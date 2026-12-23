// The dialogs, as sheets of the window, drawn by their view or the kind of their view model (ADR 0075):
// a confirmation (`ConfirmModel`, `SwitchBranchModel`, `DeleteBranchModel`), a dialog with a form
// (`FormDialogModel`, `NewIssueModel`), one that picks a branch (`BranchPickModel`), and the dialogs
// of their own: the error, about, keyboard shortcuts, log, settings, custom tools, release notes and
// third-party notices, conflicts, branches review, installed command line tool, columns and mirrors
// dialogs, or `UnbuiltSheet` for a view none draws. A dialog is the top view, and
// reads its own entry of the event. The header reads a view model by its type, whichever view has
// it (`gd_model_as_<Type>`, ADR 0130), so a kind names none of its views. A dialog shows the error that led to it.

import AppKit
import CGitDesk

@MainActor
enum Dialogs {
    /// The sheet that draws the view of `shown`.
    static func make(_ shown: Shown, core: Core) -> Sheet {
        let top = shown.top
        switch shown.view {
        case GD_VIEW_ErrorDialog: return ErrorSheet(core: core)
        case GD_VIEW_AboutDialog: return AboutPanel(core: core)
        case GD_VIEW_KeyboardShortcutsDialog: return KeyboardShortcutsPanel(core: core)
        case GD_VIEW_LogDialog: return LogPanel(core: core)
        case GD_VIEW_AppSettingsDialog: return SettingsPanel(core: core)
        case GD_VIEW_CustomToolsDialog: return CustomToolsSheet(core: core)
        case GD_VIEW_ReleaseNotesDialog, GD_VIEW_ThirdPartyNoticesDialog: return ShippedTextSheet(core: core)
        case GD_VIEW_ConflictsDialog: return ConflictsSheet(core: core)
        case GD_VIEW_BranchesReviewDialog: return BranchesReviewSheet(core: core)
        case GD_VIEW_CommandLineToolInstalledDialog: return ToolInstalledSheet(core: core)
        case GD_VIEW_EditColumnsDialog: return ColumnsSheet(core: core)
        case GD_VIEW_EditMirrorsDialog: return MirrorsSheet(core: core)
        default: break
        }
        if let confirm = gd_model_as_ConfirmModel(top)?.pointee {
            return ConfirmSheet(core: core, listsFiles: confirm.files_len != 0)
        }
        if gd_model_as_SwitchBranchModel(top) != nil || gd_model_as_DeleteBranchModel(top) != nil {
            return ConfirmSheet(core: core, listsFiles: false)
        }
        if gd_model_as_FormDialogModel(top) != nil, let form = shown.form {
            return FormSheet(core: core, fields: FormFields.of(form.form_id, core: core))
        }
        if gd_model_as_NewIssueModel(top) != nil, let form = shown.form {
            return NewIssueSheet(core: core, fields: FormFields.of(form.form_id, core: core))
        }
        if gd_model_as_BranchPickModel(top) != nil, let form = shown.form,
           let picks = BranchPickSheet.Picks(form.form_id) {
            return BranchPickSheet(core: core, form: form.form_id, picks: picks)
        }
        return UnbuiltSheet(core: core, view: shown.view)
    }
}

/// The window of a sheet. Escape runs `cancelled`.
final class SheetWindow: NSWindow {
    var cancelled: () -> Void = {}
    /// What the sheet shows over its row of buttons, its fields, top to bottom.
    var body: [NSView] = []

    /// Whether `view` is in the last of `body` that shows, the one over the row of buttons.
    func isLast(_ view: NSView) -> Bool {
        body.last { !$0.isHidden }.map(view.isDescendant) ?? false
    }

    init(width: CGFloat) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: width, height: 10), styleMask: [.titled],
                   backing: .buffered, defer: false)
    }

    override func cancelOperation(_: Any?) {
        cancelled()
    }

    /// Holds `stack`, which fills it, `width` wide where given.
    func hold(_ stack: NSView, width: CGFloat? = nil) {
        let content = NSView()
        stack.pin(to: content)
        if let width { content.width(width) }
        contentView = content
    }

    /// Makes the sheet as large as what it shows.
    func fit() {
        guard let content = contentView else { return }
        content.layoutSubtreeIfNeeded()
        if contentLayoutRect.size != content.fittingSize { setContentSize(content.fittingSize) }
    }
}

/// What every dialog has: a title, a message, a notice, its body, the error that led to it, and
/// its buttons, Cancel and the primary one, after any others, and the list it edits in place,
/// where it has one. Every dialog is as wide as
/// `DialogFrame.width`, but for a confirmation that lists files, the conflicts, the mirrors, the
/// custom tools (all `DialogFrame.wide`) and a text the app ships, which are wider.
@MainActor
class DialogFrame: NSObject, Sheet {
    static let width: CGFloat = 480
    static let wide: CGFloat = 640
    /// The space between the edge of the sheet and what it shows.
    private static let inset: CGFloat = 20
    /// How wide what a dialog shows is, within its insets: of one `width` wide, and of one `wide`.
    static let inner = width - 2 * inset
    static let wideInner = wide - 2 * inset
    let window: SheetWindow
    let core: Core
    /// The list whose rows are edited in place, where the dialog has one: Return in it presses the
    /// primary button, but while a row is edited it ends that edit and leaves the sheet open.
    let editedTable: EditedTable?
    let title = label(size: 15)
    let message = label()
    let notice = label(size: NSFont.smallSystemFontSize)
    let error = errorLabel(identifier: "dialog.error")
    let errorBox = NSView()
    let cancel: ActionButton
    let primary: ActionButton

    init(core: Core, body: [NSView], buttons: [NSView] = [], width: CGFloat = DialogFrame.width,
         cancelTitle: String = localized("Cancel"), editedTable: EditedTable? = nil) {
        self.core = core
        self.editedTable = editedTable
        window = SheetWindow(width: width)
        cancel = ActionButton(cancelTitle, identifier: "dialog.cancel", stands: GD_ACTION_dialog_cancel) {
            core.send(gd_send_dialog_cancel)
        }
        primary = ActionButton("", identifier: "dialog.submit") {}
        super.init()
        primary.run = { [unowned self] in submit() }
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.setAccessibilityIdentifier("dialog.title")
        message.setAccessibilityIdentifier("dialog.message")
        notice.setAccessibilityIdentifier("dialog.notice")
        notice.textColor = .secondaryLabelColor
        let inner = width - 2 * DialogFrame.inset
        // The error that led to the dialog is git's own words, in a red box.
        error.font = .monospacedSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        error.isSelectable = true
        error.preferredMaxLayoutWidth = inner - 20
        let errorStack = column([error], insets: 10)
        Fill(NSColor.systemRed.withAlphaComponent(0.10), radius: Metrics.radius).pin(to: errorBox)
        errorStack.pin(to: errorBox)
        for text in [title, message, notice] { text.preferredMaxLayoutWidth = inner }
        for button in [cancel, primary] {
            button.controlSize = .large
            button.widthAnchor.constraint(greaterThanOrEqualToConstant: 88).isActive = true
        }
        // The row of the buttons stands further from what is over it.
        let actions = row(buttons + [NSView(), cancel, primary], spacing: 8)
        actions.edgeInsets = NSEdgeInsets(top: 8, left: 0, bottom: 0, right: 0)
        let stack = column([title, message] + body + [notice, errorBox, actions], spacing: 12,
                           insets: DialogFrame.inset)
        stack.setCustomSpacing(6, after: title)
        for part in stack.arrangedSubviews { part.widthAnchor.constraint(equalToConstant: inner).isActive = true }
        window.hold(stack, width: width)
        window.body = body
        window.cancelled = { [unowned self] in if cancel.isEnabled { cancel.performClick(nil) } }
        editedTable?.returned = { [unowned self] in if primary.isEnabled { primary.performClick(nil) } }
    }

