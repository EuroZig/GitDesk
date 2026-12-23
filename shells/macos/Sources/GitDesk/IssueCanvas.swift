// What the board and the graph of the issues share: the view their cards stand in, which takes the
// focus and the arrow keys (`IssueCanvas`), a card, which takes the clicks on its texts and
// draws its background as a row's (`IssueCardView`), and what a click, a double click or an arrow
// key on the cards sends (`Core.selectIssue`, `Core.openIssue`, `Core.stepIssue`).

import AppKit
import CGitDesk

/// The view the cards stand in, the board's columns' or the graph's canvas. It takes the focus on a
/// click, and an arrow key steps among the cards; it says when the focus came or went and when its
/// window became the key one or stopped being it, which draws the selection again.
class IssueCanvas: NSView {
    var moved: (gd_StepWay) -> Void = { _ in }
    /// The focus came or went, or the window became the key one or stopped being it.
    var focused: () -> Void = {}

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    /// The selection is drawn as a row's is: emphasized while the canvas has the focus in the key
    /// window.
    var emphasized: Bool {
        window?.isKeyWindow == true && window?.firstResponder === self
    }

    /// A click on a card: the canvas takes the focus.
    func focus() {
        window?.makeFirstResponder(self)
    }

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

    /// Draws the selection of `cards`, the cards that stand in the canvas, as its focus has it.
    func emphasize<Card: IssueCardView>(_ cards: some Sequence<Card>) {
        let emphasized = emphasized
        for card in cards { card.emphasize(emphasized) }
    }

    override func mouseDown(with _: NSEvent) {
        focus()
    }

    override func keyDown(with event: NSEvent) {
        if let way = Self.way(of: event) { moved(way) } else { super.keyDown(with: event) }
    }

    /// The way an arrow key steps among the cards.
    private static func way(of event: NSEvent) -> gd_StepWay? {
        switch event.specialKey {
        case .upArrow: GD_StepWay_up
        case .downArrow: GD_StepWay_down
        case .leftArrow: GD_StepWay_left
        case .rightArrow: GD_StepWay_right
        default: nil
        }
    }
}

/// What a click, a double click or an arrow key on an issue's card of the board or the graph sends,
/// where `shown`, the event the cards are drawn from, offers it.
extension Core {
    /// A click on the card of the issue `id`, which is `selected` or not: the issue is selected.
    func selectIssue(_ id: String, selected: Bool, in shown: Shown?) {
        guard let shown, shown.can(GD_ACTION_issue_select), !selected else { return }
        send(id, gd_send_issue_select)
    }

    /// A double click on the card of the issue `id`: selected, and its detail shown again where it
    /// was hidden.
    func openIssue(_ id: String, in shown: Shown?) {
        guard let shown, shown.can(GD_ACTION_issue_open) else { return }
        send(id, gd_send_issue_open)
    }

    /// An arrow key: the core selects the issue whose card is the nearest to the selected one's that
    /// way, in the board's columns or across the graph's grid.
    func stepIssue(_ way: gd_StepWay, in shown: Shown?) {
        guard let shown, shown.can(GD_ACTION_issue_step) else { return }
        send(gd_IssueStep(way: way), gd_send_issue_step)
    }
}

/// A card of the board or the graph. It takes the clicks on its texts, and is drawn as a row is: a
/// rounded box of the control background framed by a separator, or selected, of the selection's
/// colour, emphasized while its canvas has the focus in the key window. A click and VoiceOver's
/// press run `clicked`; the second click of a double click runs `opened` alone, as the first
/// selected the card and opening selects it too.
class IssueCardView: NSView {
    var clicked: () -> Void = {}
    var opened: () -> Void = {}
    /// Its canvas has the focus in the key window.
    private(set) var emphasized = false

    /// It is drawn selected.
    var drawnSelected: Bool { false }

    /// Its texts drawn on its background, as the background's style has them.
    func restyle(_: NSView.BackgroundStyle) {}

    /// Draws the selection for a canvas that has the focus in the key window, or not.
    func emphasize(_ given: Bool) {
        emphasized = given
        restyle(drawnSelected && given ? .emphasized : .normal)
        needsDisplay = true
    }

    /// The card takes the clicks on its texts.
    override func hitTest(_ point: NSPoint) -> NSView? {
        frame.contains(point) ? self : nil
    }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { opened() } else { clicked() }
    }

    override func accessibilityPerformPress() -> Bool {
        clicked()
        return true
    }

    override func draw(_: NSRect) {
        let selected = drawnSelected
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
