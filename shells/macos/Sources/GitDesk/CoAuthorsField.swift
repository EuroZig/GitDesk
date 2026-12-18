// The field Co-Authors of the commit form, as GitHub Desktop's: a token field of the people the
// next commit names in its `Co-Authored-By` trailers, the model's `coAuthors.people`, under the
// button that shows and hides it, and the list under what is typed of the people the core offers
// for it, `coAuthors.offered` (docs/ux/macos-conventions.md, "The co-authors of a commit"). The
// tokens are the core's: a keystroke, a pick, Return and a token deleted each send an action, and
// the next event says who the co-authors are.

import AppKit
import CGitDesk

/// A co-author as a token of the field: their name shown, by their e-mail.
final class CoAuthorToken: NSObject {
    let name: String
    let email: String

    init(name: String, email: String) {
        self.name = name
        self.email = email
    }
}

/// The label Co-Authors and the token field, in one row, hidden while the model has no field. What
/// is typed after the tokens is sent with each keystroke, `commit.coAuthors.type`; a row of the list
/// picked by ↓, ↑, Return, Tab or a click sends `commit.coAuthors.pick`; Return and a comma send
/// `commit.coAuthors.take`, which takes a name with an e-mail typed whole; a token deleted, by
/// Delete as a token field deletes one, sends `commit.coAuthors.remove` with its place.
@MainActor
final class CoAuthorsField: NSObject, NSTokenFieldDelegate {
    let view: NSStackView
    let field = NSTokenField()
    private let core: Core
    private let list = CompletionList()
    private var shown: Shown?
    /// The co-authors of the last event, the tokens the field holds.
    private var people: [CoAuthorToken] = []
    /// The people offered for what is typed, as the list's rows.
    private var offered: [CompletionList.Row] = []
    /// What was typed after the tokens and sent last.
    private var typed = ""
    /// What a pick or a take sent last would turn into a co-author, which goes from the field once
    /// the event that adds them comes.
    private var consumed: String?
    /// What was typed when Escape closed the list, which stays closed until the text changes.
    private var dismissedAt: String?
    /// The field shows what the core holds, which it sends nothing of.
    private var applying = false
    /// The button that shows the field was clicked: the field takes the focus once it shows.
    var focusOnShow = false