    /// What the primary button sends. Return while a row of the `editedTable` is edited ends that
    /// edit instead; a click on the button submits at once.
    func submit() {
        if let editedTable, NSApp.currentEvent?.type == .keyDown, editedField(in: editedTable) != nil {
            window.makeFirstResponder(editedTable)
            return
        }
        core.send(gd_send_dialog_submit)
    }

    func render(_: Shown) {}

    /// Shows the words of a dialog and enables its buttons; the primary one, where it stands for an
    /// action, says in its help why the event withholds it. The primary button is the default, but
    /// where people are to read first, `readFirst`, as before a destructive action or trusting a
    /// repository: then no button is, and Cancel never is. A confirmation asks before what people
    /// chose, so its button is not styled destructive (docs/ux/macos-conventions.md, "Sheets,
    /// popovers and alerts"). The box of the error is drawn where `shown` holds one, but not where
    /// the dialog says the error itself, `saysError`.
    func show(_ shown: Shown, title: String, message: String?, notice: gd_Notice?, primary: String?,
              readFirst: Bool = false, saysError: Bool = false, canSubmit: Bool) {
        self.title.stringValue = title
        self.message.stringValue = message ?? ""
        self.message.isHidden = message?.isEmpty ?? true
        // A message belongs to the title; anything else stands off from it.
        (self.title.superview as? NSStackView)?
            .setCustomSpacing(self.message.isHidden ? 16 : 6, after: self.title)
        self.notice.stringValue = notice.map { text($0.text) } ?? ""
        self.notice.isHidden = notice == nil
        error.stringValue = shown.error?.cause ?? ""
        errorBox.isHidden = saysError || shown.error == nil
        self.primary.title = primary ?? ""
        self.primary.isHidden = primary == nil
        self.primary.isEnabled = canSubmit
        self.primary.explain(shown)
        self.primary.keyEquivalent = readFirst ? "" : "\r"
        cancel.keyEquivalent = ""
        cancel.enable(shown)
        window.fit()
    }
}

/// A confirmation: `ConfirmModel`, and the two that carry a choice with their submit, the
/// changes of `SwitchBranchModel` and the box of `DeleteBranchModel`. The box of
/// `RemoveRepositoryDialog` that moves the folder to the trash is worded by the core (ADR 0256).
/// A confirmation that a setting turns off has the box "Do not show this message again", which
/// the core keeps (ADR 0119). One whose model lists files, as the question on files too large for a
/// commit does, has them under its message, a row each in a rounded box, and is as wide as a dialog
/// with a list of files.
final class ConfirmSheet: DialogFrame {
    private let files = ScrollingRows(identifier: "dialog.files", tallest: 200)
    /// The paths of the files drawn.
    private var listed: [String] = []
    private let choices: NSStackView
    /// What the choice chosen overwrites, under the choices: a symbol of warning and the words of
    /// the core (ADR 0247).
    private let warning: NSStackView
    private let warningText: NSTextField
    private let box: NSButton
    private let dontShowAgain: CheckBox
    /// The changes each choice stands for, in the order of the model, and what each overwrites.
    private var cases: [gd_LeaveOrBring] = []
    private var warnings: [String?] = []
    private var chosen = 0
    private enum Submit { case confirm, switchBranch, deleteBranch, removeRepository }
    private var submits = Submit.confirm
    private var boxShown = false

    init(core: Core, listsFiles: Bool) {
        let choices = column([], spacing: 4)
        // The radio buttons are a group, as a form's are, which the dialog's message names.
        choices.setAccessibilityElement(true)
        choices.setAccessibilityRole(.radioGroup)
        choices.setAccessibilityIdentifier("dialog.choices")
        let warningText = label(size: NSFont.smallSystemFontSize)
        let warning = warningRow(warningText, identifier: "dialog.warning", within: DialogFrame.inner)
        warning.isHidden = true
        let box = NSButton(checkboxWithTitle: "", target: nil, action: nil)
        box.setAccessibilityIdentifier("dialog.box")
        let dontShowAgain = CheckBox(title: "", identifier: "dialog.dontShowAgain")
        dontShowAgain.toggled = { _ in core.send(gd_send_prompt_dontShowAgain_toggle) }
        self.choices = choices
        self.warning = warning
        self.warningText = warningText
        self.box = box
        self.dontShowAgain = dontShowAgain
        super.init(core: core, body: [files.box, choices, warning, column([box, dontShowAgain], spacing: 6)],
                   width: listsFiles ? DialogFrame.wide : DialogFrame.width)
    }

