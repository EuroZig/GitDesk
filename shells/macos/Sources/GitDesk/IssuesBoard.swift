// The board of the issues (`IssuesModel.columns`; docs/ux/macos-conventions.md, "A board of
// cards"): a column per workflow state and done work last, side by side, each under its name and
// count, its cards in the board's order. The board scrolls sideways where the columns don't fit,
// and each column scrolls its cards by itself. A click on a card or an arrow key sends
// `issue.select`, and a double click `issue.open`; the card selected is drawn as a selected row is.
// Beside the board, the detail of the issue selected while the model shows it (`IssueBoardPane`).

import AppKit
import CGitDesk

/// A column of `gd_IssueColumnItem`, read out of the event.
struct IssueColumn: Equatable {
    let name: String
    let done: Bool
    let count: UInt32
    let cards: [IssueCardEntry]
    let empty: String?
    let takesCards: Bool

    init(_ item: gd_IssueColumnItem, labels names: [String]) {
        name = text(item.name)
        done = item.done != 0
        count = item.count
        cards = list(item.cards, item.cards_len).map { IssueCardEntry($0, labels: names) }
        empty = optional(item.has_empty, item.empty)
        takesCards = item.takesCards != 0
    }
}

/// A card of `gd_IssueCard`, read out of the event, its labels by their names.
struct IssueCardEntry: Equatable {
    let id: String
    let shortId: String
    let forgeIds: String?
    let title: String
    /// Its state in words: "Open", "Closed".
    let state: String
    let labels: [String]
    /// Who it is assigned to, in a line as the core words it: "@ada, @grace"; nil for no one.
    let assigned: String?
    let progress: String?
    let blocked: Bool
    let selected: Bool
    /// It lands not in done work, while an issue under it is open, nor in a workflow state's column,
    /// while it is done and an issue above it is closed.
    let staysOpen: Bool
    let staysDone: Bool
    /// The gaps of its column a drop of it lands in, the first and the last; nil where the board's
    /// order reorders it in none.
    let lands: ClosedRange<Int>?
    /// Move Up and Move Down, as the board's order lets them; nil where it doesn't.
    let up: CardMove?
    let down: CardMove?

    init(_ card: gd_IssueCard, labels names: [String]) {
        id = text(card.id)
        shortId = text(card.shortId)
        forgeIds = optional(card.has_forgeIds, card.forgeIds)
        title = text(card.title)
        state = text(gd_IssueState_text(language, card.state))
        labels = list(card.labels, card.labels_len).compactMap { Int($0) < names.count ? names[Int($0)] : nil }
        assigned = optional(card.has_assigned, card.assigned)
        progress = optional(card.has_progress, card.progress)
        blocked = card.blocked != 0
        selected = card.selected != 0
        staysOpen = card.staysOpen != 0
        staysDone = card.staysDone != 0
        lands = optional(card.has_lands, card.lands).map { Int($0.first) ... Int($0.last) }
        up = optional(card.has_up, card.up).map(CardMove.init)
        down = optional(card.has_down, card.down).map(CardMove.init)
    }
}

/// A card moved: `issue.move` of the issue `issue` to the column at `column`, right before the card
/// `before`, or last for none.
struct CardMove: Equatable {
    let issue: String
    let column: Int
    let before: String?

    init(issue: String, column: Int, before: String?) {
        self.issue = issue
        self.column = column
        self.before = before
    }

    /// The move a column of the detail's workflow states sends.
    init(_ choice: gd_IssueMoveChoice) {
        self.init(issue: text(choice.issue), column: Int(choice.column),
                  before: optional(choice.has_before, choice.before))
    }

    @MainActor
    func send(_ core: Core) {
        core.send(gd_send_issue_move) { text in
            gd_IssueMoveChoice(issue: text(issue), column: UInt32(column), has_before: before == nil ? 0 : 1,
                               before: before.map { text($0) })
        }
    }
}

/// Where the card of an issue lands on the board, as the model's fields say alone: its own column
/// at another place among the gaps the board's order lets it (`lands`), and another column that
/// takes a card of another (`takesCards`), but done work for a card that stays open and a workflow
/// state for one that stays done. The core refuses the rest quietly. A place is a gap of a column:
/// before its card at that index, its count after the last.
struct CardPlaces {
    let columns: [IssueColumn]
    /// The card's column, and its place in it.
    let column: Int
    let index: Int
    var card: IssueCardEntry { columns[column].cards[index] }

    /// The card of the issue `id`, nil where the board shows none.
    init?(_ columns: [IssueColumn], id: String) {
        guard let (column, index) = columns.enumerated().lazy.compactMap({ c, item in
            item.cards.firstIndex { $0.id == id }.map { (c, $0) }
        }).first else { return nil }
        self.columns = columns
        self.column = column
        self.index = index
    }

    /// The card selected, nil where none is.
    init?(selectedIn columns: [IssueColumn]) {
        guard let id = columns.lazy.flatMap(\.cards).first(where: \.selected)?.id else { return nil }
        self.init(columns, id: id)
    }

    /// The column at `to` takes the card.
    func takes(_ to: Int) -> Bool {
        if to == column { return true }
        let target = columns[to]
        return target.takesCards && (target.done ? !card.staysOpen : !card.staysDone)
    }

    /// Where a drop at the gap `gap` of the column at `to` lands, where the board lands a card of
    /// another column at the gap it is dropped in (`byGap`) or else where its order puts it.
    func landing(_ to: Int, gap: Int, byGap: Bool) -> CardLanding {
        guard takes(to) else { return .none }
        guard to == column else { return byGap ? .gap(gap) : .column }
        if gap == index || gap == index + 1 { return .none }
        return card.lands?.contains(gap) == true ? .gap(gap) : .refused(gap)
    }

