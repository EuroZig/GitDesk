// `RefsView`: every ref of the repository, HEAD first, then a group of each namespace the refs are
// under, as an outline beside the sidebar, under a search field that narrows them. A ref's row has
// its name, the ref a symbolic one names, the kind of what it points at where that is no commit,
// the subject of the commit it leads to and its short sha, whose words are all the core's or
// git's. A keystroke in the field sends `refs.search`; a click on a ref's row sends what the core
// says it shows, and a right click asks for its menu. Everything shown is of the last event, but
// which groups are closed, which the shell keeps as the sidebar keeps its groups.

import AppKit
import CGitDesk

@MainActor
final class RefsScreen: NSObject, Screen, NSOutlineViewDataSource, NSOutlineViewDelegate, NSSearchFieldDelegate {
    /// The rows are read from the core this many at a time.
    private static let chunk = 2000
    /// The widest the names' column gets, so the subjects keep room.
    private static let widestName: CGFloat = 280
    private let pane = NSView()
    private let core: Core
    private var shown: Shown?
    private let search = NSSearchField()
    /// The text of the search sent last, or the model's.
    private var searchSent = ""
    private let scroll = NSScrollView()
    private let outline = MenuOutline()
    private let count: NSTextField = {
        let count = headerLabel("refs.count")
        count.setContentCompressionResistancePriority(.required, for: .horizontal)
        return count
    }()
    /// What the list says while the search finds no ref, in its middle.
    private let noMatch = label()
    private let notice = NoticeBox(identifier: "refs.notice")
    /// The rows of the list, as the model lists them, a heading before the refs of its group.
    private var rows: [RefEntry] = []
    /// The rows at the top, HEAD and the headings, by their indexes in `rows`, and the refs each
    /// heading holds.
    private var top: [Int] = []
    private var held: [Int: [Int]] = [:]
    /// A row's item, one object per row by its id, kept between events as an outline view needs.
    private var nodes: [String: Node] = [:]
    /// What the rows drawn were made of: an event that says the same is not read again.
    private var rowsShown: UInt64?
    /// The width of the names' column: the widest name drawn, up to `widestName`.
    private var nameWidth: CGFloat = 0
    /// The repository whose refs are drawn, by its path, which keeps the groups closed across
    /// launches.
    private var repository: String?
    /// The groups closed, by their namespaces.
    private var closed: Set<String> = []
    /// The groups open are being set from an event, not by the user.
    private var applying = false

    /// The row of a heading or of a ref, by its namespace or its full name.
    private final class Node {
        let id: String
        init(_ id: String) {
            self.id = id
        }
    }

    /// A row of the list: the heading of a group, or a ref.
    struct RefEntry: Equatable {
        /// A heading's namespace; nil for a ref.
        let group: String?
        let count: String
        let ref: String
        let name: String
        let sha: String
        let kind: String
        let target: String
        let subject: String
        /// What a click on the row shows, and what it sends that with.
        let shows: gd_RefShows
        let branch: String
        let remote: String
        let commit: String

        init(_ row: gd_RefRow) {
            group = optional(row.has_group, row.group)
            count = text(row.count)
            ref = text(row.ref)
            name = text(row.name)
            sha = text(row.sha)
            kind = text(row.kind)
            target = text(row.target)
            subject = text(row.subject)
            shows = row.shows
            branch = text(row.branch)
            remote = text(row.remote)
            commit = text(row.commit)
        }

        var id: String { group.map { "group:" + $0 } ?? "ref:" + ref }
    }

