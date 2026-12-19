// `IssuesView`: the issues the repository keeps (docs/adr/0286-issues-are-an-area-of-the-window.md),
// laid out as a list, as a board or as a graph, as the model says (docs/ux/macos-conventions.md, "A
// board of cards" and "A graph of issues on a canvas"). The list: a search field, Open and Closed,
// the pop-ups of the labels and of the authors, and under a header that names what it lists,
// counts it and holds the control of its order (`IssueSortButton`), the issues as an outline, a
// sub-issue under its parent; beside it the issue selected (`IssueDetailView`). The board
// (`IssueBoard`): the same filter and header, with the control of the board's order, over a column
// per workflow state and done work, beside the sidebar, the issue of the card
// selected in a pane at its trailing side, which the button at the end of the filter's row hides and
// shows again (`issues.detail.toggle`). The graph (`IssueGraph`) takes the board's place in that
// pane, under the same filter. Everything shown is of the last event; a click or a
// keystroke sends an action and changes nothing here, but which parents are open, which the shell
// keeps as the sidebar keeps its folders.

import AppKit
import CGitDesk

@MainActor
final class IssuesScreen: NSObject, Screen, NSOutlineViewDataSource, NSOutlineViewDelegate {
    private let listPane = NSView()
    private let core: Core
    /// The last event: what the list shows and which actions are offered.
    private var shown: Shown?
    /// The search, the filter, the header and the status lines over and under the list, and those
    /// over and under the board: one of them is in the window.
    private let listFilter: IssuesFilter
    private let boardFilter: IssuesFilter
    /// Why the list shows no issue, while the model says.
    private let empty = label(size: NSFont.smallSystemFontSize)
    private let scroll = NSScrollView()
    private let outline = NSOutlineView()
    private let detail: IssueDetailView
    private let board: IssueBoard
    private let graph: IssueGraph
    /// The board or the graph, under its filter, beside the detail of the issue selected.
    private let boardPane: IssueBoardPane
    /// How the issues are laid out, as the last event says.
    private var layout = GD_IssuesLayout_list
    /// The rows drawn, as the model lists them, a parent before its sub-issues.
    private var rows: [IssueEntry] = []
    /// The rows each row holds, by its index in `rows`, and those at the top under nil.
    private var held: [Int?: [Int]] = [:]
    /// A row's item, one object per issue by its id, kept between events as an outline view needs.
    private var nodes: [String: Node] = [:]
    /// The repository whose issues are drawn, by its path, which keeps the parents open across
    /// launches, as the sidebar keeps its folders.
    private var repository: String?
    /// The parents that are open, by their ids.
    private var expanded: Set<String> = []
    /// The issue selected when it was last drawn: the parents of one newly selected open.
    private var marked: String?
    /// The selection or the parents open are being set from an event, not by the user.
    private var applying = false

    /// The row of an issue: its id, which the core names it by.
    private final class Node {
        let id: String
        init(_ id: String) {
            self.id = id
        }
    }

