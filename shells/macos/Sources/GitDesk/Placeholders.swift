// A placeholder of a text a person edits, `<#name#>`, drawn as a pill with its name alone
// (docs/ux/macos-conventions.md, "A placeholder in a text";
// docs/adr/0307-a-placeholder-in-a-template-is-written-as-xcode-writes-one.md). The text keeps its
// marks, so what a field reports as typed is the text the core holds, and the core's ranges hold:
// the layout draws each mark as a narrow blank, the pill's margin, and the fill behind the whole.
// A placeholder that names its values, `<#type|feat|fix#>`, keeps them in the text too: the layout
// draws the first `|` as a chevron after the name and the rest as nothing
// (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
// The core names each placeholder; the shell finds none in the text. A placeholder is an
// attribute of the characters it covers, which moves with the text as it is edited until the
// next event names them again.

import AppKit
import CGitDesk

/// A placeholder of a text, as UTF-16 offsets of the text it is drawn in, its name and its values.
struct Pill: Equatable {
    let range: NSRange
    let name: String
    var values: [String] = []

    /// The placeholders the model names in `text`, whose spans count its bytes of UTF-8.
    static func of(_ named: UnsafeBufferPointer<gd_Placeholder>, in text: String) -> [Pill] {
        let bytes = text.utf8
        return named.compactMap { placeholder in
            let (start, end) = (Int(placeholder.span.start), Int(placeholder.span.end))
            guard start <= end, end <= bytes.count else { return nil }
            let from = bytes.index(bytes.startIndex, offsetBy: start)
            let to = bytes.index(bytes.startIndex, offsetBy: end)
            return Pill(range: NSRange(from ..< to, in: text), name: GitDesk.text(placeholder.name),
                        values: GitDesk.list(placeholder.values, placeholder.values_len).map { GitDesk.text($0) })
        }
    }

    /// The attribute of the characters of a placeholder: a `Mark` each, so two placeholders side
    /// by side are two runs.
    static let key = NSAttributedString.Key("GitDeskPlaceholder")

    final class Mark: NSObject {
        let name: String
        let values: [String]

        init(_ name: String, values: [String]) {
            self.name = name
            self.values = values
        }
    }

    /// The placeholders `text` carries as the attribute, in their order.
    static func carried(by text: NSAttributedString) -> [Pill] {
        var out: [Pill] = []
        text.enumerateAttribute(key, in: NSRange(location: 0, length: text.length)) { value, range, _ in
            if let mark = value as? Mark { out.append(Pill(range: range, name: mark.name, values: mark.values)) }
        }
        return out
    }

    /// Marks `pills` in `storage`, and no other characters, where they differ from what it carries.
    /// Returns whether it changed.
    @discardableResult
    static func mark(_ pills: [Pill], in storage: NSTextStorage) -> Bool {
        let fitting = pills.filter { NSMaxRange($0.range) <= storage.length && $0.range.length >= 4 }
        guard carried(by: storage) != fitting else { return false }
        storage.beginEditing()
        storage.removeAttribute(key, range: NSRange(location: 0, length: storage.length))
        for pill in fitting {
            storage.addAttribute(key, value: Mark(pill.name, values: pill.values), range: pill.range)
        }
        storage.endEditing()
        return true
    }

    /// `text` as it is read: each placeholder of it whole in `range` its name.
    static func spoken(_ text: NSAttributedString, in range: NSRange) -> NSAttributedString {
        let out = NSMutableAttributedString(attributedString: text.attributedSubstring(from: range))
        for pill in carried(by: text).reversed() where NSIntersectionRange(pill.range, range) == pill.range {
            out.replaceCharacters(in: NSRange(location: pill.range.location - range.location,
                                              length: pill.range.length), with: pill.name)
        }
        return out
    }
}

