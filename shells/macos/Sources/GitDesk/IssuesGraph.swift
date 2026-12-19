// The graph of the issues (`IssuesModel.graph`; docs/ux/macos-conventions.md, "A graph of issues
// on a canvas"): the cards of the issues, and of the commits and the people they name, in the cells
// the core gives them (docs/adr/0316-the-graph-of-the-issues-is-laid-out-on-a-grid.md), the frames
// of the parents, and the lines routed through the gaps between the cells, on a canvas that scrolls
// both ways and zooms by a pinch and by View's Zoom In, Zoom Out and Actual Size. The core names no
// size: the shell gives a cell, a gap and a track their points (`GraphGeometry`). The legend floats
// in the canvas's trailing bottom corner. A click on an issue's card, or an arrow key of the canvas,
// which takes the focus, sends `issue.select`, and a double click `issue.open`; a click on a
// commit's card `issue.commit.select`, on a person's `issue.person.show`. VoiceOver reads each card,
// and each line in words.

import AppKit
import CGitDesk

/// `gd_IssueGraphModel`, read out of the event.
struct IssueGraphEntry: Equatable {
    let layout: GraphLayout
    let cards: [GraphCardEntry]
    let notRelated: String
    let legend: [GraphLegendEntry]

    init(_ model: gd_IssueGraphModel) {
        layout = GraphLayout(model.layout)
        cards = list(model.cards, model.cards_len).map(GraphCardEntry.init)
        notRelated = text(model.notRelated)
        legend = list(model.legend, model.legend_len).map { GraphLegendEntry(kind: $0.kind, text: text($0.text)) }
    }
}

/// `gd_IssueGraph`: the cells of the nodes, the frames and the routes of the lines, by columns, rows
/// and the tracks of the gaps.
struct GraphLayout: Equatable {
    struct Node: Equatable {
        let column: Int
        let row: Int
    }

    struct Frame: Equatable {
        let node: Int
        let columns: ClosedRange<Int>
        let rows: ClosedRange<Int>
        let depth: Int
    }

    struct Place: Equatable {
        let on: gd_IssueGraphOn
        let index: Int
        let track: Int
    }

    struct Point: Equatable {
        let x: Place
        let y: Place
    }

    struct Edge: Equatable {
        let kind: gd_IssueGraphEdgeKind
        let from: Int
        let to: Int
        let route: [Point]
    }

    let nodes: [Node]
    let frames: [Frame]
    let edges: [Edge]
    let columns: Int
    let rows: Int
    let columnGaps: [Int]
    let rowGaps: [Int]
    let notRelated: Int?

    init(_ graph: gd_IssueGraph) {
        nodes = list(graph.nodes, graph.nodes_len).map { Node(column: Int($0.column), row: Int($0.row)) }
        frames = list(graph.frames, graph.frames_len).map {
            Frame(node: Int($0.node), columns: Int($0.firstColumn) ... Int(max($0.lastColumn, $0.firstColumn)),
                  rows: Int($0.firstRow) ... Int(max($0.lastRow, $0.firstRow)), depth: Int($0.depth))
        }
        func place(_ place: gd_IssueGraphPlace) -> Place {
            Place(on: place.on, index: Int(place.index), track: Int(place.track))
        }
        edges = list(graph.edges, graph.edges_len).map { edge in
            Edge(kind: edge.kind, from: Int(edge.from), to: Int(edge.to),
                 route: list(edge.route, edge.route_len).map { Point(x: place($0.x), y: place($0.y)) })
        }
        columns = Int(graph.columns)
        rows = Int(graph.rows)
        columnGaps = list(graph.columnGaps, graph.columnGaps_len).map { Int($0) }
        rowGaps = list(graph.rowGaps, graph.rowGaps_len).map { Int($0) }
        notRelated = optional(graph.has_notRelated, graph.notRelated).map { Int($0) }
    }
}

/// `gd_IssueGraphCard`, read out of the event.
struct GraphCardEntry: Equatable {
    let kind: gd_IssueGraphNodeKind
    let id: String
    let shortId: String
    let title: String
    /// Its state in words: "Open", "Closed".
    let state: String
    let workflow: String?
    let progress: String?
    let blocked: Bool
    let selected: Bool
    /// Of a person, the initials of their name; null where it is not known, and of an issue and a
    /// commit.
    let initials: String?

    init(_ card: gd_IssueGraphCard) {
        kind = card.kind
        id = text(card.id)
        shortId = text(card.shortId)
        title = text(card.title)
        state = text(gd_IssueState_text(language, card.state))
        workflow = optional(card.has_workflow, card.workflow)
        progress = optional(card.has_progress, card.progress)
        blocked = card.blocked != 0
        selected = card.selected != 0
        initials = optional(card.has_initials, card.initials)
    }

    /// What names its view: an issue and a commit by their short ids, a person by their e-mail
    /// address, as their login may be unknown.
    var name: String { kind == GD_IssueGraphNodeKind_person ? id : shortId }

