// The list under the caret of a field that completes the word being typed: an issue after `#`, a
// commit after `c:`, a changed file after `\`, and in an issue's text a person after `@`, as the
// core lists them in the `completion` of the view's model: the commit form's summary and
// description, an issue's description and comment, and New Issue's description
// (docs/ux/macos-conventions.md, "A word completed as it is typed"). In the commit form it lists
// the values of the placeholder selected, under its pill, and a value picked is the core's to put
// in its place (docs/adr/0315-a-placeholder-names-the-values-it-takes.md). The field Co-Authors of
// the commit form lists the people the core offers under what is typed in it, a row picked a
// co-author (`CoAuthorsField`, docs/ux/macos-conventions.md, "The co-authors of a commit").

import AppKit
import CGitDesk

/// A field of several lines that completes a word: a plain text, `FormTextView`, or a rich one,
/// `RichTextEditor`, which says what it holds before its caret as the core takes it.
@MainActor
protocol TextOfLines: AnyObject {
    var textView: NSTextView { get }
    var commands: (Selector, Bool) -> Bool { get set }
    var ended: () -> Void { get set }
    var typed: () -> Void { get set }
    func beforeCaret() -> String
}

extension FormTextView: TextOfLines {
    var textView: NSTextView { text }

    /// The whole text before the caret.
    func beforeCaret() -> String {
        GitDesk.beforeCaret(of: text)
    }
}

/// The whole text of `editor` before its caret.
@MainActor
func beforeCaret(of editor: NSTextView) -> String {
    let string = editor.string as NSString
    return string.substring(to: min(editor.selectedRange().location, string.length))
}

extension RichTextEditor: TextOfLines {
    /// The text, or the cell of a table of it that has the focus.
    var textView: NSTextView { focusedCell ?? text }
}

/// The fields of a view's form that complete a word, by one `CompletionList`: each keystroke in one
/// sends what it holds before its caret with `complete`, the list takes the keys it moves by before
/// the field's own, a list the person closes, or one the field leaves, sends `close`, and `show`
/// draws the model's `completion` under the caret of its field while that field is typed into. A
/// row of a value picked sends `fill` with its place. `showHelp` says the prefixes the fields take,
/// in the model's `completionHelp`: its legend on each line of help, the sentence as the line's
/// tooltip and as the help VoiceOver reads of the line and of each field.
@MainActor
final class CompletingFields {
    private let list = CompletionList()
    private let core: Core
    private let complete: SendWith<gd_CompletionAt>
    private let close: Send
    /// The text editor of each field while it is typed into.
    private var editors: [(field: gd_CompletionField, editor: () -> NSTextView?)] = []
    /// The views of the fields, which take the help for VoiceOver, and the lines of help by them.
    private var fields: [NSView] = []
    private var helpLines: [KeyLegend] = []

    init(core: Core, complete: @escaping SendWith<gd_CompletionAt>, close: @escaping Send,
         fill: SendWith<gd_ValuePick>? = nil) {
        self.core = core
        self.complete = complete
        self.close = close
        list.dismissed = { core.send(close) }
        if let fill { list.picked = { row in core.send(gd_ValuePick(row: UInt32(row)), fill) } }
    }

    /// `input` completes as `field`. Attached once its own `commands` and `ended` are set, which
    /// it keeps: a command the list doesn't take is the field's, as is every one while no list shows.
    func attach(_ input: FormField, as field: gd_CompletionField) {
        let own = input.commands
        (input.typed, input.ended) = attach(field, input.field, ended: input.ended,
                                            editor: { [weak input] in input?.field.currentEditor() as? NSTextView },
                                            before: { beforeCaret(of: $0) })
        input.commands = { [weak self] selector in self?.list.command(selector) == true || own(selector) }
    }

    /// `input` completes as `field`, as a `FormField` does; a command with ⌘ held, such as the
    /// ⌘Return that saves an issue's description, stays the field's while the list shows.
    func attach(_ input: some TextOfLines, as field: gd_CompletionField) {
        let own = input.commands
        (input.typed, input.ended) = attach(field, input.textView, ended: input.ended,
                                            editor: { [weak input] in input?.textView },
                                            before: { [weak input] _ in input?.beforeCaret() })
        input.commands = { [weak self] selector, command in
            !command && self?.list.command(selector) == true || own(selector, command)
        }
    }