    init(core: Core) {
        self.core = core
        detail = IssueDetailView(core: core)
        listFilter = IssuesFilter(core: core, wide: false)
        boardFilter = IssuesFilter(core: core, wide: true)
        board = IssueBoard(core: core)
        graph = IssueGraph(core: core)
        boardPane = IssueBoardPane(filter: boardFilter, board: board)
        super.init()
        empty.textColor = .secondaryLabelColor
        empty.alignment = .center
        empty.setAccessibilityIdentifier("issues.empty")

        setUpList(outline, in: scroll, column: "issue")
        outline.outlineTableColumn = outline.tableColumns.first
        outline.tableColumns[0].resizingMask = .autoresizingMask
        outline.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
        outline.autoresizesOutlineColumn = false
        outline.rowHeight = 44
        outline.indentationPerLevel = 16
        outline.allowsEmptySelection = true
        outline.dataSource = self
        outline.delegate = self
        outline.setAccessibilityIdentifier("issues.list")
        scroll.automaticallyAdjustsContentInsets = false
        scroll.contentInsets = NSEdgeInsets(top: 4, left: 0, bottom: 8, right: 0)

        // The list: the search over the filter, over the header and the issues.
        let left = listPane
        let stack = column(listFilter.bars + [listFilter.header, scroll, listFilter.status], spacing: 8)
        stack.setCustomSpacing(4, after: listFilter.bars[listFilter.bars.count - 1])
        stack.setCustomSpacing(0, after: listFilter.header)
        stack.setCustomSpacing(0, after: scroll)
        for part in stack.arrangedSubviews {
            part.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        scroll.setContentHuggingPriority(.init(1), for: .vertical)
        for part in [stack, empty] as [NSView] {
            part.translatesAutoresizingMaskIntoConstraints = false
            left.addSubview(part)
        }
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: left.safeAreaLayoutGuide.topAnchor, constant: 8),
            stack.leadingAnchor.constraint(equalTo: left.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: left.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: left.bottomAnchor),
            empty.topAnchor.constraint(equalTo: scroll.topAnchor, constant: 24),
            empty.leadingAnchor.constraint(equalTo: left.leadingAnchor, constant: 24),
            empty.trailingAnchor.constraint(equalTo: left.trailingAnchor, constant: -24),
        ])
    }

    /// The list beside the detail, or the board or the graph, which fills the window beside the
    /// sidebar and holds the detail itself; the sidebar collapses at the same width for each.
    var content: ScreenContent {
        layout == GD_IssuesLayout_list ? .panes(list: listPane, detail: detail.view)
            : .wide(boardPane.view, least: IssueBoardPane.least)
    }

    func render(_ shown: Shown) {
        guard let model = gd_shown_IssuesView(shown.window)?.pointee else { return }
        self.shown = shown
        layout = model.layout
        listFilter.render(model, of: shown)
        boardFilter.render(model, of: shown)
        let labelNames = listFilter.labelNames
        let none = optional(model.has_empty, model.empty)
        empty.stringValue = none ?? ""
        empty.isHidden = none == nil

        let given = model.has_rows != 0
            ? list(model.rows, model.rows_len).map { IssueEntry($0, labels: labelNames) } : []
        let givenRepository = RepositoryModel(shown.main).flatMap {
            optional($0.sidebar.has_repository, $0.sidebar.repository)
        }
        applying = true
        if givenRepository != repository {
            repository = givenRepository
            expanded = KeptRows.read(Self.key(repository))
            marked = nil
            rows = []
        }
        if given != rows {
            rows = given
            held = Dictionary(grouping: rows.indices, by: { rows[$0].parent })
            outline.reloadData()
            open()
        }
        select()
        applying = false
        outline.isEnabled = shown.can(GD_ACTION_issue_select)
        board.render(list(model.columns, model.columns_len).map { IssueColumn($0, labels: labelNames) },
                     reorderRefused: optional(model.has_reorderRefused, model.reorderRefused), of: shown)
        graph.render(optional(model.has_graph, model.graph).map(IssueGraphEntry.init), empty: none, of: shown)
        detail.render(model, of: shown)
        // On the board and the graph, the detail shows beside it while an issue is selected and the
        // model shows it; the board or the graph fills the width otherwise.
        if layout != GD_IssuesLayout_list {
            boardPane.lay(layout == GD_IssuesLayout_graph ? graph.view : board.view)
            boardPane.show(model.has_issue != 0 && model.detailHidden == 0 ? detail.view : nil)
        }
    }

    /// Opens the parents the user left open, and those that hold the issue selected where it is
    /// newly selected, a parent before what it holds.
    private func open() {
        let selected = rows.first(where: \.selected)
        if let selected, selected.id != marked {
            var parent = selected.parent
            while let index = parent {
                expanded.insert(rows[index].id)
                parent = rows[index].parent
            }
        }
        marked = selected?.id
        for row in rows where row.folder && expanded.contains(row.id) {
            if let parent = row.parent, !outline.isItemExpanded(node(rows[parent].id)) { continue }
            outline.expandItem(node(row.id))
        }
    }

    /// Selects the row of the issue selected, as the model says.
    private func select() {
        guard let selected = rows.first(where: \.selected) else {
            outline.deselectAll(nil)
            return
        }
        if selected.id != marked { open() }
        let row = outline.row(forItem: node(selected.id))
        if row >= 0 {
            outline.selectRowIndexes([row], byExtendingSelection: false)
            outline.scrollRowToVisible(row)
        } else {
            outline.deselectAll(nil)
        }
    }

    private func node(_ id: String) -> Node {
        if let node = nodes[id] { return node }
        let node = Node(id)
        nodes[id] = node
        return node
    }

    private func entry(of item: Any?) -> IssueEntry? {
        guard let node = item as? Node else { return nil }
        return rows.first { $0.id == node.id }
    }

    /// Where the user defaults keep the parents open of the repository `repository`; none while a
    /// UI script drives the app, whose sessions start with every parent closed.
    private static func key(_ repository: String?) -> String? {
        guard let repository, !UIScript.drives else { return nil }
        return "issues.folders." + repository
    }

    private func keep() {
        KeptRows.write(expanded, Self.key(repository))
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
        guard let item else { return held[nil] ?? [] }
        guard let node = item as? Node, let index = rows.firstIndex(where: { $0.id == node.id }) else { return [] }
        return held[index] ?? []
    }

    func outlineView(_: NSOutlineView, isItemExpandable item: Any) -> Bool {
        entry(of: item)?.folder == true
    }

    func outlineView(_ outline: NSOutlineView, viewFor _: NSTableColumn?, item: Any) -> NSView? {
        guard let entry = entry(of: item) else { return nil }
        let cell = outline.makeView(withIdentifier: IssueCell.id, owner: nil) as? IssueCell ?? IssueCell()
        cell.show(entry)
        return cell
    }

    func outlineView(_: NSOutlineView, typeSelectStringFor _: NSTableColumn?, item: Any) -> String? {
        entry(of: item)?.title
    }

    func outlineViewSelectionDidChange(_: Notification) {
        guard !applying else { return }
        if let picked = entry(of: outline.item(atRow: outline.selectedRow)), !picked.selected,
           shown?.can(GD_ACTION_issue_select) == true {
            core.send(picked.id, gd_send_issue_select)
        } else {
            // The issue selected stays selected until an event says otherwise.
            applying = true
            select()
            applying = false
        }
    }

    func outlineViewItemDidExpand(_ notification: Notification) {
        guard !applying, let node = notification.userInfo?["NSObject"] as? Node else { return }
        expanded.insert(node.id)
        keep()
    }

    func outlineViewItemDidCollapse(_ notification: Notification) {
        guard !applying, let node = notification.userInfo?["NSObject"] as? Node else { return }
        expanded.remove(node.id)
        keep()
    }

    /// Edit › Find › Search Issues: the field over the list, or over the board or the graph, takes
    /// the focus, its text selected.
    func focusSearch() {
        (layout == GD_IssuesLayout_list ? listFilter : boardFilter).focusSearch()
    }

    /// View's Zoom In, Zoom Out and Actual Size: the graph's canvas zooms.
    func zoomGraph(_ zoom: IssueGraph.Zoom) {
        graph.zoom(zoom)
    }
}