    override func render(_ shown: Shown) {
        let top = shown.top
        var confirmation: gd_Confirmation
        var notice: gd_Notice?
        choices.isHidden = true
        warning.isHidden = true
        boxShown = false
        dontShowAgain.isHidden = true
        var paths: [String] = []
        if let model = gd_model_as_SwitchBranchModel(top)?.pointee {
            (confirmation, notice) = (model.confirmation, optional(model.has_notice, model.notice))
            submits = .switchBranch
            showChoices(list(model.changes, model.changes_len))
            choices.setAccessibilityLabel(text(model.confirmation.message))
        } else if let model = gd_model_as_DeleteBranchModel(top)?.pointee {
            (confirmation, notice) = (model.confirmation, optional(model.has_notice, model.notice))
            submits = .deleteBranch
            boxShown = model.remoteBranchExists != 0
            box.title = text(model.deleteRemote)
        } else if let model = gd_model_as_ConfirmModel(top)?.pointee {
            (confirmation, notice) = (model.confirmation, optional(model.has_notice, model.notice))
            // The box of the trash is the remove dialog's, whose submit carries its state.
            let moveToTrash = optional(model.has_moveToTrash, model.moveToTrash)
            submits = moveToTrash == nil ? .confirm : .removeRepository
            paths = texts(model.files, model.files_len)
            if let moveToTrash {
                boxShown = true
                box.title = moveToTrash
            }
            if let offer = optional(model.has_dontShowAgain, model.dontShowAgain),
               shown.can(GD_ACTION_prompt_dontShowAgain_toggle) {
                dontShowAgain.isHidden = false
                dontShowAgain.title = text(offer.text)
                dontShowAgain.state = offer.checked != 0 ? .on : .off
            }
        } else {
            return
        }
        if paths != listed {
            listed = paths
            files.show(paths.map(fileRow))
        }
        files.fit()
        box.isHidden = !boxShown
        box.superview?.isHidden = box.isHidden && dontShowAgain.isHidden
        let canSubmit = switch submits {
        case .confirm: shown.can(GD_ACTION_dialog_submit)
        case .switchBranch: shown.can(GD_ACTION_branch_switch_submit)
        case .deleteBranch: shown.can(GD_ACTION_branch_delete_submit)
        case .removeRepository: shown.can(GD_ACTION_repository_remove_submit)
        }
        show(shown, title: text(confirmation.title), message: text(confirmation.message), notice: notice,
             primary: text(confirmation.primary), readFirst: confirmation.destructive != 0, canSubmit: canSubmit)
    }

    /// A file the confirmation lists: its path in the working tree on one line, cut in the middle
    /// where it is too long, and whole in its help.
    private func fileRow(_ path: String) -> NSView {
        let name = NSTextField(labelWithString: path)
        name.lineBreakMode = .byTruncatingMiddle
        name.toolTip = path
        name.setAccessibilityIdentifier("dialog.file:\(path)")
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let drawn = column([name], insets: 8)
        name.widthAnchor.constraint(equalTo: drawn.widthAnchor, constant: -16).isActive = true
        return drawn
    }

    /// A radio button per choice, the first chosen when the dialog opens.
    private func showChoices(_ given: UnsafeBufferPointer<gd_LeaveOrBringChoice>) {
        choices.isHidden = false
        if cases.count != given.count {
            choices.arrangedSubviews.forEach { $0.removeFromSuperview() }
            for (index, _) in given.enumerated() {
                let radio = NSButton(radioButtonWithTitle: "", target: self, action: #selector(choose(_:)))
                radio.tag = index
                choices.addArrangedSubview(radio)
            }
            chosen = 0
        }
        cases = given.map(\.changes)
        warnings = given.map { optional($0.has_warning, $0.warning) }
        for (index, choice) in given.enumerated() {
            guard let radio = choices.arrangedSubviews[index] as? NSButton else { continue }
            radio.title = text(choice.text)
            radio.state = index == chosen ? .on : .off
            radio.setAccessibilityIdentifier("choice:\(index)")
        }
        showWarning()
    }

    @objc private func choose(_ radio: NSButton) {
        chosen = radio.tag
        for case let other as NSButton in choices.arrangedSubviews { other.state = other.tag == chosen ? .on : .off }
        showWarning()
    }

    /// The warning of the choice chosen under the choices, where it has one.
    private func showWarning() {
        let said = chosen < warnings.count ? warnings[chosen] : nil
        warningText.stringValue = said ?? ""
        warning.isHidden = said == nil
    }

    override func submit() {
        switch submits {
        case .confirm: core.send(gd_send_dialog_submit)
        case .switchBranch:
            if chosen < cases.count {
                core.send(gd_SwitchBranchChoice(changes: cases[chosen]), gd_send_branch_switch_submit)
            }
        case .deleteBranch:
            core.send(gd_DeleteBranchChoice(deleteRemote: boxShown ? box.state == .on : nil),
                      gd_send_branch_delete_submit)
        case .removeRepository:
            core.send(gd_RemoveRepositoryChoice(moveToTrash: box.state == .on), gd_send_repository_remove_submit)
        }
    }
}

/// A button beside Cancel that opens another dialog, there while the event offers its action.
@MainActor
private func offeredButton(_ title: String, identifier: String, action: gd_action_id, core: Core,
                           send: @escaping Send) -> ActionButton {
    let button = ActionButton(title, identifier: identifier, stands: action) { core.send(send) }
    button.controlSize = .large
    button.isHidden = true
    return button
}

/// Shows `button` while `shown` offers its action.
@MainActor
private func offer(_ button: ActionButton, in shown: Shown) {
    button.isHidden = !(button.stands.map(shown.can) ?? false)
    button.enable(shown)
}

/// The rows of a dialog's list in a rounded box, from the top down, which scrolls past `tallest`
/// points and is hidden while there are none: the branches of the review, the files of a
/// confirmation.
@MainActor
private final class ScrollingRows {
    let rows = column([], spacing: 0)
    /// What the dialog puts in its body.
    let box = NSView()
    private let height: NSLayoutConstraint
    private let tallest: CGFloat

    init(identifier: String, tallest: CGFloat) {
        self.tallest = tallest
        rows.setAccessibilityIdentifier(identifier)
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        // The rows are in it from the top down.
        let document = FlippedView()
        rows.pin(to: document)
        document.translatesAutoresizingMaskIntoConstraints = false
        scroll.documentView = document
        NSLayoutConstraint.activate([
            document.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            document.trailingAnchor.constraint(equalTo: scroll.contentView.trailingAnchor),
            document.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
        ])
        Fill(.quaternarySystemFill, radius: Metrics.radius).pin(to: box)
        scroll.pin(to: box)
        height = box.heightAnchor.constraint(equalToConstant: 0)
        height.isActive = true
    }

    /// Puts `drawn` in place of the rows, each as wide as the box.
    func show(_ drawn: [NSView]) {
        rows.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for row in drawn {
            rows.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true
        }
    }

    /// Makes the box as tall as its rows, up to `tallest`.
    func fit() {
        rows.layoutSubtreeIfNeeded()
        height.constant = min(rows.fittingSize.height, tallest)
        box.isHidden = rows.arrangedSubviews.isEmpty
    }
}

/// A dialog with a form, `FormDialogModel`: its message between the title and the fields, a row
/// per field of the form, with its label, its error and its hint, and the explanation under them
/// (docs/ux/macos-conventions.md, "Sheets, popovers and alerts"). Adding a local repository offers to
/// create one instead, and to trust the folder git refused as another user's, while no button is the
/// default; creating one offers to open the repository GitDesk knows in its folder. A dialog whose
/// model says so, as one of git's question does, opens with the focus in its first empty field that
/// shows (docs/ux/macos-conventions.md, "Dialogs that ask for a password").
final class FormSheet: DialogFrame {
    private let fields: [FormFields.Row]
    private let explanation: NSTextField
    private let create: ActionButton
    private let open: ActionButton
    private let trust: ActionButton
    private let trustRow: NSStackView
    private var focused = false

