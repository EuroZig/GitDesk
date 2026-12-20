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
    /// The list, its title over the stashes, and the detail, the stash selected over its files and
    /// the diff.
    private let panes: CommitPanes
    private let core: Core
    /// The last event: what the list shows and which actions are offered.
    private var shown: Shown?
    private let details: StashDetailsView
    /// The stashes the event carries.
    private var rows: UnsafeBufferPointer<gd_StashRow> = list(nil, 0)

    init(core: Core) {
        self.core = core
        details = StashDetailsView(core: core)
        panes = CommitPanes(core: core, name: "stash", filePrefix: "stashFile") { path in
            core.send(path, gd_send_stashFile_select)
        }
        panes.files.contextMenu = { path in core.send(path, gd_send_stashFile_contextMenu) }
        super.init()

        // The list: the title over the stashes.
        let title = headerLabel("stash.title")
        title.textColor = .labelColor
        title.stringValue = text(GD_TEXT_stashed_changes)
        panes.showList(of: self, column: "stash", identifier: "stash.entries", header: [paneHeader([title])])

        // The detail: the notice and the stash, over the files and the diff.
        panes.showDetail(details.view)
    }

    var content: ScreenContent {
        .panes(list: panes.listPane, detail: panes.detailPane,leastList: 240, leastDetail: 420)
    }

    func render(_ shown: Shown) {
        guard let model = gd_shown_StashView(shown.window)?.pointee else { return }
        self.shown = shown
        panes.notice.show(optional(model.has_notice, model.notice).map { text($0.text) })
        rows = list(model.rows, model.rows_len)
        panes.reload(rows: model.rowsKey)
        syncSelection()
        let selected = optional(model.has_selected, model.selected)
        details.render(selected, of: shown)
        panes.detailsLine.isHidden = selected == nil
        panes.render(files: model.has_files != 0 ? list(model.files, model.files_len) : nil,
                     label: optional(model.has_filesLabel, model.filesLabel),
                     canSelect: shown.can(GD_ACTION_stashFile_select), diff: model.diff, of: shown)
        panes.showFiles(selected != nil)
    }

    /// Selects the row of the stash the model says is selected.
    private func syncSelection() {
        panes.select(row: rows.firstIndex { $0.selected != 0 })
    }

    func numberOfRows(in _: NSTableView) -> Int {
        rows.count
    }

    func tableView(_ table: NSTableView, viewFor _: NSTableColumn?, row: Int) -> NSView? {
        let cell = table.makeView(withIdentifier: StashCell.id, owner: nil) as? StashCell ?? StashCell()
        if row < rows.count { cell.show(rows[row]) }
        return cell
    }

    func tableViewSelectionDidChange(_: Notification) {
        guard !panes.applying else { return }
        let row = panes.table.selectedRow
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
