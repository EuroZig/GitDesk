// A row of the history's list of commits, and the badge of a tag it and the details show.

import AppKit
import CGitDesk

/// The name of a tag on a tinted capsule. Its identifier is that of its text.
final class TagBadge: Badge {
    init(_ name: String, identifier: String) {
        super.init(name, tint: .systemBlue, symbolName: "tag.fill")
        text.setAccessibilityIdentifier(identifier)
    }
}

/// The tags of a commit, a badge each, in a row: in a row of the history, of the reflog and in a
/// commit's details.
@MainActor
final class TagRow {
    let view = row([], spacing: 4)

    /// Shows a badge for each of `names`, whose text has the identifier `kind`, a colon and the
    /// tag's name.
    func show(_ names: [String], kind: String) {
        view.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for name in names {
            view.addArrangedSubview(TagBadge(name, identifier: "\(kind):\(name)"))
        }
    }

    /// Draws the badges as on an emphasized selection, or not.
    func emphasize(_ emphasized: Bool) {
        for case let badge as Badge in view.arrangedSubviews { badge.emphasize(emphasized) }
    }
}

/// A commit's row of the graph of the history, as the core lays it out: the lines of its upper half
/// from the top edge to the middle, those of its lower half from the middle to the bottom edge,
/// each from one lane to another, and the commit's dot in its lane, a merge's hollow. The core
/// numbers the colours; the row draws each in a system colour of its own. It says nothing to
/// accessibility: the list and the details say what it shows.
final class GraphView: NSView {
    /// The width of a lane, and the most lanes drawn: a wider graph is cut at the right.
    static let lane: CGFloat = 14
    static let mostLanes = 12
    private static let colors: [NSColor] = [.systemBlue, .systemOrange, .systemGreen, .systemPurple,
                                            .systemPink, .systemTeal, .systemIndigo, .systemBrown]
    private struct Line { let from: CGFloat, to: CGFloat, color: Int }
    private var above: [Line] = []
    private var below: [Line] = []
    private var dot: (lane: CGFloat, color: Int)?
    private var merge = false
    /// On a row selected in the key window, as the row's text is, the graph is drawn in the colour
    /// of text on the selection, which no lane's colour vanishes into.
    var emphasized = false {
        didSet { if emphasized != oldValue { needsDisplay = true } }
    }

    /// The width of a graph of `lanes` lanes, 0 for none.
    static func width(lanes: Int) -> CGFloat {
        lanes == 0 ? 0 : CGFloat(min(lanes, mostLanes)) * lane + 4
    }

    override var isFlipped: Bool { true }

    /// Shows the row `row`, copied out of the event, or none.
    func show(_ row: gd_GraphRow?, merge: Bool) {
        func lines(_ items: UnsafePointer<gd_GraphLine>?, _ count: Int) -> [Line] {
            list(items, count).map { Line(from: CGFloat($0.from), to: CGFloat($0.to), color: Int($0.color)) }
        }
        above = row.map { lines($0.above, Int($0.above_len)) } ?? []
        below = row.map { lines($0.below, Int($0.below_len)) } ?? []
        dot = row.map { (CGFloat($0.lane), Int($0.color)) }
        self.merge = merge
        needsDisplay = true
    }

    override func draw(_: NSRect) {
        let middle = bounds.midY
        func x(_ lane: CGFloat) -> CGFloat { 2 + (lane + 0.5) * GraphView.lane }
        let emphasized = emphasized
        func color(_ index: Int) -> NSColor {
            emphasized ? .alternateSelectedControlTextColor : GraphView.colors[index % GraphView.colors.count]
        }
        func stroke(_ line: Line, from top: CGFloat, to bottom: CGFloat) {
            let path = NSBezierPath()
            path.lineWidth = 2
            path.lineCapStyle = .round
            path.move(to: NSPoint(x: x(line.from), y: top))
            if line.from == line.to {
                path.line(to: NSPoint(x: x(line.to), y: bottom))
            } else {
                // A line that changes lanes bends over the half row.
                let half = (bottom - top) / 2
                path.curve(to: NSPoint(x: x(line.to), y: bottom),
                           controlPoint1: NSPoint(x: x(line.from), y: top + half),
                           controlPoint2: NSPoint(x: x(line.to), y: bottom - half))
            }
            color(line.color).setStroke()
            path.stroke()
        }
        for line in above { stroke(line, from: 0, to: middle) }
        for line in below { stroke(line, from: middle, to: bounds.height) }
        guard let dot else { return }
        let radius: CGFloat = 4.5
        let circle = NSBezierPath(ovalIn: NSRect(x: x(dot.lane) - radius, y: middle - radius,
                                                 width: radius * 2, height: radius * 2))
        circle.lineWidth = 2
        // A merge's dot is hollow: filled with what is behind the row, the selection on one selected.
        (merge ? (emphasized ? NSColor.selectedContentBackgroundColor : .textBackgroundColor) : color(dot.color))
            .setFill()
        circle.fill()
        color(dot.color).setStroke()
        circle.stroke()
    }
}

