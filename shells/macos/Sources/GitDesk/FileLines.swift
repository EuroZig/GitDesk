// The lines of a file of the area Files: one text view of them, a line to a row, which selects
// across lines and copies what it selects as a text view does, with the platform's find bar; beside
// it the gutter of the commits that last changed them, while the blame is shown, and of their
// numbers, the ruler of its scroll view, which stays as the text scrolls sideways.

import AppKit

/// The lines of the file shown: their text in a text view, and their gutter in its ruler.
@MainActor
final class FileLinesView: NSObject {
    let scroll = DiffScrollView()
    let text: FileTextView
    let gutter: FileGutter
    /// How many columns a tab of the lines is wide, as the file says: the lines shown are laid out
    /// anew at another.
    var tabSize = 0 {
        didSet {
            guard tabSize != oldValue else { return }
            text.retab(tabSize)
            fit()
        }
    }

    override init() {
        text = FileTextView()
        gutter = FileGutter(scroll)
        super.init()
        scroll.hold(text, gutter: gutter)
        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(scrolled),
                                               name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        scroll.tiled = { [weak self] in self?.fit() }
        text.widened = { [weak self] in self?.fit() }
    }

    /// The clip view scrolled: the gutter follows the lines.
    @objc private func scrolled() {
        gutter.place()
    }

    /// Shows `lines`, nothing of them selected, their tabs at the tab size; where only their gutter
    /// changed, as the commits of the lines are read after them, what is selected stays.
    func show(_ lines: [FilesScreen.FileLine]) {
        let joined = NSMutableAttributedString()
        let newline = NSAttributedString(string: "\n", attributes: DiffLines.attributes(tabSize: tabSize))
        for (index, line) in lines.enumerated() {
            if index > 0 { joined.append(newline) }
            joined.append(line.text)
        }
        joined.addAttribute(.paragraphStyle, value: DiffLines.paragraph(tabSize: tabSize),
                            range: NSRange(location: 0, length: joined.length))
        text.said = lines.map(\.text.string).joined(separator: "\n") as NSString
        RowTextView.standIns(joined)
        gutter.lines = lines
        if let storage = text.textStorage, storage.isEqual(to: joined) {
            gutter.place()
            return
        }
        text.textStorage?.setAttributedString(joined)
        text.typingAttributes = DiffLines.attributes(tabSize: tabSize)
        text.setSelectedRange(NSRange(location: 0, length: 0))
        text.widest = 0
        fit()
    }

    /// Scrolls to the first line and the leading edge of the text.
    func top() {
        scroll.scrollToStart()
        gutter.place()
    }

    /// Makes the text as tall as its lines and as wide as the widest laid out, at least as large as
    /// its scroll view shows. The text view sizes nothing itself, which would lay out all of it.
    private func fit() {
        let shown = scroll.contentSize
        text.fit(height: max(shown.height, CGFloat(gutter.lines.count) * DiffLines.rowHeight), least: shown.width)
        gutter.place()
    }
}

/// The text of a file's lines: Copy copies what is selected, Select All selects every line, and
/// Edit › Find finds in its find bar, as any text view does.
final class FileTextView: RowTextView {
    /// The lines as the file holds them, where the text draws a stand-in of a character that breaks
    /// a line (`RowTextView.standIns`), each of the same length: Copy copies what they hold.
    var said: NSString = ""

    init() {
        super.init(inset: DiffLines.pad)
        setAccessibilityIdentifier("files.lines")
    }

    override func writeSelection(to pboard: NSPasteboard, types: [NSPasteboard.PasteboardType]) -> Bool {
        // The text is plain: what types the selection is offered as, it is its characters.
        guard said.length == textStorage?.length else { return super.writeSelection(to: pboard, types: types) }
        let selected = selectedRanges.map { said.substring(with: $0.rangeValue) }.joined(separator: "\n")
        pboard.declareTypes([.string], owner: nil)
        return pboard.setString(selected, forType: .string)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }
}

/// The gutter of a file's lines: for each line shown, the commit that last changed it
/// (`BlameCell`) and its number (`NumberCell`), views placed beside its row as the text scrolls,
/// made for the rows in sight alone.
final class FileGutter: RowGutter {
    /// The lines whose gutter it shows.
    var lines: [FilesScreen.FileLine] = [] {
        didSet { shown = nil }
    }

    /// The first line the cells show, how many show, and whether with the commits, while the
    /// lines stay: a scroll that keeps them places the cells alone.
    private var shown: (first: Int, count: Int, blame: Bool)?
    /// Shows the commit of a line's gutter clicked.
    var picked: (String) -> Void = { _ in }
    private var blames: [BlameCell] = []
    private var numbers: [NumberCell] = []
    static let numberWidth: CGFloat = 44
    /// The commits are shown beside the numbers; hidden, the gutter is the numbers alone, and the
    /// lines take the commits' width.
    var blame = true {
        didSet {
            guard blame != oldValue else { return }
            thickness(FileGutter.thickness(blame: blame))
            place()
        }
    }

    override init(_ scroll: NSScrollView) {
        super.init(scroll)
        ruleThickness = FileGutter.thickness(blame: blame)
    }

    private static func thickness(blame: Bool) -> CGFloat {
        (blame ? BlameCell.width : 0) + numberWidth
    }

    @available(*, unavailable)
    required init(coder _: NSCoder) {
        fatalError("not used")
    }

    /// Places a cell of the commit, where the commits are shown, and of the number beside each line in
    /// sight, and hides the rest; a cell shows its line anew only where the cells show other lines.
    func place() {
        guard let text = scrollView?.documentView as? NSTextView else { return }
        let row = DiffLines.rowHeight
        let visible = text.visibleRect
        let first = max(0, Int((visible.minY / row).rounded(.down)))
        let last = min(lines.count, Int((visible.maxY / row).rounded(.up)))
        let count = max(0, last - first)
        while blames.count < count {
            let blame = BlameCell()
            let number = NumberCell()
            addSubview(blame)
            addSubview(number)
            blames.append(blame)
            numbers.append(number)
        }
        let same = shown.map { $0 == (first, count, blame) } ?? false
        shown = (first, count, blame)
        for slot in 0 ..< blames.count {
            let index = first + slot
            let hidden = slot >= count
            blames[slot].isHidden = hidden || !blame
            numbers[slot].isHidden = hidden
            guard !hidden else { continue }
            let line = lines[index]
            let top = convert(NSPoint(x: 0, y: CGFloat(index) * row), from: text).y
            let blameWidth = blame ? BlameCell.width : 0
            numbers[slot].frame = NSRect(x: blameWidth, y: top, width: FileGutter.numberWidth, height: row)
            if blame { blames[slot].frame = NSRect(x: 0, y: top, width: BlameCell.width, height: row) }
            guard !same else { continue }
            if blame { blames[slot].show(line.blame, line: line.number, picked: picked) }
            numbers[slot].show(line.number)
        }
    }
}