    /// The move to the gap `gap` of the column at `to`, or last in it for none.
    func move(_ to: Int, gap: Int?) -> CardMove {
        let cards = columns[to].cards
        return CardMove(issue: card.id, column: to, before: gap.flatMap { $0 < cards.count ? cards[$0].id : nil })
    }

    /// Move to: last in another column that takes it; nil for its own and one that doesn't.
    func moveTo(_ to: Int) -> CardMove? {
        to != column && takes(to) ? move(to, gap: nil) : nil
    }

    /// Move Up and Move Down, as the model gives them.
    var up: CardMove? { card.up }
    var down: CardMove? { card.down }
}

/// Where a card dropped over a column at a gap lands: at the gap, the line shown there; in the
/// column where the board's order puts it, the column ringed; nowhere, as the order refuses to
/// reorder it at the gap, its words shown there; or nowhere else, with nothing shown.
enum CardLanding: Equatable {
    case gap(Int)
    case column
    case refused(Int)
    case none
}

/// The items that move a card, in its context menu and in the menu bar's Issue
/// (docs/ux/macos-conventions.md, "A board of cards"): Move to, a submenu of the columns, the
/// card's own checked and those it can't go to dimmed; Move Up and Move Down.
@MainActor
enum CardMenu {
    /// One item of Move to: a column's name, checked for the card's own, and its move, nil where it
    /// is dimmed.
    struct Target: Equatable {
        let name: String
        let checked: Bool
        let move: CardMove?
    }

    /// The items of Move to for the card of `places`.
    static func targets(_ places: CardPlaces) -> [Target] {
        places.columns.enumerated().map { c, column in
            Target(name: column.name, checked: c == places.column, move: places.moveTo(c))
        }
    }

    /// The items of Move to for the issue of `issue`, the detail's workflow states, as the list
    /// offers them.
    static func targets(_ issue: gd_IssueDetails) -> [Target] {
        list(issue.workflowStates, issue.workflowStates_len).map {
            Target(name: text($0.name), checked: $0.selected != 0,
                   move: $0.has_move != 0 ? CardMove($0.move) : nil)
        }
    }

    /// The submenu Move to of `targets`, each item identified under `id`, made by `item` from its
    /// target's move.
    static func moveTo(_ targets: [Target], id: String, item: (CardMove?) -> NSMenuItem) -> NSMenu {
        let menu = NSMenu(title: text(GD_TEXT_move_to))
        for target in targets {
            let made = item(target.move)
            made.title = target.name
            made.state = target.checked ? .on : .off
            made.identifier = NSUserInterfaceItemIdentifier("\(id).\(target.name)")
            menu.addItem(made)
        }
        return menu
    }

    /// The context menu of the card of `places`, which sends to `core`: Move to, then Move Up and
    /// Move Down where the board's order lets the card go up or down, as a context menu hides what
    /// doesn't apply, without keys.
    static func make(_ places: CardPlaces, core: Core) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = Opened.shared
        let target = Picked(core: core)
        func item(_ title: String, _ move: CardMove?) -> NSMenuItem {
            let made = NSMenuItem(title: title, action: #selector(Picked.picked(_:)), keyEquivalent: "")
            made.target = target
            made.representedObject = move.map(MovePick.init)
            made.isEnabled = move != nil
            return made
        }
        let to = NSMenuItem(title: text(GD_TEXT_move_to), action: nil, keyEquivalent: "")
        to.identifier = NSUserInterfaceItemIdentifier("issue.move.to")
        to.submenu = moveTo(targets(places), id: "issue.move.to") { item("", $0) }
        to.submenu?.autoenablesItems = false
        menu.addItem(to)
        if places.up != nil || places.down != nil { menu.addItem(.separator()) }
        for (title, move, id) in [(text(GD_TEXT_move_up), places.up, "up"),
                                  (text(GD_TEXT_move_down), places.down, "down")] {
            guard let move else { continue }
            let made = item(title, move)
            made.identifier = NSUserInterfaceItemIdentifier("issue.move.\(id)")
            menu.addItem(made)
        }
        // An item holds its target weakly: the last menu made keeps it.
        picked = target
        return menu
    }

    private static var picked: Picked?

    /// The context menu of a card that is open, for the UI script; or another context menu of the
    /// shell's own that `tracked` made known.
    private(set) static var opened: NSMenu?

    /// `menu`, made known to the UI script while it is open, as a card's is.
    static func tracked(_ menu: NSMenu) -> NSMenu {
        menu.delegate = Opened.shared
        return menu
    }

    /// The context menu of a column's header: Edit Columns…, dimmed with the reason as its help
    /// where the event withholds it.
    static func header(core: Core, shown: Shown?) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let item = NSMenuItem(title: text(GD_TEXT_edit_columns_item), action: #selector(EditColumns.picked(_:)),
                              keyEquivalent: "")
        let target = EditColumns(core: core)
        item.target = target
        item.representedObject = target
        item.identifier = NSUserInterfaceItemIdentifier(text(gd_action_name(GD_ACTION_issues_columns_open)))
        item.isEnabled = shown?.can(GD_ACTION_issues_columns_open) ?? false
        item.explain(GD_ACTION_issues_columns_open, in: shown)
        menu.addItem(item)
        return tracked(menu)
    }

    /// What Edit Columns… of a header's menu sends.
    @MainActor
    private final class EditColumns: NSObject {
        let core: Core

        init(core: Core) {
            self.core = core
        }

        @objc func picked(_: NSMenuItem) {
            core.send(gd_send_issues_columns_open)
        }
    }

    @MainActor
    private final class Opened: NSObject, NSMenuDelegate {
        static let shared = Opened()

        func menuWillOpen(_ menu: NSMenu) {
            CardMenu.opened = menu
        }

        func menuDidClose(_ menu: NSMenu) {
            if CardMenu.opened === menu { CardMenu.opened = nil }
        }
    }

    /// What an item of the context menu sends.
    @MainActor
    private final class Picked: NSObject {
        let core: Core

        init(core: Core) {
            self.core = core
        }

        @objc func picked(_ item: NSMenuItem) {
            (item.representedObject as? MovePick)?.move.send(core)
        }
    }
}

