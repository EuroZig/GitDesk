// Small controls the views share.

import AppKit
import CGitDesk

extension RunLoop {
    /// Runs `body` once the main run loop comes round to it in `modes`, with its `perform`, which
    /// runs what it is handed on the run loop's thread: the main thread, so on the main actor.
    static func performOnMain(inModes modes: [RunLoop.Mode] = [.common],
                              _ body: @escaping @MainActor @Sendable () -> Void) {
        RunLoop.main.perform(inModes: modes) { MainActor.assumeIsolated(body) }
    }
}

/// The help of a control enabled from an event: why the event withholds its action, in the app
/// core's words, while it does, and the control's own help otherwise. A control's tooltip is
/// context-sensitive so, as the guidelines allow (docs/ux/macos-conventions.md, "Buttons, text
/// fields, pop-up buttons and toggles"); every control and item of the menu bar that an event
/// enables shows it from here.
extension NSView {
    private static var ownKey: UInt8 = 0
    private static var withheldKey: UInt8 = 0

    /// The view's own help, its tooltip while the event doesn't withhold its action. It is the
    /// tooltip the view had when it was first explained, until it is set.
    var ownHelp: String? {
        get { objc_getAssociatedObject(self, &NSView.ownKey) as? String }
        set {
            objc_setAssociatedObject(self, &NSView.ownKey, newValue, .OBJC_ASSOCIATION_COPY_NONATOMIC)
            showHelp()
        }
    }

    /// Why the event withholds the view's action, its help meanwhile.
    private var withheldWhy: String? {
        get { objc_getAssociatedObject(self, &NSView.withheldKey) as? String }
        set { objc_setAssociatedObject(self, &NSView.withheldKey, newValue, .OBJC_ASSOCIATION_COPY_NONATOMIC) }
    }

    /// Shows why `shown` withholds `action` as the view's help, and its own help while it doesn't.
    func explain(_ action: gd_action_id?, in shown: Shown) {
        let why = action.flatMap(shown.why)
        let was = withheldWhy
        // A tooltip set by other means stays while nothing is withheld.
        if why == nil, was == nil { return }
        if why != nil, was == nil, ownHelp == nil, let had = toolTip {
            objc_setAssociatedObject(self, &NSView.ownKey, had, .OBJC_ASSOCIATION_COPY_NONATOMIC)
        }
        withheldWhy = why
        showHelp()
    }

    private func showHelp() {
        let shows = withheldWhy ?? ownHelp
        guard toolTip != shows else { return }
        toolTip = shows
        setAccessibilityHelp(shows)
    }
}

extension NSControl {
    /// Enables the control while `shown` offers `action`, and explains it.
    func enable(_ action: gd_action_id, in shown: Shown) {
        isEnabled = shown.can(action)
        explain(action, in: shown)
    }
}

extension NSMenuItem {
    /// Shows why `shown` withholds `action` as the item's help while it does, and none otherwise:
    /// an item of a menu has no help of its own.
    func explain(_ action: gd_action_id, in shown: Shown?) {
        let why = shown.flatMap { $0.why(action) }
        if toolTip != why { toolTip = why }
    }
}

/// A button that sends what it stands for when it is clicked: `run`, which sends `stands`, if set.
final class ActionButton: NSButton {
    var run: () -> Void = {}
    /// The action the button sends, which an event enables.
    var stands: gd_action_id?
    /// The button's own help, its tooltip while the event doesn't withhold its action.
    var help: String? {
        get { ownHelp }
        set { ownHelp = newValue }
    }

    /// Enables the button if `shown` offers the action it stands for, and explains it.
    func enable(_ shown: Shown) {
        isEnabled = stands.map(shown.can) ?? true
        explain(shown)
    }

    /// Enables the button if `shown` offers the action it stands for and `also` holds, and explains
    /// it.
    func enable(_ shown: Shown, and also: Bool) {
        enable(shown)
        isEnabled = isEnabled && also
    }

    /// Shows why `shown` withholds the action the button stands for as its help.
    func explain(_ shown: Shown) {
        explain(stands, in: shown)
    }

    /// A button that runs `run`, which sends `stands` where it is set.
    convenience init(_ title: String, identifier: String, stands: gd_action_id? = nil, run: @escaping () -> Void) {
        self.init(title: title, target: nil, action: nil)
        self.run = run
        self.stands = stands
        target = self
        action = #selector(clicked)
        setAccessibilityIdentifier(identifier)
    }

    @objc private func clicked() {
        run()
    }

    /// An item of a menu that stands for the button, such as the toolbar's overflow menu draws for
    /// an item it has no room for: choosing it does what a click does, while the button is enabled.
    func menuItem(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(chosen), keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func chosen(_: NSMenuItem) {
        if isEnabled { run() }
    }
}

extension ActionButton: NSMenuItemValidation {
    func validateMenuItem(_: NSMenuItem) -> Bool {
        isEnabled
    }
}

/// A text field of a form the core holds. Each change is sent as an edit. The value of an event
/// that includes every edit sent is shown; an older event is the echo of a keystroke the user
/// has typed past, and the field keeps what it shows. A `secure` field hides what is typed, with
/// a dot for each character, and can't be copied from (`NSSecureTextField`); `content` tells
/// password AutoFill what the field holds. One that has `pills` draws the model's placeholders as
/// pills (`showPills`).
@MainActor
final class FormField: NSObject, NSTextFieldDelegate {
    let field: NSTextField
    private let edited: (String) -> Void

    init(placeholder: String, identifier: String, secure: Bool = false, pills: Bool = false,
         content: NSTextContentType? = nil, edited: @escaping (String) -> Void) {
        field = secure ? NSSecureTextField(string: "") : pills ? PillField(string: "") : NSTextField(string: "")
        field.contentType = content
        field.placeholderString = placeholder
        field.setAccessibilityIdentifier(identifier)
        self.edited = edited
        super.init()
        field.delegate = self
    }

    /// What the field does once it is left, or Return is pressed in it, after its last edit.
    var ended: () -> Void = {}
    /// Takes a command of the field's editor, such as `insertNewline:` for Return or
    /// `cancelOperation:` for Escape, before the field does: true for one it took.
    var commands: (Selector) -> Bool = { _ in false }
    /// What the field does after each edit is sent, as the commit form reports its caret.
    var typed: () -> Void = {}

    func controlTextDidChange(_: Notification) {
        edited(field.stringValue)
        typed()
    }

    func control(_: NSControl, textView _: NSTextView, doCommandBy selector: Selector) -> Bool {
        commands(selector)
    }

    func controlTextDidEndEditing(_: Notification) {
        ended()
    }

    /// Shows the value the core holds, if the event includes every edit sent. While an input method's
    /// marked text is in the field, which a value set would end, the field keeps what it shows: the
    /// edit sent as the composition is committed brings the core in step. A value that replaces
    /// what the field is being edited with takes the undo of that typing with it.
    func show(_ value: String, current: Bool) {
        let editor = field.currentEditor() as? NSTextView
        guard current, editor?.hasMarkedText() != true, value != field.stringValue else { return }
        if let editor, let storage = editor.textStorage {
            editor.undoManager?.removeAllActions(withTarget: storage)
        }
        field.stringValue = value
    }

    /// Draws `pills`, the placeholders the model names in `value`, while the field holds `value`,
    /// and in its editor while it is edited; the pills drawn move with what is typed meanwhile.
    func showPills(_ pills: [Pill], of value: String) {
        guard let cell = (field as? PillField)?.pillCell, field.stringValue == value else { return }
        cell.pills = pills
        (field.currentEditor() as? PillTextView)?.show(pills)
    }

    /// The pills the field holds: its editor's while it is edited, as they moved with what was typed.
    var pills: [Pill] {
        (field.currentEditor() as? PillTextView)?.pills ?? (field as? PillField)?.pillCell?.pills ?? []
    }
}

/// A search field whose text the core holds, as the history's search and the changes' filter.
/// Each keystroke sends its text with `send` while the event offers `action`, and so do the clear
/// button and Escape, which empty it: the field sends its text at once
/// (`sendsSearchStringImmediately`), and a text the field and its action both tell of is sent
/// once. It shows the core's text, also while it is typed into, where it is no echo of a text
/// typed before (`takes`).
@MainActor
final class SearchField: NSObject, NSSearchFieldDelegate {
    let field = NSSearchField()
    private let action: gd_action_id
    private let send: (String) -> UInt64?
    /// The last event: whether it offers the action.
    private var shown: Shown?
    /// The text sent last, or the core's.
    private var sent = ""
    /// The number of the message that sent the text last; 0 before the field sent one.
    private var sentNumber: UInt64 = 0
    /// The core's text the field took last, and each text sent since.
    private var known: [String] = [""]

