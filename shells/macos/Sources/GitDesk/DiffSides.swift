// A side of a diff: its text view in a scroll view that holds its find bar, laid out a row to a
// line.

import AppKit
import CGitDesk

/// A side of the diff: its text view in a scroll view, with its gutter as the scroll view's ruler,
/// and the lines its text shows.
@MainActor
final class DiffSideView {
    let side: DiffSide
    let scroll = DiffScrollView()
    let text: DiffTextView
    let gutter: DiffGutter
    /// How tall its lines are.
    var height: CGFloat = 0
    /// Its line in each row; in the unified layout the old side has the rows, and in the split
    /// layout a hunk's header is on both sides. Nil where it has no line, or the row could not be
    /// read.
    var lines: [Line?] = []
    /// Where each line of its text starts, as UTF-16 offsets, and after the last where the text
    /// would go on; and what the lines were made of, which says whether they changed.
    var starts: [Int] = [0]
    var made = DiffText()

    init(_ side: DiffSide) {
        self.side = side
        text = DiffTextView(side)
        gutter = DiffGutter(scroll, side: side)
        scroll.hold(text, gutter: gutter)
    }

    /// The length in UTF-16 units of line `index` of its text, its line feed left out.
    func length(ofLine index: Int) -> Int {
        starts[index + 1] - starts[index] - 1
    }

    /// The index of the line of its text that holds the UTF-16 offset `location`.
    func lineIndex(_ location: Int) -> Int {
        var (low, high) = (0, max(0, starts.count - 2))
        while low < high {
            let middle = (low + high + 1) / 2
            if starts[middle] <= location { low = middle } else { high = middle - 1 }
        }
        return low
    }
}

/// The scroll view of a side of a diff, or of the lines of a file of the area Files, which holds
/// the find bar of its text over the text and the gutter, and says when the bar shows, hides or
/// changes its height. The bar hides as a
/// person closes it, by Done or Escape: the focus goes back to the text, which the window would
/// give to the next view in its key view loop.
final class DiffScrollView: NSScrollView {
    var findBarChanged: (() -> Void)?
    /// It laid out its parts again, as its size changed.
    var tiled: (() -> Void)?

    /// Holds `text`, with `gutter` as its ruler and its find bar over both.
    func hold(_ text: RowTextView, gutter: RowGutter) {
        automaticallyAdjustsContentInsets = false
        borderType = .noBorder
        hasVerticalScroller = true
        hasHorizontalScroller = true
        autohidesScrollers = true
        drawsBackground = true
        backgroundColor = .textBackgroundColor
        documentView = text
        verticalRulerView = gutter
        hasVerticalRuler = true
        rulersVisible = true
        findBarPosition = .aboveContent
    }

    /// Scrolls to the first line and the leading edge of the text, which the gutter over the clip
    /// view puts left of the origin.
    func scrollToStart() {
        let far = NSPoint(x: -1e7, y: -1e7)
        contentView.scroll(to: contentView.constrainBoundsRect(NSRect(origin: far, size: contentView.bounds.size))
            .origin)
        reflectScrolledClipView(contentView)
    }

    override func tile() {
        super.tile()
        tiled?()
    }

    override var isFindBarVisible: Bool {
        willSet {
            guard !newValue, isFindBarVisible, !isHidden, let window else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, let text = documentView, !isHidden else { return }
                window.makeFirstResponder(text)
            }
        }
        didSet { findBarChanged?() }
    }

    override func findBarViewDidChangeHeight() {
        super.findBarViewDidChangeHeight()
        findBarChanged?()
    }

    /// How tall its find bar is where it shows, else 0.
    var findBarHeight: CGFloat {
        isFindBarVisible && !isHidden ? findBarView?.frame.height ?? 0 : 0
    }
}

/// Lays out a line of a diff's text as tall as a row, its baseline where the gutter's numbers have
/// theirs.
@MainActor
final class RowLayout: NSObject, @MainActor NSLayoutManagerDelegate {
    static let shared = RowLayout()

    func layoutManager(_: NSLayoutManager, shouldSetLineFragmentRect lineFragmentRect: UnsafeMutablePointer<NSRect>,
                       lineFragmentUsedRect: UnsafeMutablePointer<NSRect>,
                       baselineOffset: UnsafeMutablePointer<CGFloat>,
                       in _: NSTextContainer, forGlyphRange _: NSRange) -> Bool {
        lineFragmentRect.pointee.size.height = DiffLines.rowHeight
        lineFragmentUsedRect.pointee.size.height = DiffLines.rowHeight
        baselineOffset.pointee = DiffLines.baseline
        return true
    }

