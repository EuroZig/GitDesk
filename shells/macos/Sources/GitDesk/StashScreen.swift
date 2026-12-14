// `StashView`: every stash of the repository, newest first, each with its message over the branch
// it was made on and when, the current branch's marked "This branch"; beside them the stash
// selected, its message, branch and date over Restore and Discard, and under them its files and
// the diff of the file picked, as the history shows a commit
// (docs/adr/0309-every-stash-of-the-repository-is-listed.md). Everything shown is of the last
// event; a click sends an action and changes nothing here.

import AppKit
import CGitDesk

@MainActor
final class StashScreen: NSObject, Screen, NSTableViewDataSource, NSTableViewDelegate {
    /// The list: its title over the stashes.
    private let listPane = NSView()
    /// The detail: the stash selected over its files and the diff.
    private let detailPane = NSView()
    private let core: Core
    /// The last event: what the list shows and which actions are offered.
    private var shown: Shown?
    private let scroll = NSScrollView()
    private let table = NSTableView()
    /// The notice, which shows while the model has one.
    private let notice = NoticeBox(identifier: "stash.notice")
    private let details: StashDetailsView
    /// The line under the details, which shows with them.
    private let detailsLine = separator(vertical: false)
    private let filesLabel = headerLabel("stash.filesLabel")
    private let files: CommittedFileList
    private let filesColumn = NSView()
    private let diff: DiffPane
    /// The files and the diff, side by side, as the history has them.
    private let bottom: SplitView
    /// The detail reaches the foot of the pane while a stash is selected, its files and diff
    /// taking the room under the details; with none, it is as tall as the notice.
    private var fills: NSLayoutConstraint!
    /// The stashes the event carries.
    private var rows: UnsafeBufferPointer<gd_StashRow> = list(nil, 0)
    /// What the rows drawn were made of: an event that says the same is not drawn again.
    private var rowsShown: UInt64?
    /// The selection of the rows is being set from an event, not by the user.
    private var applying = false