    /// A field with `placeholder`, which also names it for VoiceOver.
    init<Payload: TextPayload>(core: Core, placeholder: String, identifier: String, action: gd_action_id,
                               send: @escaping SendWith<Payload>) {
        self.action = action
        self.send = { core.send($0, send) }
        super.init()
        field.placeholderString = placeholder
        field.setAccessibilityLabel(placeholder)
        field.setAccessibilityIdentifier(identifier)
        field.sendsSearchStringImmediately = true
        field.delegate = self
        field.target = self
        field.action = #selector(searched)
    }

    /// Shows `value`, the core's text, where the field `takes` it, and enables the field while
    /// `shown` offers the action. A text that replaces what the field is being typed into with takes
    /// the undo of that typing with it.
    func show(_ value: String, in shown: Shown) {
        self.shown = shown
        if takes(value, answering: shown.event.c.pointee.answers.number) {
            if field.stringValue != value {
                if let editor = field.currentEditor() as? NSTextView, let storage = editor.textStorage {
                    editor.undoManager?.removeAllActions(withTarget: storage)
                }
                field.stringValue = value
            }
            sent = value
            known = [value]
        }
        field.enable(action, in: shown)
    }

    /// Whether the field shows `value`, the core's text in an event that answers the message
    /// `number`. An event that answers a message before the text sent last is older than the last
    /// keystroke: it tells of a text typed before, and the field keeps what it shows. Of a later
    /// event, the field takes the text while it is not typed into. While it is:
    /// - it keeps what it shows while an input method's marked text is in it, which a text set
    ///   would end;
    /// - a text the field shows is in step with the core;
    /// - one it took or sent since it was last in step is of a call that still runs for a text
    ///   typed before, as a search of the history holds the text it searched by until the commits it
    ///   found arrive: the field keeps what it shows;
    /// - a text that is part of what it shows, but the empty one, is the core's of the text typed
    ///   without what is around it, as the history searches by the text without the white space
    ///   around it: the field keeps what it shows, and shows the core's once it is left;
    /// - any other is the core's own, as Clear Filter, a button that leaves the focus in the field,
    ///   empties it, and Back goes to a place searched by another text: the field takes it.
    private func takes(_ value: String, answering number: UInt64) -> Bool {
        if number < sentNumber { return false }
        guard let editor = field.currentEditor() as? NSTextView else { return true }
        if editor.hasMarkedText() { return false }
        let typed = field.stringValue
        if value == typed { return true }
        if known.contains(value) { return false }
        return value.isEmpty || !typed.contains(value)
    }

    /// The field takes the focus, its text selected.
    func focus() {
        field.window?.makeFirstResponder(field)
    }

    func controlTextDidChange(_: Notification) {
        sendText()
    }

    /// The field's action: its clear button and Escape, and each keystroke.
    @objc private func searched() {
        sendText()
    }

    /// Sends the text of the field, unless it was sent last or is the core's.
    private func sendText() {
        guard let shown, shown.can(action), field.stringValue != sent else { return }
        sent = field.stringValue
        guard let number = send(sent) else { return }
        sentNumber = number
        known.append(sent)
    }
}

/// A text of several lines of a form the core holds, which sends and shows its value as a
/// `FormField` does. Its placeholder is a label over it while it is empty.
@MainActor
final class FormTextView: NSObject, NSTextViewDelegate {
    /// The text in a rounded box, as a text field draws itself.
    let view = FieldBox()
    let scroll = NSScrollView()
    /// The text, which draws the pills of the model's placeholders (`showPills`).
    let text = PillTextView.made()
    private let placeholder: NSTextField
    private let edited: (String) -> Void
    /// The undo manager the last edit was registered with, which keeps its undo while the text is
    /// out of its window.
    private weak var undo: UndoManager?

    /// A `bezeled` one is drawn as a text field of a form is, on the text's background inside a
    /// thin border, where the others are a filled box, as the commit's description is.
    init(placeholder: String, identifier: String, bezeled: Bool = false, edited: @escaping (String) -> Void) {
        self.placeholder = Unclickable(labelWithString: placeholder)
        self.edited = edited
        super.init()
        // As a scrollable text view is made: as wide as the scroll view, as tall as its text.
        text.minSize = .zero
        text.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        text.isVerticallyResizable = true
        text.isHorizontallyResizable = false
        text.autoresizingMask = [.width]
        scroll.hasVerticalScroller = true
        scroll.documentView = text
        view.bezeled = bezeled
        scroll.borderType = .noBorder
        scroll.drawsBackground = false
        scroll.autohidesScrollers = true
        text.drawsBackground = false
        text.isRichText = false
        text.allowsUndo = true
        text.font = .systemFont(ofSize: NSFont.systemFontSize)
        text.textContainerInset = NSSize(width: 3, height: 6)
        text.setAccessibilityIdentifier(identifier)
        text.delegate = self
        self.placeholder.textColor = .placeholderTextColor
        self.placeholder.font = text.font
        self.placeholder.translatesAutoresizingMaskIntoConstraints = false
        text.addSubview(self.placeholder)
        NSLayoutConstraint.activate([
            self.placeholder.leadingAnchor.constraint(equalTo: text.leadingAnchor, constant: 8),
            self.placeholder.topAnchor.constraint(equalTo: text.topAnchor, constant: 6),
        ])
        scroll.pin(to: view)
    }

    /// A rounded box filled as a text field is, or, `bezeled`, drawn as a form's text field: the
    /// text's background inside a thin border of the separator's color.
    final class FieldBox: NSView {
        var bezeled = false {
            didSet { needsDisplay = true }
        }

        override func draw(_: NSRect) {
            guard bezeled else {
                NSColor.quaternarySystemFill.setFill()
                NSBezierPath(roundedRect: bounds, xRadius: 6, yRadius: 6).fill()
                return
            }
            let outline = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 6, yRadius: 6)
            NSColor.textBackgroundColor.setFill()
            outline.fill()
            NSColor.separatorColor.setStroke()
            outline.lineWidth = 1
            outline.stroke()
        }
    }

    /// A label that a click goes through, to the text under it.
    final class Unclickable: NSTextField {
        override func hitTest(_: NSPoint) -> NSView? {
            nil
        }
    }

    /// Takes a command of the text view, such as `insertNewline:` or `cancelOperation:`, before it
    /// does, with whether Command is held, as for ⌘Return: true for one it took.
    var commands: (Selector, Bool) -> Bool = { _, _ in false }
    /// What the text does once it is left, after its last edit.
    var ended: () -> Void = {}
    /// What the text does after each edit is sent, as the commit form reports its caret.
    var typed: () -> Void = {}

    func textDidChange(_: Notification) {
        undo = text.undoManager ?? undo
        placeholder.isHidden = !text.string.isEmpty
        edited(text.string)
        typed()
    }

    func textDidEndEditing(_: Notification) {
        ended()
    }

    func textView(_: NSTextView, doCommandBy selector: Selector) -> Bool {
        let (taken, command) = NSTextView.command(selector)
        return commands(taken, command)
    }

    /// Shows the value the core holds, if the event includes every edit sent. A value that replaces
    /// the text takes the undo of what was typed with it, which would be applied to a text it was not
    /// typed in.
    func show(_ value: String, current: Bool) {
        if current, value != text.string {
            if let storage = text.textStorage { (text.undoManager ?? undo)?.removeAllActions(withTarget: storage) }
            text.string = value
        }
        placeholder.isHidden = !text.string.isEmpty
    }

    /// Draws `pills`, the placeholders the model names in `value`, while the text is `value`; the
    /// pills drawn move with what is typed meanwhile.
    func showPills(_ pills: [Pill], of value: String) {
        if text.string == value { text.show(pills) }
    }
}