    /// What VoiceOver names it by: its title, or its short id where the window knows not the commit.
    var spoken: String { title.isEmpty ? shortId : title }
}

/// An item of the legend: a kind of line and the core's words for it.
struct GraphLegendEntry: Equatable {
    let kind: gd_IssueGraphEdgeKind
    let text: String
}

/// The points the shell gives the grid: a cell, a gap and a track, and where each column, row and
/// gap of `layout` stands on the canvas.
struct GraphGeometry {
    static let cell = CGSize(width: 240, height: 72)
    /// A gap with no line or one; each line beyond the first widens it by a track.
    static let gap: CGFloat = 28
    static let track: CGFloat = 6
    /// The room over the issues no relation joins for their heading, in the gap over them.
    static let heading: CGFloat = 28
    /// The space between the grid and the canvas's edges.
    static let inset: CGFloat = 12

    private let columnStarts: [CGFloat]
    private let columnGapStarts: [CGFloat]
    private let rowStarts: [CGFloat]
    private let rowGapStarts: [CGFloat]
    private let layout: GraphLayout
    let size: CGSize

    init(_ layout: GraphLayout) {
        self.layout = layout
        func lay(_ count: Int, _ gaps: [Int], cell: CGFloat, extra: Int?) -> ([CGFloat], [CGFloat], CGFloat) {
            var (starts, gapStarts) = ([CGFloat](), [CGFloat]())
            var at = Self.inset
            for index in 0 ... count {
                gapStarts.append(at)
                at += Self.size(of: Self.tracks(gaps, index)) + (index == extra ? Self.heading : 0)
                if index < count {
                    starts.append(at)
                    at += cell
                }
            }
            return (starts, gapStarts, at + Self.inset)
        }
        let (columnStarts, columnGapStarts, width) = lay(layout.columns, layout.columnGaps, cell: Self.cell.width,
                                                          extra: nil)
        let (rowStarts, rowGapStarts, height) = lay(layout.rows, layout.rowGaps, cell: Self.cell.height,
                                                    extra: layout.notRelated)
        self.columnStarts = columnStarts
        self.columnGapStarts = columnGapStarts
        self.rowStarts = rowStarts
        self.rowGapStarts = rowGapStarts
        size = CGSize(width: width, height: height)
    }

    private static func tracks(_ gaps: [Int], _ index: Int) -> Int {
        gaps.indices.contains(index) ? gaps[index] : 0
    }

    /// The width of a gap of `tracks` tracks, its heading's room aside.
    private static func size(of tracks: Int) -> CGFloat {
        gap + CGFloat(max(tracks - 1, 0)) * track
    }

    /// Where a place is across or down: a cell's side or middle, or a track, the tracks centred in
    /// their gap's own width.
    private static func at(_ place: GraphLayout.Place, starts: [CGFloat], gapStarts: [CGFloat], gaps: [Int],
                           cell: CGFloat) -> CGFloat
    {
        let index = place.index
        if place.on == GD_IssueGraphOn_gap {
            guard gapStarts.indices.contains(index) else { return 0 }
            let tracks = Self.tracks(gaps, index)
            let first = (size(of: tracks) - CGFloat(max(tracks - 1, 0)) * track) / 2
            return gapStarts[index] + first + CGFloat(place.track) * track
        }
        guard starts.indices.contains(index) else { return 0 }
        switch place.on {
        case GD_IssueGraphOn_middle: return starts[index] + cell / 2
        case GD_IssueGraphOn_end: return starts[index] + cell
        default: return starts[index]
        }
    }

    func point(_ point: GraphLayout.Point) -> CGPoint {
        CGPoint(x: Self.at(point.x, starts: columnStarts, gapStarts: columnGapStarts, gaps: layout.columnGaps,
                           cell: Self.cell.width),
                y: Self.at(point.y, starts: rowStarts, gapStarts: rowGapStarts, gaps: layout.rowGaps,
                           cell: Self.cell.height))
    }

    /// The cell of the node at `column` and `row`.
    func cell(_ column: Int, _ row: Int) -> CGRect {
        guard columnStarts.indices.contains(column), rowStarts.indices.contains(row) else { return .zero }
        return CGRect(origin: CGPoint(x: columnStarts[column], y: rowStarts[row]), size: Self.cell)
    }

    /// A frame's box: around its cells, into the gaps by 10 points, 3 less for each frame that holds
    /// it and 2 at least.
    func box(_ frame: GraphLayout.Frame) -> CGRect {
        let first = cell(frame.columns.lowerBound, frame.rows.lowerBound)
        let last = cell(frame.columns.upperBound, frame.rows.upperBound)
        let reach = max(10 - 3 * CGFloat(frame.depth), 2)
        return first.union(last).insetBy(dx: -reach, dy: -reach)
    }

    /// The box around a line through `points`, `outset` points wider on each side; nil for no point.
    static func box(_ points: [CGPoint], outset: CGFloat) -> CGRect? {
        let xs = points.map(\.x)
        let ys = points.map(\.y)
        guard let left = xs.min(), let right = xs.max(), let top = ys.min(), let bottom = ys.max() else { return nil }
        return CGRect(x: left, y: top, width: right - left, height: bottom - top).insetBy(dx: -outset, dy: -outset)
    }