    init(core: Core) {
        self.core = core
        details = StashDetailsView(core: core)
        diff = DiffPane(core: core)
        files = CommittedFileList(identifier: "stash.files", prefix: "stashFile") { path in
            core.send(path, gd_send_stashFile_select)
        }
        files.contextMenu = { path in core.send(path, gd_send_stashFile_contextMenu) }
        bottom = SplitView("stash.files", [filesColumn, diff.view], minimums: [180, 320], positions: [260])
        super.init()
        setUpList(table, in: scroll, column: "stash")
        table.tableColumns[0].resizingMask = .autoresizingMask
        table.rowHeight = 44
        table.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
        table.allowsEmptySelection = true
        table.dataSource = self
        table.delegate = self
        table.setAccessibilityIdentifier("stash.entries")
        scroll.automaticallyAdjustsContentInsets = false
        scroll.contentInsets = NSEdgeInsets(top: 4, left: 0, bottom: 8, right: 0)

        // The list: the title over the stashes.
        let title = headerLabel("stash.title")
        title.textColor = .labelColor
        title.stringValue = text(GD_TEXT_stashed_changes)
        let stack = column([paneHeader([title]), scroll], spacing: 0)
        for part in stack.arrangedSubviews {
            part.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        scroll.setContentHuggingPriority(.init(1), for: .vertical)
        stack.translatesAutoresizingMaskIntoConstraints = false
        listPane.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: listPane.safeAreaLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: listPane.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: listPane.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: listPane.bottomAnchor),
        ])

        // The files of the stash, under their count, which lines up with the names of the files.
        files.files.scroll.automaticallyAdjustsContentInsets = false
        files.files.scroll.contentInsets = NSEdgeInsets(top: 4, left: 0, bottom: 8, right: 0)
        let filesHeader = paneHeader([filesLabel], leading: 24)
        for part in [filesHeader, files.files.scroll] as [NSView] {
            part.translatesAutoresizingMaskIntoConstraints = false
            filesColumn.addSubview(part)
        }
        NSLayoutConstraint.activate([
            filesHeader.topAnchor.constraint(equalTo: filesColumn.topAnchor),
            filesHeader.leadingAnchor.constraint(equalTo: filesColumn.leadingAnchor),
            filesHeader.trailingAnchor.constraint(equalTo: filesColumn.trailingAnchor),
            files.files.scroll.topAnchor.constraint(equalTo: filesHeader.bottomAnchor),
            files.files.scroll.leadingAnchor.constraint(equalTo: filesColumn.leadingAnchor),
            files.files.scroll.trailingAnchor.constraint(equalTo: filesColumn.trailingAnchor),
            files.files.scroll.bottomAnchor.constraint(equalTo: filesColumn.bottomAnchor),
        ])

        // The detail: the notice and the stash, over the files and the diff.
        let right = column([notice.view, details.view, detailsLine, bottom], spacing: 0)
        for part in right.arrangedSubviews {
            part.widthAnchor.constraint(equalTo: right.widthAnchor).isActive = true
        }
        bottom.setContentHuggingPriority(.init(1), for: .vertical)
        details.view.setContentHuggingPriority(.required, for: .vertical)
        fills = right.bottomAnchor.constraint(equalTo: detailPane.bottomAnchor)
        right.translatesAutoresizingMaskIntoConstraints = false
        detailPane.addSubview(right)
        NSLayoutConstraint.activate([
            right.topAnchor.constraint(equalTo: detailPane.safeAreaLayoutGuide.topAnchor),
            right.leadingAnchor.constraint(equalTo: detailPane.leadingAnchor),
            right.trailingAnchor.constraint(equalTo: detailPane.trailingAnchor),
            right.bottomAnchor.constraint(lessThanOrEqualTo: detailPane.bottomAnchor),
        ])
    }

    var content: ScreenContent {
        .panes(list: listPane, detail: detailPane, leastList: 240, leastDetail: 420)
    }

    func render(_ shown: Shown) {
        guard let model = gd_shown_StashView(shown.window)?.pointee else { return }
        self.shown = shown
        notice.show(optional(model.has_notice, model.notice).map { text($0.text) })
        rows = list(model.rows, model.rows_len)
        if model.rowsKey != rowsShown {
            rowsShown = model.rowsKey
            applying = true
            table.reloadData()
            applying = false
        }
        syncSelection()
        let selected = optional(model.has_selected, model.selected)
        details.render(selected, of: shown)
        detailsLine.isHidden = selected == nil
        filesLabel.stringValue = optional(model.has_filesLabel, model.filesLabel) ?? ""
        files.render(model.has_files != 0 ? list(model.files, model.files_len) : list(nil, 0), of: shown,
                     canSelect: shown.can(GD_ACTION_stashFile_select))
        diff.render(model.diff, of: shown)
        bottom.isHidden = selected == nil
        fills.isActive = selected != nil
    }

    /// Selects the row of the stash the model says is selected.
    private func syncSelection() {
        let selected = rows.firstIndex { $0.selected != 0 }
        let wanted = selected.map { IndexSet(integer: $0) } ?? IndexSet()
        guard wanted != table.selectedRowIndexes else { return }
        applying = true
        table.selectRowIndexes(wanted, byExtendingSelection: false)
        applying = false
        if let selected { table.scrollRowToVisible(selected) }
    }

    func numberOfRows(in _: NSTableView) -> Int {
        rows.count
    }

    func tableView(_: NSTableView, viewFor _: NSTableColumn?, row: Int) -> NSView? {
        let cell = table.makeView(withIdentifier: StashCell.id, owner: nil) as? StashCell ?? StashCell()
        if row < rows.count { cell.show(rows[row]) }
        return cell
    }

    func tableViewSelectionDidChange(_: Notification) {
        guard !applying else { return }
        let row = table.selectedRow
        if let shown, shown.can(GD_ACTION_stash_entry_select), row >= 0, row < rows.count {
            core.send(text(rows[row].sha), gd_send_stash_entry_select)
        } else {
            // A click on no stash sends nothing: what the model selects stays selected.
            syncSelection()
        }
    }
}

/// GitDesk's icon of a branch, at the size of a line of secondary text.
@MainActor
private func branchIcon() -> NSImageView {
    let icon = NSImageView()
    icon.image = SidebarIcon.branch.image(.small)
    icon.image?.size = NSSize(width: 11, height: 11)
    icon.contentTintColor = .secondaryLabelColor
    icon.setContentHuggingPriority(.required, for: .horizontal)
    icon.setContentCompressionResistancePriority(.required, for: .horizontal)
    return icon
}

/// The mark of the current branch's stash, the one Stash All Changes made.
@MainActor
private func branchMark(_ identifier: String) -> Badge {
    let badge = Badge(text(GD_TEXT_this_branch), tint: .controlAccentColor)
    badge.text.setAccessibilityIdentifier(identifier)
    badge.setContentHuggingPriority(.required, for: .horizontal)
    badge.setContentCompressionResistancePriority(.required, for: .horizontal)
    return badge
}

/// The stash selected, as a commit's details are drawn: its message as their headline, the branch
/// it was made on and when under it, and under them what Restore does, with Discard and Restore.
@MainActor
final class StashDetailsView {
    let view: NSStackView
    private let message = NSTextField(wrappingLabelWithString: "")
    private let branch = NSTextField(labelWithString: "")
    private let date = NSTextField(labelWithString: "")
    private let mark = branchMark("stash.ofBranch")
    private let restore: ActionButton
    private let discard: ActionButton