extension NSTextView {
    /// The command `selector` of the key being pressed, as a delegate takes it, with whether Command
    /// is held: `insertNewline:` for ⌘Return, which the text system binds to no command and sends as
    /// `noop:`.
    static func command(_ selector: Selector) -> (selector: Selector, command: Bool) {
        let event = NSApp.currentEvent
        let command = event?.modifierFlags.contains(.command) == true
        let commandReturn = command && event?.type == .keyDown && event?.charactersIgnoringModifiers == "\r"
        return (commandReturn ? #selector(NSResponder.insertNewline(_:)) : selector, command)
    }
}

/// An item a menu of the model's offers to pick: the name of its item, what a pick of it sends,
/// nil where it sends nothing, its title, whether it is in effect, and whether it can be picked,
/// dimmed where not.
struct Pick: Equatable {
    /// What a pick sends: an id of the model's, a place in the list the model gives, or a move of
    /// an issue's card.
    enum Sends: Equatable {
        case id(String)
        case place(UInt32)
        case move(CardMove)
    }

    let id: String
    let sends: Sends?
    let title: String
    let checked: Bool
    var enabled = true
}

extension Pick {
    /// A milestone of the model's: picked by its id, titled by its name.
    init(_ milestone: gd_MilestoneOption) {
        self.init(id: text(milestone.name), sends: .id(text(milestone.id)), title: text(milestone.name),
                  checked: milestone.selected != 0)
    }

    /// A workflow state of an issue's: a column of the board, the one it is in checked, picked by
    /// its move, dimmed where it has none.
    init(_ state: gd_WorkflowOption) {
        let name = text(state.name)
        self.init(id: name, sends: state.has_move != 0 ? .move(CardMove(state.move)) : nil, title: name,
                  checked: state.selected != 0, enabled: state.has_move != 0)
    }

    /// The move a pick sends, where it sends one.
    var sentMove: CardMove? {
        guard case .move(let move)? = sends else { return nil }
        return move
    }

    /// The id a pick sends, where it sends one.
    var sentId: String? {
        guard case .id(let id)? = sends else { return nil }
        return id
    }

    /// The place a pick sends, where it sends one.
    var sentPlace: UInt32? {
        guard case .place(let place)? = sends else { return nil }
        return place
    }
}

extension NSPopUpButton {
    /// Draws the button as the symbol `name` of its title item `item` alone, borderless, without
    /// its arrows, in the secondary label's color.
    func showSymbol(_ name: String, on item: NSMenuItem, size: CGFloat = 10, weight: NSFont.Weight = .semibold) {
        item.image = symbolImage(name, size: size, weight: weight)
        isBordered = false
        (cell as? NSPopUpButtonCell)?.arrowPosition = .noArrow
        imagePosition = .imageOnly
        contentTintColor = .secondaryLabelColor
    }
}

extension NSButton {
    /// Draws the button as the symbol `name` alone, quiet: borderless, as an accessory bar's.
    func showQuietSymbol(_ name: String) {
        isBordered = false
        bezelStyle = .accessoryBarAction
        image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
        imagePosition = .imageOnly
    }

    /// Draws the button as the prominent one of a bar of glass: large, tinted, its title semibold,
    /// and as wide as the bar leaves it.
    func primaryGlass() {
        bezelStyle = .glass
        tintProminence = .primary
        controlSize = .large
        font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        setContentHuggingPriority(.init(1), for: .horizontal)
    }
}

/// A pull-down button of the picks of the model, those in effect checked
/// (docs/ux/macos-conventions.md, "Picking the values of a field"), after None where the model
/// may hold none of them. The button shows `title` with its chevron, or `image` alone where it has
/// no title, borderless. A choice reports the place of its pick, or nil for None, and the next
/// event says what is checked. Its items are named `<identifier>.none` and `<identifier>:<id>`.
final class PickButton: NSPopUpButton {
    var picked: (Int?) -> Void = { _ in }
    private var offersNone = false
    private var drawn: ([Pick], String?)?

    convenience init(identifier: String, none: Bool, image: String? = nil) {
        self.init(frame: .zero, pullsDown: true)
        offersNone = none
        target = self
        action = #selector(chose)
        setAccessibilityIdentifier(identifier)
        let title = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        if let image { showSymbol(image, on: title) }
        menu?.addItem(title)
        // A pick that can't be made is dimmed, as the model says, not as its action validates.
        autoenablesItems = false
    }

    /// Lists `picks`, after None where it offers it, and shows `title` on the button where given.
    func show(_ picks: [Pick], title: String? = nil) {
        guard drawn.map({ $0.0 != picks || $0.1 != title }) ?? true else { return }
        drawn = (picks, title)
        while numberOfItems > 1 { removeItem(at: 1) }
        if let title { item(at: 0)?.title = title }
        let named = accessibilityIdentifier()
        if offersNone {
            let none = NSMenuItem(title: text(GD_TEXT_none), action: nil, keyEquivalent: "")
            none.identifier = .init("\(named).none")
            none.state = picks.contains(where: \.checked) ? .off : .on
            menu?.addItem(none)
        }
        for pick in picks {
            let item = NSMenuItem(title: pick.title, action: nil, keyEquivalent: "")
            let id = pick.id
            item.identifier = .init("\(named):\(id)")
            item.state = pick.checked ? .on : .off
            item.isEnabled = pick.enabled
            menu?.addItem(item)
        }
    }

    @objc private func chose() {
        let index = indexOfSelectedItem - 1 - (offersNone ? 1 : 0)
        if offersNone, index == -1 { return picked(nil) }
        if index >= 0 { picked(index) }
    }
}

/// Floating chrome on Liquid Glass: `content` in a glass effect, inset by `padding`. Its corners
/// are a capsule, or concentric with those of the window, and at least `radius` where the view
/// is not in a corner of it.
final class GlassPanel: NSGlassEffectView {
    enum Shape {
        case capsule
        case concentric(CGFloat)
    }

    private let shape: Shape

    init(_ content: NSView, shape: Shape, padding: NSEdgeInsets) {
        self.shape = shape
        super.init(frame: .zero)
        switch shape {
        case .capsule: cornerRadius = 18
        case .concentric(let radius): cornerRadius = radius
        }
        let inner = NSView()
        content.translatesAutoresizingMaskIntoConstraints = false
        inner.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: inner.leadingAnchor, constant: padding.left),
            content.trailingAnchor.constraint(equalTo: inner.trailingAnchor, constant: -padding.right),
            content.topAnchor.constraint(equalTo: inner.topAnchor, constant: padding.top),
            content.bottomAnchor.constraint(equalTo: inner.bottomAnchor, constant: -padding.bottom),
        ])
        contentView = inner
        if #available(macOS 27, *) { effectIsInteractive = true }
    }

    /// The bar of glass at the foot of a list, whose rows scroll under it: `content` inset by 12
    /// points, its corners concentric with the window's.
    static func bar(_ content: NSView) -> GlassPanel {
        GlassPanel(content, shape: .concentric(16), padding: NSEdgeInsets(top: 12, left: 12, bottom: 12, right: 12))
    }

    /// Where a bar floats over `pane`: 8 points from its sides and its foot.
    func floating(over pane: NSView) -> [NSLayoutConstraint] {
        [
            leadingAnchor.constraint(equalTo: pane.leadingAnchor, constant: 8),
            trailingAnchor.constraint(equalTo: pane.trailingAnchor, constant: -8),
            bottomAnchor.constraint(equalTo: pane.bottomAnchor, constant: -8),
        ]
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    @available(macOS 27, *)
    override var cornerConfiguration: NSViewCornerConfiguration? {
        switch shape {
        case .capsule: .capsule
        case .concentric(let radius): .uniformCorners(radius: .containerConcentric(radius))
        }
    }

    /// The glass has one radius for its corners: the largest the configuration resolves to.
    @available(macOS 27, *)
    override func viewDidChangeEffectiveCornerRadii() {
        super.viewDidChangeEffectiveCornerRadii()
        guard let radii = effectiveCornerRadii else { return }
        cornerRadius = max(radii.topLeft, radii.topRight, radii.bottomLeft, radii.bottomRight)
    }
}