    /// Where the heading of the issues no relation joins stands: in the room over their first row,
    /// from the first column.
    func heading(_ row: Int) -> CGRect {
        guard rowStarts.indices.contains(row), let x = columnStarts.first else { return .zero }
        return CGRect(x: x, y: rowStarts[row] - 24, width: max(size.width - x - Self.inset, 0), height: 18)
    }
}

/// How each kind of line is drawn: its colour, its width, its dashes and whether it ends in an
/// arrowhead.
enum GraphLineStyle {
    static func color(_ kind: gd_IssueGraphEdgeKind) -> NSColor {
        switch kind {
        case GD_IssueGraphEdgeKind_blocks: .systemOrange
        case GD_IssueGraphEdgeKind_names: .systemBlue
        case GD_IssueGraphEdgeKind_commit: .systemPurple
        default: .systemGreen
        }
    }

    static func arrow(_ kind: gd_IssueGraphEdgeKind) -> Bool {
        kind == GD_IssueGraphEdgeKind_blocks || kind == GD_IssueGraphEdgeKind_names
    }

    /// The name of the kind in the views' identifiers.
    static func name(_ kind: gd_IssueGraphEdgeKind) -> String {
        switch kind {
        case GD_IssueGraphEdgeKind_blocks: "blocks"
        case GD_IssueGraphEdgeKind_names: "names"
        case GD_IssueGraphEdgeKind_commit: "commit"
        default: "person"
        }
    }

    private static let arrowLength: CGFloat = 8
    private static let arrowWidth: CGFloat = 7
    private static let radius: CGFloat = 4

    /// Strokes the line through `points` in the form of `kind`, its corners rounded, and fills its
    /// arrowhead, in `color`.
    static func draw(_ kind: gd_IssueGraphEdgeKind, through given: [CGPoint], color: NSColor) {
        var points: [CGPoint] = []
        for point in given where points.last != point { points.append(point) }
        guard points.count >= 2, let end = points.last else { return }
        let before = points[points.count - 2]
        let length = hypot(end.x - before.x, end.y - before.y)
        let direction = CGPoint(x: (end.x - before.x) / length, y: (end.y - before.y) / length)
        let pointed = arrow(kind)
        // The line stops at the arrowhead's base, which the head covers.
        if pointed {
            let cut = min(arrowLength - 1, length)
            points[points.count - 1] = CGPoint(x: end.x - direction.x * cut, y: end.y - direction.y * cut)
        }
        let path = NSBezierPath()
        path.move(to: points[0])
        for index in 1 ..< points.count - 1 {
            let (from, corner, to) = (points[index - 1], points[index], points[index + 1])
            let room = min(hypot(corner.x - from.x, corner.y - from.y), hypot(to.x - corner.x, to.y - corner.y)) / 2
            path.appendArc(from: corner, to: to, radius: min(radius, room))
        }
        path.line(to: points[points.count - 1])
        stroke(path, kind, color: color)
        guard pointed else { return }
        let base = CGPoint(x: end.x - direction.x * arrowLength, y: end.y - direction.y * arrowLength)
        let side = CGPoint(x: -direction.y * arrowWidth / 2, y: direction.x * arrowWidth / 2)
        let head = NSBezierPath()
        head.move(to: end)
        head.line(to: CGPoint(x: base.x + side.x, y: base.y + side.y))
        head.line(to: CGPoint(x: base.x - side.x, y: base.y - side.y))
        head.close()
        color.setFill()
        head.fill()
    }

    /// Strokes `path` in the width and the dashes of `kind`.
    static func stroke(_ path: NSBezierPath, _ kind: gd_IssueGraphEdgeKind, color: NSColor) {
        path.lineWidth = kind == GD_IssueGraphEdgeKind_person ? 1 : 1.5
        path.lineJoinStyle = .round
        switch kind {
        case GD_IssueGraphEdgeKind_names:
            path.setLineDash([6, 4], count: 2, phase: 0)
        case GD_IssueGraphEdgeKind_commit, GD_IssueGraphEdgeKind_person:
            path.lineCapStyle = .round
            path.setLineDash([0, 4], count: 2, phase: 0)
        default:
            break
        }
        color.setStroke()
        path.stroke()
    }
}

/// The graph in its canvas, the legend over its corner, and the core's words in its middle while it
/// shows no issue.
@MainActor
final class IssueGraph {
    /// The scale under which the cards show their short id and workflow state alone.
    static let compactUnder: CGFloat = 0.6
    /// How far clear of the canvas's edge a card newly selected is scrolled into view.
    private static let clearance: CGFloat = 12