    init(core: Core, fields: [FormFields.Row]) {
        self.fields = fields
        let explanation = label()
        explanation.preferredMaxLayoutWidth = DialogFrame.inner
        explanation.textColor = .secondaryLabelColor
        explanation.setAccessibilityIdentifier("dialog.explanation")
        self.explanation = explanation
        create = offeredButton(text(GD_TEXT_new_repository_ellipsis), identifier: "dialog.createRepository",
                               action: GD_ACTION_repository_create_open, core: core,
                               send: gd_send_repository_create_open)
        open = offeredButton(text(GD_TEXT_open_repository), identifier: "dialog.openRepository",
                             action: GD_ACTION_repository_openKnown, core: core,
                             send: gd_send_repository_openKnown)
        // Under the explanation it acts on, as the row of the buttons holds no fourth whole.
        trust = offeredButton(text(GD_TEXT_trust_repository), identifier: "dialog.trustRepository",
                              action: GD_ACTION_repository_trust, core: core, send: gd_send_repository_trust)
        trust.controlSize = .regular
        trustRow = row([trust, NSView()])
        trustRow.isHidden = true
        super.init(core: core, body: fields.map(\.view) + [explanation, trustRow], buttons: [create, open])
    }

    override func render(_ shown: Shown) {
        guard let model = formModel(shown) else { return }
        let current = shown.form.map(core.includesEdits) ?? true
        for field in fields { field.render(shown, current: current) }
        offer(create, in: shown)
        offer(open, in: shown)
        offer(trust, in: shown)
        trustRow.isHidden = trust.isHidden
        let said = optional(model.has_explanation, model.explanation)
        explanation.stringValue = said ?? ""
        explanation.isHidden = said == nil
        show(shown, title: text(model.title), message: optional(model.has_message, model.message),
             notice: optional(model.has_notice, model.notice), primary: text(model.primary),
             readFirst: !trust.isHidden, canSubmit: shown.can(GD_ACTION_dialog_submit))
        // Once, as the sheet is drawn before it shows: where the focus starts.
        if !focused, model.focusesFirstEmpty != 0 {
            focused = true
            let first = fields.first { !$0.view.isHidden && $0.input.map { $0.stringValue.isEmpty } == true }
            window.initialFirstResponder = first?.input
        }
    }
}

/// The sheet New Issue, `NewIssueModel`: a row per field of its form, its title, its description,
/// the labels picked and new ones, the branches and tags it is about, its milestone, its parent and
/// the issues that block it, what is picked being picked of what the model lists
/// (docs/ux/macos-conventions.md, "Picking the values of a field").
/// It opens with the focus in the title.
final class NewIssueSheet: DialogFrame {
    private let fields: [FormFields.Row]

    init(core: Core, fields: [FormFields.Row]) {
        self.fields = fields
        super.init(core: core, body: fields.map(\.view))
        window.initialFirstResponder = fields.first?.input
        // Tab goes through the fields in their order, the description's text view among them, as
        // the window lays them out.
        window.autorecalculatesKeyViewLoop = true
    }

    override func render(_ shown: Shown) {
        guard let model = gd_model_as_NewIssueModel(shown.top)?.pointee else { return }
        let current = shown.form.map(core.includesEdits) ?? true
        for field in fields { field.render(shown, current: current) }
        show(shown, title: text(model.title), message: nil, notice: optional(model.has_notice, model.notice),
             primary: text(model.primary), canSubmit: shown.can(GD_ACTION_dialog_submit))
    }
}

/// A dialog that picks a branch, `BranchPickModel`: the branches to pick from, which set the
/// branch of the form, with the error of that field under them in red, as a form's field has its
/// error, and what a submit does with the one picked, after the symbol of what git foresees of it.
/// The merge dialog also picks whether it merges or squashes. Cherry-picking offers to create a
/// branch instead.
final class BranchPickSheet: DialogFrame, NSTableViewDataSource, NSTableViewDelegate {
    /// The forms of the dialogs that pick a branch.
    enum Picks {
        case merge, rebase, cherryPick

        /// The dialog of `form`; nil for a form that picks no branch.
        init?(_ form: gd_form_id) {
            switch form {
            case GD_FORM_MergeDialog: self = .merge
            case GD_FORM_RebaseDialog: self = .rebase
            case GD_FORM_CherryPickDialog: self = .cherryPick
            default: return nil
            }
        }

        /// The field of the branch in a form: its label, the branch a window's form holds with the
        /// error of the field, and the edit that sets it.
        typealias Field = (label: String, picked: (Shown) -> (branch: String?, error: String),
                           edit: (OpaquePointer?, UInt64, UInt64, UnsafePointer<CChar>?) -> UInt64)

        /// The field of the branch in the dialog's form.
        var branch: Field {
            switch self {
            case .merge:
                (text(gd_MergeDialog_label(language, GD_MergeDialog_branch)), { shown in
                    (gd_form_MergeDialog(shown.window).flatMap { optional($0.pointee.has_branch, $0.pointee.branch) },
                     text(gd_MergeDialog_error(shown.formEntry, GD_MergeDialog_branch)))
                }, gd_edit_MergeDialog_branch)
            case .rebase:
                (text(gd_RebaseDialog_label(language, GD_RebaseDialog_branch)), { shown in
                    (gd_form_RebaseDialog(shown.window).flatMap { optional($0.pointee.has_branch, $0.pointee.branch) },
                     text(gd_RebaseDialog_error(shown.formEntry, GD_RebaseDialog_branch)))
                }, gd_edit_RebaseDialog_branch)
            case .cherryPick:
                (text(gd_CherryPickDialog_label(language, GD_CherryPickDialog_branch)), { shown in
                    (gd_form_CherryPickDialog(shown.window)
                        .flatMap { optional($0.pointee.has_branch, $0.pointee.branch) },
                     text(gd_CherryPickDialog_error(shown.formEntry, GD_CherryPickDialog_branch)))
                }, gd_edit_CherryPickDialog_branch)
            }
        }
    }

    /// The field of the branch in the form, `Picks.branch`.
    private let branchField: Picks.Field
    private let form: gd_form_id
    private let newBranch: ActionButton
    private let table: NSTableView
    /// What a submit does with the branch picked, in secondary text, after what git foresees of it.
    private let status: NSTextField
    private let preview: PreviewMark
    /// Why the branch picked can't be submitted, in red under the list.
    private let fieldError: NSTextField
    private let strategy: NSPopUpButton
    private let strategyLabel: NSTextField
    private var branches: [String] = []
    /// The selection of the table is being set from an event, not by the user.
    private var applying = false
    private static let strategies = [GD_MergeOrSquash_merge, GD_MergeOrSquash_squash]