/// A move an item of a menu holds.
final class MovePick: NSObject {
    let move: CardMove

    init(_ move: CardMove) {
        self.move = move
    }
}

/// The columns of the board side by side in a view that scrolls sideways.
@MainActor
final class IssueBoard {
    /// The width of a column, and the space between two and at the board's edges.
    static let columnWidth: CGFloat = 260
    static let spacing: CGFloat = 12

    let view = NSScrollView()
    private let core: Core
    private let document = BoardDocument()
    private var shown: Shown?
    private var columns: [IssueColumn] = []
    private var reorderRefused: String?
    private var columnViews: [BoardColumnView] = []
    /// The constraints that place the columns, made again as their number changes.
    private var placing: [NSLayoutConstraint] = []
    /// A card's view by its issue's id, kept between events.
    private var cardViews: [String: BoardCardView] = [:]
    /// The card selected when it was last drawn: one newly selected is scrolled into view.
    private var marked: String?

    init(core: Core) {
        self.core = core
        view.hasHorizontalScroller = true
        view.hasVerticalScroller = false
        view.autohidesScrollers = true
        view.borderType = .noBorder
        view.drawsBackground = false
        view.verticalScrollElasticity = .none
        view.documentView = document
        view.setAccessibilityIdentifier("issues.board")
        document.setAccessibilityIdentifier("issues.board.columns")
        document.translatesAutoresizingMaskIntoConstraints = false
        let clip = view.contentView
        NSLayoutConstraint.activate([
            document.topAnchor.constraint(equalTo: clip.topAnchor),
            document.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            document.heightAnchor.constraint(equalTo: clip.heightAnchor),
            document.widthAnchor.constraint(greaterThanOrEqualTo: clip.widthAnchor),
        ])
        document.moved = { [unowned self] in move($0) }
        document.focused = { [unowned self] in emphasize() }
        document.registerForDraggedTypes([Self.cardType])
        document.dragged = { [unowned self] in sideways($0) }
    }

    // ---- a card dragged ----

    /// What a card's drag carries: the issue's id, in a type no other app takes.
    static let cardType = NSPasteboard.PasteboardType("org.gitdesk.issue.card")
    /// How near the edge of a column or of the board a drag scrolls it, and how far each time.
    private static let edge: CGFloat = 24
    private static let step: CGFloat = 8

    /// Where the card a drag over `columnView` carries lands there: the card's places, the column's
    /// and where in it; nil where the drag carries no card of this board.
    private func landing(_ info: NSDraggingInfo, on columnView: BoardColumnView) -> (CardPlaces, Int, CardLanding)? {
        guard let shown, shown.can(GD_ACTION_issue_move),
              let id = info.draggingPasteboard.string(forType: Self.cardType),
              let source = info.draggingSource as? BoardCardView, cardViews[id] === source,
              let column = columnViews.firstIndex(where: { $0 === columnView }), column < columns.count,
              let places = CardPlaces(columns, id: id) else { return nil }
        let gap = columnView.gap(at: info.draggingLocation)
        // A card of another column lands at the gap where the board reorders every card anywhere.
        return (places, column, places.landing(column, gap: gap, byGap: reorderRefused == nil))
    }

    /// A drag over a column: it scrolls near its edges, and shows where the card lands, or why the
    /// order refuses it there.
    private func over(_ info: NSDraggingInfo, _ columnView: BoardColumnView) -> NSDragOperation {
        columnView.scroll(near: info.draggingLocation, edge: Self.edge, step: Self.step)
        sideways(info)
        let landing = landing(info, on: columnView)?.2 ?? .none
        columnView.show(landing, refused: reorderRefused)
        switch landing {
        case .gap, .column: return .move
        case .refused, .none: return []
        }
    }

    private func drop(_ info: NSDraggingInfo, _ columnView: BoardColumnView) -> Bool {
        columnView.show(.none, refused: nil)
        guard let (places, column, landing) = landing(info, on: columnView) else { return false }
        switch landing {
        case let .gap(gap): places.move(column, gap: gap).send(core)
        case .column: places.move(column, gap: nil).send(core)
        case .refused, .none: return false
        }
        return true
    }

    /// The board scrolls sideways while a drag is near its leading or trailing edge.
    private func sideways(_ info: NSDraggingInfo) {
        let at = document.convert(info.draggingLocation, from: nil)
        let visible = document.visibleRect
        if at.x - visible.minX < Self.edge {
            document.scrollToVisible(NSRect(x: visible.minX - Self.step, y: visible.minY, width: 1, height: 1))
        } else if visible.maxX - at.x < Self.edge {
            document.scrollToVisible(NSRect(x: visible.maxX + Self.step - 1, y: visible.minY, width: 1, height: 1))
        }
    }

    /// The context menu of the card of the issue `id`: none while the board moves no card.
    private func menu(of id: String) -> NSMenu? {
        guard let shown, shown.can(GD_ACTION_issue_move), let places = CardPlaces(columns, id: id) else { return nil }
        return CardMenu.make(places, core: core)
    }

    /// Draws the columns `given`, and keeps the words of a reorder the board's order refuses
    /// (`IssuesModel.reorderRefused`), nil where it reorders every card anywhere.
    func render(_ given: [IssueColumn], reorderRefused refused: String?, of shown: Shown) {
        self.shown = shown
        reorderRefused = refused
        if given != columns {
            columns = given
            lay()
        }
        let selected = columns.lazy.flatMap(\.cards).first(where: \.selected)?.id
        if selected != marked {
            marked = selected
            if let selected, let card = cardViews[selected] {
                // Once the cards are laid out, as far as needed.
                DispatchQueue.main.async { [weak card] in card?.reveal() }
            }
        }
    }