    init(core: Core) {
        self.core = core
        super.init()
        setUpList(outline, in: scroll, column: "ref")
        outline.outlineTableColumn = outline.tableColumns.first
        outline.tableColumns[0].resizingMask = .autoresizingMask
        outline.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
        outline.rowHeight = 28
        outline.allowsEmptySelection = true
        outline.allowsTypeSelect = true
        outline.autoresizesOutlineColumn = false
        outline.dataSource = self
        outline.delegate = self
        outline.target = self
        outline.action = #selector(clicked)
        outline.asked = { [weak self] row in self?.openMenu(row) }
        outline.setAccessibilityIdentifier("refs.list")
        scroll.automaticallyAdjustsContentInsets = false
        scroll.contentInsets = NSEdgeInsets(top: 4, left: 0, bottom: 8, right: 0)

        search.placeholderString = text(GD_TEXT_search_refs)
        search.sendsSearchStringImmediately = true
        search.delegate = self
        search.target = self
        search.action = #selector(searchAction)
        search.setAccessibilityIdentifier("refs.search")
        search.setAccessibilityLabel(text(GD_TEXT_search_refs))
        search.setContentHuggingPriority(.init(1), for: .horizontal)

        // The notice, the search, then the title and the count over the refs.
        let title = headerLabel("refs.title")
        title.textColor = .labelColor
        title.stringValue = text(gd_Area_text(language, GD_Area_refs))
        let searchBar = row([search], spacing: 6)
        searchBar.edgeInsets = NSEdgeInsets(top: 8, left: Metrics.inset, bottom: 0, right: Metrics.inset)
        let stack = column([notice.view, searchBar, paneHeader([title, count]), scroll], spacing: 0)
        for part in stack.arrangedSubviews {
            part.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        scroll.setContentHuggingPriority(.init(1), for: .vertical)
        noMatch.textColor = .secondaryLabelColor
        noMatch.alignment = .center
        noMatch.setAccessibilityIdentifier("refs.noMatch")
        noMatch.isHidden = true
        for part in [stack, noMatch] {
            part.translatesAutoresizingMaskIntoConstraints = false
            pane.addSubview(part)
        }
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: pane.safeAreaLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: pane.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: pane.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: pane.bottomAnchor),
            noMatch.centerXAnchor.constraint(equalTo: scroll.centerXAnchor),
            noMatch.centerYAnchor.constraint(equalTo: scroll.centerYAnchor),
            noMatch.widthAnchor.constraint(lessThanOrEqualTo: scroll.widthAnchor, constant: -32),
        ])
    }

    var content: ScreenContent {
        .wide(pane, least: 480)
    }

    func render(_ shown: Shown) {
        guard let model = gd_shown_RefsView(shown.window)?.pointee else { return }
        self.shown = shown
        notice.show(optional(model.has_notice, model.notice).map { text($0.text) })
        count.stringValue = text(model.count)
        if search.currentEditor() == nil, search.stringValue != text(model.search) {
            search.stringValue = text(model.search)
        }
        searchSent = text(model.search)
        search.enable(GD_ACTION_refs_search, in: shown)
        let said = optional(model.has_noMatch, model.noMatch)
        noMatch.stringValue = said ?? ""
        noMatch.isHidden = said == nil
        // Another repository: its groups closed are those it had.
        let givenRepository = RepositoryModel(shown.main).flatMap {
            optional($0.sidebar.has_repository, $0.sidebar.repository)
        }
        if givenRepository != repository {
            repository = givenRepository
            closed = KeptRows.read(Self.key(repository))
            rowsShown = nil
        }
        let key: UInt64? = model.has_rows != 0 ? model.rowsKey : nil
        if key != rowsShown {
            rowsShown = key
            readRows(model.has_rows != 0 ? Int(model.rows) : 0)
        }
    }

    /// Reads the rows of the list anew, `count` of them, and draws them with the groups open that
    /// the user left open.
    private func readRows(_ count: Int) {
        var read: [RefEntry] = []
        read.reserveCapacity(count)
        var offset = 0
        while offset < count {
            guard let range = core.refRows(offset: offset, limit: Self.chunk) else {
                // The view changed since the event: the next one reads them again.
                rowsShown = nil
                return
            }
            let items = list(gd_items_refs(range.c), range.c.pointee.items_len)
            if items.isEmpty { break }
            read.append(contentsOf: items.map(RefEntry.init))
            offset += items.count
        }
        rows = read
        top = []
        held = [:]
        var heading: Int?
        for (index, row) in rows.enumerated() {
            if row.group != nil {
                heading = index
                top.append(index)
                held[index] = []
            } else if let heading {
                held[heading]?.append(index)
            } else {
                top.append(index)
            }
        }
        let font = RefCell.nameFont
        let widest = rows.lazy.filter { $0.group == nil }
            .map { ($0.name as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        nameWidth = min(ceil(widest) + 2, Self.widestName)
        applying = true
        outline.reloadData()
        for index in top where rows[index].group.map({ !closed.contains($0) }) == true {
            outline.expandItem(node(rows[index].id))
        }
        applying = false
    }

    private func node(_ id: String) -> Node {
        if let node = nodes[id] { return node }
        let node = Node(id)
        nodes[id] = node
        return node
    }

    private func entry(of item: Any?) -> RefEntry? {
        guard let node = item as? Node else { return nil }
        return rows.first { $0.id == node.id }
    }

    /// Where the user defaults keep the groups closed of the repository `repository`; none while a
    /// UI script drives the app, whose sessions start with every group open.
    private static func key(_ repository: String?) -> String? {
        guard let repository, !UIScript.drives else { return nil }
        return "refs.closed." + repository
    }

    // ---- the outline ----

    func outlineView(_: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        under(item).count
    }

    func outlineView(_: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        node(rows[under(item)[index]].id)
    }

    /// The rows under `item`, by their indexes in `rows`, and those at the top under nil.
    private func under(_ item: Any?) -> [Int] {
        guard let item else { return top }
        guard let node = item as? Node, let index = rows.firstIndex(where: { $0.id == node.id }) else { return [] }
        return held[index] ?? []
    }

    func outlineView(_: NSOutlineView, isItemExpandable item: Any) -> Bool {
        entry(of: item)?.group != nil
    }

    func outlineView(_ outline: NSOutlineView, viewFor _: NSTableColumn?, item: Any) -> NSView? {
        guard let entry = entry(of: item) else { return nil }
        if entry.group != nil {
            let cell = outline.makeView(withIdentifier: RefGroupCell.id, owner: nil) as? RefGroupCell
                ?? RefGroupCell()
            cell.show(entry)
            return cell
        }
        let cell = outline.makeView(withIdentifier: RefCell.id, owner: nil) as? RefCell ?? RefCell()
        // A ref at the top, HEAD, has its names' column as wide as a group's ref has it with its
        // indent, so the subjects line up.
        let level = outline.level(forItem: item)
        cell.show(entry, nameWidth: nameWidth + (level == 0 ? outline.indentationPerLevel : 0))
        return cell
    }

    /// A click on a ref's row sends what the core says it shows: a branch's history, a remote
    /// branch's, or a tag's commit. A click on a group's row opens or closes it, as its triangle
    /// does, which takes its own click.
    @objc private func clicked() {
        let row = outline.clickedRow
        guard row >= 0, let item = outline.item(atRow: row), let entry = entry(of: item) else { return }
        guard entry.group != nil else { return show(entry) }
        if let event = NSApp.currentEvent,
           outline.frameOfOutlineCell(atRow: row).contains(outline.convert(event.locationInWindow, from: nil)) {
            return
        }
        if outline.isItemExpanded(item) { outline.collapseItem(item) } else { outline.expandItem(item) }
    }

    /// Sends what the ref of `entry` shows, where the event offers it.
    private func show(_ entry: RefEntry) {
        guard let shown else { return }
        switch entry.shows {
        case GD_RefShows_branch where shown.can(GD_ACTION_branch_show):
            core.send(entry.branch, gd_send_branch_show)
        case GD_RefShows_remoteBranch where shown.can(GD_ACTION_remoteBranch_show):
            core.send(gd_send_remoteBranch_show) { gd_RemoteBranch(remote: $0(entry.remote), branch: $0(entry.branch)) }
        case GD_RefShows_commit where shown.can(GD_ACTION_ref_commit_select):
            core.send(entry.commit, gd_send_ref_commit_select)
        default:
            break
        }
    }

    /// A right click on a ref's row asks for its menu; a heading has none.
    private func openMenu(_ row: Int) {
        guard let shown, shown.can(GD_ACTION_ref_contextMenu), row >= 0,
              let entry = entry(of: outline.item(atRow: row)), entry.group == nil else { return }
        core.send(entry.ref, gd_send_ref_contextMenu)
    }

    func outlineView(_: NSOutlineView, shouldSelectItem item: Any) -> Bool {
        entry(of: item)?.group == nil
    }

    func outlineView(_: NSOutlineView, typeSelectStringFor _: NSTableColumn?, item: Any) -> String? {
        entry(of: item).map { $0.group ?? $0.name }
    }

    func outlineViewItemDidExpand(_ notification: Notification) {
        guard !applying, let group = entry(of: notification.userInfo?["NSObject"])?.group else { return }
        closed.remove(group)
        KeptRows.write(closed, Self.key(repository))
    }

    func outlineViewItemDidCollapse(_ notification: Notification) {
        guard !applying, let group = entry(of: notification.userInfo?["NSObject"])?.group else { return }
        closed.insert(group)
        KeptRows.write(closed, Self.key(repository))
    }

    // ---- the search ----

    func controlTextDidChange(_: Notification) {
        sendSearch()
    }

    /// The field's action: the clear button and Escape empty the field and send it, which a
    /// keystroke does too, as the field sends its text at once (`sendsSearchStringImmediately`).
    @objc private func searchAction() {
        sendSearch()
    }

    /// Sends the text of the field, unless it was sent last or is the model's.
    private func sendSearch() {
        guard let shown, shown.can(GD_ACTION_refs_search), search.stringValue != searchSent else { return }
        searchSent = search.stringValue
        core.send(search.stringValue, gd_send_refs_search)
    }
}

/// The heading of a group of refs: its namespace, and how many refs it shows at its trailing end.
final class RefGroupCell: NSTableCellView {
    static let id = NSUserInterfaceItemIdentifier("refGroup")
    private let group = NSTextField(labelWithString: "")
    private let count = NSTextField(labelWithString: "")

    init() {
        super.init(frame: .zero)
        identifier = RefGroupCell.id
        group.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        group.lineBreakMode = .byTruncatingMiddle
        group.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        count.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        count.textColor = .secondaryLabelColor
        count.setContentHuggingPriority(.required, for: .horizontal)
        count.setContentCompressionResistancePriority(.required, for: .horizontal)
        let space = NSView()
        space.setContentHuggingPriority(.init(1), for: .horizontal)
        let stack = row([group, space, count], spacing: 8)
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 2, bottom: 0, right: 6)
        stack.pin(to: self)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    func show(_ entry: RefsScreen.RefEntry) {
        let name = entry.group ?? ""
        group.stringValue = name
        group.setAccessibilityIdentifier("refGroup:\(name)")
        count.stringValue = entry.count
        count.setAccessibilityIdentifier("refGroupCount:\(name)")
    }
}

/// A row of a ref: its name in a column as wide as the widest, then the ref a symbolic one names
/// after an arrow, the kind of what it points at where that is no commit, the commit's subject,
/// and its short sha at the trailing end.
final class RefCell: NSTableCellView {
    static let id = NSUserInterfaceItemIdentifier("refRow")
    static let nameFont = NSFont.systemFont(ofSize: NSFont.systemFontSize)
    private let name = NSTextField(labelWithString: "")
    private let arrow = symbol("arrow.right", size: 10)
    private let target = NSTextField(labelWithString: "")
    private let kind = NSTextField(labelWithString: "")
    private let subject = NSTextField(labelWithString: "")
    private let sha = NSTextField(labelWithString: "")
    private var nameWidth: NSLayoutConstraint!

    init() {
        super.init(frame: .zero)
        identifier = RefCell.id
        name.font = RefCell.nameFont
        name.lineBreakMode = .byTruncatingMiddle
        nameWidth = name.widthAnchor.constraint(equalToConstant: 0)
        nameWidth.isActive = true
        for text in [target, kind, subject] {
            text.textColor = .secondaryLabelColor
            text.lineBreakMode = .byTruncatingTail
        }
        target.lineBreakMode = .byTruncatingMiddle
        // The subject gives way first, then the target; the kind, a word, stays.
        subject.setContentCompressionResistancePriority(.init(249), for: .horizontal)
        subject.setContentHuggingPriority(.init(1), for: .horizontal)
        target.setContentCompressionResistancePriority(.init(250), for: .horizontal)
        kind.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        sha.font = .monospacedSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        sha.textColor = .secondaryLabelColor
        for fixed in [kind, sha] {
            fixed.setContentHuggingPriority(.required, for: .horizontal)
            fixed.setContentCompressionResistancePriority(.required, for: .horizontal)
        }
        let pointing = row([arrow, target], spacing: 3)
        let stack = row([name, pointing, kind, subject, sha], spacing: 10)
        stack.distribution = .fill
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 2, bottom: 0, right: 6)
        stack.pin(to: self)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    func show(_ entry: RefsScreen.RefEntry, nameWidth width: CGFloat) {
        let id = entry.ref
        nameWidth.constant = width
        name.stringValue = entry.name
        name.toolTip = entry.ref
        name.setAccessibilityIdentifier("ref:\(id)")
        target.stringValue = entry.target
        target.setAccessibilityIdentifier("refTarget:\(id)")
        target.superview?.isHidden = entry.target.isEmpty
        // The kind is said where what the ref points at is no commit, as a tree or an annotated tag.
        kind.stringValue = entry.kind
        kind.setAccessibilityIdentifier("refKind:\(id)")
        kind.isHidden = entry.kind.isEmpty || entry.kind == "commit"
        subject.stringValue = entry.subject
        // Empty, the subject still fills the row, so the sha stays at its trailing end.
        subject.setAccessibilityIdentifier("refSubject:\(id)")
        sha.stringValue = entry.sha
        sha.setAccessibilityIdentifier("refSha:\(id)")
    }
}