    init(core: Core, form: gd_form_id, picks: Picks) {
        self.form = form
        branchField = picks.branch
        let table = NSTableView()
        let scroll = NSScrollView()
        setUpList(table, in: scroll, column: "branch")
        table.rowHeight = 28
        table.setAccessibilityIdentifier("dialog.branches")
        // The branches in a rounded box.
        let list = NSView()
        Fill(.quaternarySystemFill, radius: Metrics.radius).pin(to: list)
        scroll.pin(to: list)
        list.height(220)
        let status = label()
        // The status wraps beside the mark of the preview and the space after it.
        status.preferredMaxLayoutWidth = DialogFrame.inner - 22
        status.setAccessibilityIdentifier("dialog.status")
        status.textColor = .secondaryLabelColor
        let preview = PreviewMark()
        self.preview = preview
        let statusRow = row([preview, status], spacing: 6)
        statusRow.alignment = .centerY
        // The error of the branch picked, under the list, as a form's field has its error under it.
        let fieldError = errorLabel(identifier: "field:branch.error")
        fieldError.preferredMaxLayoutWidth = DialogFrame.inner
        let branches = column([list, fieldError], spacing: 4)
        let strategy = NSPopUpButton()
        strategy.setAccessibilityIdentifier("dialog.strategy")
        let strategyLabel = NSTextField(labelWithString: "")
        (self.table, self.status, self.fieldError, self.strategy, self.strategyLabel) =
            (table, status, fieldError, strategy, strategyLabel)
        let merges = picks == .merge
        newBranch = offeredButton(text(GD_TEXT_new_branch_ellipsis), identifier: "dialog.newBranch",
                                  action: GD_ACTION_branch_new_open, core: core, send: gd_send_branch_new_open)
        super.init(core: core,
                   body: merges ? [branches, row([strategyLabel, strategy]), statusRow] : [branches, statusRow],
                   buttons: [newBranch])
        for part in [list, fieldError] { part.widthAnchor.constraint(equalTo: branches.widthAnchor).isActive = true }
        // The list and the popup are named by their fields' labels for VoiceOver.
        table.setAccessibilityLabel(branchField.label)
        table.dataSource = self
        table.delegate = self
        strategy.addItems(withTitles: BranchPickSheet.strategies.map { text(gd_MergeOrSquash_text(language, $0)) })
        strategy.target = self
        strategy.action = #selector(pickStrategy)
        strategyLabel.stringValue = text(gd_MergeDialog_label(language, GD_MergeDialog_mergeOrSquash))
        strategy.setAccessibilityLabel(strategyLabel.stringValue)
    }

    override func render(_ shown: Shown) {
        guard let model = gd_model_as_BranchPickModel(shown.top)?.pointee else { return }
        let listed = texts(model.branches, model.branches_len)
        let (branch, fieldError) = branchField.picked(shown)
        applying = true
        // The table is drawn again only where the branches differ, and selected only where the
        // branch picked moved.
        if listed != branches {
            branches = listed
            table.reloadData()
        }
        if let branch, let index = branches.firstIndex(of: branch) {
            if table.selectedRowIndexes != [index] { table.selectRowIndexes([index], byExtendingSelection: false) }
        } else if !table.selectedRowIndexes.isEmpty {
            table.deselectAll(nil)
        }
        applying = false
        if let fields = gd_form_MergeDialog(shown.window)?.pointee, fields.has_mergeOrSquash != 0 {
            strategy.selectItem(at: BranchPickSheet.strategies.firstIndex(of: fields.mergeOrSquash) ?? 0)
        }
        offer(newBranch, in: shown)
        let said = optional(model.has_status, model.status)
        status.stringValue = said ?? ""
        status.isHidden = said == nil
        preview.show(optional(model.has_preview, model.preview))
        self.fieldError.stringValue = fieldError
        self.fieldError.isHidden = fieldError.isEmpty
        show(shown, title: text(model.title), message: nil, notice: optional(model.has_notice, model.notice),
             primary: text(model.primary), canSubmit: shown.can(GD_ACTION_dialog_submit))
    }

    func numberOfRows(in _: NSTableView) -> Int {
        branches.count
    }

    func tableView(_: NSTableView, viewFor _: NSTableColumn?, row index: Int) -> NSView? {
        let name = NSTextField(labelWithString: branches[index])
        name.lineBreakMode = .byTruncatingMiddle
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        name.setAccessibilityIdentifier("branch:\(branches[index])")
        let cell = NSTableCellView()
        let stack = row([symbol("arrow.triangle.branch", size: 12), name], spacing: 8)
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
        stack.pin(to: cell)
        return cell
    }

    func tableViewSelectionDidChange(_: Notification) {
        guard !applying, table.selectedRow >= 0, table.selectedRow < branches.count else { return }
        core.edit(form, branches[table.selectedRow], branchField.edit)
    }

    @objc private func pickStrategy() {
        let index = strategy.indexOfSelectedItem
        guard index >= 0, index < BranchPickSheet.strategies.count else { return }
        core.edit(form, BranchPickSheet.strategies[index], gd_edit_MergeDialog_mergeOrSquash)
    }
}

/// `ConflictsDialog`: the conflicted files, each with the side to take and the programs that open
/// it, under them the files resolved, each with its undo, and the buttons that give up or continue
/// the operation, or skip the patch a `git am` stopped at while the model words that button.
final class ConflictsSheet: DialogFrame {
    private let files: NSStackView
    private let commandLine: ActionButton
    private let abort: ActionButton
    private let skip: ActionButton
    /// The line under the rows, which says the files can be resolved elsewhere, while the model has it.
    private let elsewhere: NSTextField
    /// The rows of the event drawn: each conflicted file's path, folder and name, what its conflict
    /// is, how many conflicts its markers mark and the words of its choices and its merge tool, then
    /// each resolved file's path, folder and name, what it is and the words of its undo.
    private var rows: [[String?]] = []
    /// The buttons of the rows drawn, in their order.
    private var buttons: [ActionButton] = []