/// The search, Open and Closed and the pop-ups of the labels and of the authors over the issues,
/// the header that names what they are and counts them, and the lines under them of what is not
/// in step with the remote (docs/ux/macos-conventions.md, "A status line under a list"). Over the
/// list the search, Open and Closed and the pop-ups are three rows, each the list's width; over the
/// board they are one row, the search a column's width.
@MainActor
final class IssuesFilter: NSObject, NSSearchFieldDelegate {
    private let core: Core
    /// The last event: which actions are offered.
    private var shown: Shown?
    /// The text of the search, which each keystroke sends.
    private let search = NSSearchField()
    /// The text of the search sent last, or the model's.
    private var searchSent = ""
    /// Open and Closed, in the order of their segments.
    private static let states = [GD_IssueState_open, GD_IssueState_closed]
    private let state = NSSegmentedControl()
    /// All Labels, then the labels the issues have.
    private let labelMenu = NSPopUpButton(frame: .zero, pullsDown: false)
    /// The names of the labels the pop-up lists after All Labels, as the model lists them.
    private(set) var labelNames: [String] = []
    /// All Authors, then the people who wrote the issues, each by name, the e-mail address under it.
    private let authorMenu = NSPopUpButton(frame: .zero, pullsDown: false)
    /// The names and addresses of the authors the pop-up lists after All Authors, as the model lists them.
    private var authorsShown: [Author] = []
    private struct Author: Equatable {
        let name: String
        let email: String
    }
    /// What is listed, and how many issues are shown.
    private let title: NSTextField = {
        let title = headerLabel("issues.title")
        title.textColor = .labelColor
        return title
    }()
    private let count: NSTextField = {
        let count = headerLabel("issues.count")
        count.setContentCompressionResistancePriority(.required, for: .horizontal)
        return count
    }()
    /// How many issues are not pushed, and how many could not be merged, each while the model says it.
    private let notPushed = IssuesFilter.statusText("issues.notPushed")
    private let unmerged = IssuesFilter.statusText("issues.unmerged")
    private let notPushedLine: NSStackView
    private let unmergedLine: NSStackView
    /// The board's button that opens the dialog Edit Columns; none over the list.
    private let editColumns: ActionButton?
    /// The board's button that hides the detail beside it and shows it again; none over the list.
    private let detailToggle: ActionButton?
    /// The graph's Show Commits and Show People, buttons on while the graph shows what they name;
    /// none over the list.
    private let commitsToggle: ActionButton?
    private let peopleToggle: ActionButton?
    /// The control of the order of the list or of the board, at the header's trailing end.
    private let sort: IssueSortButton
    /// The bars over the issues, the header under them, and the status under the issues.
    let bars: [NSView]
    let header: NSView
    let status: NSStackView