    /// Makes the columns and their cards as `columns` has them, keeping the views that stay.
    private func lay() {
        while columnViews.count < columns.count {
            let made = BoardColumnView()
            made.translatesAutoresizingMaskIntoConstraints = false
            made.over = { [unowned self, unowned made] in over($0, made) }
            made.dropped = { [unowned self, unowned made] in drop($0, made) }
            made.headerMenu = { [unowned self] in CardMenu.header(core: core, shown: shown) }
            document.addSubview(made)
            columnViews.append(made)
        }
        while columnViews.count > columns.count {
            columnViews.removeLast().removeFromSuperview()
        }
        NSLayoutConstraint.deactivate(placing)
        placing = []
        var before: NSLayoutXAxisAnchor = document.leadingAnchor
        for (index, columnView) in columnViews.enumerated() {
            placing += [
                columnView.leadingAnchor.constraint(equalTo: before, constant: Self.spacing),
                columnView.topAnchor.constraint(equalTo: document.topAnchor, constant: 4),
                columnView.bottomAnchor.constraint(equalTo: document.bottomAnchor, constant: -Self.spacing),
                columnView.widthAnchor.constraint(equalToConstant: Self.columnWidth),
            ]
            before = columnView.trailingAnchor
            if index == columnViews.count - 1 {
                placing.append(document.trailingAnchor.constraint(greaterThanOrEqualTo: before, constant: Self.spacing))
                // Below the split views' holding priorities and the window's: a board wider than its
                // columns fills its width, and narrows neither its pane nor the window.
                let snug = document.trailingAnchor.constraint(equalTo: before, constant: Self.spacing)
                snug.priority = .init(200)
                placing.append(snug)
            }
        }
        NSLayoutConstraint.activate(placing)
        let ids = Set(columns.flatMap { $0.cards.map(\.id) })
        cardViews = cardViews.filter { ids.contains($0.key) }
        for (column, columnView) in zip(columns, columnViews) {
            let cards = column.cards.map { entry in
                let card = cardViews[entry.id] ?? BoardCardView()
                cardViews[entry.id] = card
                card.clicked = { [unowned self] in pick(entry.id) }
                card.opened = { [unowned self] in open(entry.id) }
                card.menuOf = { [unowned self] in menu(of: entry.id) }
                card.show(entry, emphasized: emphasized)
                return card
            }
            columnView.show(column, cards: cards)
        }
    }

    /// The selection is drawn as a row's is: emphasized while the board has the focus in the key
    /// window.
    private var emphasized: Bool {
        document.window?.isKeyWindow == true && document.window?.firstResponder === document
    }

    private func emphasize() {
        let emphasized = emphasized
        for card in cardViews.values { card.emphasize(emphasized) }
    }

    /// A click on the card of the issue `id`: the board takes the focus and the card is selected.
    private func pick(_ id: String) {
        document.window?.makeFirstResponder(document)
        select(id)
    }

    private func select(_ id: String) {
        guard let shown, shown.can(GD_ACTION_issue_select),
              !columns.contains(where: { $0.cards.contains { $0.id == id && $0.selected } }) else { return }
        core.send(id, gd_send_issue_select)
    }

    /// A double click on the card of the issue `id`: selected, and its detail shown again where it
    /// was hidden.
    private func open(_ id: String) {
        guard let shown, shown.can(GD_ACTION_issue_open) else { return }
        core.send(id, gd_send_issue_open)
    }

    /// An arrow key: up and down within the column of the card selected, left and right to the
    /// card at its place in the next column with cards; the first card where none is selected.
    private func move(_ way: BoardDocument.Way) {
        let place = columns.enumerated().lazy.compactMap { column, item in
            item.cards.firstIndex(where: \.selected).map { (column, $0) }
        }.first
        guard let (column, card) = place else {
            if let first = columns.first(where: { !$0.cards.isEmpty })?.cards.first { select(first.id) }
            return
        }
        switch way {
        case .up:
            if card > 0 { select(columns[column].cards[card - 1].id) }
        case .down:
            if card + 1 < columns[column].cards.count { select(columns[column].cards[card + 1].id) }
        case .left, .right:
            let step = way == .left ? -1 : 1
            var next = column + step
            while next >= 0, next < columns.count, columns[next].cards.isEmpty { next += step }
            guard next >= 0, next < columns.count else { return }
            let cards = columns[next].cards
            select(cards[min(card, cards.count - 1)].id)
        }
    }
}

/// The view the columns stand in, which takes the focus and the arrow keys.
final class BoardDocument: NSView {
    enum Way { case up, down, left, right }

    var moved: (Way) -> Void = { _ in }
    /// The focus came or went, or the window became the key one or stopped being it.
    var focused: () -> Void = {}
    /// A card is dragged over the board between its columns, where it lands not.
    var dragged: (NSDraggingInfo) -> Void = { _ in }

    override func draggingEntered(_ info: NSDraggingInfo) -> NSDragOperation {
        dragged(info)
        return []
    }

    override func draggingUpdated(_ info: NSDraggingInfo) -> NSDragOperation {
        dragged(info)
        return []
    }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override func becomeFirstResponder() -> Bool {
        DispatchQueue.main.async { [weak self] in self?.focused() }
        return true
    }