    init(core: Core) {
        commandLine = ActionButton(text(GD_TEXT_open_in_command_line_ellipsis), identifier: "conflicts.commandLine",
                                   stands: GD_ACTION_conflict_openCommandLine) {
            core.send(gd_send_conflict_openCommandLine)
        }
        abort = ActionButton("", identifier: "conflicts.abort", stands: GD_ACTION_operation_abort) {
            core.send(gd_send_operation_abort)
        }
        skip = ActionButton("", identifier: "conflicts.skip", stands: GD_ACTION_operation_skip) {
            core.send(gd_send_operation_skip)
        }
        let files = column([], spacing: 0)
        self.files = files
        // The files in a rounded box, a row each.
        let box = NSView()
        Fill(.quaternarySystemFill, radius: Metrics.radius).pin(to: box)
        files.pin(to: box)
        let elsewhere = label(size: NSFont.smallSystemFontSize)
        self.elsewhere = elsewhere
        elsewhere.setAccessibilityIdentifier("conflicts.elsewhere")
        elsewhere.textColor = .secondaryLabelColor
        elsewhere.preferredMaxLayoutWidth = DialogFrame.wideInner
        for button in [commandLine, abort, skip] { button.controlSize = .large }
        super.init(core: core, body: [box, elsewhere], buttons: [commandLine, abort, skip], width: DialogFrame.wide,
                   cancelTitle: text(GD_TEXT_close))
        // The primary button continues: while that is withheld, its help says why.
        primary.stands = GD_ACTION_operation_continue
    }

    override func submit() {
        core.send(gd_send_operation_continue)
    }

    override func render(_ shown: Shown) {
        guard let model = gd_model_ConflictsDialog(shown.top)?.pointee else { return }
        let conflicts = list(model.conflicts, model.conflicts_len)
        let resolved = list(model.resolved, model.resolved_len)
        let drawn = conflicts.map { file -> [String?] in
            [text(file.path), optional(file.has_folder, file.folder), text(file.name), text(file.conflict),
             optional(file.has_marked, file.marked), text(file.useHead),
             optional(file.has_useIncoming, file.useIncoming), optional(file.has_openInMergeTool, file.openInMergeTool)]
        } + resolved.map { file -> [String?] in
            [text(file.path), optional(file.has_folder, file.folder), text(file.name), text(file.resolution),
             file.undo != 0 ? text(GD_TEXT_undo) : nil]
        }
        if drawn != rows {
            rows = drawn
            files.arrangedSubviews.forEach { $0.removeFromSuperview() }
            let made = conflicts.map(fileRow) + resolved.map(resolvedRow)
            buttons = made.flatMap(\.1)
            for (view, _) in made {
                files.addArrangedSubview(view)
                view.widthAnchor.constraint(equalTo: files.widthAnchor).isActive = true
            }
        }
        for button in buttons { button.enable(shown) }
        commandLine.enable(shown)
        let aborting = optional(model.has_abortButton, model.abortButton)
        abort.title = aborting ?? ""
        abort.isHidden = aborting == nil
        abort.enable(shown)
        let skipping = optional(model.has_skipButton, model.skipButton)
        skip.title = skipping ?? ""
        skip.isHidden = skipping == nil
        skip.enable(shown)
        let resolveElsewhere = optional(model.has_elsewhere, model.elsewhere)
        elsewhere.stringValue = resolveElsewhere ?? ""
        elsewhere.isHidden = resolveElsewhere == nil
        let next = optional(model.has_continueButton, model.continueButton)
        show(shown, title: text(model.title), message: optional(model.has_summary, model.summary),
             notice: optional(model.has_notice, model.notice), primary: next,
             canSubmit: shown.can(GD_ACTION_operation_continue))
    }

    /// A conflicted file: its folder and its name, at the trailing end of their line how many
    /// conflicts its markers mark where the model counts them, what each side did to it, and under
    /// them the sides to take, one where the row offers one, and the apps it opens in: the merge tool
    /// where the row offers it, and the editor; and its buttons.
    private func fileRow(_ file: gd_ConflictedFile) -> (NSView, [ActionButton]) {
        let path = text(file.path)
        let name = FileName(weight: .medium)
        name.show(folder: optional(file.has_folder, file.folder), name: text(file.name), path: path, prefix: "conflict")
        let title = row([symbol("exclamationmark.triangle.fill", size: 12, color: .systemOrange), name], spacing: 6)
        title.setAccessibilityIdentifier("conflict.heading:\(path)")
        // In secondary text at the trailing end of the name's line, as Mail has a mailbox's count,
        // where GitHub Desktop says it under the path (docs/ux/macos-conventions.md, "Sheets,
        // popovers and alerts"). The stack's trailing gravity holds it there whichever of the line's
        // views takes the room left.
        if let words = optional(file.has_marked, file.marked) {
            let marked = label(words, size: NSFont.smallSystemFontSize)
            marked.textColor = .secondaryLabelColor
            marked.setAccessibilityIdentifier("conflict.marked:\(path)")
            title.addView(marked, in: .trailing)
        }
        let conflict = label(text(file.conflict), size: NSFont.smallSystemFontSize)
        conflict.textColor = .secondaryLabelColor
        conflict.setAccessibilityIdentifier("conflict.sides:\(path)")
        let core = self.core
        let head = ActionButton(text(file.useHead), identifier: "conflict.head:\(path)",
                                stands: GD_ACTION_conflict_useHead) {
            core.send(path, gd_send_conflict_useHead)
        }
        var sides = [head]
        if let words = optional(file.has_useIncoming, file.useIncoming) {
            let incoming = ActionButton(words, identifier: "conflict.incoming:\(path)",
                                        stands: GD_ACTION_conflict_useIncoming) {
                core.send(path, gd_send_conflict_useIncoming)
            }
            sides.append(incoming)
        }
        // Each opens another app, and ends with an ellipsis (docs/ux/macos-conventions.md, "Buttons,
        // text fields, pop-up buttons and toggles").
        let editor = ActionButton(text(GD_TEXT_open_in_editor_ellipsis), identifier: "conflict.editor:\(path)",
                                  stands: GD_ACTION_conflict_openInEditor) {
            core.send(path, gd_send_conflict_openInEditor)
        }
        // The platform's words for the default program and Finder (ADR 0098).
        let program = ActionButton(localized("Open with Default Program…"),
                                   identifier: "conflict.openDefault:\(path)", stands: GD_ACTION_conflict_openDefault) {
            core.send(path, gd_send_conflict_openDefault)
        }
        let reveal = ActionButton(localized("Reveal in Finder…"), identifier: "conflict.reveal:\(path)",
                                  stands: GD_ACTION_conflict_reveal) {
            core.send(path, gd_send_conflict_reveal)
        }
        var others = [editor, program, reveal]
        // The merge tool the settings name, first, where the row offers it (docs/decisions.md).
        if let words = optional(file.has_openInMergeTool, file.openInMergeTool) {
            let merge = ActionButton(words, identifier: "conflict.mergeTool:\(path)",
                                     stands: GD_ACTION_conflict_openInMergeTool) {
                core.send(path, gd_send_conflict_openInMergeTool)
            }
            others.insert(merge, at: 0)
        }
        for button in sides + others { button.controlSize = .small }
        let file = column([title, conflict, row(sides, spacing: 6), row(others, spacing: 6)],
                          spacing: 8, insets: 12)
        // The first line is as wide as the row, so the count is at its trailing end.
        title.widthAnchor.constraint(equalTo: file.widthAnchor, constant: -24).isActive = true
        return (file, sides + others)
    }