/// The layout of a text with pills: each mark, `<#` and `#>`, is a blank of `margin` / 2, and each
/// placeholder's fill is drawn behind its name; the fill of one selected in a text view with the
/// focus is the accent color, whose text view draws the name in the selected text's white. Of a
/// placeholder with values, the `|` before them is a blank as wide as the chevron drawn in it, in
/// the color of the name, and the values are blanks of no width.
final class PillLayout: NSLayoutManager, NSLayoutManagerDelegate {
    nonisolated static let margin: CGFloat = 3
    nonisolated static let radius: CGFloat = 4

    override init() {
        super.init()
        delegate = self
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// What a character of a placeholder is drawn as: a mark, one of its first two or last two; of
    /// one with values, the chevron, its first `|`; or nothing, the rest of its values.
    private enum Part {
        case mark, chevron, hidden
    }

    /// What the character at `index` of `storage` is drawn as, of a placeholder; nil for a character
    /// of a name and of no placeholder.
    private nonisolated static func part(_ storage: NSTextStorage?, _ index: Int) -> Part? {
        guard let storage, index < storage.length else { return nil }
        var run = NSRange()
        guard let mark = storage.attribute(Pill.key, at: index, longestEffectiveRange: &run,
                                           in: NSRange(location: 0, length: storage.length)) as? Pill.Mark
        else { return nil }
        if index < run.location + 2 || index >= NSMaxRange(run) - 2 { return .mark }
        guard !mark.values.isEmpty else { return nil }
        let inside = NSRange(location: run.location + 2, length: run.length - 4)
        let bar = (storage.string as NSString).range(of: "|", range: inside)
        guard bar.location != NSNotFound, index >= bar.location else { return nil }
        return index == bar.location ? .chevron : .hidden
    }

    /// The width of the chevron of a pill in `font`, the room before it with it.
    private nonisolated static func chevronWidth(_ font: NSFont) -> CGFloat {
        ceil(font.pointSize * 0.6) + margin
    }

    func layoutManager(_ manager: NSLayoutManager, shouldGenerateGlyphs glyphs: UnsafePointer<CGGlyph>,
                       properties: UnsafePointer<NSLayoutManager.GlyphProperty>,
                       characterIndexes: UnsafePointer<Int>, font: NSFont, forGlyphRange range: NSRange) -> Int {
        let storage = manager.textStorage
        var changed = Array(UnsafeBufferPointer(start: properties, count: range.length))
        var any = false
        for at in 0 ..< range.length where Self.part(storage, characterIndexes[at]) != nil {
            changed[at] = .controlCharacter
            any = true
        }
        guard any else { return 0 }
        changed.withUnsafeBufferPointer { made in
            manager.setGlyphs(glyphs, properties: made.baseAddress!, characterIndexes: characterIndexes, font: font,
                              forGlyphRange: range)
        }
        return range.length
    }

    func layoutManager(_ manager: NSLayoutManager, shouldUse action: NSLayoutManager.ControlCharacterAction,
                       forControlCharacterAt index: Int) -> NSLayoutManager.ControlCharacterAction {
        Self.part(manager.textStorage, index) != nil ? .whitespace : action
    }

    func layoutManager(_ manager: NSLayoutManager, boundingBoxForControlGlyphAt _: Int, for _: NSTextContainer,
                       proposedLineFragment _: NSRect, glyphPosition position: NSPoint,
                       characterIndex index: Int) -> NSRect {
        let width: CGFloat = switch Self.part(manager.textStorage, index) {
        case .mark: Self.margin / 2
        case .chevron: Self.chevronWidth(Self.font(of: manager.textStorage, at: index))
        case .hidden, nil: 0
        }
        return NSRect(x: position.x, y: 0, width: width, height: 0)
    }

    /// The font of the character at `index` of `storage`.
    private nonisolated static func font(of storage: NSTextStorage?, at index: Int) -> NSFont {
        storage?.attribute(.font, at: index, effectiveRange: nil) as? NSFont
            ?? .systemFont(ofSize: NSFont.systemFontSize)
    }

    override func drawBackground(forGlyphRange glyphs: NSRange, at origin: NSPoint) {
        super.drawBackground(forGlyphRange: glyphs, at: origin)
        guard let storage = textStorage else { return }
        let characters = characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        // TextKit 1 draws on the main thread, as the text view it serves.
        let view = firstTextView
        let (focused, selected) = MainActor.assumeIsolated {
            (view.map { $0.window?.firstResponder === $0 } ?? false, view?.selectedRange())
        }
        for pill in Pill.carried(by: storage) where NSIntersectionRange(pill.range, characters).length > 0 {
            let font = Self.font(of: storage, at: pill.range.location)
            let shown = glyphRange(forCharacterRange: pill.range, actualCharacterRange: nil)
            guard let container = textContainer(forGlyphAt: shown.location, effectiveRange: nil) else { continue }
            let line = lineFragmentRect(forGlyphAt: shown.location, effectiveRange: nil)
            let baseline = line.minY + location(forGlyphAt: shown.location).y
            var box = boundingRect(forGlyphRange: shown, in: container)
            box.origin.y = baseline - ceil(font.ascender) - 1
            box.size.height = ceil(font.ascender - font.descender) + 2
            let path = NSBezierPath(roundedRect: box.offsetBy(dx: origin.x, dy: origin.y),
                                    xRadius: Self.radius, yRadius: Self.radius)
            let chosen = focused && selected == pill.range
            (chosen ? NSColor.controlAccentColor : NSColor.secondarySystemFill).setFill()
            path.fill()
            guard !pill.values.isEmpty else { continue }
            let bar = (storage.string as NSString).range(of: "|", range: pill.range)
            guard bar.location != NSNotFound else { continue }
            let color = chosen ? NSColor.alternateSelectedControlTextColor
                : storage.attribute(.foregroundColor, at: pill.range.location, effectiveRange: nil) as? NSColor
                ?? .labelColor
            let glyph = glyphIndexForCharacter(at: bar.location)
            let at = NSPoint(x: line.minX + location(forGlyphAt: glyph).x + origin.x, y: baseline + origin.y)
            Self.drawChevron(at: at, in: font, color: color)
        }
    }

    /// The chevron of a pill with values, `chevron.down` in `color`, in the room of `chevronWidth`
    /// after `point` on its baseline, centred on the font's x-height.
    private static func drawChevron(at point: NSPoint, in font: NSFont, color: NSColor) {
        let size = ceil(font.pointSize * 0.6)
        let configuration = NSImage.SymbolConfiguration(pointSize: size, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        guard let image = NSImage(systemSymbolName: "chevron.down", accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration) else { return }
        let height = size * image.size.height / max(image.size.width, 1)
        let box = NSRect(x: point.x + margin, y: point.y - font.xHeight / 2 - height / 2, width: size, height: height)
        image.draw(in: box, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }
}

/// A text view whose text may hold pills, laid out by a `PillLayout`: a caret or a selection that
/// reaches into a pill takes it whole, Delete after a pill and forward Delete before it remove it
/// whole, and what is typed takes no pill's attribute. VoiceOver reads each pill as its name.
class PillTextView: NSTextView {
    /// A text view of TextKit 1, on a `PillLayout`, with a container that tracks its width.
    static func made() -> PillTextView {
        let storage = NSTextStorage()
        let layout = PillLayout()
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        layout.addTextContainer(container)
        return PillTextView(frame: .zero, textContainer: container)
    }

    /// A field editor, as a window's own is: one line that scrolls sideways, with the text field's
    /// padding.
    static func madeFieldEditor() -> PillTextView {
        let editor = made()
        editor.isFieldEditor = true
        editor.isRichText = false
        editor.allowsUndo = true
        editor.isHorizontallyResizable = true
        editor.isVerticallyResizable = true
        editor.textContainer?.widthTracksTextView = false
        editor.textContainer?.size = NSSize(width: 40000, height: 10_000_000)
        editor.textContainer?.lineFragmentPadding = 2
        return editor
    }

    /// The selection's look of the text view, while no pill alone is selected.
    private lazy var ownSelectedLook = selectedTextAttributes

    /// The pills the text holds, in their order.
    var pills: [Pill] {
        textStorage.map(Pill.carried) ?? []
    }

    /// Draws `pills` in the text, which they were named in.
    func show(_ pills: [Pill]) {
        guard let storage = textStorage, Pill.mark(pills, in: storage) else { return }
        let all = NSRange(location: 0, length: storage.length)
        layoutManager?.invalidateGlyphs(forCharacterRange: all, changeInLength: 0, actualCharacterRange: nil)
        layoutManager?.invalidateLayout(forCharacterRange: all, actualCharacterRange: nil)
        showSelection()
    }

    /// Selects `pill`, which the text holds.
    func select(_ pill: Pill) {
        setSelectedRange(pill.range)
        scrollRangeToVisible(pill.range)
    }

    /// What the text does when a pill alone becomes selected in it while it has the focus, by a
    /// click, an arrow or Tab: the pill's place among its pills.
    var pillSelected: (Int) -> Void = { _ in }
    /// What the text does each time its selection settles while it has the focus: the place among
    /// its pills of the one selected alone, or nil for any other selection, a caret or text typed.
    var selectionSettled: (Int?) -> Void = { _ in }
    /// The range of the pill last reported selected, while it stays so.
    private var reported: NSRange?

    /// Reports the selection as it settles, and the pill selected alone, where one newly is.
    private func reportSelectedPill() {
        let range = selectedRange()
        guard window?.firstResponder === self else {
            reported = nil
            return
        }
        let selected = pills.firstIndex(where: { $0.range == range })
        selectionSettled(selected)
        guard let place = selected else {
            reported = nil
            return
        }
        guard reported != range else { return }
        reported = range
        pillSelected(place)
    }

    override func didChangeText() {
        reported = nil
        super.didChangeText()
    }

    /// A selection that reaches into a pill takes it whole.
    override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool) {
        let pills = self.pills
        let whole = pills.isEmpty ? ranges : ranges.map { value -> NSValue in
            var range = value.rangeValue
            for pill in pills {
                let inside = range.location > pill.range.location && range.location < NSMaxRange(pill.range)
                let endInside = NSMaxRange(range) > pill.range.location && NSMaxRange(range) < NSMaxRange(pill.range)
                guard inside || endInside else { continue }
                range = NSUnionRange(range, pill.range)
            }
            return NSValue(range: range)
        }
        super.setSelectedRanges(whole, affinity: affinity, stillSelecting: stillSelecting)
        if typingAttributes[Pill.key] != nil { typingAttributes[Pill.key] = nil }
        showSelection()
        if !stillSelecting { reportSelectedPill() }
    }

    override func deleteBackward(_ sender: Any?) {
        let caret = selectedRange()
        if caret.length == 0, let pill = pills.first(where: { NSMaxRange($0.range) == caret.location }) {
            setSelectedRange(pill.range)
        }
        super.deleteBackward(sender)
    }

    override func deleteForward(_ sender: Any?) {
        let caret = selectedRange()
        if caret.length == 0, let pill = pills.first(where: { $0.range.location == caret.location }) {
            setSelectedRange(pill.range)
        }
        super.deleteForward(sender)
    }

    override func becomeFirstResponder() -> Bool {
        defer { showSelection() }
        return super.becomeFirstResponder()
    }

    override func resignFirstResponder() -> Bool {
        defer {
            reported = nil
            showSelection()
        }
        return super.resignFirstResponder()
    }

    /// A pill selected alone in the text with the focus has its name in white on the accent color
    /// its layout fills it with; any other selection the text view's own look.
    private func showSelection() {
        let own = ownSelectedLook
        let chosen = window?.firstResponder === self && pills.contains { $0.range == selectedRange() }
        selectedTextAttributes = chosen
            ? [.foregroundColor: NSColor.alternateSelectedControlTextColor, .backgroundColor: NSColor.clear] : own
        if let storage = textStorage {
            layoutManager?.invalidateDisplay(forCharacterRange: NSRange(location: 0, length: storage.length))
        }
    }

    // ---- VoiceOver reads a pill as its name ----

    override func accessibilityString(for range: NSRange) -> String? {
        guard let storage = textStorage, NSMaxRange(range) <= storage.length else {
            return super.accessibilityString(for: range)
        }
        return Pill.spoken(storage, in: range).string
    }

    override func accessibilityAttributedString(for range: NSRange) -> NSAttributedString? {
        guard let storage = textStorage, NSMaxRange(range) <= storage.length, !pills.isEmpty else {
            return super.accessibilityAttributedString(for: range)
        }
        return Pill.spoken(storage, in: range)
    }

    override func accessibilitySelectedText() -> String? {
        accessibilityString(for: selectedRange())
    }
}

/// The cell of a text field with pills: it edits in a `PillTextView` of its own, given the pills,
/// and draws them while it is not edited, as its field editor lays them out.
final class PillFieldCell: NSTextFieldCell {
    /// The pills of the text the cell holds.
    var pills: [Pill] = [] {
        didSet { if pills != oldValue { controlView?.needsDisplay = true } }
    }

    /// What the field does when a pill alone becomes selected in its editor (`PillTextView`).
    var pillSelected: (Int) -> Void = { _ in }

    private lazy var editor: PillTextView = {
        let editor = PillTextView.madeFieldEditor()
        editor.pillSelected = { [weak self] place in self?.pillSelected(place) }
        return editor
    }()

    override func fieldEditor(for _: NSView) -> NSTextView? {
        editor
    }

    override func edit(withFrame rect: NSRect, in view: NSView, editor text: NSText, delegate: Any?,
                       event: NSEvent?) {
        super.edit(withFrame: rect, in: view, editor: text, delegate: delegate, event: event)
        (text as? PillTextView)?.show(pills)
    }

    override func select(withFrame rect: NSRect, in view: NSView, editor text: NSText, delegate: Any?,
                         start: Int, length: Int) {
        super.select(withFrame: rect, in: view, editor: text, delegate: delegate, start: start, length: length)
        (text as? PillTextView)?.show(pills)
    }

    /// The pills as the editor moved them with what was typed, until an event names them again.
    override func endEditing(_ text: NSText) {
        let moved = (text as? PillTextView)?.pills
        super.endEditing(text)
        if let moved { pills = moved }
    }

    override func drawInterior(withFrame frame: NSRect, in view: NSView) {
        let editing = (view as? NSControl)?.currentEditor() != nil
        guard !pills.isEmpty, !editing else { return super.drawInterior(withFrame: frame, in: view) }
        let place = drawingRect(forBounds: frame)
        let storage = NSTextStorage(attributedString: attributedStringValue)
        let layout = PillLayout()
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: NSSize(width: 40000, height: place.height))
        container.lineFragmentPadding = 2
        layout.addTextContainer(container)
        Pill.mark(pills, in: storage)
        let glyphs = layout.glyphRange(for: container)
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: place).addClip()
        layout.drawBackground(forGlyphRange: glyphs, at: place.origin)
        layout.drawGlyphs(forGlyphRange: glyphs, at: place.origin)
        NSGraphicsContext.restoreGraphicsState()
    }
}

/// A text field whose cell is a `PillFieldCell`.
final class PillField: NSTextField {
    override class var cellClass: AnyClass? {
        get { PillFieldCell.self }
        set {}
    }

    var pillCell: PillFieldCell? {
        cell as? PillFieldCell
    }
}