@MainActor
func label(_ text: String = "", size: CGFloat = NSFont.systemFontSize, bold: Bool = false) -> NSTextField {
    let label = NSTextField(wrappingLabelWithString: text)
    label.font = bold ? .boldSystemFont(ofSize: size) : .systemFont(ofSize: size)
    label.isSelectable = false
    return label
}

/// A label that wraps at the width it is given, whichever pass of the layout measures it first: its
/// height is one for one text and one width.
final class WidthWrappedLabel: NSTextField {
    override func layout() {
        super.layout()
        guard preferredMaxLayoutWidth != bounds.width else { return }
        preferredMaxLayoutWidth = bounds.width
        invalidateIntrinsicContentSize()
    }
}

/// The label under a field that says what is wrong with it.
@MainActor
func errorLabel(identifier: String) -> NSTextField {
    let label = label(size: NSFont.smallSystemFontSize)
    label.textColor = .systemRed
    label.setAccessibilityIdentifier(identifier)
    return label
}

/// The hint of a field, under it in secondary text.
@MainActor
func hintLabel(identifier: String) -> NSTextField {
    let label = label(size: NSFont.smallSystemFontSize)
    label.textColor = .secondaryLabelColor
    label.setAccessibilityIdentifier(identifier)
    return label
}

/// The window's notice in a main view: a box tinted red, as the banner of an operation that waits
/// is tinted orange, with a symbol of warning before the core's words, which wrap. It takes room
/// of its own over what it is of, which it covers none of (docs/ux/macos-conventions.md,
/// "Notices"), and is hidden while there is none.
final class NoticeBar: NSView {
    let text = label(size: NSFont.smallSystemFontSize)

    init(identifier: String) {
        super.init(frame: .zero)
        text.setAccessibilityIdentifier(identifier)
        text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let warning = symbol("exclamationmark.triangle.fill", size: 13, color: .systemRed)
        let stack = row([warning, text], spacing: 8)
        stack.alignment = .centerY
        tint(NSColor.systemRed.withAlphaComponent(0.12), holding: stack)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// Shows `notice`, or hides the bar where there is none.
    func show(_ notice: String?) {
        text.stringValue = notice ?? ""
        isHidden = notice == nil
    }
}

/// The window's notice as a part of a column of a main view: its bar inset by 8 points, which
/// takes no room while there is none.
@MainActor
final class NoticeBox {
    let view: NSStackView
    private let bar: NoticeBar

    init(identifier: String) {
        bar = NoticeBar(identifier: identifier)
        view = column([bar], insets: 8)
        bar.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -16).isActive = true
        view.isHidden = true
    }

    /// Shows `notice`, or hides the box where there is none.
    func show(_ notice: String?) {
        bar.show(notice)
        view.isHidden = bar.isHidden
    }
}

@MainActor
func column(_ views: [NSView], spacing: CGFloat = 8, insets: CGFloat = 0) -> NSStackView {
    let stack = NSStackView(views: views)
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = spacing
    stack.edgeInsets = NSEdgeInsets(top: insets, left: insets, bottom: insets, right: insets)
    return stack
}

@MainActor
func row(_ views: [NSView], spacing: CGFloat = 8) -> NSStackView {
    let stack = NSStackView(views: views)
    stack.orientation = .horizontal
    stack.spacing = spacing
    return stack
}

extension NSView {
    /// Fills `parent`.
    func pin(to parent: NSView) {
        translatesAutoresizingMaskIntoConstraints = false
        parent.addSubview(self)
        NSLayoutConstraint.activate([
            leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            trailingAnchor.constraint(equalTo: parent.trailingAnchor),
            topAnchor.constraint(equalTo: parent.topAnchor),
            bottomAnchor.constraint(equalTo: parent.bottomAnchor),
        ])
    }

    /// Makes the view a box of a warning: tinted with `fill` in a rectangle with rounded corners,
    /// `content` filling it 10 points in from its edges.
    func tint(_ fill: NSColor, holding content: NSStackView) {
        Fill(fill, radius: Metrics.radius).pin(to: self)
        content.edgeInsets = NSEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        content.pin(to: self)
    }

    func width(_ points: CGFloat) {
        widthAnchor.constraint(equalToConstant: points).isActive = true
    }

    func height(_ points: CGFloat) {
        heightAnchor.constraint(equalToConstant: points).isActive = true
    }

    /// Keeps the view as wide as its content, neither wider nor narrower, whatever the views beside
    /// it ask: a small button, a count.
    func keepsWidth() {
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }
}

/// `top` over `under`, two lines of a row of a list, each as wide as the row lets it be, which the
/// stack returned takes up whatever the views beside it, and gives up before they do.
@MainActor
func twoLines(_ top: NSView, _ under: NSView, spacing: CGFloat = 2) -> NSStackView {
    let lines = column([top, under], spacing: spacing)
    top.widthAnchor.constraint(lessThanOrEqualTo: lines.widthAnchor).isActive = true
    under.widthAnchor.constraint(lessThanOrEqualTo: lines.widthAnchor).isActive = true
    lines.setContentHuggingPriority(.init(1), for: .horizontal)
    lines.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    return lines
}

/// `title` over `byline` in `twoLines`, the two lines of a row of a commit or of a person: the
/// title in the system font, medium, followed by `tags`, which keep their width, where given; the
/// byline small and secondary; each cut at its end before the views beside them give way.
@MainActor
func titleOverByline(_ title: NSTextField, _ byline: NSTextField, tags: NSView? = nil) -> NSStackView {
    for text in [title, byline] {
        text.lineBreakMode = .byTruncatingTail
        text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }
    title.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
    byline.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
    byline.textColor = .secondaryLabelColor
    guard let tags else { return twoLines(title, byline) }
    // The tags follow the title, so the byline under them keeps the width of the row.
    tags.keepsWidth()
    return twoLines(row([title, tags], spacing: 6), byline)
}

/// A table that hands a right click to `asked`, with the row under it, for its menu, and a key to
/// `keys` before it takes it itself: the files and the commits.
final class MenuTable: NSTableView {
    var asked: (Int) -> Void = { _ in }
    /// Takes a key before the table does, while it has the focus: true for one it took.
    var keys: (NSEvent) -> Bool = { _ in false }

    override func menu(for event: NSEvent) -> NSMenu? {
        asked(row(at: convert(event.locationInWindow, from: nil)))
        return nil
    }

    override func keyDown(with event: NSEvent) {
        if !keys(event) { super.keyDown(with: event) }
    }
}

/// An outline that hands a right click to `asked`, with the row under it, for its menu: the files
/// of a commit and the refs.
final class MenuOutline: NSOutlineView {
    var asked: (Int) -> Void = { _ in }

    override func menu(for event: NSEvent) -> NSMenu? {
        asked(row(at: convert(event.locationInWindow, from: nil)))
        return nil
    }
}

/// The table of a list whose rows are edited in place: the names of Edit Columns, the values of a
/// placeholder and the mirrors. While it has the focus, Tab edits the row selected, Return is the
/// owner's, ⌥⌘↑ and ⌥⌘↓ move the row selected where `moved` is set, and a row has the menu
/// `menuOf` gives.
final class EditedTable: NSTableView {
    /// The row selected is moved, up where true; none where the list is not reordered.
    var moved: ((Bool) -> Void)?
    /// The context menu of the row at a place.
    var menuOf: (Int) -> NSMenu? = { _ in nil }
    /// Tab: the row selected is edited; false where none is, and Tab goes on.
    var tabbed: () -> Bool = { false }
    /// Return: a sheet's default button, or the row selected edited where there is none, which a
    /// table would take to edit the row selected.
    var returned: () -> Void = {}

    override func keyDown(with event: NSEvent) {
        let keys = event.modifierFlags.intersection([.command, .option, .shift, .control])
        if event.charactersIgnoringModifiers == "\t", keys.isEmpty, tabbed() { return }
        if event.charactersIgnoringModifiers == "\r", keys.isEmpty {
            returned()
            return
        }
        super.keyDown(with: event)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let place = row(at: convert(event.locationInWindow, from: nil))
        return place >= 0 ? menuOf(place) : nil
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let keys = event.modifierFlags.intersection([.command, .option, .shift, .control])
        if window?.firstResponder === self, keys.isEmpty, event.charactersIgnoringModifiers == "\r" {
            returned()
            return true
        }
        guard let moved, window?.firstResponder === self, keys == [.command, .option],
              event.specialKey == .upArrow || event.specialKey == .downArrow else {
            return super.performKeyEquivalent(with: event)
        }
        moved(event.specialKey == .upArrow)
        return true
    }
}