    init(core: Core) {
        self.core = core
        let title = NSTextField(labelWithString: text(GD_TEXT_co_authors))
        title.textColor = .secondaryLabelColor
        title.setContentHuggingPriority(.required, for: .horizontal)
        title.setContentCompressionResistancePriority(.required, for: .horizontal)
        view = row([title, field], spacing: 6)
        super.init()
        view.alignment = .firstBaseline
        view.isHidden = true
        field.delegate = self
        field.tokenStyle = .rounded
        field.tokenizingCharacterSet = CharacterSet(charactersIn: ",")
        field.placeholderString = text(GD_TEXT_co_authors_placeholder)
        field.setAccessibilityIdentifier("commit.coAuthors")
        field.setAccessibilityLabel(text(GD_TEXT_co_authors))
        // One line, which scrolls sideways where the tokens are more than it shows.
        field.cell?.wraps = false
        field.cell?.isScrollable = true
        field.setContentHuggingPriority(.init(1), for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        list.picks = true
        list.picked = { [weak self] row in self?.pick(row) }
        list.dismissed = { [weak self] in self?.dismissedAt = self?.typed }
    }

    /// Shows `model`, the field of the last event, or hides the row where it is null.
    func render(_ model: gd_CoAuthorsField?, in shown: Shown) {
        self.shown = shown
        guard let model else { return hide() }
        let opened = view.isHidden
        view.isHidden = false
        field.isEnabled = shown.can(GD_ACTION_commit_coAuthors_type)
        let given = GitDesk.list(model.people, model.people_len).map { (name: text($0.name), email: text($0.email)) }
        let added = given.contains { who in !people.contains { $0.email == who.email } }
        if given.map(\.email) != people.map(\.email) || given.map(\.name) != people.map(\.name) {
            people = given.map { who in
                people.first { $0.email == who.email && $0.name == who.name }
                    ?? CoAuthorToken(name: who.name, email: who.email)
            }
        }
        if tokensShown().map({ $0?.email }) != people.map(\.email) { showTokens(dropping: added ? consumed : nil) }
        if added { consumed = nil }
        if opened, focusOnShow, let window = field.window { window.makeFirstResponder(field) }
        focusOnShow = false
        offered = GitDesk.list(model.offered, model.offered_len).map {
            CompletionList.Row(kind: GD_CompletionKind_person, insert: text($0.name), detail: text($0.email),
                               spoken: text($0.name), spaced: false, code: false)
        }
        showList()
    }

    /// The row goes, and the field's people with it; a field being typed into lets go of the focus.
    private func hide() {
        list.close()
        if !view.isHidden, field.currentEditor() != nil { field.window?.makeFirstResponder(nil) }
        view.isHidden = true
        people = []
        typed = ""
        consumed = nil
        dismissedAt = nil
        if (field.objectValue as? [Any])?.isEmpty == false { field.objectValue = [] }
    }

    /// The editor of the field while it is typed into.
    private var editor: NSTextView? {
        field.currentEditor() as? NSTextView
    }

    /// The co-authors of the tokens the field shows, in their order, nil for a token of a text.
    private func tokensShown() -> [CoAuthorToken?] {
        guard let editor, let storage = editor.textStorage else {
            return (field.objectValue as? [Any] ?? []).map { $0 as? CoAuthorToken }
        }
        var tokens: [CoAuthorToken?] = []
        storage.enumerateAttribute(.attachment, in: NSRange(location: 0, length: storage.length)) { value, _, _ in
            guard let attachment = value as? NSTextAttachment else { return }
            tokens.append((attachment.attachmentCell as? NSCell)?.representedObject as? CoAuthorToken)
        }
        return tokens
    }

    /// What the field holds after its tokens, as it is typed.
    private func typedShown() -> String {
        (editor?.string ?? "").replacingOccurrences(of: "\u{FFFC}", with: "")
    }

    /// The field shows the tokens of `people`, and what is typed after them but for `dropping`, the
    /// text a co-author added was made of, which the core let go of as it added them.
    private func showTokens(dropping: String?) {
        applying = true
        defer { applying = false }
        let editing = editor != nil
        let kept = editing && typedShown() != dropping ? typedShown() : ""
        field.objectValue = people
        guard editing, let editor else { return }
        editor.setSelectedRange(NSRange(location: (editor.string as NSString).length, length: 0))
        if !kept.isEmpty { editor.insertText(kept, replacementRange: editor.selectedRange()) }
        typed = kept
    }

    /// The list of the people offered under what is typed, while the field is typed into and
    /// Escape didn't close it for this text.
    private func showList() {
        guard let editor, editor.window?.firstResponder === editor, !offered.isEmpty, typed != dismissedAt else {
            return list.close()
        }
        list.show(offered, word: typedShown(), in: editor)
    }

    private func can(_ action: gd_action_id) -> Bool {
        shown?.can(action) == true
    }

    private func send(typed now: String) {
        typed = now
        guard can(GD_ACTION_commit_coAuthors_type) else { return }
        core.send(gd_send_commit_coAuthors_type) { lend in gd_CoAuthorTyped(typed: lend(now)) }
    }

    private func pick(_ row: Int) {
        guard can(GD_ACTION_commit_coAuthors_pick) else { return }
        consumed = typed
        core.send(gd_ValuePick(row: UInt32(row)), gd_send_commit_coAuthors_pick)
    }

    /// What is typed taken whole as a name and an e-mail, which the core makes a co-author of where
    /// it is one.
    private func take() {
        guard !typed.isEmpty, can(GD_ACTION_commit_coAuthors_take) else { return }
        consumed = typed
        core.send(gd_send_commit_coAuthors_take)
    }

    // ---- the token field's delegate ----

    func tokenField(_: NSTokenField, displayStringForRepresentedObject object: Any) -> String? {
        (object as? CoAuthorToken)?.name ?? object as? String
    }

    /// A token is no text to edit: it is deleted, and typed again.
    func tokenField(_: NSTokenField, editingStringForRepresentedObject _: Any) -> String? {
        nil
    }

    /// A comma takes what is typed, which leaves the field as the core says, and makes no token of
    /// its own: the core's co-authors are the tokens.
    func tokenField(_: NSTokenField, shouldAdd tokens: [Any], at _: Int) -> [Any] {
        guard !applying else { return tokens }
        if tokens.contains(where: { $0 is String }) {
            take()
            send(typed: "")
        }
        return tokens.filter { $0 is CoAuthorToken }
    }

    /// A keystroke: what is typed after the tokens, and each token deleted, the last first, so each
    /// place is one of the core's; the tokens left are the field's people until the next event.
    func controlTextDidChange(_: Notification) {
        guard !applying, editor != nil else { return }
        let kept = Set(tokensShown().compactMap { $0?.email })
        let removed = people.indices.filter { !kept.contains(people[$0].email) }
        if !removed.isEmpty, can(GD_ACTION_commit_coAuthors_remove) {
            for place in removed.reversed() {
                core.send(gd_CoAuthorPlace(coAuthor: UInt32(place)), gd_send_commit_coAuthors_remove)
                people.remove(at: place)
            }
        }
        let now = typedShown()
        if now != typed { send(typed: now) }
        if dismissedAt != nil, now != dismissedAt { dismissedAt = nil }
    }

    /// The list takes ↓, ↑, Return, Tab and Escape while it shows; else Return takes what is typed.
    func control(_: NSControl, textView _: NSTextView, doCommandBy selector: Selector) -> Bool {
        if list.command(selector) { return true }
        guard selector == #selector(NSResponder.insertNewline(_:)), !typed.isEmpty else { return false }
        take()
        return true
    }

    /// The field left: the list closes, what is typed is taken where it is a co-author, and goes
    /// otherwise, as the field turns it into a token of its own, which the core's tokens replace.
    func controlTextDidEndEditing(_: Notification) {
        list.close()
        dismissedAt = nil
        if !typed.isEmpty {
            take()
            send(typed: "")
        }
        applying = true
        defer { applying = false }
        if tokensShown().map({ $0?.email }) != people.map(\.email) { field.objectValue = people }
    }
}