    init(core: Core, wide: Bool) {
        self.core = core
        notPushedLine = row([symbol("arrow.up.circle", size: 11), notPushed], spacing: 4)
        unmergedLine = row([symbol("exclamationmark.triangle.fill", size: 11, color: .systemYellow), unmerged],
                           spacing: 4)
        for line in [notPushedLine, unmergedLine] { line.alignment = .firstBaseline }
        let rule = separator(vertical: false)
        status = column([rule, notPushedLine, unmergedLine], spacing: 6)
        status.edgeInsets = NSEdgeInsets(top: 0, left: 0, bottom: 10, right: 0)
        // The lines inset from the pane's edges as the header's text is, the rule across it.
        status.alignment = .centerX
        rule.widthAnchor.constraint(equalTo: status.widthAnchor).isActive = true
        for line in [notPushedLine, unmergedLine] {
            line.widthAnchor.constraint(equalTo: status.widthAnchor, constant: -2 * Metrics.inset).isActive = true
        }
        status.setCustomSpacing(8, after: rule)
        sort = IssueSortButton(core: core)
        header = paneHeader([title, count, sort])
        let insets = NSEdgeInsets(top: 0, left: Metrics.inset, bottom: 0, right: Metrics.inset)
        if wide {
            // The search as wide as a column of the board, the filter after it; on a narrow board
            // the search gives way before the pop-ups do.
            let wide = search.widthAnchor.constraint(equalToConstant: IssueBoard.columnWidth)
            wide.priority = .init(700)
            wide.isActive = true
            search.widthAnchor.constraint(greaterThanOrEqualToConstant: 120).isActive = true
            // At the bar's trailing end, the board's Edit Columns…, a quiet button of a symbol.
            let edit = ActionButton("", identifier: "issues.columns.open", stands: GD_ACTION_issues_columns_open) {
                core.send(gd_send_issues_columns_open)
            }
            edit.isBordered = false
            edit.bezelStyle = .accessoryBarAction
            edit.image = NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: nil)
            edit.imagePosition = .imageOnly
            edit.help = text(GD_TEXT_edit_columns_item)
            edit.setAccessibilityLabel(text(GD_TEXT_edit_columns))
            editColumns = edit
            // Last, the button that hides the detail beside the board and shows it again, the
            // symbol of an inspector's button, its help the core's Hide or Show Issue Details.
            let toggle = ActionButton("", identifier: "issues.detail.toggle", stands: GD_ACTION_issues_detail_toggle) {
                core.send(gd_send_issues_detail_toggle)
            }
            toggle.isBordered = false
            toggle.bezelStyle = .accessoryBarAction
            toggle.image = NSImage(systemSymbolName: "sidebar.trailing", accessibilityDescription: nil)
            toggle.imagePosition = .imageOnly
            detailToggle = toggle
            // Over the graph, in Edit Columns…'s place, Show Commits and Show People: quiet buttons
            // of symbols that stay pressed, each titled as View's item.
            let commits = Self.toggle("smallcircle.filled.circle", GD_TEXT_show_commits,
                                      GD_ACTION_issues_commits_toggle) { core.send(gd_send_issues_commits_toggle) }
            let people = Self.toggle("person.2", GD_TEXT_show_people, GD_ACTION_issues_people_toggle) {
                core.send(gd_send_issues_people_toggle)
            }
            commitsToggle = commits
            peopleToggle = people
            let bar = row([search, state, labelMenu, authorMenu, NSView(), edit, commits, people, toggle], spacing: 8)
            bar.setCustomSpacing(12, after: search)
            bar.edgeInsets = insets
            bars = [bar]
        } else {
            editColumns = nil
            detailToggle = nil
            commitsToggle = nil
            peopleToggle = nil
            search.setContentHuggingPriority(.init(1), for: .horizontal)
            let searchBar = row([search], spacing: 6)
            searchBar.edgeInsets = insets
            // Open and Closed across the list's width, and under them the two pop-ups, each half
            // of it: beside Open and Closed the list's narrow width leaves them too little room.
            state.setContentHuggingPriority(.init(1), for: .horizontal)
            let stateBar = row([state], spacing: 6)
            stateBar.edgeInsets = insets
            let menusBar = row([labelMenu, authorMenu], spacing: 8)
            menusBar.distribution = .fillEqually
            menusBar.edgeInsets = insets
            bars = [searchBar, stateBar, menusBar]
        }
        super.init()
        search.placeholderString = text(GD_TEXT_search_issues)
        search.sendsSearchStringImmediately = true
        search.delegate = self
        search.target = self
        search.action = #selector(searchAction)
        search.setAccessibilityIdentifier("issues.search")
        search.setAccessibilityLabel(text(GD_TEXT_search_issues))
        state.segmentCount = Self.states.count
        for (segment, case_) in Self.states.enumerated() {
            state.setLabel(text(gd_IssueState_text(language, case_)), forSegment: segment)
            state.setToolTip(text(gd_IssueState_help(language, case_)), forSegment: segment)
        }
        state.trackingMode = .selectOne
        state.segmentDistribution = .fillEqually
        state.target = self
        state.action = #selector(stateChosen)
        state.setAccessibilityIdentifier("issues.state")
        labelMenu.target = self
        labelMenu.action = #selector(labelChosen)
        labelMenu.setAccessibilityIdentifier("issues.label")
        labelMenu.setAccessibilityLabel(text(GD_TEXT_label))
        labelMenu.toolTip = text(GD_TEXT_label)
        authorMenu.target = self
        authorMenu.action = #selector(authorChosen)
        authorMenu.setAccessibilityIdentifier("issues.author")
        authorMenu.setAccessibilityLabel(text(GD_TEXT_author))
        authorMenu.toolTip = text(GD_TEXT_author)
        if !wide {
            for menu in [labelMenu, authorMenu] {
                menu.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
                menu.setContentHuggingPriority(.init(1), for: .horizontal)
            }
        }
    }

    /// A quiet button of the symbol `symbol` that stays pressed while what it shows is shown, its
    /// tooltip and its VoiceOver label `title`, which sends `action`.
    private static func toggle(_ symbol: String, _ title: gd_text_id, _ action: gd_action_id,
                               run: @escaping () -> Void) -> ActionButton {
        let button = ActionButton("", identifier: text(gd_action_name(action)), stands: action, run: run)
        button.setButtonType(.pushOnPushOff)
        button.isBordered = false
        button.bezelStyle = .accessoryBarAction
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        button.imagePosition = .imageOnly
        button.help = text(title)
        button.setAccessibilityLabel(text(title))
        return button
    }

    func render(_ model: gd_IssuesModel, of shown: Shown) {
        self.shown = shown
        title.stringValue = text(model.title)
        count.stringValue = text(model.rowsLabel)
        // The text the core holds, unless the field is being typed into: the core has each keystroke.
        if search.currentEditor() == nil, search.stringValue != text(model.search) {
            search.stringValue = text(model.search)
        }
        searchSent = text(model.search)
        search.enable(GD_ACTION_issues_search, in: shown)
        state.selectedSegment = Self.states.firstIndex(of: model.state) ?? 0
        state.enable(GD_ACTION_issues_state, in: shown)
        let labels = list(model.labels, model.labels_len)
        showLabels(labels.map { text($0.name) }, picked: labels.firstIndex { $0.selected != 0 })
        labelMenu.enable(GD_ACTION_issues_label, in: shown)
        let authors = list(model.authors, model.authors_len)
        showAuthors(authors.map { Author(name: text($0.name), email: text($0.email)) },
                    picked: authors.firstIndex { $0.selected != 0 })
        authorMenu.enable(GD_ACTION_issues_author, in: shown)
        sort.render(model, of: shown)
        // The columns are the board's: over the graph, Edit Columns… is absent.
        editColumns?.isHidden = model.layout != GD_IssuesLayout_board
        editColumns?.enable(shown)
        if let detailToggle {
            let said = text(model.detailToggle)
            detailToggle.help = said
            detailToggle.setAccessibilityLabel(said)
            detailToggle.enable(shown)
        }
        // Show Commits and Show People, over the graph alone, on while it shows what they name.
        for (toggle, on) in [(commitsToggle, model.showCommits != 0), (peopleToggle, model.showPeople != 0)] {
            guard let toggle else { continue }
            toggle.isHidden = model.layout != GD_IssuesLayout_graph
            toggle.state = on ? .on : .off
            toggle.contentTintColor = on ? .controlAccentColor : nil
            toggle.enable(shown)
        }
        let notPushedSaid = optional(model.has_notPushed, model.notPushed)
        let unmergedSaid = optional(model.has_unmerged, model.unmerged)
        notPushed.stringValue = notPushedSaid ?? ""
        unmerged.stringValue = unmergedSaid ?? ""
        notPushedLine.isHidden = notPushedSaid == nil
        unmergedLine.isHidden = unmergedSaid == nil
        status.isHidden = notPushedSaid == nil && unmergedSaid == nil
    }

    /// A line of the status under the issues, in small secondary text that wraps at their width.
    private static func statusText(_ identifier: String) -> NSTextField {
        let text = WidthWrappedLabel(wrappingLabelWithString: "")
        text.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        text.textColor = .secondaryLabelColor
        text.isSelectable = true
        text.setContentHuggingPriority(.init(1), for: .horizontal)
        text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        text.setAccessibilityIdentifier(identifier)
        return text
    }

    /// The pop-up lists All Labels and `names`, the one at `picked` shown, All Labels for none.
    private func showLabels(_ names: [String], picked: Int?) {
        if names != labelNames || labelMenu.numberOfItems == 0 {
            labelNames = names
            // Items made one by one: a pop-up given titles keeps one item of a title.
            labelMenu.removeAllItems()
            for (index, name) in ([text(GD_TEXT_all_labels)] + names).enumerated() {
                let item = NSMenuItem(title: name, action: nil, keyEquivalent: "")
                item.identifier = .init(index == 0 ? "issues.label.all" : "issues.label:\(name)")
                labelMenu.menu?.addItem(item)
            }
        }
        labelMenu.selectItem(at: picked.map { $0 + 1 } ?? 0)
    }

    /// The pop-up lists All Authors and `authors`, the one at `picked` shown, All Authors for none.
    /// An author's item has their e-mail address as its subtitle, which tells two of one name apart,
    /// as the repositories' menu has their paths.
    private func showAuthors(_ authors: [Author], picked: Int?) {
        if authors != authorsShown || authorMenu.numberOfItems == 0 {
            authorsShown = authors
            authorMenu.removeAllItems()
            let all = NSMenuItem(title: text(GD_TEXT_all_authors), action: nil, keyEquivalent: "")
            all.identifier = .init("issues.author.all")
            authorMenu.menu?.addItem(all)
            for (name, email) in authors.map({ ($0.name, $0.email) }) {
                let item = NSMenuItem(title: name, action: nil, keyEquivalent: "")
                item.subtitle = email
                item.identifier = .init("issues.author:\(email)")
                authorMenu.menu?.addItem(item)
            }
        }
        authorMenu.selectItem(at: picked.map { $0 + 1 } ?? 0)
    }

    /// The field takes the focus, its text selected.
    func focusSearch() {
        search.window?.makeFirstResponder(search)
    }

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
        guard let shown, shown.can(GD_ACTION_issues_search), search.stringValue != searchSent else { return }
        searchSent = search.stringValue
        core.send(search.stringValue, gd_send_issues_search)
    }

    @objc private func stateChosen() {
        let segment = state.selectedSegment
        guard segment >= 0, segment < Self.states.count, shown?.can(GD_ACTION_issues_state) == true else { return }
        core.send(gd_IssueStateChoice(state: Self.states[segment]), gd_send_issues_state)
    }

    /// All Labels sends none, a label its place in the model's labels.
    @objc private func labelChosen() {
        let index = labelMenu.indexOfSelectedItem
        guard index >= 0, shown?.can(GD_ACTION_issues_label) == true else { return }
        let choice = index == 0 ? gd_LabelChoice(has_label: 0, label: 0)
            : gd_LabelChoice(has_label: 1, label: UInt32(index - 1))
        core.send(choice, gd_send_issues_label)
    }

    /// All Authors sends none, an author their place in the model's authors.
    @objc private func authorChosen() {
        let index = authorMenu.indexOfSelectedItem
        guard index >= 0, shown?.can(GD_ACTION_issues_author) == true else { return }
        let choice = index == 0 ? gd_IssueAuthorChoice(has_issueAuthor: 0, issueAuthor: 0)
            : gd_IssueAuthorChoice(has_issueAuthor: 1, issueAuthor: UInt32(index - 1))
        core.send(choice, gd_send_issues_author)
    }
}