/// A row of the history: the graph beside it where the core draws one, the initials of its author,
/// the summary of a commit and its tags over its byline, the mark of a merge, and an arrow while
/// the core marks it as not pushed, each mark with the core's words as its help and its
/// accessibility label.
final class CommitCell: NSTableCellView {
    static let id = NSUserInterfaceItemIdentifier("commit")
    private let graph = GraphView()
    private var graphWidth: NSLayoutConstraint!
    private let avatar = Avatar(size: 24)
    private let summary = NSTextField(labelWithString: "")
    private let byline = NSTextField(labelWithString: "")
    private let tags = TagRow()
    private let merge = symbol("arrow.triangle.merge", size: 12)
    private let unpushed = symbol("arrow.up.circle", size: 13)

    init() {
        super.init(frame: .zero)
        identifier = CommitCell.id
        merge.toolTip = text(GD_TEXT_merge_commit_help)
        merge.setAccessibilityLabel(text(GD_TEXT_merge_commit_help))
        unpushed.toolTip = text(GD_TEXT_unpushed_commit_help)
        unpushed.setAccessibilityLabel(text(GD_TEXT_unpushed_commit_help))
        for text in [summary, byline] {
            text.lineBreakMode = .byTruncatingTail
            text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        summary.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        byline.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        byline.textColor = .secondaryLabelColor
        // The tags follow the summary, so the byline under them keeps the width of the row.
        tags.view.keepsWidth()
        let lines = twoLines(row([summary, tags.view], spacing: 6), byline)
        // The marks take room only while they show, so a summary is cut no sooner than it must.
        let marks = row([merge, unpushed], spacing: 6)
        marks.setHuggingPriority(.required, for: .horizontal)
        let stack = row([avatar, lines, marks], spacing: 6)
        // The lines take the width the others leave, however short their text.
        stack.distribution = .fill
        stack.setCustomSpacing(10, after: avatar)
        // A commit without initials keeps their place, so the summaries line up.
        stack.detachesHiddenViews = false
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
        // The graph takes the row's whole height, so its lines meet those of the rows around it.
        graph.translatesAutoresizingMaskIntoConstraints = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(graph)
        addSubview(stack)
        graphWidth = graph.widthAnchor.constraint(equalToConstant: 0)
        NSLayoutConstraint.activate([
            graph.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            graph.topAnchor.constraint(equalTo: topAnchor),
            graph.bottomAnchor.constraint(equalTo: bottomAnchor),
            graphWidth,
            stack.leadingAnchor.constraint(equalTo: graph.trailingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// The row's labels and marks turn white on the background of a selection that has the focus;
    /// so do the initials and the tags, which have colours of their own.
    override var backgroundStyle: NSView.BackgroundStyle {
        didSet { emphasize() }
    }

    private func emphasize() {
        let emphasized = backgroundStyle == .emphasized
        avatar.emphasize(emphasized)
        graph.emphasized = emphasized
        tags.emphasize(emphasized)
    }

    /// Shows `commit`, beside a graph of `lanes` lanes, 0 for none; a commit that could not be read
    /// is blank until the next event.
    func show(_ commit: gd_CommitInfo?, lanes: Int = 0) {
        let sha = text(commit?.sha)
        graphWidth.constant = GraphView.width(lanes: lanes)
        graph.isHidden = lanes == 0
        graph.show(commit.flatMap { optional($0.has_graph, $0.graph) }, merge: commit?.merge == 1)
        graph.setAccessibilityIdentifier("graph:\(sha)")
        summary.stringValue = text(commit?.summary)
        summary.setAccessibilityIdentifier("commit:\(sha)")
        let said = commit.flatMap { optional($0.has_byline, $0.byline) }
        byline.stringValue = said ?? ""
        byline.isHidden = said == nil
        byline.setAccessibilityIdentifier("byline:\(sha)")
        avatar.show(commit.flatMap { optional($0.has_initials, $0.initials) })
        avatar.text.setAccessibilityIdentifier("initials:\(sha)")
        tags.show(texts(commit?.tags, commit?.tags_len ?? 0), kind: "tag")
        emphasize()
        merge.isHidden = commit?.merge != 1
        merge.setAccessibilityIdentifier("merge:\(sha)")
        unpushed.isHidden = commit?.unpushed != 1
        unpushed.setAccessibilityIdentifier("unpushed:\(sha)")
    }
}