    /// Keeps `editor`, the text editor of the field `view` while it is typed into, and `view`,
    /// which takes the help, and returns what the field does as it is typed into, which sends
    /// `before`, what it holds before the caret of its editor, and as it is left, which closes the
    /// list before it does what it did, `ended`.
    private func attach(_ field: gd_CompletionField, _ view: NSView, ended: @escaping () -> Void,
                        editor: @escaping () -> NSTextView?,
                        before: @escaping (NSTextView) -> String?) -> (typed: () -> Void, ended: () -> Void) {
        editors.append((field, editor))
        fields.append(view)
        let typed = { [weak self] in
            guard let self, let editor = self.editor(of: field), let text = before(editor) else { return }
            core.send(complete) { lend in
                gd_CompletionAt(completionField: field, beforeCaret: lend(text))
            }
        }
        return (typed, { [weak self] in
            self?.left()
            ended()
        })
    }

    /// Closes the list the field shows, not the core's: before the shell moves the focus to what
    /// the core selected, whose list `show` draws next.
    func hide() {
        list.close()
    }

    /// The field that showed the list was left: the list closes, and the core's with it, so it
    /// shows again only once the field is typed into or a placeholder is selected.
    private func left() {
        guard list.isShown else { return list.close() }
        list.close()
        core.send(close)
    }

    /// A line of help by the fields, which takes the room its row leaves it, its entries at its
    /// `trailing` end or at its leading one; `showHelp` fills it.
    func helpLine(identifier: String, trailing: Bool) -> KeyLegend {
        let line = KeyLegend(identifier: identifier, trailing: trailing)
        helpLines.append(line)
        return line
    }

    /// The prefixes the fields take, as `help` words them.
    func showHelp(_ help: gd_CompletionHelp) {
        let legend = GitDesk.list(help.legend, help.legend_len).map {
            KeyLegend.Entry(key: text($0.prefix), word: text($0.word))
        }
        let sentence = text(help.sentence)
        for line in helpLines { line.show(legend, saying: sentence) }
        for field in fields where field.accessibilityHelp() != sentence { field.setAccessibilityHelp(sentence) }
    }

    /// The list of `completion` under the caret of its field, while that field is typed into; none
    /// otherwise.
    func show(_ completion: gd_Completion?) {
        guard let completion, let editor = editor(of: completion.completionField) else { return list.close() }
        let rows = GitDesk.list(completion.items, completion.items_len).map {
            CompletionList.Row(kind: $0.kind, insert: text($0.insert), detail: text($0.detail), spoken: text($0.spoken),
                               spaced: $0.spaced != 0, code: $0.code != 0)
        }
        list.show(Array(rows), word: text(completion.word), spoken: text(completion.spoken), in: editor)
    }

    /// The text editor of `field` while it has the focus.
    private func editor(of field: gd_CompletionField) -> NSTextView? {
        guard let editor = editors.first(where: { $0.field == field })?.editor(),
              editor.window?.firstResponder === editor else { return nil }
        return editor
    }
}