/// What an item of the menu of the order of the issues sends, of the list or the board shown: the
/// first criterion, its direction, the second, nil for none, and its direction.
enum IssueSort: Equatable {
    case first(gd_IssueCriterion)
    case firstReversed(Bool)
    case then(gd_IssueCriterion?)
    case thenReversed(Bool)

    var action: gd_action_id {
        switch self {
        case .first: GD_ACTION_issues_sort
        case .firstReversed: GD_ACTION_issues_sort_reversed
        case .then: GD_ACTION_issues_sort_then
        case .thenReversed: GD_ACTION_issues_sort_then_reversed
        }
    }

    @MainActor
    func send(_ core: Core) {
        switch self {
        case let .first(criterion):
            core.send(gd_IssueCriterionChoice(criterion: criterion), gd_send_issues_sort)
        case let .firstReversed(reversed):
            core.send(gd_IssueDirection(reversed: reversed ? 1 : 0), gd_send_issues_sort_reversed)
        case let .then(criterion):
            core.send(gd_IssueThenChoice(has_criterion: criterion == nil ? 0 : 1,
                                         criterion: criterion ?? GD_IssueCriterion_created),
                      gd_send_issues_sort_then)
        case let .thenReversed(reversed):
            core.send(gd_IssueDirection(reversed: reversed ? 1 : 0), gd_send_issues_sort_then_reversed)
        }
    }
}