    let view = NSView()
    private let core: Core
    /// The last event: which actions are offered.
    private var event: Shown?
    private let scroll = GraphScrollView()
    private let canvas = GraphDocument()
    private let frames = GraphCanvas()
    private let lines = GraphLines()
    private let heading = NSTextField(labelWithString: "")
    private let cards = GraphCanvas()
    private let legend = GraphLegend()
    private let empty = label(size: NSFont.smallSystemFontSize)
    private var drawn: IssueGraphEntry?
    /// A card's view by its kind and id, kept between events.
    private var cardViews: [CardKey: GraphCardView] = [:]
    private struct CardKey: Hashable {
        let kind: UInt32
        let id: String

        init(_ card: GraphCardEntry) {
            kind = card.kind.rawValue
            id = card.id
        }
    }
    private var frameViews: [GraphFrameView] = []
    /// The card selected when the graph was last drawn: one newly selected is scrolled into view, and
    /// one that stays selected keeps its place on the screen as the graph is laid out again.
    private var marked: CardKey?

    init(core: Core) {
        self.core = core
        scroll.hasHorizontalScroller = true
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = false
        scroll.allowsMagnification = true
        scroll.minMagnification = 0.25
        scroll.maxMagnification = 2
        let clip = FlippedClipView()
        clip.drawsBackground = false
        scroll.contentView = clip
        scroll.documentView = canvas
        scroll.setAccessibilityIdentifier("issues.graph")
        canvas.setAccessibilityIdentifier("issues.graph.canvas")
        canvas.setAccessibilityLabel(text(gd_IssuesLayout_text(language, GD_IssuesLayout_graph)))
        canvas.moved = { [unowned self] in move($0) }
        canvas.focused = { [unowned self] in emphasize() }
        scroll.magnified = { [unowned self] in compact() }
        for part in [frames, lines, heading, cards] as [NSView] { canvas.addSubview(part) }
        heading.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        heading.textColor = .secondaryLabelColor
        heading.setAccessibilityIdentifier("issues.graph.notRelated")
        empty.textColor = .secondaryLabelColor
        empty.alignment = .center
        empty.setAccessibilityIdentifier("issues.graph.empty")
        for part in [scroll, legend, empty] as [NSView] {
            part.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(part)
        }
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            legend.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            legend.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -12),
            empty.topAnchor.constraint(equalTo: view.topAnchor, constant: 24),
            empty.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            empty.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
        ])
        NotificationCenter.default.addObserver(forName: NSScrollView.didEndLiveMagnifyNotification, object: scroll,
                                               queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.compact() }
        }
    }

    /// Draws `graph`, null before the issues are read; `empty` is what the canvas says while the
    /// filter shows no issue. A card newly selected is scrolled into view; one that stays selected
    /// while the graph is laid out again stays where it stood on the screen.
    func render(_ graph: IssueGraphEntry?, empty said: String?, of event: Shown) {
        self.event = event
        let nodes = graph?.layout.nodes.count ?? 0
        empty.stringValue = nodes == 0 ? said ?? "" : ""
        empty.isHidden = nodes != 0 || said == nil
        legend.isHidden = nodes == 0
        guard graph != drawn else { return }
        let before = drawn
        drawn = graph
        let selected = graph?.cards.first(where: \.selected).map(CardKey.init)
        let stood = selected != nil && selected == marked && before?.layout != graph?.layout
            ? selected.flatMap { cardViews[$0]?.frame.origin } : nil
        place(graph)
        if let selected, let card = cardViews[selected] {
            if let stood {
                hold(card, from: stood)
            } else if selected != marked {
                reveal(card)
            }
        }
        marked = selected
    }

    /// Scrolls the canvas as far as `card` moved from `origin`, so it stands where it stood on the
    /// screen, within what the canvas can scroll.
    private func hold(_ card: NSView, from origin: NSPoint) {
        let clip = scroll.contentView
        var bounds = clip.bounds
        bounds.origin.x += card.frame.minX - origin.x
        bounds.origin.y += card.frame.minY - origin.y
        clip.scroll(to: clip.constrainBoundsRect(bounds).origin)
        scroll.reflectScrolledClipView(clip)
    }

    /// Scrolls `card` into view, as far as needed and clear of the canvas's edge, once the canvas
    /// is laid out.
    private func reveal(_ card: NSView) {
        DispatchQueue.main.async { [weak self, weak card] in
            guard let self, let card, card.superview != nil else { return }
            canvas.scrollToVisible(card.frame.insetBy(dx: -Self.clearance, dy: -Self.clearance))
        }
    }

    // ---- a card clicked, and the arrow keys ----

    /// A click on a card: an issue's selects it and gives the canvas the focus; a commit's shows it
    /// in the History, a person's their page.
    private func click(_ card: GraphCardEntry) {
        guard let event else { return }
        switch card.kind {
        case GD_IssueGraphNodeKind_issue:
            canvas.window?.makeFirstResponder(canvas)
            select(card.id)
        case GD_IssueGraphNodeKind_commit:
            if event.can(GD_ACTION_issue_commit_select) { core.send(card.id, gd_send_issue_commit_select) }
        default:
            if event.can(GD_ACTION_issue_person_show) {
                core.send(gd_send_issue_person_show) { text in gd_AuthorChoice(author: text(card.id)) }
            }
        }
    }

    /// A double click on an issue's card: selected, and its detail shown again where it was hidden.
    private func open(_ card: GraphCardEntry) {
        guard card.kind == GD_IssueGraphNodeKind_issue, let event, event.can(GD_ACTION_issue_open) else { return }
        core.send(card.id, gd_send_issue_open)
    }

    private func select(_ id: String) {
        guard let event, event.can(GD_ACTION_issue_select),
              drawn?.cards.contains(where: { $0.kind == GD_IssueGraphNodeKind_issue && $0.id == id && $0.selected })
              == false else { return }
        core.send(id, gd_send_issue_select)
    }

    /// An arrow key: the nearest issue's card in its direction across the grid. Left and right, the
    /// nearest column that way, then the nearest row, the upper first; up and down, the nearest row
    /// that way, then the nearest column, the leading first. The first issue where none is selected.
    private func move(_ way: BoardDocument.Way) {
        guard let drawn else { return }
        let issues = zip(drawn.layout.nodes, drawn.cards).filter { $0.1.kind == GD_IssueGraphNodeKind_issue }
        guard let at = issues.first(where: { $0.1.selected })?.0 else {
            if let first = issues.min(by: { ($0.0.row, $0.0.column) < ($1.0.row, $1.0.column) }) { select(first.1.id) }
            return
        }
        let across = way == .left || way == .right
        let ahead: (GraphLayout.Node) -> Bool = switch way {
        case .left: { $0.column < at.column }
        case .right: { $0.column > at.column }
        case .up: { $0.row < at.row }
        case .down: { $0.row > at.row }
        }
        func rank(_ node: GraphLayout.Node) -> (Int, Int, Int) {
            let (columns, rows) = (abs(node.column - at.column), abs(node.row - at.row))
            return across ? (columns, rows, node.row) : (rows, columns, node.column)
        }
        if let next = issues.filter({ ahead($0.0) }).min(by: { rank($0.0) < rank($1.0) }) { select(next.1.id) }
    }

    /// The selection is drawn as a row's is: emphasized while the canvas has the focus in the key
    /// window.
    private var emphasized: Bool {
        canvas.window?.isKeyWindow == true && canvas.window?.firstResponder === canvas
    }

    private func emphasize() {
        let emphasized = emphasized
        for card in cardViews.values { card.emphasize(emphasized) }
    }

    /// Lays the canvas out for `graph`: its size, the frames, the lines, the heading and the cards,
    /// and what VoiceOver reads of them.
    private func place(_ graph: IssueGraphEntry?) {
        let layout = graph?.layout
        let geometry = layout.map(GraphGeometry.init)
        canvas.setFrameSize(geometry?.size ?? .zero)
        for part in [frames, lines, cards] as [NSView] { part.frame = canvas.bounds }
        // The frames, each before those it holds, so a frame inside another is drawn over it.
        let boxes = (layout?.frames ?? []).map { (geometry?.box($0) ?? .zero, $0) }
        while frameViews.count > boxes.count { frameViews.removeLast().removeFromSuperview() }
        while frameViews.count < boxes.count {
            let frame = GraphFrameView()
            frames.addSubview(frame)
            frameViews.append(frame)
        }
        for (view, (box, frame)) in zip(frameViews, boxes) {
            view.frame = box
            let name = graph.flatMap { $0.cards.indices.contains(frame.node) ? $0.cards[frame.node].name : nil } ?? ""
            view.setAccessibilityIdentifier("frame:\(name)")
        }
        if let graph, let geometry {
            lines.show(graph.layout.edges.map { edge in
                (edge.kind, edge.route.map(geometry.point),
                 [edge.from, edge.to].contains { graph.cards.indices.contains($0) && graph.cards[$0].selected })
            }, dims: graph.cards.contains(where: \.selected))
        } else {
            lines.show([], dims: false)
        }
        heading.stringValue = graph?.notRelated ?? ""
        heading.isHidden = layout?.notRelated == nil
        if let row = layout?.notRelated, let geometry { heading.frame = geometry.heading(row) }
        // The cards, each view kept by its kind and id.
        var kept: [CardKey: GraphCardView] = [:]
        var placed: [GraphCardView] = []
        if let graph, let geometry {
            let emphasized = emphasized
            for (node, card) in zip(graph.layout.nodes, graph.cards) {
                let key = CardKey(card)
                let view = cardViews[key] ?? GraphCardView()
                if view.superview == nil { cards.addSubview(view) }
                view.frame = geometry.cell(node.column, node.row)
                view.show(card, compact: compacted, emphasized: emphasized)
                view.clicked = { [unowned self] in click(card) }
                view.opened = { [unowned self] in open(card) }
                kept[key] = view
                placed.append(view)
            }
        }
        for (key, view) in cardViews where kept[key] == nil { view.removeFromSuperview() }
        cardViews = kept
        legend.show(graph?.legend ?? [])
        canvas.spoken = graph.flatMap { graph in geometry.map { spoken(graph, $0, placed) } } ?? []
    }

    /// What VoiceOver reads in the canvas, in the grid's order, top to bottom and left to right: each
    /// card, then the lines that leave it, each said as the card it leaves, its kind as the legend
    /// words it and the card it goes to; the heading before the first card under it.
    private func spoken(_ graph: IssueGraphEntry, _ geometry: GraphGeometry, _ views: [GraphCardView]) -> [Any] {
        let nodes = graph.layout.nodes
        let words = Dictionary(graph.legend.map { ($0.kind.rawValue, $0.text) },
                               uniquingKeysWith: { first, _ in first })
        let order = nodes.indices.filter { views.indices.contains($0) && graph.cards.indices.contains($0) }
            .sorted { (nodes[$0].row, nodes[$0].column) < (nodes[$1].row, nodes[$1].column) }
        var spoken: [Any] = []
        var headed = graph.layout.notRelated == nil
        for index in order {
            if !headed, let row = graph.layout.notRelated, nodes[index].row >= row {
                spoken.append(heading)
                headed = true
            }
            spoken.append(views[index])
            for edge in graph.layout.edges where edge.from == index && graph.cards.indices.contains(edge.to) {
                let said = [graph.cards[index].spoken, words[edge.kind.rawValue] ?? "", graph.cards[edge.to].spoken]
                    .filter { !$0.isEmpty }.joined(separator: ", ")
                guard let box = GraphGeometry.box(edge.route.map(geometry.point), outset: 4) else { continue }
                spoken.append(GraphLineElement(said, box: box, in: canvas))
            }
        }
        return spoken
    }

    // ---- View's Zoom In, Zoom Out and Actual Size ----

    /// The scales View's Zoom In and Zoom Out step through, within the pinch's bounds: each goes to
    /// the next one past the scale shown, which a pinch may have left between two.
    static let steps: [CGFloat] = [0.25, 0.5, 0.75, 1, 1.25, 1.5, 2]

    enum Zoom {
        case zoomIn, zoomOut, actual
    }

    /// The scale `zoom` goes to from `scale`: the next step up or down, or one.
    static func scale(_ zoom: Zoom, from scale: CGFloat) -> CGFloat {
        let near: CGFloat = 0.001
        return switch zoom {
        case .zoomIn: steps.first { $0 > scale + near } ?? scale
        case .zoomOut: steps.last { $0 < scale - near } ?? scale
        case .actual: 1
        }
    }

    /// Zooms the canvas around the middle of what it shows. A card selected that was in sight is
    /// scrolled back into view where the zoom took it out.
    func zoom(_ zoom: Zoom) {
        let to = Self.scale(zoom, from: scroll.magnification)
        guard to != scroll.magnification else { return }
        let clip = scroll.contentView
        let inSight = marked.flatMap { cardViews[$0] }.flatMap { card in
            clip.bounds.intersects(card.frame) ? card : nil
        }
        // Unlike a pinch, this sets no `magnification`, which says when the scale changed.
        scroll.setMagnification(to, centeredAt: NSPoint(x: clip.bounds.midX, y: clip.bounds.midY))
        compact()
        if let inSight { reveal(inSight) }
    }

    /// Whether the canvas is zoomed out so far that the cards show their short id alone.
    private var compacted: Bool { scroll.magnification < Self.compactUnder }

    /// The cards show their short id alone, or all of themselves, as the canvas's scale has it.
    private func compact() {
        let compacted = compacted
        for view in cardViews.values { view.compact(compacted) }
    }
}