    override func resignFirstResponder() -> Bool {
        DispatchQueue.main.async { [weak self] in self?.focused() }
        return true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        guard let window else { return }
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(keyChanged), name: name, object: window)
        }
    }

    @objc private func keyChanged() {
        focused()
    }

    override func mouseDown(with _: NSEvent) {
        window?.makeFirstResponder(self)
    }

    override func keyDown(with event: NSEvent) {
        let way: Way? = switch event.specialKey {
        case .upArrow: .up
        case .downArrow: .down
        case .leftArrow: .left
        case .rightArrow: .right
        default: nil
        }
        if let way { moved(way) } else { super.keyDown(with: event) }
    }
}

/// A column of the board: its name and count over its cards, which scroll by themselves, or the
/// core's words in its middle while it has none.
final class BoardColumnView: NSView {
    private let fill = Fill(.quaternarySystemFill, radius: BoardColumnView.radius)
    private let done = symbol("checkmark.circle", size: 11)
    private let name = NSTextField(labelWithString: "")
    private let count = IssueMarks.progressText()
    private let empty = NSTextField(wrappingLabelWithString: "")
    private let scroll = NSScrollView()
    private let cards = column([], spacing: BoardColumnView.spacing)
    private let document = FlippedView()
    /// The place a card dragged over the column lands, while it lands there.
    private let line = DropLine()
    /// The ring around the column while a card dragged over it lands where the board's order puts it.
    private let ring = DropRing(radius: BoardColumnView.radius)
    /// Why the board's order reorders not the card dragged at the gap under the drag.
    private let refusal = DropRefusal()
    private static let spacing: CGFloat = 8
    private static let radius: CGFloat = 10

    /// A card is dragged over the column: what it takes, and its drop.
    var over: (NSDraggingInfo) -> NSDragOperation = { _ in [] }
    var dropped: (NSDraggingInfo) -> Bool = { _ in false }
    /// The context menu of the header.
    var headerMenu: () -> NSMenu? = { nil }
    private let header: NSStackView

    init() {
        header = row([done, name, NSView(), count], spacing: 6)
        super.init(frame: .zero)
        registerForDraggedTypes([IssueBoard.cardType])
        line.isHidden = true
        document.addSubview(line)
        refusal.isHidden = true
        document.addSubview(refusal)
        fill.pin(to: self)
        name.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        name.lineBreakMode = .byTruncatingTail
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        header.edgeInsets = NSEdgeInsets(top: 0, left: Metrics.inset, bottom: 0, right: Metrics.inset)
        header.height(32)
        document.translatesAutoresizingMaskIntoConstraints = false
        // Room over the first card for the line of a drop there.
        cards.edgeInsets = NSEdgeInsets(top: 4, left: 8, bottom: 8, right: 8)
        cards.alignment = .centerX
        cards.pin(to: document)
        scroll.documentView = document
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = false
        scroll.horizontalScrollElasticity = .none
        let clip = scroll.contentView
        NSLayoutConstraint.activate([
            document.topAnchor.constraint(equalTo: clip.topAnchor),
            document.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            document.widthAnchor.constraint(equalTo: clip.widthAnchor),
        ])
        empty.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        empty.textColor = .secondaryLabelColor
        empty.alignment = .center
        for part in [header, scroll, empty] as [NSView] {
            part.translatesAutoresizingMaskIntoConstraints = false
            addSubview(part)
        }
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: topAnchor),
            header.leadingAnchor.constraint(equalTo: leadingAnchor),
            header.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.topAnchor.constraint(equalTo: header.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            empty.centerYAnchor.constraint(equalTo: centerYAnchor),
            empty.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Metrics.inset),
            empty.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Metrics.inset),
        ])
        // Over the header and the cards.
        ring.isHidden = true
        ring.pin(to: self)
        setAccessibilityElement(true)
        setAccessibilityRole(.list)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    private final class FlippedView: NSView {
        override var isFlipped: Bool { true }
    }

    /// A secondary click on the header opens its menu, Edit Columns….
    override func menu(for event: NSEvent) -> NSMenu? {
        header.frame.contains(convert(event.locationInWindow, from: nil)) ? headerMenu() : nil
    }

    // ---- a card dragged over it ----

    override func draggingEntered(_ info: NSDraggingInfo) -> NSDragOperation {
        over(info)
    }

    override func draggingUpdated(_ info: NSDraggingInfo) -> NSDragOperation {
        over(info)
    }

    override func draggingExited(_: NSDraggingInfo?) {
        show(.none, refused: nil)
    }

    override func performDragOperation(_ info: NSDraggingInfo) -> Bool {
        dropped(info)
    }

    /// The frames of the cards in the column's document, which is flipped.
    private var cardFrames: [NSRect] {
        cards.arrangedSubviews.map { document.convert($0.bounds, from: $0) }
    }

    /// The gap of the column a point of the window is at: the number of cards whose middle is above it.
    func gap(at point: NSPoint) -> Int {
        let y = document.convert(point, from: nil).y
        return cardFrames.count { $0.midY < y }
    }

    /// The middle of the gap `gap` in the document: between two cards, over the first, under the
    /// last, or at the top of a column with none.
    private func middle(ofGap gap: Int) -> CGFloat {
        let frames = cardFrames
        let half = Self.spacing / 2
        if frames.isEmpty { return half }
        return gap < frames.count ? frames[gap].minY - half : frames[frames.count - 1].maxY + half
    }

    /// The middle of the gap `gap` in the window, where a drop lands there.
    func point(ofGap gap: Int) -> NSPoint {
        document.convert(NSPoint(x: document.bounds.midX, y: middle(ofGap: gap)), to: nil)
    }

    /// Shows where a card dragged over the column lands: the line at its gap, across the cards'
    /// width; the ring around the column, where the order puts it; or the words `refused` at the
    /// gap under the drag, where the order refuses it there. Nothing for `.none`.
    func show(_ landing: CardLanding, refused: String?) {
        ring.isHidden = landing != .column
        line.isHidden = true
        refusal.isHidden = true
        let width = BoardCardView.width
        let x = (document.bounds.width - width) / 2
        switch landing {
        case let .gap(gap):
            line.frame = NSRect(x: x, y: middle(ofGap: gap) - DropLine.thickness / 2, width: width,
                                height: DropLine.thickness)
            if document.subviews.last !== line { document.addSubview(line, positioned: .above, relativeTo: nil) }
            line.isHidden = false
        case let .refused(gap):
            guard let refused else { return }
            refusal.say(refused, within: width)
            let size = refusal.frame.size
            // Centred on the gap, within the cards' document.
            let y = min(max(middle(ofGap: gap) - size.height / 2, 0), max(document.bounds.height - size.height, 0))
            refusal.setFrameOrigin(NSPoint(x: (document.bounds.width - size.width) / 2, y: y))
            if document.subviews.last !== refusal {
                document.addSubview(refusal, positioned: .above, relativeTo: nil)
            }
            refusal.isHidden = false
        case .column, .none:
            break
        }
    }

    /// The column scrolls its cards while a drag at `point` of the window is within `edge` of its
    /// top or bottom, by `step` each time.
    func scroll(near point: NSPoint, edge: CGFloat, step: CGFloat) {
        let at = document.convert(point, from: nil)
        let visible = document.visibleRect
        if at.y - visible.minY < edge {
            document.scrollToVisible(NSRect(x: visible.minX, y: visible.minY - step, width: 1, height: 1))
        } else if visible.maxY - at.y < edge {
            document.scrollToVisible(NSRect(x: visible.minX, y: visible.maxY + step - 1, width: 1, height: 1))
        }
    }

    /// Shows `column` with the views of its cards. Done work has a checkmark before its name; a
    /// column that takes no card of another has no fill and its name in italics.
    func show(_ column: IssueColumn, cards shown: [BoardCardView]) {
        let named = column.name
        let id = "column:\(named)"
        setAccessibilityIdentifier(id)
        setAccessibilityLabel(column.name)
        name.stringValue = column.name
        name.setAccessibilityIdentifier("\(id).name")
        header.setAccessibilityIdentifier("\(id).header")
        let size = NSFont.systemFontSize
        name.font = column.takesCards ? .systemFont(ofSize: size, weight: .semibold)
            : NSFontManager.shared.convert(.systemFont(ofSize: size, weight: .semibold), toHaveTrait: .italicFontMask)
        name.textColor = column.takesCards ? .labelColor : .secondaryLabelColor
        fill.color = column.takesCards ? .quaternarySystemFill : nil
        done.isHidden = !column.done
        count.stringValue = String(column.count)
        count.setAccessibilityIdentifier("\(id).count")
        empty.stringValue = column.empty ?? ""
        empty.isHidden = column.empty == nil
        empty.setAccessibilityIdentifier("\(id).empty")
        document.setAccessibilityIdentifier("\(id).cards")
        line.setAccessibilityIdentifier("\(id).drop")
        ring.setAccessibilityIdentifier("\(id).dropon")
        refusal.words.setAccessibilityIdentifier("\(id).refused")
        if cards.arrangedSubviews != shown {
            cards.arrangedSubviews.forEach { $0.removeFromSuperview() }
            for card in shown { cards.addArrangedSubview(card) }
        }
    }
}