/// What an item of a menu of the order of the issues holds.
final class IssueSortPick: NSObject {
    let sort: IssueSort

    init(_ sort: IssueSort) {
        self.sort = sort
    }
}

/// The menu of the order of the list or of the board shown, View › Sort Issues By and the pull-down
/// button of their header (docs/ux/macos-conventions.md, "A list sorted by the person"): the
/// criteria to sort by first,
/// the one in effect checked; after a separator the two directions of that criterion, worded by
/// it, the one in effect checked; then, under the header Then By, None and the criteria but the
/// first's, and the two directions of the second while there is one. Items are named under
/// `issues.sort`: `issues.sort:priority`, `issues.sort.reversed`, `issues.sort.then.none`,
/// `issues.sort.then:state`, `issues.sort.then.natural`.
@MainActor
enum IssueSortMenu {
    struct Item: Equatable {
        enum Kind: Equatable {
            case pick(IssueSort)
            case header
            case separator
        }

        let kind: Kind
        var id = ""
        var title = ""
        var checked = false
    }

    /// Every criterion, as the header has its cases, with its name in its item's identifier.
    private static let criteria: [(gd_IssueCriterion, String)] = [
        (GD_IssueCriterion_created, "created"), (GD_IssueCriterion_updated, "updated"),
        (GD_IssueCriterion_priority, "priority"), (GD_IssueCriterion_state, "state"),
        (GD_IssueCriterion_rank, "rank"),
    ]

    private static func name(_ criterion: gd_IssueCriterion) -> String {
        criteria.first { $0.0 == criterion }?.1 ?? ""
    }