/// The scroll view of the canvas, which says when its scale changed.
final class GraphScrollView: NSScrollView {
    var magnified: () -> Void = {}

    override var magnification: CGFloat {
        didSet { magnified() }
    }
}

/// A clip view whose document stands at its top, as a canvas smaller than the view does.
final class FlippedClipView: NSClipView {
    override var isFlipped: Bool { true }
}

/// A layer of the canvas, top to bottom as the grid's rows go: the frames, the cards.
final class GraphCanvas: NSView {
    override var isFlipped: Bool { true }
}

/// The canvas: the frames, the lines over them, the heading and the cards over the lines, each a
/// layer of its own. It takes the focus and the arrow keys, and is the group VoiceOver reads the
/// cards and the lines in.
final class GraphDocument: NSView {
    var moved: (BoardDocument.Way) -> Void = { _ in }
    /// The focus came or went, or the window became the key one or stopped being it.
    var focused: () -> Void = {}
    /// What VoiceOver reads in it, in order: the cards, the lines and the heading.
    var spoken: [Any] = []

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
        let way: BoardDocument.Way? = switch event.specialKey {
        case .upArrow: .up
        case .downArrow: .down
        case .leftArrow: .left
        case .rightArrow: .right
        default: nil
        }
        if let way { moved(way) } else { super.keyDown(with: event) }
    }

    override func isAccessibilityElement() -> Bool {
        true
    }

    override func accessibilityRole() -> NSAccessibility.Role? {
        .group
    }

    override func accessibilityChildren() -> [Any]? {
        spoken
    }
}

