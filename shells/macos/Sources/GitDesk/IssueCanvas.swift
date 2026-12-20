// What the board and the graph of the issues share: the view their cards stand in, which takes the
// focus and the arrow keys (`IssueCanvas`), and a card, which takes the clicks on its texts and
// draws its background as a row's (`IssueCardView`).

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

    override func mouseDown(with _: NSEvent) {
        focus()
    }

    override func keyDown(with event: NSEvent) {
        if let way = Self.way(of: event) { moved(way) } else { super.keyDown(with: event) }
    }

    /// The way an arrow key steps among the cards.
    static func way(of event: NSEvent) -> gd_StepWay? {
        switch event.specialKey {
        case .upArrow: GD_StepWay_up
        case .downArrow: GD_StepWay_down
        case .leftArrow: GD_StepWay_left
        case .rightArrow: GD_StepWay_right
        default: nil
        }
    }
}

/// A card of the board or the graph. It takes the clicks on its texts, and is drawn as a row is: a
/// rounded box of the control background framed by a separator, or selected, of the selection's
/// colour, emphasized while its canvas has the focus in the key window.
class IssueCardView: NSView {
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
