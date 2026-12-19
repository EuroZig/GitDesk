// The graph of the issues (`IssuesModel.graph`; docs/ux/macos-conventions.md, "A graph of issues
// on a canvas"): the cards of the issues, and of the commits and the people they name, in the cells
// the core gives them (docs/adr/0316-the-graph-of-the-issues-is-laid-out-on-a-grid.md), the frames
// of the parents, and the lines routed through the gaps between the cells, on a canvas that scrolls
// both ways and zooms by a pinch. The core names no size: the shell gives a cell, a gap and a track
// their points (`GraphGeometry`). The legend floats in the canvas's trailing bottom corner.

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
    }

    /// What names its view: an issue and a commit by their short ids, a person by their e-mail
    /// address, as their login may be unknown.
    var name: String { kind == GD_IssueGraphNodeKind_person ? id : shortId }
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

    let view = NSView()
    private let scroll = GraphScrollView()
    private let canvas = GraphCanvas()
    private let frames = GraphCanvas()
    private let lines = GraphLines()
    private let heading = NSTextField(labelWithString: "")
    private let cards = GraphCanvas()
    private let legend = GraphLegend()
    private let empty = label(size: NSFont.smallSystemFontSize)
    private var shown: IssueGraphEntry?
    /// A card's view by its kind and id, kept between events.
    private var cardViews: [CardKey: GraphCardView] = [:]
    private struct CardKey: Hashable {
        let kind: UInt32
        let id: String
    }
    private var frameViews: [GraphFrameView] = []

    init() {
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
    /// filter shows no issue.
    func render(_ graph: IssueGraphEntry?, empty said: String?) {
        let nodes = graph?.layout.nodes.count ?? 0
        empty.stringValue = nodes == 0 ? said ?? "" : ""
        empty.isHidden = nodes != 0 || said == nil
        legend.isHidden = nodes == 0
        guard graph != shown else { return }
        shown = graph
        place(graph)
    }

    /// Lays the canvas out for `graph`: its size, the frames, the lines, the heading and the cards.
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
        if let graph, let geometry {
            for (node, card) in zip(graph.layout.nodes, graph.cards) {
                let key = CardKey(kind: card.kind.rawValue, id: card.id)
                let view = cardViews[key] ?? GraphCardView()
                if view.superview == nil { cards.addSubview(view) }
                view.frame = geometry.cell(node.column, node.row)
                view.show(card, compact: compacted)
                kept[key] = view
            }
        }
        for (key, view) in cardViews where kept[key] == nil { view.removeFromSuperview() }
        cardViews = kept
        legend.show(graph?.legend ?? [])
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

/// The canvas: the frames, the lines over them, the heading and the cards over the lines, each a
/// layer of its own, top to bottom as the grid's rows go.
final class GraphCanvas: NSView {
    override var isFlipped: Bool { true }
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
            let xs = route.points.map(\.x)
            let ys = route.points.map(\.y)
            guard let left = xs.min(), let right = xs.max(), let top = ys.min(), let bottom = ys.max() else { continue }
            let bounds = CGRect(x: left, y: top, width: right - left, height: bottom - top).insetBy(dx: -8, dy: -8)
            guard bounds.intersects(dirty) else { continue }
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
/// under it. The issue selected is drawn as the board's card selected.
final class GraphCardView: NSView {
    private static let inset: CGFloat = 10
    private let title = NSTextField(wrappingLabelWithString: "")
    private let avatar = GraphAvatar()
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
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    func show(_ card: GraphCardEntry, compact: Bool) {
        let name = card.name
        let id = "node:\(name)"
        setAccessibilityIdentifier(id)
        let person = card.kind == GD_IssueGraphNodeKind_person
        let issue = card.kind == GD_IssueGraphNodeKind_issue
        title.stringValue = card.title
        title.maximumNumberOfLines = person ? 1 : 2
        title.preferredMaxLayoutWidth = GraphGeometry.cell.width - 2 * Self.inset - (person ? GraphAvatar.size + 8 : 0)
        title.setAccessibilityIdentifier("\(id).title")
        avatar.isHidden = !person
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
        if card.selected != entry?.selected { needsDisplay = true }
        entry = card
        self.compact(compact)
    }

    /// Shows the short id alone, or all of the card.
    func compact(_ compact: Bool) {
        full.isHidden = compact
        small.isHidden = !compact
    }

    override func draw(_: NSRect) {
        let selected = entry?.selected == true
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 8, yRadius: 8)
        (selected ? NSColor.unemphasizedSelectedContentBackgroundColor : .controlBackgroundColor).setFill()
        shape.fill()
        if !selected {
            NSColor.separatorColor.setStroke()
            shape.lineWidth = 1
            shape.stroke()
        }
    }
}

/// A person's avatar on a card of the graph: the system's person in a circle, in the accent tint.
final class GraphAvatar: NSView {
    static let size: CGFloat = 28

    init() {
        super.init(frame: .zero)
        let image = symbol("person.crop.circle.fill", size: Self.size - 4, color: .controlAccentColor)
        let fill = Fill(NSColor.controlAccentColor.withAlphaComponent(0.18), radius: Self.size / 2)
        fill.pin(to: self)
        image.translatesAutoresizingMaskIntoConstraints = false
        addSubview(image)
        translatesAutoresizingMaskIntoConstraints = false
        width(Self.size)
        height(Self.size)
        NSLayoutConstraint.activate([
            image.centerXAnchor.constraint(equalTo: centerXAnchor),
            image.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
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