    /// The items of the order of `model`, the list's or the board's, while it lists the criteria;
    /// else, with no issues shown, every criterion and None, none checked and each dimmed by its
    /// action, without the directions, which name a criterion in effect. With `titled`, the header
    /// Sort Issues By first, where the menu has no title of its own.
    static func items(_ model: gd_IssuesModel?, titled: Bool) -> [Item] {
        var items = titled ? [Item(kind: .header, title: text(GD_TEXT_sort_issues_by))] : []
        let sortBy = model.map { Array(list($0.sortBy, $0.sortBy_len)) } ?? []
        let thenBy = model.map { Array(list($0.thenBy, $0.thenBy_len)) } ?? []
        let order = sortBy.isEmpty ? nil : model?.order
        func pick(_ sort: IssueSort, _ id: String, _ title: String, _ checked: Bool) -> Item {
            Item(kind: .pick(sort), id: id, title: title, checked: checked)
        }
        func criterion(_ criterion: gd_IssueCriterion, checked: Bool, then: Bool) -> Item {
            let named = name(criterion)
            let title = text(gd_IssueCriterion_text(language, criterion))
            return then ? pick(.then(criterion), "issues.sort.then:\(named)", title, checked)
                : pick(.first(criterion), "issues.sort:\(named)", title, checked)
        }
        func directions(_ sorting: gd_IssueSorting, then: Bool) -> [Item] {
            let reversed = sorting.reversed != 0
            let natural = text(gd_IssueCriterion_natural(language, sorting.criterion))
            let turned = text(gd_IssueCriterion_reversed(language, sorting.criterion))
            return [
                Item(kind: .separator),
                then ? pick(.thenReversed(false), "issues.sort.then.natural", natural, !reversed)
                    : pick(.firstReversed(false), "issues.sort.natural", natural, !reversed),
                then ? pick(.thenReversed(true), "issues.sort.then.reversed", turned, reversed)
                    : pick(.firstReversed(true), "issues.sort.reversed", turned, reversed),
            ]
        }
        if let order {
            items += sortBy.map { criterion($0.criterion, checked: $0.selected != 0, then: false) }
            items += directions(order.first, then: false)
        } else {
            items += criteria.map { criterion($0.0, checked: false, then: false) }
        }
        items.append(Item(kind: .separator))
        items.append(Item(kind: .header, title: text(GD_TEXT_then_by)))
        items.append(pick(.then(nil), "issues.sort.then.none", text(GD_TEXT_none),
                          order.map { $0.has_then == 0 } ?? false))
        if let order {
            items += thenBy.map { criterion($0.criterion, checked: $0.selected != 0, then: true) }
            if order.has_then != 0 { items += directions(order.then, then: true) }
        } else {
            items += criteria.map { criterion($0.0, checked: false, then: true) }
        }
        return items
    }

    /// Adds `items` to `menu`, each pick made by `make` from what it sends and named after
    /// `prefix`.
    static func add(_ items: [Item], to menu: NSMenu, prefix: String, make: (IssueSort) -> NSMenuItem) {
        for item in items {
            switch item.kind {
            case .separator:
                menu.addItem(.separator())
            case .header:
                menu.addItem(.sectionHeader(title: item.title))
            case let .pick(sort):
                let made = make(sort)
                made.title = item.title
                made.state = item.checked ? .on : .off
                made.identifier = NSUserInterfaceItemIdentifier("\(prefix)\(item.id)")
                menu.addItem(made)
            }
        }
    }
}

/// The control of the order of the list or of the board: a borderless pull-down button of a symbol
/// at the trailing end of their header, whose tooltip and VoiceOver label are the core's "Sort Issues By", and
/// whose menu is View › Sort Issues By's under that title. An item the event withholds is dimmed,
/// its reason its help. A choice sends what its item holds, and the next event says what is checked.
final class IssueSortButton: NSPopUpButton {
    private let core: Core
    private var shown: Shown?
    private var drawn: [IssueSortMenu.Item]?

    init(core: Core) {
        self.core = core
        super.init(frame: .zero, pullsDown: true)
        let title = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        title.image = NSImage(systemSymbolName: "arrow.up.arrow.down", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 11, weight: .regular))
        menu?.addItem(title)
        isBordered = false
        (cell as? NSPopUpButtonCell)?.arrowPosition = .noArrow
        imagePosition = .imageOnly
        contentTintColor = .secondaryLabelColor
        autoenablesItems = false
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        toolTip = text(GD_TEXT_sort_issues_by)
        setAccessibilityLabel(text(GD_TEXT_sort_issues_by))
        setAccessibilityIdentifier("issues.sort")
        target = self
        action = #selector(chose)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    func render(_ model: gd_IssuesModel, of shown: Shown) {
        self.shown = shown
        let items = IssueSortMenu.items(model, titled: true)
        if items != drawn {
            drawn = items
            while numberOfItems > 1 { removeItem(at: 1) }
            if let menu {
                IssueSortMenu.add(items, to: menu, prefix: "") { sort in
                    let item = NSMenuItem(title: "", action: nil, keyEquivalent: "")
                    item.representedObject = IssueSortPick(sort)
                    return item
                }
            }
        }
        for item in itemArray {
            guard let pick = item.representedObject as? IssueSortPick else { continue }
            item.isEnabled = shown.can(pick.sort.action)
            item.explain(pick.sort.action, in: shown)
        }
        isEnabled = model.sortBy_len > 0 && shown.can(GD_ACTION_issues_sort)
    }

    @objc private func chose() {
        guard let pick = selectedItem?.representedObject as? IssueSortPick,
              shown?.can(pick.sort.action) == true else { return }
        pick.sort.send(core)
    }
}

/// A row of `gd_IssueRow`, read out of the event, its labels by their names.
struct IssueEntry: Equatable {
    let id: String
    let shortId: String
    let forgeIds: String?
    let title: String
    let labels: [String]
    let parent: Int?
    let folder: Bool
    let progress: String?
    let blocked: Bool
    let selected: Bool