/// What a change of the rows of an `EditedTable` waits for of an event: the row to select once
/// `ready` holds of the rows, and whether a field of it is then edited.
struct PendingRow<Row> {
    let row: Int
    let edits: Bool
    let ready: ([Row]) -> Bool

    /// The row + adds under the `count` rows, edited once the event has it.
    static func added(to count: Int) -> PendingRow {
        PendingRow(row: count, edits: true) { $0.count == count + 1 }
    }

    /// The row selected once the row `place` of the `count` rows is removed: the next, else the
    /// one before, else -1, none, where it was the only one.
    static func removed(_ place: Int, of count: Int) -> PendingRow {
        PendingRow(row: place < count - 1 ? place : place - 1, edits: false) { $0.count == count - 1 }
    }

    /// Whether `rows` are those it waits for.
    func isReady(_ rows: [Row]) -> Bool {
        row < rows.count && ready(rows)
    }
}

extension NSTextField {
    /// Makes it a field of a row of an `EditedTable`, edited where it stands: without a border or a
    /// background of its own, on one line that scrolls while it is edited and is cut by `cut`
    /// while it isn't, and the first to give way in its row.
    func editsInPlace(cut: NSLineBreakMode = .byTruncatingTail) {
        isBordered = false
        drawsBackground = false
        focusRingType = .none
        lineBreakMode = cut
        cell?.isScrollable = true
        cell?.wraps = false
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }

    /// Shows `text`, or hides the label where there is none.
    func show(_ text: String?) {
        stringValue = text ?? ""
        isHidden = text == nil
    }
}

/// The field of `table` being edited, whose delegate the field editor is; none while none is.
@MainActor
func editedField(in table: NSTableView) -> NSTextField? {
    guard let field = (table.window?.firstResponder as? NSTextView)?.delegate as? NSTextField,
          field.isDescendant(of: table) else { return nil }
    return field
}

/// + and − joined under a list, then the room to its trailing end: `add` and `remove` as small
/// square buttons of their symbol alone, `adding` and `removing` their help and their VoiceOver
/// labels (docs/ux/macos-conventions.md, "A list that people add to").
@MainActor
func listButtons(add: ActionButton, adding: String, remove: ActionButton, removing: String) -> NSStackView {
    for (button, image, words) in [(add, NSImage.addTemplateName, adding),
                                   (remove, NSImage.removeTemplateName, removing)] {
        button.bezelStyle = .smallSquare
        button.image = NSImage(named: image)
        button.imagePosition = .imageOnly
        button.setAccessibilityLabel(words)
        button.help = words
        button.width(24)
        button.height(22)
    }
    return row([add, remove, NSView()], spacing: 0)
}

/// What an item of a menu or a button the shell makes of its own runs: of a row of a list renamed in
/// place and reordered, of a milestone's row in the sidebar, of a card of the board, or the OK of
/// the app's error in a window of its own. A control holds its target weakly: whoever makes one
/// keeps it, as an item does its own.
@MainActor
final class MenuRun: NSObject {
    private let run: () -> Void
    init(_ run: @escaping () -> Void) {
        self.run = run
    }

    @objc func picked(_: Any?) {
        run()
    }

    /// An item titled `title`, its identifier `id` where it has one, that runs `run`. The item
    /// holds its run as its `representedObject`.
    static func item(title: String, id: String?, run: @escaping () -> Void) -> NSMenuItem {
        let runner = MenuRun(run)
        let item = NSMenuItem(title: title, action: #selector(picked(_:)), keyEquivalent: "")
        item.target = runner
        item.representedObject = runner
        item.identifier = id.map { .init($0) }
        return item
    }
}

/// A view whose content starts at its top, as a page reads: the document of a scroll view or a
/// layer laid out from the top down.
final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// A table of a window of its own that has no use for Escape: Escape goes to its window, which
/// closes (the log, the keyboard shortcuts).
final class EscapingTable: NSTableView {
    override func cancelOperation(_ sender: Any?) {
        window?.cancelOperation(sender)
    }
}

/// Makes `table` a list of one column, `column` its identifier, without a header, in the style
/// `style`, in `scroll`, a scroll view without a border or a background of its own, whose
/// scroller shows while it scrolls. A list of the inset style has no background of its own
/// either; a source list keeps the one AppKit gives it.
@MainActor
func setUpList(_ table: NSTableView, in scroll: NSScrollView, column: String, style: NSTableView.Style = .inset) {
    table.addTableColumn(NSTableColumn(identifier: .init(column)))
    table.headerView = nil
    table.style = style
    if style == .inset { table.backgroundColor = .clear }
    scroll.documentView = table
    scroll.hasVerticalScroller = true
    scroll.autohidesScrollers = true
    scroll.borderType = .noBorder
    scroll.drawsBackground = false
}

/// A row of an outline drawn from the model's rows: its id, which names it across events, the index
/// of the row that holds it, and whether it holds rows, which open and close.
protocol OutlineRow {
    var id: String { get }
    var parent: Int? { get }
    var holds: Bool { get }
}

/// Which rows of outlines are open, by the rows' ids, the user's, kept in the user defaults: those
/// open, or those closed where every row opens unless closed. The outlines of one view may share
/// one, as the groups of branches of the sidebar do.
@MainActor
final class OpenRows {
    /// What the ids kept name: the rows open, or the rows closed, every other row open.
    enum Kept {
        case open
        case closed
    }

    private let kept: Kept
    /// The rows open or closed, as `kept` says, by their ids.
    private var ids: Set<String> = []
    /// Where the user defaults keep `ids`; none where they are not kept.
    private var key: String?
    /// The outline is being changed from an event, not by the user: a row that opens or closes is
    /// kept so, but not written to the user defaults.
    var applying = false

    init(keeping kept: Kept) {
        self.kept = kept
    }

    /// Reads the rows open or closed from the user defaults under `key`, where they are kept from
    /// now on.
    func read(_ key: String?) {
        self.key = key
        ids = KeptRows.read(key)
    }

    func isOpen(_ id: String) -> Bool {
        ids.contains(id) == (kept == .open)
    }

    func mark(_ id: String, open: Bool) {
        if open == (kept == .open) { ids.insert(id) } else { ids.remove(id) }
    }

    /// Forgets the rows that are not of `shown`, as rows leave the outlines.
    func forget(allBut shown: Set<String>) {
        ids.formIntersection(shown)
    }

    /// Writes the rows open or closed to the user defaults.
    func write() {
        KeptRows.write(ids, key)
    }
}

/// The rows of an outline view, as the model lists them, a row before those it holds, and what the
/// outline view asks of them, each found by a row's id: an item per row, one object per id kept
/// while the model lists it, as an outline view needs, and the rows each row holds. Which rows are
/// open is kept in its `OpenRows`.
@MainActor
final class OutlineRows<Row: OutlineRow> {
    /// The item of a row, by the row's id.
    final class Node {
        let id: String
        init(_ id: String) {
            self.id = id
        }
    }

    private(set) var rows: [Row] = []
    /// The rows each row holds, by their indexes in `rows`, and those at the top under nil.
    private var held: [Int?: [Int]] = [:]
    /// The index in `rows` of each row, by its id.
    private var indexes: [String: Int] = [:]
    private var nodes: [String: Node] = [:]
    /// Which rows are open, the outline's own or shared with others.
    let openRows: OpenRows

    var applying: Bool {
        get { openRows.applying }
        set { openRows.applying = newValue }
    }

    init(keeping kept: OpenRows.Kept) {
        openRows = OpenRows(keeping: kept)
    }

    init(sharing openRows: OpenRows) {
        self.openRows = openRows
    }

    /// Reads the rows open or closed from the user defaults under `key`, where they are kept from
    /// now on.
    func read(_ key: String?) {
        openRows.read(key)
    }