/// A card: the issue's title on two lines at most; its short id, its forge ids and how many of its
/// sub-issues are done; its labels and "Blocked", as a row of the list draws them; the people it is
/// assigned to. Selected, it is drawn as a selected row is.
final class BoardCardView: NSView {
    static let width = IssueBoard.columnWidth - 16
    private static let inset: CGFloat = 10

    var clicked: () -> Void = {}
    /// A double click, after the click that selected the card.
    var opened: () -> Void = {}
    /// Its context menu, made as it opens.
    var menuOf: () -> NSMenu? = { nil }
    /// Where the button was pressed, until a drag starts or it is let go.
    private var pressed: NSPoint?
    /// It is drawn as a drag carries it, not selected.
    private var lifted = false
    private let title = NSTextField(wrappingLabelWithString: "")
    private let shortId = IssueMarks.idText()
    private let forgeIds = IssueMarks.idText()
    private let progress = IssueMarks.progressText()
    private let marks = row([], spacing: 4)
    private let assignees = NSTextField(labelWithString: "")
    private var entry: IssueCardEntry?
    private var emphasized = false

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        width(Self.width)
        title.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        title.maximumNumberOfLines = 2
        title.lineBreakMode = .byTruncatingTail
        title.cell?.truncatesLastVisibleLine = true
        title.preferredMaxLayoutWidth = Self.width - 2 * Self.inset
        title.isSelectable = false
        assignees.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        assignees.textColor = .secondaryLabelColor
        assignees.lineBreakMode = .byTruncatingTail
        assignees.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let byline = row([shortId, forgeIds, NSView(), progress], spacing: 6)
        marks.setHuggingPriority(.defaultHigh, for: .horizontal)
        marks.setClippingResistancePriority(.defaultLow, for: .horizontal)
        marks.clipsToBounds = true
        let lines = column([title, byline, marks, assignees], spacing: 4)
        lines.edgeInsets = NSEdgeInsets(top: 8, left: Self.inset, bottom: 9, right: Self.inset)
        lines.pin(to: self)
        for part in [title, byline, marks, assignees] as [NSView] {
            part.widthAnchor.constraint(lessThanOrEqualTo: lines.widthAnchor, constant: -2 * Self.inset).isActive = true
        }
        byline.widthAnchor.constraint(equalTo: lines.widthAnchor, constant: -2 * Self.inset).isActive = true
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// The card takes the clicks on its texts.
    override func hitTest(_ point: NSPoint) -> NSView? {
        frame.contains(point) ? self : nil
    }