/// A line of the graph as VoiceOver reads it: an image named by the card it leaves, its kind and
/// the card it goes to, over the box of its route.
final class GraphLineElement: NSAccessibilityElement {
    private let box: CGRect
    private weak var canvas: NSView?

    init(_ said: String, box: CGRect, in canvas: NSView) {
        self.box = box
        self.canvas = canvas
        super.init()
        setAccessibilityRole(.image)
        setAccessibilityLabel(said)
        setAccessibilityParent(canvas)
    }

    /// Asked on the main thread, as AppKit asks its views.
    override func accessibilityFrame() -> NSRect {
        let (canvas, box) = (canvas, box)
        return MainActor.assumeIsolated {
            guard let canvas, canvas.window != nil else { return .zero }
            return NSAccessibility.screenRect(fromView: canvas, rect: box)
        }
    }
}

/// A parent's frame: a rounded box of the quaternary fill around its cells.
final class GraphFrameView: NSView {
    override var isFlipped: Bool { true }

    override func draw(_: NSRect) {
        NSColor.quaternarySystemFill.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 10, yRadius: 10).fill()
    }
}

/// The lines of the graph, each through the points of its route in the form of its kind; while an
/// issue is selected, those that don't touch its card at a third of their strength.
final class GraphLines: NSView {
    private var routes: [(kind: gd_IssueGraphEdgeKind, points: [CGPoint], strong: Bool)] = []
    private var dims = false