/// A borderless child window of the form's window that never becomes key, so the field keeps the
/// focus: ↓ and ↑ move its selection, Return and Tab insert the row selected, a click the row
/// clicked, and Escape closes it, as Xcode's completion list does. A list of a placeholder's values
/// leaves Tab to the field, which selects the next placeholder, and hands the value picked to
/// `picked`, as does a list that `picks`, of the people the field Co-Authors offers. VoiceOver is
/// told the values as their list opens and the row selected as it moves, as the focus stays in the
/// field.
@MainActor
final class CompletionList: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    /// A row: the symbol of its kind, what it inserts and its title or summary, whether a space
    /// follows what it inserts, and whether that is code, which a rich text editor sets as a code
    /// span.
    struct Row: Equatable {
        let kind: gd_CompletionKind
        let insert: String
        let detail: String
        /// What VoiceOver says of the row as it is selected, worded by the core.
        let spoken: String
        let spaced: Bool
        let code: Bool
    }

    private let panel: Panel
    private let table = NSTableView()
    private let scroll = NSScrollView()
    /// The rows the table draws: the table takes each change at once, as it asks for the view of a
    /// row it counted in a later pass of layout, after a close or a shorter list too.
    private var rows: [Row] = [] {
        didSet { if rows != oldValue { table.reloadData() } }
    }

    /// The word the rows replace, its trigger with it, which ends at the caret of `editor`.
    private var word = ""
    private weak var editor: NSTextView?
    /// Whether the list watches the caret of `editor`, while it shows, and the length of its text
    /// and its selection then.
    private var watching = false
    private var shownLength = 0
    private var shownSelection = NSRange()
    /// The list was closed by Escape, or by a caret moved without typing.
    var dismissed: () -> Void = {}
    /// A row of a value, or of a list that `picks`, was picked, by its place.
    var picked: (Int) -> Void = { _ in }
    /// The rows are picked, not inserted: what a pick does is the core's, as a co-author picked in
    /// the field Co-Authors.
    var picks = false
    /// What the list told VoiceOver last, which the UI script reads.
    private(set) static var announced = ""

    var isShown: Bool {
        panel.isVisible
    }

    /// The rows are a placeholder's values.
    private var ofValues: Bool {
        rows.first?.kind == GD_CompletionKind_value
    }

    static let width: CGFloat = 360
    static let rowHeight: CGFloat = 22
    static let mostRows = 8

    override init() {
        panel = Panel(contentRect: NSRect(x: 0, y: 0, width: CompletionList.width, height: 40),
                      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        super.init()
        panel.hasShadow = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        // Over the window, as a menu is.
        panel.level = .popUpMenu
        let material = NSVisualEffectView()
        material.material = .menu
        material.state = .active
        material.wantsLayer = true
        material.layer?.cornerRadius = 6
        material.layer?.masksToBounds = true
        panel.contentView = material
        table.addTableColumn(NSTableColumn(identifier: NSUserInterfaceItemIdentifier("completion")))
        table.headerView = nil
        table.rowHeight = CompletionList.rowHeight
        table.style = .plain
        table.backgroundColor = .clear
        table.intercellSpacing = NSSize(width: 0, height: 0)
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.action = #selector(clicked)
        table.refusesFirstResponder = true
        table.setAccessibilityIdentifier("completion.list")
        scroll.documentView = table
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        material.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: material.leadingAnchor, constant: 4),
            scroll.trailingAnchor.constraint(equalTo: material.trailingAnchor, constant: -4),
            scroll.topAnchor.constraint(equalTo: material.topAnchor, constant: 4),
            scroll.bottomAnchor.constraint(equalTo: material.bottomAnchor, constant: -4),
        ])
    }

    /// A panel that never takes the keyboard from the field.
    final class Panel: NSPanel {
        override var canBecomeKey: Bool { false }
        override var canBecomeMain: Bool { false }
    }

    /// Shows `rows` under `word`, which ends at the caret of `editor`, the first one selected where
    /// they changed; closes the list where there are none. VoiceOver says `spoken` as the list
    /// opens, where it isn't empty: the core's sentence of a placeholder's values.
    func show(_ rows: [Row], word: String, spoken: String = "", in editor: NSTextView) {
        guard !rows.isEmpty, let window = editor.window else { return close() }
        let changed = rows != self.rows || !panel.isVisible
        let opened = !panel.isVisible || rows.first?.kind != self.rows.first?.kind
        self.rows = rows
        self.word = word
        if self.editor !== editor || !watching { watch(editor) }
        self.editor = editor
        shownLength = (editor.string as NSString).length
        shownSelection = editor.selectedRange()
        if changed {
            table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
            table.scrollRowToVisible(0)
        }
        let height = CGFloat(min(rows.count, CompletionList.mostRows)) * CompletionList.rowHeight + 8
        let caret = editor.selectedRange().location
        let start = max(0, caret - (word as NSString).length)
        var line = editor.firstRect(forCharacterRange: NSRange(location: start, length: 0), actualRange: nil)
        if line == .zero { line = window.convertToScreen(editor.convert(editor.bounds, to: nil)) }
        let screen = window.screen?.visibleFrame ?? .infinite
        var frame = NSRect(x: line.minX - 8, y: line.minY - height - 2, width: CompletionList.width, height: height)
        // Above the line where the screen has no room below it.
        if frame.minY < screen.minY { frame.origin.y = line.maxY + 2 }
        frame.origin.x = min(max(frame.minX, screen.minX), screen.maxX - frame.width)
        panel.setFrame(frame, display: true)
        if panel.parent !== window {
            panel.parent?.removeChildWindow(panel)
            window.addChildWindow(panel, ordered: .above)
        }
        panel.orderFront(nil)
        if opened, !spoken.isEmpty { announce(spoken) }
    }

    /// Has VoiceOver say `text`, of the list it can't reach.
    private func announce(_ text: String) {
        Self.announced = text
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
            .announcement: text,
            .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }

    func close() {
        rows = []
        unwatch()
        guard panel.isVisible else { return }
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
    }

    /// Watches the caret of `editor` while the list shows.
    private func watch(_ editor: NSTextView) {
        unwatch()
        NotificationCenter.default.addObserver(self, selector: #selector(caretMoved),
                                               name: NSTextView.didChangeSelectionNotification, object: editor)
        watching = true
    }

    private func unwatch() {
        NotificationCenter.default.removeObserver(self, name: NSTextView.didChangeSelectionNotification, object: nil)
        watching = false
    }

    /// A caret moved without typing, by a click or an arrow, closes the list: typing changes the
    /// text before it moves the caret, and the list follows what is typed. A change of selection
    /// that leaves the caret where it was, as the field's focus given back, moves none. A pill
    /// selected alone closes it here alone: the field reports the placeholder, whose values the
    /// core lists, or none.
    @objc private func caretMoved() {
        guard panel.isVisible, let editor, (editor.string as NSString).length == shownLength,
              editor.selectedRange() != shownSelection else { return }
        close()
        let pill = (editor as? PillTextView)?.pills.contains { $0.range == editor.selectedRange() } == true
        if !pill { dismissed() }
    }

    /// Takes a command of the field's editor while the list shows: ↓ and ↑ move the selection,
    /// Return and Tab insert the row selected, Tab not of values, and Escape closes the list. True
    /// for one it took.
    func command(_ selector: Selector) -> Bool {
        guard panel.isVisible, !rows.isEmpty else { return false }
        switch selector {
        case #selector(NSResponder.moveDown(_:)): move(by: 1)
        case #selector(NSResponder.moveUp(_:)): move(by: -1)
        case #selector(NSResponder.insertTab(_:)) where ofValues: return false
        case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertTab(_:)):
            insert(table.selectedRow)
        case #selector(NSResponder.cancelOperation(_:)):
            close()
            dismissed()
        default: return false
        }
        return true
    }

    private func move(by step: Int) {
        let row = min(max(table.selectedRow + step, 0), rows.count - 1)
        table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        table.scrollRowToVisible(row)
        let shown = rows[row]
        announce(shown.spoken)
    }

    @objc private func clicked() {
        insert(table.clickedRow)
    }

    /// The range of `word` where the text of `editor` ends with it at the caret, as the core took it
    /// from what the field held before its caret, character for character; nil where the text has
    /// moved past it, typed into before the core's list for the newer word came.
    private func wordBeforeCaret(of editor: NSTextView) -> NSRange? {
        let string = editor.string as NSString
        let caret = min(editor.selectedRange().location, string.length)
        let length = (word as NSString).length
        guard length <= caret else { return nil }
        let range = NSRange(location: caret - length, length: length)
        return string.compare(word, options: .literal, range: range) == .orderedSame ? range : nil
    }

    /// The word, its trigger with it, replaced by what the row inserts and a space where the core
    /// says, as GitHub Desktop inserts one: an edit of the field as typing is, which the field sends.
    /// Where the text before the caret no longer ends with the word, the list waits for the core's
    /// list of the newer one: nothing is inserted, and the Return or Tab that asked is the list's.
    /// What is code is a code span in a rich text editor where it takes styles, the space after it
    /// not. A value is the core's to put in place of its placeholder, and so is a row of a list that
    /// `picks`, which `picked` is told.
    private func insert(_ row: Int) {
        guard rows.indices.contains(row), let editor else { return }
        let shown = rows[row]
        if picks || shown.kind == GD_CompletionKind_value {
            close()
            return picked(row)
        }
        guard let range = wordBeforeCaret(of: editor) else { return }
        let text = shown.insert + (shown.spaced ? " " : "")
        close()
        guard editor.shouldChangeText(in: range, replacementString: text) else { return }
        if shown.code, let rich = editor as? RichTextView, rich.takesStyles, let storage = rich.textStorage {
            var plain = rich.typingAttributes
            plain[.richCode] = nil
            var code = plain
            code[.richCode] = true
            let inserted = NSMutableAttributedString(string: shown.insert, attributes: code)
            if shown.spaced { inserted.append(NSAttributedString(string: " ", attributes: plain)) }
            storage.replaceCharacters(in: range, with: inserted)
            rich.setSelectedRange(NSRange(location: range.location + inserted.length, length: 0))
            rich.typingAttributes = plain
        } else {
            editor.replaceCharacters(in: range, with: text)
        }
        editor.didChangeText()
    }

    func numberOfRows(in _: NSTableView) -> Int {
        rows.count
    }

    func tableView(_: NSTableView, viewFor _: NSTableColumn?, row: Int) -> NSView? {
        let cell = table.makeView(withIdentifier: Cell.id, owner: nil) as? Cell ?? Cell()
        cell.show(rows[row])
        return cell
    }

    func tableView(_: NSTableView, rowViewForRow _: Int) -> NSTableRowView? {
        RowView()
    }

    /// A row selected in the accent colour, as Xcode's and Mail's lists draw it while the field
    /// they complete has the focus, though the panel is never key; its corners rounded inside the
    /// panel's, as a menu draws the item under the pointer.
    final class RowView: NSTableRowView {
        override var isEmphasized: Bool {
            get { true }
            set {}
        }

        override func drawSelection(in _: NSRect) {
            NSColor.controlAccentColor.setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 5, yRadius: 5).fill()
        }
    }

    /// A row's symbol and texts, in the colours of text on the accent colour while it is selected.
    final class Cell: NSTableCellView {
        static let id = NSUserInterfaceItemIdentifier("completionRow")
        private let symbol = NSImageView()
        private let insert = NSTextField(labelWithString: "")
        private let detail = NSTextField(labelWithString: "")

        init() {
            super.init(frame: .zero)
            identifier = Cell.id
            symbol.contentTintColor = .secondaryLabelColor
            symbol.setContentHuggingPriority(.required, for: .horizontal)
            insert.font = .monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
            insert.lineBreakMode = .byTruncatingMiddle
            insert.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
            insert.setContentHuggingPriority(.required, for: .horizontal)
            detail.textColor = .secondaryLabelColor
            detail.lineBreakMode = .byTruncatingTail
            detail.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            let stack = row([symbol, insert, detail], spacing: 6)
            stack.edgeInsets = NSEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
            stack.pin(to: self)
        }

        /// Shows `shown`: the symbol of its kind, what it inserts and its title or summary.
        func show(_ shown: Row) {
            let name = switch shown.kind {
            case GD_CompletionKind_issue: "number"
            case GD_CompletionKind_commit: "smallcircle.filled.circle"
            case GD_CompletionKind_person: "person"
            case GD_CompletionKind_keyword: "checkmark.circle"
            default: "doc"
            }
            symbol.image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
            // A value has no symbol, as an item of a pop-up button's menu has none.
            symbol.isHidden = shown.kind == GD_CompletionKind_value
            insert.stringValue = shown.insert
            detail.stringValue = shown.detail
            setAccessibilityIdentifier("completion:\(shown.insert)")
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) {
            fatalError("not used")
        }

        override var backgroundStyle: NSView.BackgroundStyle {
            didSet {
                let selected = backgroundStyle == .emphasized
                insert.textColor = selected ? .alternateSelectedControlTextColor : .labelColor
                detail.textColor = selected ? .alternateSelectedControlTextColor : .secondaryLabelColor
                symbol.contentTintColor = selected ? .alternateSelectedControlTextColor : .secondaryLabelColor
            }
        }
    }
}

