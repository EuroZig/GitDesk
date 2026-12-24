// A list that people add to (docs/ux/macos-conventions.md, "A list that people add to"): a table
// in a bordered box that scrolls, + and − joined under it. `EditedList` is one whose rows are
// edited where they stand, the sheets Edit Mirrors and Edit Columns and the values of a
// placeholder in the settings; what each sends, its rows and its cells are its owner's.

import AppKit
import CGitDesk

/// `table` in `scroll`, a bordered box that scrolls, plain and without a row selected where none
/// is, and + and − joined under it, `adding` and `removing` their help, in a column each part is
/// as wide as. How tall the box is is its owner's.
@MainActor
func borderedList(_ table: NSTableView, in scroll: NSScrollView,
                  add: ActionButton, adding: String, remove: ActionButton, removing: String) -> NSStackView {
    table.style = .plain
    table.allowsEmptySelection = true
    scroll.documentView = table
    scroll.hasVerticalScroller = true
    scroll.autohidesScrollers = true
    scroll.borderType = .bezelBorder
    let buttons = listButtons(add: add, adding: adding, remove: remove, removing: removing)
    let list = column([scroll, buttons], spacing: 0)
    for part in [scroll, buttons] { part.widthAnchor.constraint(equalTo: list.widthAnchor).isActive = true }
    return list
}

/// A list whose rows have fields edited where they stand: + adds a row, which is selected and a
/// field of it edited once the event has it, and − removes the row selected, the next selected,
/// else the one before, the list keeping the focus. It is the delegate of its rows' fields: each
/// keystroke and the end of an edit are its owner's; in a field Escape gives back the text it had
/// before its first change, and Return ends the edit, each back to the list; Tab goes on to the field
/// its owner names, else to what follows the list, and Shift-Tab back, else to the list.
@MainActor
final class EditedList<Row>: NSObject, NSTextFieldDelegate {
    let table = EditedTable()
    let scroll = NSScrollView()
    /// The table in its box, + and − joined under it.
    let view: NSStackView
    private let add: ActionButton
    private let remove: ActionButton
    private var shown: Shown?
    /// What a change sent waits for of an event: the row to select, and whether a field of it is
    /// then edited.
    private var pending: PendingRow<Row>?
    /// The text the owner held for the field being edited before its first change, which Escape
    /// gives back.
    private var before: String?

    // ---- what the owner gives ----

    /// The rows as the owner holds them.
    var rows: () -> [Row] = { [] }
    /// The column whose field a row added edits.
    var editsAdded = 0
    /// + adds a row last.
    var added: () -> Void = {}
    /// − removes the row at a place.
    var removed: (Int) -> Void = { _ in }
    /// A row can be removed, as the model says: − is enabled where it does.
    var removes: () -> Bool = { true }
    /// The text the owner holds for a field of a row, as it was last sent.
    var held: (NSTextField) -> String? = { _ in nil }
    /// A field of a row is typed in, or its editing ended.
    var typed: (NSTextField) -> Void = { _ in }
    /// The editing of a field ended, after it is sent as typed.
    var ended: () -> Void = {}
    /// The row and the column of the field Tab goes to from a field, or Shift-Tab where false;
    /// none past the last or before the first.
    var neighbour: (NSTextField, Bool) -> (row: Int, column: Int)? = { _, _ in nil }

    /// + and − of the identifiers `<one>.add` and `<one>.remove`, each standing for its action,
    /// its words its help.
    init(one: String, add: (action: gd_action_id, words: String), remove: (action: gd_action_id, words: String)) {
        self.add = ActionButton("", identifier: "\(one).add", stands: add.action) {}
        self.remove = ActionButton("", identifier: "\(one).remove", stands: remove.action) {}
        view = borderedList(table, in: scroll, add: self.add, adding: add.words,
                            remove: self.remove, removing: remove.words)
        super.init()
        self.add.run = { [unowned self] in addRow() }
        self.remove.run = { [unowned self] in removeRow(table.selectedRow) }
    }

    /// Enables + and − as `shown` offers them.
    func render(_ shown: Shown) {
        self.shown = shown
        add.enable(shown)
        enableRemove()
    }

    /// − is enabled while the event offers it, a row can be removed and one is selected.
    func enableRemove() {
        guard let shown else { return }
        remove.enable(shown, and: removes() && table.selectedRow >= 0)
    }

    /// Once the event has the rows a change waited for, the list has the focus, the row is
    /// selected where `selects` and the shell holds the selection, and its field edited where the
    /// change added it. A change that leaves no row, as removing the only one does, selects none.
    func arrived(selects: Bool = true) {
        guard let wait = pending, wait.isReady(rows()) else { return }
        pending = nil
        table.window?.makeFirstResponder(table)
        guard wait.row >= 0 else {
            if selects { table.deselectAll(nil) }
            return
        }
        if selects { table.selectRowIndexes([wait.row], byExtendingSelection: false) }
        if wait.edits { edit(editsAdded, of: wait.row) } else { table.scrollRowToVisible(wait.row) }
    }

    /// Edits the field of the column `column` of the row `place`, its text selected.
    func edit(_ column: Int, of place: Int) {
        table.scrollRowToVisible(place)
        table.editColumn(column, row: place, with: nil, select: true)
    }

    /// Sends a change of the rows with `send`, after the field being edited is sent, and waits for
    /// `wait`, which is read of the rows as that field left them.
    func change(waiting wait: @autoclosure () -> PendingRow<Row>, _ send: () -> Void) {
        table.window?.makeFirstResponder(table)
        pending = wait()
        send()
    }

    /// − removes the row `place`, where it can be removed.
    func removeRow(_ place: Int) {
        let count = rows().count
        guard (0 ..< count).contains(place), removes() else { return }
        change(waiting: .removed(place, of: count)) { removed(place) }
    }

    private func addRow() {
        change(waiting: .added(to: rows().count)) { added() }
    }

    // ---- a field of a row ----

    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField else { return }
        if before == nil { before = held(field) }
        typed(field)
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        if let field = notification.object as? NSTextField { typed(field) }
        before = nil
        ended()
    }

    func control(_ control: NSControl, textView _: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard let field = control as? NSTextField else { return false }
        switch selector {
        case #selector(NSResponder.cancelOperation(_:)):
            if let before, field.stringValue != before {
                field.stringValue = before
                typed(field)
            }
            table.window?.makeFirstResponder(table)
        case #selector(NSResponder.insertNewline(_:)):
            table.window?.makeFirstResponder(table)
        case #selector(NSResponder.insertTab(_:)), #selector(NSResponder.insertBacktab(_:)):
            let forward = selector == #selector(NSResponder.insertTab(_:))
            let next = neighbour(field, forward)
            table.window?.makeFirstResponder(table)
            if let next {
                table.selectRowIndexes([next.row], byExtendingSelection: false)
                edit(next.column, of: next.row)
            } else if forward {
                table.window?.selectKeyView(following: table)
            }
        default:
            return false
        }
        return true
    }
}