    init(core: Core) {
        restore = ActionButton(text(GD_TEXT_restore), identifier: "stash.restore", stands: GD_ACTION_stash_restore) {
            core.send(gd_send_stash_restore)
        }
        discard = ActionButton(text(GD_TEXT_discard), identifier: "stash.discard", stands: GD_ACTION_stash_discard) {
            core.send(gd_send_stash_discard)
        }
        // Restore is the prominent button; Discard a plain one, as GitHub Desktop's is: the dialog
        // it opens asks first, and its button is the destructive one (docs/decisions.md).
        restore.tintProminence = .primary
        for button in [restore, discard] {
            button.setContentHuggingPriority(.required, for: .horizontal)
            button.setContentCompressionResistancePriority(.required, for: .horizontal)
        }
        message.font = .systemFont(ofSize: 15, weight: .semibold)
        message.maximumNumberOfLines = 3
        message.lineBreakMode = .byTruncatingTail
        message.isSelectable = true
        message.setAccessibilityIdentifier("stash.message")
        for text in [branch, date] {
            text.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            text.textColor = .secondaryLabelColor
            text.lineBreakMode = .byTruncatingTail
            text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        branch.setAccessibilityIdentifier("stash.branch")
        date.setAccessibilityIdentifier("stash.date")
        let meta = row([row([branchIcon(), branch], spacing: 4), row([symbol("clock", size: 11), date], spacing: 4),
                        mark], spacing: 16)
        meta.setHuggingPriority(.defaultHigh, for: .horizontal)
        let explanation = label(text(GD_TEXT_restore_explanation), size: NSFont.smallSystemFontSize)
        explanation.textColor = .secondaryLabelColor
        explanation.lineBreakMode = .byWordWrapping
        explanation.maximumNumberOfLines = 0
        explanation.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        explanation.setContentHuggingPriority(.init(1), for: .horizontal)
        explanation.setAccessibilityIdentifier("stash.explanation")
        let actions = row([explanation, discard, restore], spacing: 8)
        view = column([message, meta, actions], spacing: 6)
        view.setCustomSpacing(14, after: meta)
        view.edgeInsets = NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        for part in [message, actions] {
            part.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            part.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -32).isActive = true
        }
        meta.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -32).isActive = true
    }

    /// Shows `stash`, nil while none is selected, as `shown` offers its buttons.
    func render(_ stash: gd_StashRow?, of shown: Shown) {
        view.isHidden = stash == nil
        restore.enable(shown)
        discard.enable(shown)
        guard let stash else { return }
        message.stringValue = text(stash.message)
        branch.stringValue = text(stash.branch)
        date.stringValue = text(stash.date)
        mark.isHidden = stash.ofBranch == 0
    }
}

/// A row of the stashes: the stash's message, with "This branch" on the current branch's, over the
/// branch it was made on and when.
final class StashCell: NSTableCellView {
    static let id = NSUserInterfaceItemIdentifier("stashEntry")
    private let message = NSTextField(labelWithString: "")
    private let branch = NSTextField(labelWithString: "")
    private let date = NSTextField(labelWithString: "")
    private let mark = branchMark("")

    init() {
        super.init(frame: .zero)
        identifier = StashCell.id
        for text in [message, branch, date] {
            text.lineBreakMode = .byTruncatingTail
            text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        message.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        for text in [branch, date] {
            text.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            text.textColor = .secondaryLabelColor
        }
        // The date keeps to its words; the branch gives way first.
        date.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        let top = row([message, mark], spacing: 6)
        let byline = row([branchIcon(), branch, date], spacing: 4)
        byline.setCustomSpacing(10, after: branch)
        let lines = column([top, byline], spacing: 2)
        top.widthAnchor.constraint(lessThanOrEqualTo: lines.widthAnchor).isActive = true
        byline.widthAnchor.constraint(lessThanOrEqualTo: lines.widthAnchor).isActive = true
        lines.setContentHuggingPriority(.init(1), for: .horizontal)
        lines.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        // The lines are in the middle of the row, as a commit's are.
        let stack = row([lines], spacing: 0)
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
        stack.pin(to: self)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// The mark turns white on the background of a selection that has the focus.
    override var backgroundStyle: NSView.BackgroundStyle {
        didSet { mark.emphasize(backgroundStyle == .emphasized) }
    }

    func show(_ stash: gd_StashRow) {
        let sha = text(stash.sha)
        message.stringValue = text(stash.message)
        message.setAccessibilityIdentifier("stash:\(sha)")
        branch.stringValue = text(stash.branch)
        branch.setAccessibilityIdentifier("stashBranch:\(sha)")
        date.stringValue = text(stash.date)
        date.setAccessibilityIdentifier("stashDate:\(sha)")
        mark.isHidden = stash.ofBranch == 0
        mark.text.setAccessibilityIdentifier("stashMark:\(sha)")
        mark.emphasize(backgroundStyle == .emphasized)
    }
}