    /// A resolved file: its folder and its name, what it is, and the button that undoes its
    /// resolution where the model offers it; and its buttons.
    private func resolvedRow(_ file: gd_ResolvedFile) -> (NSView, [ActionButton]) {
        let path = text(file.path)
        let name = FileName(weight: .medium)
        name.show(folder: optional(file.has_folder, file.folder), name: text(file.name), path: path, prefix: "resolved")
        let resolution = label(text(file.resolution), size: NSFont.smallSystemFontSize)
        resolution.textColor = .secondaryLabelColor
        resolution.setAccessibilityIdentifier("resolved.state:\(path)")
        let title = row([symbol("checkmark.circle.fill", size: 12, color: .systemGreen), name], spacing: 6)
        guard file.undo != 0 else { return (column([title, resolution], spacing: 8, insets: 12), []) }
        let core = self.core
        let undo = ActionButton(text(GD_TEXT_undo), identifier: "resolved.undo:\(path)",
                                stands: GD_ACTION_conflict_undo) {
            core.send(path, gd_send_conflict_undo)
        }
        undo.controlSize = .small
        return (column([title, resolution, row([undo], spacing: 6)], spacing: 8, insets: 12), [undo])
    }
}

/// `BranchesReviewDialog`: the branches fully merged and stale, a row each in a rounded box, which
/// scrolls past a few, with a box that picks the branch, its marks at the trailing end of its line
/// as a sidebar's row has them, and when it was last committed to under it; the warning of the core
/// under the box while a branch not fully merged is picked, which leaves no button the default.
final class BranchesReviewSheet: DialogFrame {
    private let listed = ScrollingRows(identifier: "review.rows", tallest: 300)
    private let empty: NSTextField
    private let warning: NSStackView
    private let warningText: NSTextField
    /// The rows drawn: each branch and its words.
    private var drawn: [[String]] = []
    /// The box of each row drawn, in its order.
    private var boxes: [CheckBox] = []

    init(core: Core) {
        let empty = label(size: NSFont.smallSystemFontSize)
        empty.textColor = .secondaryLabelColor
        empty.setAccessibilityIdentifier("review.empty")
        let warningText = label(size: NSFont.smallSystemFontSize)
        let warning = warningRow(warningText, identifier: "dialog.warning", within: DialogFrame.inner)
        self.empty = empty
        self.warning = warning
        self.warningText = warningText
        super.init(core: core, body: [listed.box, empty, warning])
        primary.stands = GD_ACTION_branchesReview_delete
    }

    override func submit() {
        core.send(gd_send_branchesReview_delete)
    }

    override func render(_ shown: Shown) {
        guard let model = gd_model_BranchesReviewDialog(shown.top)?.pointee else { return }
        let branches = list(model.rows, model.rows_len)
        let words = branches.map { branch -> [String] in
            [text(branch.branch), branch.merged != 0 ? text(GD_TEXT_fully_merged) : "",
             branch.stale != 0 ? text(GD_TEXT_stale) : "", text(branch.lastCommit)]
        }
        if words != drawn {
            drawn = words
            let made = branches.map(branchRow)
            boxes = made.map(\.1)
            listed.show(made.map(\.0))
        }
        for (box, branch) in zip(boxes, branches) {
            box.state = branch.picked != 0 ? .on : .off
            box.isEnabled = shown.can(GD_ACTION_branchesReview_toggle)
        }
        listed.fit()
        let none = optional(model.has_empty, model.empty)
        empty.stringValue = none ?? ""
        empty.isHidden = none == nil
        let said = optional(model.has_warning, model.warning)
        warningText.stringValue = said ?? ""
        warning.isHidden = said == nil
        show(shown, title: text(model.title), message: text(model.message),
             notice: optional(model.has_notice, model.notice), primary: text(model.primary),
             readFirst: model.destructive != 0, canSubmit: shown.can(GD_ACTION_branchesReview_delete))
    }

    /// A branch: its box, titled by its name, its marks at the trailing end of that line, and when
    /// it was last committed to under it, in secondary text.
    private func branchRow(_ branch: gd_ReviewedBranch) -> (NSView, CheckBox) {
        let name = text(branch.branch)
        let core = self.core
        let box = CheckBox(title: name, identifier: "review.branch:\(name)")
        box.toggled = { _ in core.send(name, gd_send_branchesReview_toggle) }
        let line = row([box], spacing: 6)
        for (shows, words, mark) in [(branch.merged != 0, text(GD_TEXT_fully_merged), "merged"),
                                     (branch.stale != 0, text(GD_TEXT_stale), "stale")] where shows {
            let marked = label(words, size: NSFont.smallSystemFontSize)
            marked.textColor = .secondaryLabelColor
            marked.setAccessibilityIdentifier("review.\(mark):\(name)")
            line.addView(marked, in: .trailing)
        }
        let committed = label(text(branch.lastCommit), size: NSFont.smallSystemFontSize)
        committed.textColor = .secondaryLabelColor
        committed.setAccessibilityIdentifier("review.lastCommit:\(name)")
        let inset = NSView()
        inset.width(20)
        let drawn = column([line, row([inset, committed], spacing: 0)], spacing: 2, insets: 10)
        line.widthAnchor.constraint(equalTo: drawn.widthAnchor, constant: -20).isActive = true
        return (drawn, box)
    }
}

/// `ErrorDialog`: the error it holds, which its model words.
final class ErrorSheet: DialogFrame {
    private let terminal: ActionButton
    /// Reads the status again, while the core says it couldn't after a command.
    private let readAgain: ActionButton

    init(core: Core) {
        terminal = ActionButton(text(GD_TEXT_open_in_terminal_ellipsis), identifier: "error.terminal",
                                stands: GD_ACTION_error_openInTerminal) { core.send(gd_send_error_openInTerminal) }
        readAgain = ActionButton(text(GD_TEXT_try_again), identifier: "error.readAgain",
                                 stands: GD_ACTION_status_readAgain) { core.send(gd_send_status_readAgain) }
        super.init(core: core, body: [], buttons: [terminal, readAgain])
        message.isSelectable = true
        message.setAccessibilityIdentifier("error.cause")
        cancel.isHidden = true
    }