    init(_ row: gd_IssueRow, labels names: [String]) {
        id = text(row.id)
        shortId = text(row.shortId)
        forgeIds = optional(row.has_forgeIds, row.forgeIds)
        title = text(row.title)
        labels = list(row.labels, row.labels_len).compactMap { Int($0) < names.count ? names[Int($0)] : nil }
        parent = optional(row.has_parent, row.parent).map(Int.init)
        folder = row.folder != 0
        progress = optional(row.has_progress, row.progress)
        blocked = row.blocked != 0
        selected = row.selected != 0
    }
}

/// The pieces a row of the issues and a card of the board both draw: the short id and the forge
/// ids in a small monospaced secondary font, how many sub-issues are done, and the marks, an issue's
/// labels and "Blocked".
@MainActor
enum IssueMarks {
    /// The text of a short id or the forge ids.
    static func idText() -> NSTextField {
        let id = NSTextField(labelWithString: "")
        id.font = .monospacedSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        id.textColor = .secondaryLabelColor
        id.setContentCompressionResistancePriority(.required, for: .horizontal)
        return id
    }

    /// The text of how many sub-issues are done, in digits of one width.
    static func progressText() -> NSTextField {
        let progress = NSTextField(labelWithString: "")
        progress.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        progress.textColor = .secondaryLabelColor
        progress.setContentHuggingPriority(.required, for: .horizontal)
        progress.setContentCompressionResistancePriority(.required, for: .horizontal)
        return progress
    }

    /// Fills `marks` with the labels `labels` on grey and "Blocked" on orange where `blocked`, each
    /// text identified under `id`, drawn as on an emphasized selection where `emphasized`.
    static func show(_ labels: [String], blocked: Bool, in marks: NSStackView, id: String, emphasized: Bool) {
        marks.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for name in labels {
            let badge = Badge(name, tint: .systemGray)
            badge.text.setAccessibilityIdentifier("\(id).label:\(name)")
            marks.addArrangedSubview(badge)
        }
        if blocked {
            let badge = Badge(text(GD_TEXT_blocked), tint: .systemOrange)
            badge.text.setAccessibilityIdentifier("\(id).blocked")
            marks.addArrangedSubview(badge)
        }
        emphasize(marks, emphasized)
    }

    /// Draws the marks of `marks` on an emphasized selection, or not.
    static func emphasize(_ marks: NSStackView, _ emphasized: Bool) {
        for case let badge as Badge in marks.arrangedSubviews { badge.emphasize(emphasized) }
    }
}

/// A row of the issues: its title, and under it its short id, its ids on the forges, its labels and
/// "Blocked" where an open issue blocks it; at its trailing end how many of its sub-issues are
/// done, for a parent.
final class IssueCell: NSTableCellView {
    static let id = NSUserInterfaceItemIdentifier("issue")
    private let title = NSTextField(labelWithString: "")
    private let shortId = IssueMarks.idText()
    private let forgeIds = IssueMarks.idText()
    private let marks = row([], spacing: 4)
    private let progress = IssueMarks.progressText()

    init() {
        super.init(frame: .zero)
        identifier = IssueCell.id
        title.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        title.lineBreakMode = .byTruncatingTail
        title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let byline = row([shortId, forgeIds, marks], spacing: 6)
        let lines = column([title, byline], spacing: 3)
        title.widthAnchor.constraint(lessThanOrEqualTo: lines.widthAnchor).isActive = true
        byline.widthAnchor.constraint(lessThanOrEqualTo: lines.widthAnchor).isActive = true
        // The labels follow the short id one after another, the free width after the last of
        // them; on a row too narrow for them the byline cuts them off at its trailing end.
        for stack in [marks, byline] { stack.setHuggingPriority(.defaultHigh, for: .horizontal) }
        byline.setClippingResistancePriority(.defaultLow, for: .horizontal)
        byline.clipsToBounds = true
        lines.setContentHuggingPriority(.init(1), for: .horizontal)
        lines.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let stack = row([lines, progress], spacing: 6)
        // The lines take the width the count leaves, which stands at the trailing end.
        stack.distribution = .fill
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 2, bottom: 0, right: 6)
        stack.pin(to: self)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// The labels on the background of a selection that has the focus turn white, as its text does.
    override var backgroundStyle: NSView.BackgroundStyle {
        didSet { IssueMarks.emphasize(marks, backgroundStyle == .emphasized) }
    }

    func show(_ issue: IssueEntry) {
        let named = issue.shortId
        let id = "issue:\(named)"
        setAccessibilityIdentifier(id)
        title.stringValue = issue.title
        title.setAccessibilityIdentifier("\(id).title")
        shortId.stringValue = issue.shortId
        forgeIds.stringValue = issue.forgeIds ?? ""
        forgeIds.isHidden = issue.forgeIds == nil
        forgeIds.setAccessibilityIdentifier("\(id).forgeIds")
        progress.stringValue = issue.progress ?? ""
        progress.isHidden = issue.progress == nil
        progress.setAccessibilityIdentifier("\(id).progress")
        IssueMarks.show(issue.labels, blocked: issue.blocked, in: marks, id: id,
                        emphasized: backgroundStyle == .emphasized)
    }
}