    /// A press selects the card, and a drag starts once the pointer moved three points from it, as
    /// the guidelines' drag starts: selecting and dragging are one motion. A second press opens it.
    override func mouseDown(with event: NSEvent) {
        pressed = event.locationInWindow
        clicked()
        if event.clickCount == 2 { opened() }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let pressed, let entry else { return }
        let at = event.locationInWindow
        guard hypot(at.x - pressed.x, at.y - pressed.y) >= 3 else { return }
        self.pressed = nil
        let item = NSDraggingItem(pasteboardWriter: pasteboardItem(of: entry.id))
        item.setDraggingFrame(bounds, contents: liftedImage())
        beginDraggingSession(with: [item], event: event, source: self)
    }

    override func mouseUp(with _: NSEvent) {
        pressed = nil
    }

    /// What a drag of the card carries: its issue's id.
    private func pasteboardItem(of id: String) -> NSPasteboardItem {
        let item = NSPasteboardItem()
        item.setString(id, forType: IssueBoard.cardType)
        return item
    }

    /// What a drag of the card carries, for the UI script.
    var dragged: NSPasteboardItem? { entry.map { pasteboardItem(of: $0.id) } }

    /// The card drawn as one not selected, as a drag carries it.
    private func liftedImage() -> NSImage {
        lifted = true
        emphasize(emphasized)
        let image = NSImage(size: bounds.size)
        if let rep = bitmapImageRepForCachingDisplay(in: bounds) {
            cacheDisplay(in: bounds, to: rep)
            image.addRepresentation(rep)
        }
        lifted = false
        emphasize(emphasized)
        return image
    }

    override func menu(for _: NSEvent) -> NSMenu? {
        menuOf()
    }

    override func isAccessibilitySelected() -> Bool {
        entry?.selected == true
    }

    func show(_ shown: IssueCardEntry, emphasized: Bool) {
        let named = shown.shortId
        let id = "card:\(named)"
        setAccessibilityIdentifier(id)
        setAccessibilityLabel(shown.title)
        setAccessibilityValue(shown.state)
        title.stringValue = shown.title
        title.setAccessibilityIdentifier("\(id).title")
        shortId.stringValue = shown.shortId
        forgeIds.stringValue = shown.forgeIds ?? ""
        forgeIds.isHidden = shown.forgeIds == nil
        forgeIds.setAccessibilityIdentifier("\(id).forgeIds")
        progress.stringValue = shown.progress ?? ""
        progress.isHidden = shown.progress == nil
        progress.setAccessibilityIdentifier("\(id).progress")
        assignees.stringValue = shown.assigned ?? ""
        assignees.isHidden = shown.assigned == nil
        assignees.setAccessibilityIdentifier("\(id).assignees")
        if shown.labels != entry?.labels || shown.blocked != entry?.blocked {
            IssueMarks.show(shown.labels, blocked: shown.blocked, in: marks, id: id, emphasized: false)
        }
        marks.isHidden = shown.labels.isEmpty && !shown.blocked
        entry = shown
        emphasize(emphasized)
    }

    /// Draws the selection for a board that has the focus in the key window, or not.
    func emphasize(_ given: Bool) {
        emphasized = given
        let style: NSView.BackgroundStyle = selected && given ? .emphasized : .normal
        for field in [title, shortId, forgeIds, progress, assignees] { field.cell?.backgroundStyle = style }
        IssueMarks.emphasize(marks, style == .emphasized)
        needsDisplay = true
    }

    /// It is drawn selected: the issue selected, unless a drag carries it.
    private var selected: Bool { entry?.selected == true && !lifted }

    override func draw(_: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 8, yRadius: 8)
        let color: NSColor = !selected ? .controlBackgroundColor
            : emphasized ? .selectedContentBackgroundColor : .unemphasizedSelectedContentBackgroundColor
        color.setFill()
        shape.fill()
        if !selected {
            NSColor.separatorColor.setStroke()
            shape.lineWidth = 1
            shape.stroke()
        }
    }

    /// Scrolls the card into view in its column, and its column into view on the board.
    func reveal() {
        scrollToVisible(bounds)
        var column = superview
        while column != nil, !(column is BoardColumnView) { column = column?.superview }
        column?.scrollToVisible(column?.bounds ?? .zero)
    }
}

/// A card is dragged within the app alone, and is moved: Option makes no copy. The window's
/// columns take it, those of no other.
extension BoardCardView: NSDraggingSource {
    func draggingSession(_: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .withinApplication ? .move : []
    }

    func ignoreModifierKeys(for _: NSDraggingSession) -> Bool {
        true
    }
}

/// The line where a card dragged lands, as a table draws its drop line between rows: 2 points
/// thick, square at its ends, in the colour of a selection, which follows the accent colour.
final class DropLine: NSView {
    static let thickness: CGFloat = 2

    override func draw(_: NSRect) {
        NSColor.selectedContentBackgroundColor.setFill()
        bounds.fill()
    }

    override func isAccessibilityElement() -> Bool {
        false
    }
}

/// The ring around a column a card dragged over lands in where the board's order puts it, as a
/// sorted table takes a drop on itself: 2 points wide, in the colour of the drop line, following
/// the column's corners.
final class DropRing: NSView {
    static let thickness: CGFloat = 2
    private let radius: CGFloat

    init(radius: CGFloat) {
        self.radius = radius
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    override func draw(_: NSRect) {
        let inset = Self.thickness / 2
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: inset, dy: inset), xRadius: radius - inset,
                                yRadius: radius - inset)
        path.lineWidth = Self.thickness
        NSColor.selectedContentBackgroundColor.setStroke()
        path.stroke()
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    override func isAccessibilityElement() -> Bool {
        false
    }
}

