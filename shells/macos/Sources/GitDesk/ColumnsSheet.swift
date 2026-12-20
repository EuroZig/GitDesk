// The sheet Edit Columns, `EditColumnsModel`: the board's columns as the workflow states the
// settings name, a row each, renamed in place, added and removed by + and − under the list, and
// moved by a drag, the row's menu or ⌥⌘↑ and ⌥⌘↓, a `ReorderedList` (docs/ux/macos-conventions.md,
// "A list renamed in place and reordered"). The rows are the form's (`EditColumnsFields`); a name
// typed is sent as an edit of the whole list, each keystroke. Which row is selected is the shell's.

import AppKit
import CGitDesk

/// A row of the list, as the form holds it and the model says of it.
private struct ColumnEntry: Equatable {
    var name: String
    let was: String?
    let refused: String?
}

final class ColumnsSheet: DialogFrame {
    private let states: ReorderedList
    /// The first row's refusal, under the list in red.
    private let refusal = errorLabel(identifier: "columns.error")
    /// The core's note on the states removed that issues are in, after a symbol of warning.
    private let noteText = label(size: NSFont.smallSystemFontSize)
    private let note: NSStackView
    private var entries: [ColumnEntry] = []
    /// − is offered by the model: the list has more than one row.
    private var removes = false
    private var shown: Shown?

    init(core: Core) {
        states = ReorderedList(kind: .init(
            one: "columns", list: "columns.list", row: "columns.row", name: "columns.name",
            label: text(gd_EditColumnsDialog_label(language, GD_EditColumnsDialog_columns)),
            dragged: .init("org.gitdesk.workflow-state"), shownRows: 8,
            add: (GD_ACTION_issues_columns_add, text(GD_TEXT_add_column)),
            remove: (GD_ACTION_issues_columns_remove, text(GD_TEXT_remove_column)),
            move: GD_ACTION_issues_columns_move))
        noteText.textColor = .secondaryLabelColor
        noteText.preferredMaxLayoutWidth = DialogFrame.width - 64
        noteText.setAccessibilityIdentifier("columns.note")
        note = row([symbol("exclamationmark.triangle.fill", color: .systemYellow), noteText], spacing: 4)
        note.alignment = .firstBaseline
        let body = column([states.view, refusal], spacing: 4)
        for part in [states.view, refusal] { part.widthAnchor.constraint(equalTo: body.widthAnchor).isActive = true }
        super.init(core: core, body: [body, note])
        states.added = { core.send(gd_send_issues_columns_add) }
        states.removed = { core.send(gd_ColumnChoice(column: UInt32($0)), gd_send_issues_columns_remove) }
        states.moves = { place, before in
            core.send(gd_ColumnMove(column: UInt32(place), has_beforeColumn: before != nil ? 1 : 0,
                                    beforeColumn: UInt32(before ?? 0)), gd_send_issues_columns_move)
        }
        states.typed = { [unowned self] in rename($0, to: $1) }
        states.removes = { [unowned self] in removes && shown?.can(GD_ACTION_issues_columns_remove) == true }
        states.table.returned = { [unowned self] in if primary.isEnabled { primary.performClick(nil) } }
        window.initialFirstResponder = states.table
    }

    override func render(_ shown: Shown) {
        guard let model = gd_model_as_EditColumnsModel(shown.top)?.pointee else { return }
        self.shown = shown
        removes = model.removes != 0
        let refusals = list(model.columns, model.columns_len).map { optional($0.has_refused, $0.refused) }
        let current = shown.form.map(core.includesEdits) ?? true
        if current, let fields = gd_form_EditColumnsDialog(shown.window)?.pointee {
            let rows = list(fields.columns, fields.has_columns != 0 ? fields.columns_len : 0)
            entries = rows.enumerated().map { place, row in
                ColumnEntry(name: text(row.name), was: optional(row.has_was, row.was),
                            refused: place < refusals.count ? refusals[place] : nil)
            }
            states.show(entries.map { .init(name: $0.name, refused: $0.refused) }, selection: .shells)
        }
        states.render(shown)
        let firstRefused = entries.lazy.compactMap(\.refused).first
        refusal.stringValue = firstRefused ?? ""
        refusal.isHidden = firstRefused == nil
        let said = optional(model.has_note, model.note)
        noteText.stringValue = said ?? ""
        note.isHidden = said == nil
        show(shown, title: text(model.title), message: nil, notice: optional(model.has_notice, model.notice),
             primary: text(model.primary), canSubmit: shown.can(GD_ACTION_dialog_submit))
    }

    /// Sends the list with the name of the row `place` as typed.
    private func rename(_ place: Int, to name: String) {
        guard entries.indices.contains(place) else { return }
        entries[place].name = name
        core.edit(GD_FORM_EditColumnsDialog, columns: entries.map { ($0.name, $0.was) },
                  gd_edit_EditColumnsDialog_columns)
    }

    /// Return saves, but while a name is edited it ends that edit and leaves the sheet open; a
    /// click on Save saves at once.
    override func submit() {
        if NSApp.currentEvent?.type == .keyDown, editedField(in: states.table) != nil {
            window.makeFirstResponder(states.table)
            return
        }
        super.submit()
    }
}