    override func render(_ shown: Shown) {
        offer(terminal, in: shown)
        offer(readAgain, in: shown)
        let model = gd_model_ErrorDialog(shown.top)?.pointee
        let title = model.map { text($0.title) } ?? ""
        // The cause of the error the dialog holds, which stays while a command it started runs.
        let message = model.map { text($0.message) }
        // A notice the window holds, of another failure, under the cause, as every dialog shows it.
        let notice = model.flatMap { optional($0.has_notice, $0.notice) }
        // The cause is the message here, which the box of the error would repeat.
        show(shown, title: title, message: message, notice: notice, primary: text(GD_TEXT_close),
             saysError: true, canSubmit: shown.can(GD_ACTION_dialog_submit))
    }
}

/// `CommandLineToolInstalledDialog`: what Install Command Line Tool… did, titled by it, the core's
/// words of where the tool is or of what stays in its place, and OK, as GitHub Desktop's alert has
/// (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md).
final class ToolInstalledSheet: DialogFrame {
    init(core: Core) {
        super.init(core: core, body: [])
        message.isSelectable = true
        cancel.isHidden = true
    }

    override func render(_ shown: Shown) {
        let model = gd_model_CommandLineToolInstalledDialog(shown.top)?.pointee
        show(shown, title: model.map { text($0.title) } ?? "", message: model.map { text($0.message) },
             notice: nil, primary: localized("OK"), canSubmit: shown.can(GD_ACTION_dialog_submit))
    }
}

/// `AboutDialog`, the view of the window About, laid out as the system's About panel: the app's
/// icon, its name and its version, centered, and the buttons that open the release notes and the
/// third-party notices over it. The window's close button, ⌘W and Escape close it
/// (docs/ux/macos-conventions.md, "About").
@MainActor
final class AboutPanel: NSObject, Sheet {
    static let width: CGFloat = 300
    let window = SheetWindow(width: AboutPanel.width)
    private let core: Core
    private let name = label(size: 14, bold: true)
    private let version = label(size: NSFont.smallSystemFontSize)
    private let releaseNotes: ActionButton
    private let notices: ActionButton

    init(core: Core) {
        self.core = core
        releaseNotes = ActionButton(text(GD_TEXT_release_notes_ellipsis), identifier: "about.releaseNotes",
                                    stands: GD_ACTION_about_releaseNotes_open) {
            core.send(gd_send_about_releaseNotes_open)
        }
        notices = ActionButton(text(GD_TEXT_third_party_notices_ellipsis), identifier: "about.notices",
                               stands: GD_ACTION_about_notices_open) {
            core.send(gd_send_about_notices_open)
        }
        super.init()
        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.width(64)
        icon.heightAnchor.constraint(equalToConstant: 64).isActive = true
        name.setAccessibilityIdentifier("about.name")
        version.setAccessibilityIdentifier("about.version")
        version.textColor = .secondaryLabelColor
        version.isSelectable = true
        for text in [name, version] { text.alignment = .center }
        let buttons = column([releaseNotes, notices], spacing: 8)
        buttons.alignment = .centerX
        for button in [releaseNotes, notices] {
            button.widthAnchor.constraint(equalTo: buttons.widthAnchor).isActive = true
        }
        let stack = column([icon, name, version, buttons], spacing: 4, insets: 20)
        stack.alignment = .centerX
        stack.setCustomSpacing(12, after: icon)
        stack.setCustomSpacing(16, after: version)
        window.hold(stack, width: AboutPanel.width)
        window.cancelled = { core.send(gd_send_dialog_cancel) }
    }

    func render(_ shown: Shown) {
        guard let model = gd_model_AboutDialog(shown.top)?.pointee else { return }
        name.stringValue = text(model.name)
        version.stringValue = text(model.version)
        for button in [releaseNotes, notices] { button.enable(shown) }
        window.fit()
    }
}

/// `ReleaseNotesDialog` and `ThirdPartyNoticesDialog`: a text the app ships, titled by its model,
/// in a view of text that scrolls and can be selected, and Close, the default button. The text is
/// Markdown, shown as plain text in the system's monospaced font, in a sheet wide enough for a
/// line of 100 characters; a longer line wraps.
final class ShippedTextSheet: DialogFrame {
    /// Wide enough for a line of 100 characters of the text.
    private static let textWidth: CGFloat = 720
    private let scroll = NSScrollView()
    private let view = ReadingTextView(frame: NSRect(x: 0, y: 0, width: ShippedTextSheet.textWidth, height: 360))

    init(core: Core) {
        super.init(core: core, body: [scroll], width: ShippedTextSheet.textWidth, cancelTitle: text(GD_TEXT_close))
        scroll.borderType = .bezelBorder
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.heightAnchor.constraint(equalToConstant: 360).isActive = true
        view.minSize = NSSize(width: 0, height: 0)
        view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        view.isVerticallyResizable = true
        view.isHorizontallyResizable = false
        view.autoresizingMask = [.width]
        view.textContainer?.widthTracksTextView = true
        view.isEditable = false
        view.isSelectable = true
        view.isRichText = false
        view.drawsBackground = true
        view.backgroundColor = .textBackgroundColor
        view.font = .monospacedSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        view.textColor = .labelColor
        view.textContainerInset = NSSize(width: 6, height: 8)
        view.setAccessibilityIdentifier("shipped.text")
        scroll.documentView = view
    }

    override func render(_ shown: Shown) {
        guard let model = gd_model_as_ShippedTextModel(shown.top)?.pointee else { return }
        let body = text(model.text)
        if view.string != body {
            view.string = body
            view.scrollToBeginningOfDocument(nil)
        }
        show(shown, title: text(model.title), message: nil, notice: nil, primary: nil, canSubmit: false)
        cancel.keyEquivalent = "\r"
    }
}

/// A view of text that is read and not edited: Return and Escape, which it has no use for, go to
/// its window, for the default button and the window's Cancel.
private final class ReadingTextView: NSTextView {
    override func insertNewline(_ sender: Any?) {
        if let event = NSApp.currentEvent, window?.performKeyEquivalent(with: event) == true { return }
        super.insertNewline(sender)
    }

    override func cancelOperation(_ sender: Any?) {
        window?.cancelOperation(sender)
    }
}

/// A dialog, foldout, popover or menu this shell doesn't draw yet: it can only be closed.
final class UnbuiltSheet: DialogFrame {
    private let view: gd_view_id
    /// The send the view closes with, as the last event offers it.
    private var closing: Send?

    /// The actions a view closes with, each with its send.
    private static let closers: [(action: gd_action_id, send: Send)] = [
        (GD_ACTION_dialog_cancel, gd_send_dialog_cancel), (GD_ACTION_dismiss, gd_send_dismiss),
    ]

    init(core: Core, view: gd_view_id) {
        self.view = view
        super.init(core: core, body: [], cancelTitle: text(GD_TEXT_close))
        cancel.isHidden = true
    }

    override func submit() {
        if let closing { core.send(closing) }
    }

    override func render(_ shown: Shown) {
        closing = UnbuiltSheet.closers.first { shown.can($0.action) }?.send
        show(shown, title: text(gd_view_name(view)), message: text(GD_TEXT_view_not_built), notice: nil,
             primary: text(GD_TEXT_close), canSubmit: closing != nil)
    }
}