/// Why a card dragged is not reordered at the gap under the drag, in the core's words, drawn as a
/// tooltip says what is under the pointer: its small text on the system's tooltip material, as
/// wide as the words within the cards' width.
final class DropRefusal: NSView {
    let words = NSTextField(wrappingLabelWithString: "")
    private let material = NSVisualEffectView()
    private static let padding = NSSize(width: 8, height: 5)

    init() {
        super.init(frame: .zero)
        material.material = .toolTip
        material.blendingMode = .withinWindow
        material.state = .active
        material.wantsLayer = true
        material.layer?.cornerRadius = 6
        material.layer?.masksToBounds = true
        addSubview(material)
        words.font = .toolTipsFont(ofSize: 0)
        words.textColor = .labelColor
        words.alignment = .center
        words.isSelectable = false
        material.addSubview(words)
        let shadow = NSShadow()
        shadow.shadowColor = .black.withAlphaComponent(0.25)
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        shadow.shadowBlurRadius = 3
        self.shadow = shadow
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// Shows `said`, wrapped within `width`.
    func say(_ said: String, within width: CGFloat) {
        words.stringValue = said
        let padding = Self.padding
        let room = NSRect(x: 0, y: 0, width: width - 2 * padding.width, height: .greatestFiniteMagnitude)
        let size = words.cell?.cellSize(forBounds: room) ?? room.size
        let text = NSSize(width: ceil(min(size.width, room.width)), height: ceil(size.height))
        setFrameSize(NSSize(width: text.width + 2 * padding.width, height: text.height + 2 * padding.height))
        material.frame = bounds
        words.frame = NSRect(origin: NSPoint(x: padding.width, y: padding.height), size: text)
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }
}

/// The board or the graph under its filter and header, and beside it the detail of the issue
/// selected, a thin divider between them; while none is selected or the detail is hidden the board
/// or the graph fills the pane.
@MainActor
final class IssueBoardPane: NSObject, NSSplitViewDelegate {
    /// The least width of the pane: the board's and the detail's, as the list's and the detail's
    /// are, so the sidebar collapses at the same width in either layout.
    static let least: CGFloat = 260 + 360 + 1
    private static let leastDetail: CGFloat = 360

    let view = NSView()
    private let split = LaidOutSplitView()
    private let main = NSView()
    private let detailSlot = NSView()
    /// The width of the detail as the user left it.
    private var detailWidth: CGFloat = 420
    /// The detail came back, and takes its width once the split view is laid out.
    private var placing = false
    /// The filter, the header, the board or the graph, and the status, one under the other.
    private let stack: NSStackView
    /// The board or the graph, under the header.
    private var content: NSView

    init(filter: IssuesFilter, board: IssueBoard) {
        content = board.view
        stack = column(filter.bars + [filter.header, board.view, filter.status], spacing: 8)
        super.init()
        stack.setCustomSpacing(4, after: filter.bars[filter.bars.count - 1])
        stack.setCustomSpacing(0, after: filter.header)
        stack.setCustomSpacing(0, after: board.view)
        for part in stack.arrangedSubviews {
            part.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        board.view.setContentHuggingPriority(.init(1), for: .vertical)
        stack.translatesAutoresizingMaskIntoConstraints = false
        main.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: main.safeAreaLayoutGuide.topAnchor, constant: 8),
            stack.leadingAnchor.constraint(equalTo: main.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: main.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: main.bottomAnchor),
            main.widthAnchor.constraint(greaterThanOrEqualToConstant: 260),
            detailSlot.widthAnchor.constraint(greaterThanOrEqualToConstant: Self.leastDetail),
        ])
        split.isVertical = true
        split.dividerStyle = .thin
        split.delegate = self
        split.addArrangedSubview(main)
        split.laidOut = { [unowned self] in place() }
        split.pin(to: view)
    }

    /// Shows `view`, the board or the graph, under the header in place of the other.
    func lay(_ view: NSView) {
        guard view !== content, let index = stack.arrangedSubviews.firstIndex(of: content) else { return }
        stack.removeArrangedSubview(content)
        content.removeFromSuperview()
        stack.insertArrangedSubview(view, at: index)
        stack.setCustomSpacing(0, after: view)
        view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        view.setContentHuggingPriority(.init(1), for: .vertical)
        content = view
    }

    /// Shows `detail` beside the board, or the board alone for nil.
    func show(_ detail: NSView?) {
        let shows = split.arrangedSubviews.contains(detailSlot)
        if let detail {
            if detail.superview !== detailSlot { detail.pin(to: detailSlot) }
            guard !shows else { return }
            split.addArrangedSubview(detailSlot)
            // The board takes what the window gains or loses; the detail keeps its width.
            split.setHoldingPriority(.init(250), forSubviewAt: 0)
            split.setHoldingPriority(.init(260), forSubviewAt: 1)
            placing = true
            split.needsLayout = true
        } else if shows {
            if detailSlot.frame.width > 0 { detailWidth = detailSlot.frame.width }
            split.removeArrangedSubview(detailSlot)
            detailSlot.removeFromSuperview()
        }
    }

    /// The detail that came back takes the width it had, once this layout is done.
    private func place() {
        guard placing, split.bounds.width > 0, split.arrangedSubviews.count == 2 else { return }
        placing = false
        DispatchQueue.main.async { [self] in
            let width = min(detailWidth, split.bounds.width - 260 - split.dividerThickness)
            split.setPosition(split.bounds.width - max(width, Self.leastDetail) - split.dividerThickness,
                              ofDividerAt: 0)
        }
    }

    func splitViewDidResizeSubviews(_: Notification) {
        guard !placing, split.arrangedSubviews.count == 2, detailSlot.frame.width > 0 else { return }
        detailWidth = detailSlot.frame.width
    }
}

/// A split view that says when it was laid out.
final class LaidOutSplitView: NSSplitView {
    var laidOut: () -> Void = {}

    override func layout() {
        super.layout()
        laidOut()
    }
}