    override var isFlipped: Bool { true }

    override func hitTest(_: NSPoint) -> NSView? { nil }

    func show(_ given: [(gd_IssueGraphEdgeKind, [CGPoint], Bool)], dims: Bool) {
        routes = given.map { (kind: $0.0, points: $0.1, strong: $0.2) }
        self.dims = dims
        needsDisplay = true
    }

    override func draw(_ dirty: NSRect) {
        for route in routes {
            guard let bounds = GraphGeometry.box(route.points, outset: 8), bounds.intersects(dirty) else { continue }
            let color = GraphLineStyle.color(route.kind)
            GraphLineStyle.draw(route.kind, through: route.points,
                                color: dims && !route.strong ? color.withAlphaComponent(0.33) : color)
        }
    }
}

/// A card of the graph, filling its cell. An issue: its title on two lines at most, under it its
/// short id, its workflow state, "Blocked" and how many of its sub-issues are done. A commit: its
/// summary, and under it the start of its sha. A person: their avatar and name, and under them
/// their login. Zoomed out, each shows its short id alone, larger, with an issue's workflow state
/// under it. The issue selected is drawn as the board's card selected. A click and VoiceOver's press
/// run `clicked`, a second click `opened`.
final class GraphCardView: NSView {
    private static let inset: CGFloat = 10
    var clicked: () -> Void = {}
    var opened: () -> Void = {}
    private var emphasized = false
    private let title = NSTextField(wrappingLabelWithString: "")
    private static let avatarSize: CGFloat = 28
    private let avatar = Avatar(size: GraphCardView.avatarSize)
    private let shortId = IssueMarks.idText()
    private let workflow = NSTextField(labelWithString: "")
    private let blocked = Badge(text(GD_TEXT_blocked), tint: .systemOrange)
    private let progress = IssueMarks.progressText()
    private let full = column([], spacing: 4)
    /// The card zoomed out: its short id and its workflow state.
    private let compactId = NSTextField(labelWithString: "")
    private let compactWorkflow = NSTextField(labelWithString: "")
    private let small = column([], spacing: 2)
    private var entry: GraphCardEntry?

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: .zero)
        let byline = row([shortId, workflow, NSView(), blocked, progress], spacing: 6)
        let heading = row([avatar, title], spacing: 8)
        heading.alignment = .centerY
        for part in [heading, byline] { full.addArrangedSubview(part) }
        full.alignment = .leading
        for part in [compactId, compactWorkflow] { small.addArrangedSubview(part) }
        small.alignment = .centerX
        title.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        title.maximumNumberOfLines = 2
        title.lineBreakMode = .byTruncatingTail
        title.cell?.truncatesLastVisibleLine = true
        title.isSelectable = false
        title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        workflow.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        workflow.textColor = .secondaryLabelColor
        workflow.lineBreakMode = .byTruncatingTail
        workflow.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        compactId.font = .monospacedSystemFont(ofSize: 22, weight: .semibold)
        compactId.lineBreakMode = .byTruncatingTail
        compactWorkflow.font = .systemFont(ofSize: 16)
        compactWorkflow.textColor = .secondaryLabelColor
        compactWorkflow.lineBreakMode = .byTruncatingTail
        for part in [full, small] {
            part.translatesAutoresizingMaskIntoConstraints = false
            addSubview(part)
        }
        NSLayoutConstraint.activate([
            full.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            full.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.inset),
            full.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.inset),
            full.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -8),
            byline.widthAnchor.constraint(equalTo: full.widthAnchor),
            heading.widthAnchor.constraint(lessThanOrEqualTo: full.widthAnchor),
            small.centerYAnchor.constraint(equalTo: centerYAnchor),
            small.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: Self.inset),
            small.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -Self.inset),
            small.centerXAnchor.constraint(equalTo: centerXAnchor),
        ])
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

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { opened() } else { clicked() }
    }

    override func isAccessibilitySelected() -> Bool {
        entry?.selected == true
    }

    override func accessibilityPerformPress() -> Bool {
        clicked()
        return true
    }

    func show(_ card: GraphCardEntry, compact: Bool, emphasized: Bool) {
        let name = card.name
        let id = "node:\(name)"
        setAccessibilityIdentifier(id)
        setAccessibilityLabel(card.spoken)
        let person = card.kind == GD_IssueGraphNodeKind_person
        let issue = card.kind == GD_IssueGraphNodeKind_issue
        setAccessibilityValue(issue ? card.state : nil)
        title.stringValue = card.title
        title.maximumNumberOfLines = person ? 1 : 2
        // A person's avatar of their initials beside their name; none where the issues know no name.
        avatar.show(person ? card.initials : nil)
        avatar.text.setAccessibilityIdentifier("\(id).initials")
        title.preferredMaxLayoutWidth = GraphGeometry.cell.width - 2 * Self.inset
            - (avatar.isHidden ? 0 : Self.avatarSize + 8)
        title.setAccessibilityIdentifier("\(id).title")
        shortId.stringValue = card.shortId
        shortId.isHidden = card.shortId.isEmpty
        shortId.font = person ? .systemFont(ofSize: NSFont.smallSystemFontSize)
            : .monospacedSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        shortId.setAccessibilityIdentifier("\(id).shortId")
        workflow.stringValue = card.workflow ?? ""
        workflow.isHidden = card.workflow == nil
        workflow.setAccessibilityIdentifier("\(id).workflow")
        blocked.isHidden = !(issue && card.blocked)
        blocked.text.setAccessibilityIdentifier("\(id).blocked")
        progress.stringValue = card.progress ?? ""
        progress.isHidden = card.progress == nil
        progress.setAccessibilityIdentifier("\(id).progress")
        compactId.stringValue = card.shortId.isEmpty ? card.title : card.shortId
        compactId.setAccessibilityIdentifier("\(id).compact")
        compactWorkflow.stringValue = card.workflow ?? ""
        compactWorkflow.isHidden = card.workflow == nil
        entry = card
        emphasize(emphasized)
        self.compact(compact)
    }

    /// Shows the short id alone, or all of the card.
    func compact(_ compact: Bool) {
        full.isHidden = compact
        small.isHidden = !compact
    }

    /// Draws the selection for a canvas that has the focus in the key window, or not.
    func emphasize(_ given: Bool) {
        emphasized = given
        let style: NSView.BackgroundStyle = entry?.selected == true && given ? .emphasized : .normal
        for field in [title, shortId, workflow, progress, compactId, compactWorkflow] {
            field.cell?.backgroundStyle = style
        }
        needsDisplay = true
    }

    override func draw(_: NSRect) {
        let selected = entry?.selected == true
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
}