    /// Takes `rows` as those the outline shows, which its next `reloadData` draws, and keeps the
    /// items of those alone.
    func set(_ rows: [Row]) {
        self.rows = rows
        held = Dictionary(grouping: rows.indices, by: { rows[$0].parent })
        indexes = Dictionary(rows.indices.map { (rows[$0].id, $0) }, uniquingKeysWith: { first, _ in first })
        nodes = nodes.filter { indexes[$0.key] != nil }
    }

    /// The item of the row of `id`, the same object in every event.
    func node(_ id: String) -> Node {
        if let node = nodes[id] { return node }
        let node = Node(id)
        nodes[id] = node
        return node
    }

    func node(at index: Int) -> Node {
        node(rows[index].id)
    }

    /// The index in `rows` of the row of `item`, if it is still shown.
    func index(of item: Any?) -> Int? {
        (item as? Node).flatMap { indexes[$0.id] }
    }

    func row(of item: Any?) -> Row? {
        index(of: item).map { rows[$0] }
    }

    /// How many rows `item` holds, and how many are at the top for nil: the outline view's
    /// `numberOfChildrenOfItem`.
    func count(under item: Any?) -> Int {
        under(item).count
    }

    /// The item of the row at `index` of those `item` holds: the outline view's `child`.
    func child(_ index: Int, of item: Any?) -> Node {
        node(at: under(item)[index])
    }

    private func under(_ item: Any?) -> [Int] {
        guard let item else { return held[nil] ?? [] }
        return index(of: item).flatMap { held[$0] } ?? []
    }

    /// Opens the rows the user left open whose holders are open, after a `reloadData`.
    func open(in outline: NSOutlineView) {
        for (index, row) in rows.enumerated() where row.holds && openRows.isOpen(row.id) {
            if let parent = row.parent, !outline.isItemExpanded(node(at: parent)) { continue }
            outline.expandItem(node(at: index))
        }
    }

    /// Opens the rows that hold the row at `index`, the outermost first, which stay open.
    func reveal(_ index: Int, in outline: NSOutlineView) {
        var holders: [Int] = []
        var parent = rows[index].parent
        while let holder = parent {
            holders.append(holder)
            parent = rows[holder].parent
        }
        for holder in holders.reversed() {
            openRows.mark(rows[holder].id, open: true)
            outline.expandItem(node(at: holder))
        }
    }

    /// The outline opened or closed the row of `notification`'s item, as its delegate's
    /// `outlineViewItemDidExpand` and `outlineViewItemDidCollapse` say: it is kept so, and written
    /// to the user defaults where the user did it.
    func toggled(_ notification: Notification, open: Bool) {
        guard let node = notification.userInfo?["NSObject"] as? Node else { return }
        openRows.mark(node.id, open: open)
        if !applying { openRows.write() }
    }
}

/// The sizes the views share, on a grid of 4 points.
enum Metrics {
    /// The height of the header row over a pane: the count of the commits, a file's path.
    static let header: CGFloat = 36
    /// The space between the edge of a pane and its text.
    static let inset: CGFloat = 12
    /// The radius of a box of content, such as a banner or a list in a dialog.
    static let radius: CGFloat = 8
}

/// A horizontal line between two parts of a view.
@MainActor
func separator() -> NSBox {
    let line = NSBox()
    line.boxType = .separator
    line.translatesAutoresizingMaskIntoConstraints = false
    line.height(1)
    return line
}

/// The header row over a pane: `views` in a row, inset from the edges, over a line.
@MainActor
func paneHeader(_ views: [NSView], spacing: CGFloat = 8, leading: CGFloat = Metrics.inset) -> NSView {
    let header = NSView()
    let stack = row(views, spacing: spacing)
    stack.edgeInsets = NSEdgeInsets(top: 0, left: leading, bottom: 0, right: Metrics.inset)
    stack.pin(to: header)
    let line = separator()
    header.addSubview(line)
    NSLayoutConstraint.activate([
        line.leadingAnchor.constraint(equalTo: header.leadingAnchor),
        line.trailingAnchor.constraint(equalTo: header.trailingAnchor),
        line.bottomAnchor.constraint(equalTo: header.bottomAnchor),
    ])
    header.height(Metrics.header)
    return header
}

/// A secondary label of the size of a pane's header.
@MainActor
func headerLabel(_ identifier: String) -> NSTextField {
    let label = NSTextField(labelWithString: "")
    label.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
    label.textColor = .secondaryLabelColor
    label.lineBreakMode = .byTruncatingTail
    label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    label.setAccessibilityIdentifier(identifier)
    return label
}

/// The count of a list in its pane's header, after its title, which gives way before it does.
@MainActor
func countLabel(_ identifier: String) -> NSTextField {
    let count = headerLabel(identifier)
    count.setContentCompressionResistancePriority(.required, for: .horizontal)
    return count
}

/// A warning: `text`, in secondary text with `identifier`, after a yellow triangle on its first
/// line's baseline. Where `width` is given, the row wraps within it: the text within what the
/// triangle and the space after it leave.
@MainActor
func warningRow(_ text: NSTextField, identifier: String, within width: CGFloat? = nil) -> NSStackView {
    if let width { text.preferredMaxLayoutWidth = width - 24 }
    text.textColor = .secondaryLabelColor
    text.setAccessibilityIdentifier(identifier)
    let warning = row([symbol("exclamationmark.triangle.fill", color: .systemYellow), text], spacing: 4)
    warning.alignment = .firstBaseline
    return warning
}

/// What a detail pane shows while nothing is selected: the area's `icon`, 44 points, over `label`,
/// centred, which has `identifier`, with `under` under them where given, in the middle of the view
/// returned.
@MainActor
func placeholderPane(icon: SidebarIcon, label: NSTextField, identifier: String, under: NSView? = nil) -> NSView {
    let image = NSImageView()
    image.image = icon.image(.default)
    image.image?.size = NSSize(width: 44, height: 44)
    let middle = placeholderColumn(image, label, identifier: identifier, under: under)
    let pane = NSView()
    middle.translatesAutoresizingMaskIntoConstraints = false
    pane.addSubview(middle)
    NSLayoutConstraint.activate([
        middle.centerXAnchor.constraint(equalTo: pane.centerXAnchor),
        middle.centerYAnchor.constraint(equalTo: pane.centerYAnchor),
        middle.widthAnchor.constraint(lessThanOrEqualTo: pane.widthAnchor, constant: -40),
    ])
    return pane
}

/// What a pane shows while it has nothing to show: `image`, tinted tertiary, over `label`, in
/// secondary text, centred, which has `identifier`, with `under` under them where given, 16
/// points under the label.
@MainActor
func placeholderColumn(_ image: NSImageView, _ label: NSTextField, identifier: String,
                       under: NSView? = nil) -> NSStackView {
    image.contentTintColor = .tertiaryLabelColor
    label.textColor = .secondaryLabelColor
    label.alignment = .center
    label.setAccessibilityIdentifier(identifier)
    let middle = column([image, label] + (under.map { [$0] } ?? []), spacing: 12)
    middle.alignment = .centerX
    if under != nil { middle.setCustomSpacing(16, after: label) }
    return middle
}

extension NSScrollView {
    /// Makes the scroll view borderless and without a background of its own, with the scrollers
    /// of `horizontal` and `vertical`, which show while it scrolls.
    func borderless(horizontal: Bool = false, vertical: Bool = false) {
        hasHorizontalScroller = horizontal
        hasVerticalScroller = vertical
        autohidesScrollers = true
        borderType = .noBorder
        drawsBackground = false
    }
}

/// Makes `table` a list of rows 44 points tall, of one column, `column` its identifier and
/// `identifier` the table's, in `scroll`, whose rows `owner` gives and whose selection it is told of.
@MainActor
func setUpRows(_ table: NSTableView, in scroll: NSScrollView,
               of owner: some NSTableViewDataSource & NSTableViewDelegate, column: String, identifier: String) {
    setUpList(table, in: scroll, column: column)
    table.tableColumns[0].resizingMask = .autoresizingMask
    table.rowHeight = 44
    table.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
    table.allowsEmptySelection = true
    table.dataSource = owner
    table.delegate = owner
    table.setAccessibilityIdentifier(identifier)
}

/// Makes `outline` an outline of one column, `column` its identifier and `identifier` the
/// outline's, in `scroll`, as wide as the scroll view whatever the indent of its rows, whose rows
/// `owner` gives and whose selection it is told of.
@MainActor
func setUpOutline(_ outline: NSOutlineView, in scroll: NSScrollView,
                  of owner: some NSOutlineViewDataSource & NSOutlineViewDelegate, column: String,
                  identifier: String) {
    setUpList(outline, in: scroll, column: column)
    outline.outlineTableColumn = outline.tableColumns.first
    outline.tableColumns[0].resizingMask = .autoresizingMask
    outline.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
    outline.autoresizesOutlineColumn = false
    outline.allowsEmptySelection = true
    outline.dataSource = owner
    outline.delegate = owner
    outline.setAccessibilityIdentifier(identifier)
}

extension NSOutlineView {
    /// Opens or closes `item`, that of the row clicked, as its triangle does, and with Option
    /// everything under it; a click on the triangle, which opens or closes it by itself, is left
    /// to it.
    func toggleClicked(_ item: Any) {
        let event = NSApp.currentEvent
        if let event, frameOfOutlineCell(atRow: clickedRow).contains(convert(event.locationInWindow, from: nil)) {
            return
        }
        let all = event?.modifierFlags.contains(.option) == true
        if isItemExpanded(item) {
            collapseItem(item, collapseChildren: all)
        } else {
            expandItem(item, expandChildren: all)
        }
    }
}

/// The selection of the rows of `table` as the model says it, set from an event: while it is, the
/// table's delegate sends nothing for it; a change of the person's that sends nothing, such as a
/// click on no row, selects again what the model selects.
@MainActor
final class TableSelection {
    private let table: NSTableView
    /// The rows the model selects, as last set.
    private var rows = IndexSet()
    /// The selection is being set from an event, not by the person.
    private(set) var applying = false

