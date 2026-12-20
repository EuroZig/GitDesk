// `ReflogView`: where HEAD was, newest first, each entry with what moved HEAD there over its
// commit's short sha, summary and when; beside them the details of the commit of the entry
// selected and what moved HEAD to it, over the files of the commit and the diff of the file
// picked, as the history shows a commit, or a placeholder while none is selected. A right click on
// an entry asks for its menu. Everything shown is of the last event; a click sends an action and
// changes nothing here.

import AppKit
import CGitDesk

@MainActor
final class ReflogScreen: NSObject, Screen, NSTableViewDataSource, NSTableViewDelegate {
    /// The list, its title and count over the entries, and the detail, the commit of the entry
    /// selected over its files and the diff, or the placeholder.
    private let panes: CommitPanes
    private let core: Core
    /// The last event: what the list shows and which actions are offered.
    private var shown: Shown?
    private let count: NSTextField = {
        let count = headerLabel("reflog.count")
        count.setContentCompressionResistancePriority(.required, for: .horizontal)
        return count
    }()
    private let details: CommitDetailsView
    /// What moved HEAD to the entry selected, and when, under its commit.
    private let moved = label(size: NSFont.smallSystemFontSize)
    private let placeholder = label()
    private let placeholderView = NSView()
    /// The entries the event carries.
    private var rows: UnsafeBufferPointer<gd_ReflogRow> = list(nil, 0)

    init(core: Core) {
        self.core = core
        details = CommitDetailsView(core: core)
        panes = CommitPanes(core: core, name: "reflog", filePrefix: "commitFile") { path in
            core.send(path, gd_send_commitFile_select)
        }
        super.init()
        panes.table.asked = { [weak self] row in self?.openMenu(row) }

        // The list: the title and the count over the entries.
        let title = headerLabel("reflog.title")
        title.textColor = .labelColor
        title.stringValue = text(GD_TEXT_reflog)
        panes.showList(of: self, column: "entry", identifier: "reflog.entries", header: [paneHeader([title, count])])

        // The detail: the notice, the commit and what moved HEAD to it, over the files and the
        // diff; the placeholder in the middle while no entry is selected.
        moved.textColor = .secondaryLabelColor
        moved.lineBreakMode = .byTruncatingTail
        moved.setAccessibilityIdentifier("reflog.moved")
        let movedRow = row([symbol("arrow.counterclockwise", size: 11), moved], spacing: 4)
        movedRow.edgeInsets = NSEdgeInsets(top: 0, left: 16, bottom: 14, right: 16)
        // The line is as tall as what it holds, so the room left over goes to the files and the
        // diff alone.
        movedRow.setHuggingPriority(.defaultHigh, for: .vertical)
        panes.showDetail(details.view, under: [movedRow])
        let detailPane = panes.detailPane
        let image = NSImageView()
        image.image = SidebarIcon.reflog.image(.default)
        image.image?.size = NSSize(width: 44, height: 44)
        image.contentTintColor = .tertiaryLabelColor
        placeholder.textColor = .secondaryLabelColor
        placeholder.alignment = .center
        placeholder.setAccessibilityIdentifier("reflog.placeholder")
        let middle = column([image, placeholder], spacing: 12)
        middle.alignment = .centerX
        middle.translatesAutoresizingMaskIntoConstraints = false
        placeholderView.addSubview(middle)
        placeholderView.translatesAutoresizingMaskIntoConstraints = false
        detailPane.addSubview(placeholderView)
        NSLayoutConstraint.activate([
            placeholderView.topAnchor.constraint(equalTo: detailPane.safeAreaLayoutGuide.topAnchor),
            placeholderView.leadingAnchor.constraint(equalTo: detailPane.leadingAnchor),
            placeholderView.trailingAnchor.constraint(equalTo: detailPane.trailingAnchor),
            placeholderView.bottomAnchor.constraint(equalTo: detailPane.bottomAnchor),
            middle.centerXAnchor.constraint(equalTo: placeholderView.centerXAnchor),
            middle.centerYAnchor.constraint(equalTo: placeholderView.centerYAnchor),
            middle.widthAnchor.constraint(lessThanOrEqualTo: placeholderView.widthAnchor, constant: -40),
        ])
    }

    var content: ScreenContent {
        .panes(list: panes.listPane, detail: panes.detailPane,leastList: 240, leastDetail: 420)
    }