/// The legend in the canvas's corner: each kind of line the graph draws, a sample of it beside the
/// core's words, on the popover's material.
final class GraphLegend: NSVisualEffectView {
    private let items = column([], spacing: 4)
    private var shown: [GraphLegendEntry] = []

    init() {
        super.init(frame: .zero)
        material = .popover
        blendingMode = .withinWindow
        state = .active
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.masksToBounds = true
        let edge = GraphLegendEdge()
        edge.pin(to: self)
        items.alignment = .leading
        items.edgeInsets = NSEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)
        items.pin(to: self)
        setAccessibilityIdentifier("issues.graph.legend")
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    func show(_ legend: [GraphLegendEntry]) {
        guard legend != shown else { return }
        shown = legend
        items.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for item in legend {
            let words = NSTextField(labelWithString: item.text)
            words.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            words.setAccessibilityIdentifier("issues.graph.legend.\(GraphLineStyle.name(item.kind))")
            let line = row([GraphLegendSample(item.kind), words], spacing: 6)
            line.alignment = .centerY
            items.addArrangedSubview(line)
        }
    }
}

/// The hairline edge of the legend.
final class GraphLegendEdge: NSView {
    override func hitTest(_: NSPoint) -> NSView? { nil }

    override func draw(_: NSRect) {
        NSColor.separatorColor.setStroke()
        let edge = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 8, yRadius: 8)
        edge.lineWidth = 1
        edge.stroke()
    }
}

/// A line of the legend's kind, 24 points long, as the graph draws it.
final class GraphLegendSample: NSView {
    private let kind: gd_IssueGraphEdgeKind

    init(_ kind: gd_IssueGraphEdgeKind) {
        self.kind = kind
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        width(24)
        height(10)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    override func draw(_: NSRect) {
        let middle = bounds.midY
        GraphLineStyle.draw(kind, through: [CGPoint(x: 1, y: middle), CGPoint(x: bounds.maxX, y: middle)],
                            color: GraphLineStyle.color(kind))
    }
}