    init(of table: NSTableView) {
        self.table = table
    }

    /// Draws the rows again, the selection the table keeps meanwhile not the person's.
    func reload() {
        applying = true
        table.reloadData()
        applying = false
    }

    /// Selects `rows`, those the model selects, where the table has others selected: true where it
    /// did. The rows already so are left as they are, which keeps the row ⇧ extends the selection
    /// from.
    @discardableResult
    func select(_ rows: IndexSet) -> Bool {
        self.rows = rows
        guard rows != table.selectedRowIndexes else { return false }
        applying = true
        table.selectRowIndexes(rows, byExtendingSelection: false)
        applying = false
        return true
    }

    /// Selects the row `row` alone, or none, and scrolls it into sight where it newly selected it.
    func select(row: Int?) {
        guard select(row.map { IndexSet(integer: $0) } ?? IndexSet()), let row else { return }
        table.scrollRowToVisible(row)
    }

    /// The selection changed: where the person changed it, `send` sends it, true where it did;
    /// where it sent nothing, `restore` selects again what the model selects, by default the rows
    /// last set.
    func changed(restore: (() -> Void)? = nil, send: () -> Bool) {
        guard !applying, !send() else { return }
        if let restore { restore() } else { select(rows) }
    }
}

/// Puts `header` over `scroll`, the list, in `pane`, under its safe area, each as wide as the pane
/// and the list taking the room left.
@MainActor
func placeList(_ scroll: NSScrollView, under header: [NSView], in pane: NSView) {
    scroll.automaticallyAdjustsContentInsets = false
    scroll.contentInsets = NSEdgeInsets(top: 4, left: 0, bottom: 8, right: 0)
    let stack = column(header + [scroll], spacing: 0)
    for part in stack.arrangedSubviews {
        part.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
    }
    scroll.setContentHuggingPriority(.init(1), for: .vertical)
    stack.translatesAutoresizingMaskIntoConstraints = false
    pane.addSubview(stack)
    NSLayoutConstraint.activate([
        stack.topAnchor.constraint(equalTo: pane.safeAreaLayoutGuide.topAnchor),
        stack.leadingAnchor.constraint(equalTo: pane.leadingAnchor),
        stack.trailingAnchor.constraint(equalTo: pane.trailingAnchor),
        stack.bottomAnchor.constraint(equalTo: pane.bottomAnchor),
    ])
}

/// The bar over a list that holds its search `field`, which takes the bar's width.
@MainActor
func searchBar(_ field: NSSearchField) -> NSStackView {
    field.setContentHuggingPriority(.init(1), for: .horizontal)
    let bar = row([field], spacing: 6)
    bar.edgeInsets = NSEdgeInsets(top: 8, left: Metrics.inset, bottom: 0, right: Metrics.inset)
    return bar
}

/// Sets up `label`, what a list says while its search finds nothing, with `identifier`, in the
/// middle of `scroll`, the list placed in `pane`, hidden until it is given words.
@MainActor
func placeNoMatch(_ label: NSTextField, identifier: String, over scroll: NSScrollView, in pane: NSView) {
    label.textColor = .secondaryLabelColor
    label.alignment = .center
    label.setAccessibilityIdentifier(identifier)
    label.isHidden = true
    label.translatesAutoresizingMaskIntoConstraints = false
    pane.addSubview(label)
    NSLayoutConstraint.activate([
        label.centerXAnchor.constraint(equalTo: scroll.centerXAnchor),
        label.centerYAnchor.constraint(equalTo: scroll.centerYAnchor),
        label.widthAnchor.constraint(lessThanOrEqualTo: scroll.widthAnchor, constant: -32),
    ])
}

/// The image of the SF Symbol `name` at `size` points and `weight`, which VoiceOver reads as
/// `description` where there is one: by default the small chevron or mark of a button.
func symbolImage(_ name: String, size: CGFloat = 10, weight: NSFont.Weight = .semibold,
                 description: String? = nil) -> NSImage? {
    NSImage(systemSymbolName: name, accessibilityDescription: description)?
        .withSymbolConfiguration(.init(pointSize: size, weight: weight))
}

/// An SF Symbol at `size` points, tinted with `color`.
@MainActor
func symbol(_ name: String, size: CGFloat = 12, weight: NSFont.Weight = .regular,
            color: NSColor = .secondaryLabelColor) -> NSImageView {
    let image = NSImageView()
    image.image = symbolImage(name, size: size, weight: weight)
    image.contentTintColor = color
    image.keepsWidth()
    return image
}

/// A view filled with `color`, resolved in the appearance it draws in, with rounded corners
/// where `radius` is set.
final class Fill: NSView {
    var color: NSColor? {
        didSet { if color != oldValue { needsDisplay = true } }
    }

    var radius: CGFloat = 0

    convenience init(_ color: NSColor?, radius: CGFloat = 0) {
        self.init(frame: .zero)
        self.color = color
        self.radius = radius
    }

    override func draw(_: NSRect) {
        guard let color else { return }
        color.setFill()
        if radius > 0 {
            NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
        } else {
            bounds.fill()
        }
    }
}

/// A short text on a tinted capsule: a tag, a count. On the emphasized background of a selected
/// row it is white on a lighter fill, as the row's labels are.
class Badge: NSView {
    let text = NSTextField(labelWithString: "")
    private let fill: Fill
    private let tint: NSColor
    private let image: NSImageView?

    init(_ value: String = "", tint: NSColor, symbolName: String? = nil) {
        fill = Fill(tint.withAlphaComponent(0.16), radius: 4)
        self.tint = tint
        image = symbolName.map { symbol($0, size: 8, weight: .semibold, color: tint) }
        super.init(frame: .zero)
        text.stringValue = value
        text.font = .systemFont(ofSize: 10, weight: .semibold)
        text.textColor = tint
        var parts: [NSView] = [text]
        if let image { parts.insert(image, at: 0) }
        let stack = row(parts, spacing: 3)
        stack.edgeInsets = NSEdgeInsets(top: 1, left: 5, bottom: 1, right: 5)
        // A badge has no size of its own: it is as wide as its stack, which keeps to its word.
        stack.setHuggingPriority(.required, for: .horizontal)
        text.keepsWidth()
        fill.pin(to: self)
        stack.pin(to: self)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// Draws the badge for a row that is selected and emphasized, or for one that is not.
    func emphasize(_ emphasized: Bool) {
        let color = emphasized ? NSColor.alternateSelectedControlTextColor : tint
        text.textColor = color
        image?.contentTintColor = color
        fill.color = emphasized ? NSColor.white.withAlphaComponent(0.22) : tint.withAlphaComponent(0.16)
    }
}

/// The folder and the name of a file, as a row of files shows them: the folder dimmed, then the
/// name in the primary colour. The folder gives way first, truncated at its head, so the name
/// stays whole for as long as it fits. A truncated folder is as wide as what it shows, its ellipsis
/// at the leading edge and the name right after it, and the room its truncation leaves is after the
/// name.
final class FileName: NSStackView {
    let folder = NSTextField(labelWithString: "")
    let name = NSTextField(labelWithString: "")