    func render(_ shown: Shown) {
        guard let model = gd_shown_ReflogView(shown.window)?.pointee else { return }
        self.shown = shown
        panes.notice.show(optional(model.has_notice, model.notice).map { text($0.text) })
        count.stringValue = text(model.count)
        rows = model.has_rows != 0 ? list(model.rows, model.rows_len) : list(nil, 0)
        panes.reload(rows: model.has_rows != 0 ? model.rowsKey : nil)
        syncSelection()
        let commit = optional(model.has_commit, model.commit)
        details.render(commit, of: shown)
        let said = optional(model.has_moved, model.moved)
        moved.stringValue = said ?? ""
        moved.superview?.isHidden = said == nil
        panes.detailsLine.isHidden = commit == nil
        // The files of the entry's commit and the diff of the one picked, as the history's.
        panes.render(files: model.has_files != 0 ? list(model.files, model.files_len) : nil,
                     label: optional(model.has_filesLabel, model.filesLabel),
                     canSelect: shown.can(GD_ACTION_commitFile_select), diff: model.diff, of: shown)
        panes.showFiles(commit != nil)
        placeholder.stringValue = text(model.placeholder)
        placeholderView.isHidden = commit != nil
    }

    /// Selects the row of the entry the model says is selected.
    private func syncSelection() {
        panes.select(row: rows.firstIndex { $0.selected != 0 })
    }

    func numberOfRows(in _: NSTableView) -> Int {
        rows.count
    }

    func tableView(_ table: NSTableView, viewFor _: NSTableColumn?, row: Int) -> NSView? {
        let cell = table.makeView(withIdentifier: ReflogCell.id, owner: nil) as? ReflogCell ?? ReflogCell()
        if row < rows.count { cell.show(rows[row]) }
        return cell
    }

    func tableViewSelectionDidChange(_: Notification) {
        guard !panes.applying else { return }
        let row = panes.table.selectedRow
        if let shown, shown.can(GD_ACTION_reflog_entry_select), row >= 0, row < rows.count {
            core.send(gd_ReflogChoice(entry: rows[row].entry), gd_send_reflog_entry_select)
        } else {
            // A click on no entry sends nothing: what the model selects stays selected.
            syncSelection()
        }
    }

    private func openMenu(_ row: Int) {
        guard let shown, row >= 0, row < rows.count, shown.can(GD_ACTION_reflog_entry_contextMenu) else { return }
        core.send(text(rows[row].sha), gd_send_reflog_entry_contextMenu)
    }
}

/// A row of the reflog: the initials of the author of its commit, what moved HEAD there and the
/// commit's tags, over the commit's short sha, its summary and when HEAD moved.
final class ReflogCell: NSTableCellView {
    static let id = NSUserInterfaceItemIdentifier("reflogEntry")
    private let avatar = Avatar(size: 24)
    private let subject = NSTextField(labelWithString: "")
    private let byline = NSTextField(labelWithString: "")
    private let tags = row([], spacing: 4)

    init() {
        super.init(frame: .zero)
        identifier = ReflogCell.id
        for text in [subject, byline] {
            text.lineBreakMode = .byTruncatingTail
            text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        subject.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        byline.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        byline.textColor = .secondaryLabelColor
        tags.setContentHuggingPriority(.required, for: .horizontal)
        tags.setContentCompressionResistancePriority(.required, for: .horizontal)
        let top = row([subject, tags], spacing: 6)
        let lines = column([top, byline], spacing: 2)
        top.widthAnchor.constraint(lessThanOrEqualTo: lines.widthAnchor).isActive = true
        byline.widthAnchor.constraint(lessThanOrEqualTo: lines.widthAnchor).isActive = true
        lines.setContentHuggingPriority(.init(1), for: .horizontal)
        lines.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let stack = row([avatar, lines], spacing: 10)
        stack.distribution = .fill
        // A commit without initials keeps their place, so the lines of the rows line up.
        stack.detachesHiddenViews = false
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
        stack.pin(to: self)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// The initials and the tags turn white on the background of a selection that has the focus.
    override var backgroundStyle: NSView.BackgroundStyle {
        didSet { emphasize() }
    }

    private func emphasize() {
        let emphasized = backgroundStyle == .emphasized
        avatar.emphasize(emphasized)
        for case let badge as Badge in tags.arrangedSubviews { badge.emphasize(emphasized) }
    }

    func show(_ entry: gd_ReflogRow) {
        subject.stringValue = text(entry.subject)
        subject.setAccessibilityIdentifier("entry:\(entry.entry)")
        byline.stringValue = text(entry.byline)
        byline.setAccessibilityIdentifier("entryByline:\(entry.entry)")
        avatar.show(optional(entry.has_initials, entry.initials))
        tags.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for name in texts(entry.tags, entry.tags_len) {
            tags.addArrangedSubview(TagBadge(name, identifier: "entryTag:\(name)"))
        }
        emphasize()
    }
}