/// A line of help of the prefixes a field takes, each drawn as a key, a small rounded box with a
/// hairline border, and its word after it: [#] issue  [c:] commit. It is one element for VoiceOver,
/// labelled by the core's sentence, which is also its tooltip. Where its room is short, it hides
/// entries from its end, each whole, so no key is cut.
@MainActor
final class KeyLegend: NSView {
    struct Entry: Equatable {
        let key: String
        let word: String
    }

    private let stack = NSStackView()
    /// The accessibility identifier, which those of its keys and words start with.
    private let name: String
    private var entries: [Entry] = []
    private var entryViews: [NSView] = []

    init(identifier: String, trailing: Bool) {
        name = identifier
        super.init(frame: .zero)
        setAccessibilityIdentifier(identifier)
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 10
        stack.detachesHiddenViews = true
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            trailing ? stack.trailingAnchor.constraint(equalTo: trailingAnchor)
                : stack.leadingAnchor.constraint(equalTo: leadingAnchor),
        ])
        setContentHuggingPriority(.init(1), for: .horizontal)
        setContentCompressionResistancePriority(.init(1), for: .horizontal)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// The entries of `legend`, and `sentence` as the tooltip and the label for VoiceOver.
    func show(_ legend: [Entry], saying sentence: String) {
        if toolTip != sentence {
            toolTip = sentence
            setAccessibilityLabel(sentence)
        }
        guard legend != entries else { return }
        entries = legend
        for view in entryViews { view.removeFromSuperview() }
        entryViews = legend.enumerated().map { place, entry in
            let word = NSTextField(labelWithString: entry.word)
            word.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            word.textColor = .secondaryLabelColor
            word.setAccessibilityIdentifier("\(name).word:\(place)")
            word.setAccessibilityElement(false)
            let key = KeyCap(entry.key, identifier: "\(name).key:\(place)")
            let view = row([key, word], spacing: 4)
            view.alignment = .centerY
            view.setAccessibilityElement(false)
            return view
        }
        for view in entryViews { stack.addArrangedSubview(view) }
        needsLayout = true
    }

    /// The entries that fit its width, from the first; the rest hidden.
    override func layout() {
        super.layout()
        var room = bounds.width
        var fits = true
        for (place, view) in entryViews.enumerated() {
            let width = view.fittingSize.width + (place == 0 ? 0 : stack.spacing)
            fits = fits && width <= room
            if fits { room -= width }
            if view.isHidden == fits { view.isHidden = !fits }
        }
    }

    /// The line takes the pointer as a whole, so its tooltip shows over its keys and words too.
    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    /// A key: the prefix in the small monospaced system font, in a rounded box of the system's fill
    /// with a hairline border of the separator's colour, at least as wide as it is tall.
    private final class KeyCap: NSView {
        init(_ key: String, identifier: String) {
            super.init(frame: .zero)
            let label = NSTextField(labelWithString: key)
            label.font = .monospacedSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
            label.textColor = .secondaryLabelColor
            label.alignment = .center
            label.setAccessibilityIdentifier(identifier)
            label.setAccessibilityElement(false)
            label.translatesAutoresizingMaskIntoConstraints = false
            addSubview(label)
            NSLayoutConstraint.activate([
                label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
                label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
                label.topAnchor.constraint(equalTo: topAnchor, constant: 1),
                label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -1),
                widthAnchor.constraint(greaterThanOrEqualTo: heightAnchor),
            ])
            setAccessibilityElement(false)
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) {
            fatalError("not used")
        }

        override func draw(_ dirtyRect: NSRect) {
            let line = 1 / (window?.backingScaleFactor ?? 2)
            let box = NSBezierPath(roundedRect: bounds.insetBy(dx: line / 2, dy: line / 2), xRadius: 4, yRadius: 4)
            NSColor.quaternarySystemFill.setFill()
            box.fill()
            box.lineWidth = line
            NSColor.separatorColor.setStroke()
            box.stroke()
        }
    }
}