    init(size: CGFloat = NSFont.systemFontSize, weight: NSFont.Weight = .regular) {
        super.init(frame: .zero)
        orientation = .horizontal
        spacing = 0
        folder.font = .systemFont(ofSize: size)
        folder.textColor = .secondaryLabelColor
        folder.lineBreakMode = .byTruncatingHead
        folder.alignment = .right
        folder.setContentCompressionResistancePriority(.init(240), for: .horizontal)
        name.font = .systemFont(ofSize: size, weight: weight)
        name.lineBreakMode = .byTruncatingMiddle
        name.setContentCompressionResistancePriority(.init(260), for: .horizontal)
        for part in [folder, name] { part.setContentHuggingPriority(.required, for: .horizontal) }
        addArrangedSubview(folder)
        addArrangedSubview(name)
        setContentHuggingPriority(.init(1), for: .horizontal)
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }

    @available(*, unavailable)
    required init(coder _: NSCoder) {
        fatalError("not used")
    }

    /// Shows `folder`, nil at the top of the working tree, and `name`, the row of `path`, with
    /// the identifier `prefix:path` on the name and `prefix.folder:path` on the folder.
    func show(folder shownFolder: String?, name shownName: String, path: String, prefix: String) {
        folder.show(shownFolder)
        name.stringValue = shownName
        name.setAccessibilityIdentifier("\(prefix):\(path)")
        folder.setAccessibilityIdentifier("\(prefix).folder:\(path)")
        // The frames of the last layout fit the strings shown before.
        needsLayout = true
    }

    /// A label truncated in a wider frame draws the room left over before its ellipsis: once the
    /// constraints have placed them, a truncated folder is narrowed to what it shows and the name
    /// moved to its end. The frames alone change, so the width the row gives stays what it was.
    override func layout() {
        super.layout()
        guard let fitted = truncatedFolderWidth(room: folder.frame.width), fitted < folder.frame.width else {
            return
        }
        // The frames overlap by the labels' insets, which the stack aligns by.
        let overlap = folder.frame.maxX - name.frame.minX
        folder.frame.size.width = fitted
        name.frame.origin.x = folder.frame.maxX - overlap
    }

    /// The width of the folder shortened at its head to `room`, or nil where the whole folder fits
    /// or there is none.
    private func truncatedFolderWidth(room: CGFloat) -> CGFloat? {
        guard !folder.isHidden, let cell = folder.cell?.copy() as? NSCell else { return nil }
        if folder.intrinsicContentSize.width <= room { return nil }
        let whole = Array(folder.stringValue)
        // The width a label needs to draw `kept` characters of the folder's end after an ellipsis
        // untruncated: its text and insets, and a point more, which AppKit's truncation asks.
        func width(_ kept: Int) -> CGFloat {
            cell.stringValue = "…" + String(whole.suffix(kept))
            return cell.cellSize.width.rounded(.up) + 1
        }
        // The most characters that fit, found by halving.
        var fits = 0
        var low = 1
        var high = whole.count
        while low <= high {
            let kept = (low + high) / 2
            if width(kept) <= room {
                fits = kept
                low = kept + 1
            } else {
                high = kept - 1
            }
        }
        // Where not even the ellipsis fits, the folder keeps its insets alone and draws nothing.
        let insets = folder.frame.width - folder.alignmentRect(forFrame: folder.frame).width
        return min(max(room, 0), width(0) > room ? insets : width(fits))
    }
}

/// The initials of an author on a tinted circle, `size` points wide. On the emphasized background
/// of a selected row they are white on a lighter circle.
final class Avatar: NSView {
    let text = NSTextField(labelWithString: "")
    private let fill: Fill

    init(size: CGFloat) {
        fill = Fill(NSColor.controlAccentColor.withAlphaComponent(0.18), radius: size / 2)
        super.init(frame: .zero)
        text.font = .systemFont(ofSize: (size * 0.4).rounded(), weight: .semibold)
        text.textColor = .controlAccentColor
        text.alignment = .center
        fill.pin(to: self)
        text.translatesAutoresizingMaskIntoConstraints = false
        addSubview(text)
        NSLayoutConstraint.activate([
            text.centerXAnchor.constraint(equalTo: centerXAnchor),
            text.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        translatesAutoresizingMaskIntoConstraints = false
        width(size)
        height(size)
        keepsWidth()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// Shows `initials`; without them the circle is hidden.
    func show(_ initials: String?) {
        text.stringValue = initials ?? ""
        isHidden = initials?.isEmpty ?? true
    }

    /// Draws the circle for a row that is selected and emphasized, or for one that is not.
    func emphasize(_ emphasized: Bool) {
        text.textColor = emphasized ? .alternateSelectedControlTextColor : .controlAccentColor
        fill.color = emphasized ? NSColor.white.withAlphaComponent(0.22)
            : NSColor.controlAccentColor.withAlphaComponent(0.18)
    }
}

/// Two panes side by side with a thin divider the user drags. Each pane keeps its minimum width;
/// the first keeps its own as the window resizes, and the second takes the change. The divider
/// starts where the user left it, else at `position`, once the view is first laid out
/// (docs/adr/index.md#0154).
final class SplitView: NSSplitView {
    /// Where the divider is put at the first layout, nil once it is.
    private var position: CGFloat?
    private let first: NSView
    private let second: NSView
    /// The first pane's width when it was last hidden, which it has again when it shows.
    private var firstWidth: CGFloat
    /// Where the user defaults keep the divider of this split view. None while a UI script drives
    /// the app: a session starts at the same widths every time.
    private let key: String?

    init(_ name: String, _ first: NSView, _ second: NSView, minimums: (first: CGFloat, second: CGFloat),
         position: CGFloat) {
        key = UIScript.drives ? nil : "dividers." + name
        var start = position
        if let key, let kept = UserDefaults.standard.array(forKey: key) as? [Double], kept.count == 1 {
            start = CGFloat(kept[0])
        }
        self.position = start
        self.first = first
        self.second = second
        firstWidth = start
        super.init(frame: .zero)
        isVertical = true
        dividerStyle = .thin
        addArrangedSubview(first)
        addArrangedSubview(second)
        first.widthAnchor.constraint(greaterThanOrEqualToConstant: minimums.first).isActive = true
        second.widthAnchor.constraint(greaterThanOrEqualToConstant: minimums.second).isActive = true
        hold()
    }

    /// The first pane keeps its width as the window resizes.
    private func hold() {
        for (index, pane) in arrangedSubviews.enumerated() {
            setHoldingPriority(.init(pane === second ? 250 : 260), forSubviewAt: index)
        }
    }

    /// Hides or shows the first pane: hidden, it leaves the split view with the divider, and comes
    /// back as wide as it was.
    func hideFirst(_ hidden: Bool) {
        guard arrangedSubviews.contains(first) == hidden else { return }
        if hidden {
            if first.frame.width > 0 { firstWidth = first.frame.width }
            removeArrangedSubview(first)
            first.removeFromSuperview()
        } else {
            insertArrangedSubview(first, at: 0)
            layoutSubtreeIfNeeded()
            setPosition(firstWidth, ofDividerAt: 0)
        }
        hold()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// A drag of the divider ends here: the divider is kept as the user left it, while both panes
    /// show.
    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        guard let key, arrangedSubviews.count == 2 else { return }
        UserDefaults.standard.set([Double(first.frame.maxX)], forKey: key)
    }

    override func layout() {
        super.layout()
        guard let start = position, bounds.width > 0 else { return }
        position = nil
        if arrangedSubviews.count == 2 { setPosition(start, ofDividerAt: 0) }
    }
}