    /// More of a text is laid out, as it scrolls into view or while the app is idle: its view
    /// widens to the widest line, once this layout is done.
    func layoutManager(_ layoutManager: NSLayoutManager, didCompleteLayoutFor _: NSTextContainer?, atEnd _: Bool) {
        guard let text = layoutManager.firstTextView as? RowTextView else { return }
        DispatchQueue.main.async { [weak text] in
            text?.laidOut()
        }
    }
}

/// A text laid out a row to a line (`RowLayout`), which can be selected and not edited, finds in
/// the find bar of its scroll view, and widens to the widest line laid out. What holds it sets its
/// size: sizing itself would lay all of its lines out.
class RowTextView: NSTextView {
    /// The text it shows, which it holds: a text view made on a container owns none of its text
    /// system.
    private let storage: NSTextStorage

    /// `inset` is the room before the text and as much after it.
    init(inset: CGFloat) {
        let (storage, container) = RowTextView.textSystem()
        self.storage = storage
        super.init(frame: .zero, textContainer: container)
        isEditable = false
        isSelectable = true
        isRichText = false
        importsGraphics = false
        allowsUndo = false
        usesRuler = false
        // The platform's find bar, in its scroll view over the text, which finds as a person types; a
        // text that is not editable offers no Replace.
        usesFindBar = true
        isIncrementalSearchingEnabled = true
        drawsBackground = true
        backgroundColor = .textBackgroundColor
        textContainerInset = NSSize(width: inset, height: 0)
        isHorizontallyResizable = false
        isVerticallyResizable = false
        autoresizingMask = []
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// A new text and its container, laid out a row to a line, as wide and as tall as its lines.
    private static func textSystem() -> (NSTextStorage, NSTextContainer) {
        let storage = NSTextStorage()
        let layout = NSLayoutManager()
        layout.delegate = RowLayout.shared
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: NSSize(width: CGFloat.greatestFiniteMagnitude,
                                                     height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = false
        container.heightTracksTextView = false
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        return (storage, container)
    }

    /// Draws each character of `text` that the text system would break a line at, within a line of
    /// it, as its stand-in, a control picture or a pilcrow of one unit as it is: a line of the text
    /// is a row, where the gutter has it. A CR before the LF that ends a line, or at the end of the
    /// text, stays, as the two are one line end.
    static func standIns(_ text: NSMutableAttributedString) {
        let string = text.mutableString
        let count = string.length
        guard count > 0 else { return }
        var units = [unichar](repeating: 0, count: count)
        string.getCharacters(&units, range: NSRange(location: 0, length: count))
        for (at, unit) in units.enumerated() {
            guard let standIn = standIn(of: unit) else { continue }
            if unit == 0x0D, at + 1 == count || units[at + 1] == 0x0A { continue }
            text.replaceCharacters(in: NSRange(location: at, length: 1),
                                   with: String(utf16CodeUnits: [standIn], count: 1))
        }
    }

    /// What draws a character that breaks a line in a row: VT, FF and CR their control pictures,
    /// NEL and the line separator the symbol for a new line, the paragraph separator a pilcrow.
    private static func standIn(of unit: unichar) -> unichar? {
        switch unit {
        case 0x0B: 0x240B
        case 0x0C: 0x240C
        case 0x0D: 0x240D
        case 0x85, 0x2028: 0x2424
        case 0x2029: 0x00B6
        default: nil
        }
    }

    /// It widened to the widest line laid out: what holds it sizes it again.
    var widened: (() -> Void)?

    /// More of the text was laid out: it widens where a line laid out is wider than it was.
    func laidOut() {
        if widen() { widened?() }
    }

    /// How wide the widest line laid out is.
    var widest: CGFloat = 0

    /// Draws the tabs of its text `tabSize` columns wide: its lines are laid out anew, and it widens
    /// again as they are.
    func retab(_ tabSize: Int) {
        typingAttributes = DiffLines.attributes(tabSize: tabSize)
        guard let textStorage, textStorage.length > 0 else { return }
        textStorage.addAttribute(.paragraphStyle, value: DiffLines.paragraph(tabSize: tabSize),
                                 range: NSRange(location: 0, length: textStorage.length))
        widest = 0
    }

    /// Makes the text `height` tall and as wide as the widest line laid out, at least `least`, as
    /// wide as its scroll view shows.
    func fit(height: CGFloat, least: CGFloat) {
        let size = NSSize(width: max(least, (widest + 2 * textContainerInset.width).rounded(.up)), height: height)
        if frame.size != size { setFrameSize(size) }
    }

    /// The text was laid out further: the widest line laid out is its widest so far; true where it
    /// widened.
    private func widen() -> Bool {
        guard let layoutManager, let textContainer else { return false }
        let width = layoutManager.usedRect(for: textContainer).width
        guard width > widest else { return false }
        widest = width
        return true
    }

    /// The I-beam over the text that shows, not under the gutter that stands over the clip view's
    /// leading edge.
    override func resetCursorRects() {
        guard let scroll = enclosingScrollView, let gutter = scroll.verticalRulerView else {
            return super.resetCursorRects()
        }
        var shown = visibleRect
        let start = scroll.contentView.bounds.minX + gutter.ruleThickness
        if shown.minX < start {
            shown.size.width -= start - shown.minX
            shown.origin.x = start
        }
        if shown.width > 0 { addCursorRect(shown, cursor: .iBeam) }
    }

    /// The text selected is dragged nowhere: it is copied.
    override func dragSelection(with _: NSEvent, offset _: NSSize, slideBack _: Bool) -> Bool {
        false
    }
}

/// The text of a side of a diff. It sends what it selects to its `lines`, and shows what they say
/// the core holds; it hands Copy, Select All and its menu to them, and draws under its text what
/// they draw.
final class DiffTextView: RowTextView {
    weak var lines: DiffLines?
    let side: DiffSide
    /// While the core's selection is shown, or the text is replaced: what is selected then is not
    /// sent.
    var applying = false
    /// While the mouse makes a selection.
    private(set) var tracking = false

    init(_ side: DiffSide) {
        self.side = side
        // The sign of a changed line stands before its text, and as much space after the text.
        super.init(inset: DiffLines.pad + DiffLines.sign)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// What is selected is sent once the selecting ends: a drag of the mouse sends where it let go,
    /// not each step.
    override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool) {
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
        guard !applying, !stillSelecting, let range = ranges.first?.rangeValue else { return }
        lines?.textViewSelected(side, range)
    }

    /// A press selects text as a text view does, but on the row after the last hunk; it gives the
    /// side the focus.
    override func mouseDown(with event: NSEvent) {
        guard let lines else { return super.mouseDown(with: event) }
        if event.modifierFlags.contains(.control) {
            _ = menu(for: event)
            return
        }
        guard lines.selectsText(at: convert(event.locationInWindow, from: nil), side) else {
            window?.makeFirstResponder(self)
            return
        }
        tracking = true
        super.mouseDown(with: event)
        tracking = false
        lines.tracked()
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        lines?.asksTextMenu(convert(event.locationInWindow, from: nil), side)
        return nil
    }

    override func rightMouseDown(with event: NSEvent) {
        _ = menu(for: event)
    }

    // ---- Edit › Copy and Select All, while the side has the focus ----

    override func copy(_: Any?) {
        lines?.copyText()
    }

    override func selectAll(_: Any?) {
        lines?.selectAllText(side)
    }

    /// Copy and Select All while the event offers them; Find is the text view's own, its find
    /// bar's.
    private func validates(_ action: Selector?) -> Bool? {
        switch action {
        case #selector(copy(_:)): lines?.can(GD_ACTION_diff_copy) == true
        case #selector(selectAll(_:)): lines?.can(GD_ACTION_diff_text_selectAll) == true
        default: nil
        }
    }

    override func validateUserInterfaceItem(_ item: NSValidatedUserInterfaceItem) -> Bool {
        validates(item.action) ?? super.validateUserInterfaceItem(item)
    }

    override func validateMenuItem(_ item: NSMenuItem) -> Bool {
        validates(item.action) ?? super.validateMenuItem(item)
    }

    // ---- drawing ----

    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        // A rect outside the text, as the find bar's indicator asks for, intersects it in nothing.
        let shown = rect.intersection(bounds)
        guard !shown.isEmpty else { return }
        lines?.drawLines(side, in: shown, of: self)
    }

    /// Where the character at the UTF-16 offset `location` starts.
    func characterX(_ location: Int) -> CGFloat {
        guard let layoutManager, let textContainer else { return textContainerOrigin.x }
        let glyph = layoutManager.glyphIndexForCharacter(at: location)
        return textContainerOrigin.x + layoutManager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1),
                                                                  in: textContainer).minX
    }

    /// Where the text of the line that starts at the UTF-16 offset `start` and is `length` long
    /// ends.
    func lineEnd(_ start: Int, length: Int) -> CGFloat {
        guard length > 0, let layoutManager, let textContainer else { return textContainerOrigin.x }
        let glyphs = layoutManager.glyphRange(forCharacterRange: NSRange(location: start, length: length),
                                              actualCharacterRange: nil)
        return textContainerOrigin.x + layoutManager.boundingRect(forGlyphRange: glyphs, in: textContainer).maxX
    }
}
