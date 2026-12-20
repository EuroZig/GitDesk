// A list renamed in place and reordered (docs/ux/macos-conventions.md, "A list renamed in place
// and reordered"): a bordered table of one column without a header, a row a name edited where it
// stands, + and − joined under it, and a row moved by a drag, its menu or ⌥⌘↑ and ⌥⌘↓. The sheet
// Edit Columns and the values of a placeholder in the settings are drawn by it; what each sends,
// and what a row is called by its identifiers, are its owner's.

import AppKit
import CGitDesk

@MainActor
final class ReorderedList: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate {
    /// A row: its name, and its refusal, which a red exclamation mark at its trailing end shows.
    struct Row: Equatable {
        var name: String
        var refused: String?
    }

    /// Who holds which row is selected: the shell, which selects the row a change waited for, or
    /// the model, whose row is selected as each event has it.
    enum Selection {
        case shells
        case model(Int?)
    }

    /// What the list is of: its identifiers and words, and the actions the event offers of it.
    struct Kind {
        /// The prefix of the identifiers of its buttons, `<one>.add` and `<one>.remove`, of the items
        /// of a row's menu, `<one>.move.up`, `<one>.move.down` and `<one>.menu.remove`, and of a
        /// row's mark, `<one>.refused:<row>`.
        let one: String
        /// The table's identifier, and the prefixes of a row's, `<row>:<place>`, and of its field's,
        /// `<name>:<place>`.
        let list: String
        let row: String
        let name: String
        /// The table's VoiceOver label.
        let label: String
        /// What a drag of a row carries: its place in the list.
        let dragged: NSPasteboard.PasteboardType
        /// How many rows the list shows without scrolling.
        let shownRows: CGFloat
        let add: (action: gd_action_id, words: String)
        let remove: (action: gd_action_id, words: String)
        let move: gd_action_id
    }

    static let rowHeight: CGFloat = 24

    /// The table in its bordered scroll view, + and − joined under it.
    let view: NSStackView
    let table = EditedTable()
    let scroll = NSScrollView()
    private let kind: Kind
    private let add: ActionButton
    private let remove: ActionButton
    private var rows: [Row] = []
    private var shown: Shown?
    /// The selection of the table is being set from an event, not by the person.
    private var applying = false
    /// What a change sent waits for of an event: the row to select once `ready` holds of the rows,
    /// and whether its name is then edited.
    private var pending: (row: Int, edits: Bool, ready: ([Row]) -> Bool)?
    /// The name of the row being edited before its first change, which Escape gives back.
    private var before: String?

    // ---- what the owner sends ----

    /// + adds a row last.
    var added: () -> Void = {}
    /// − removes the row at a place.
    var removed: (Int) -> Void = { _ in }
    /// A row is moved from a place to the gap before another, or under the last where none.
    var moves: (Int, Int?) -> Void = { _, _ in }
    /// The name of the row at a place is typed.
    var typed: (Int, String) -> Void = { _, _ in }
    /// The editing of a name ended.
    var ended: () -> Void = {}
    /// The person selected the row at a place, or none where it is -1.
    var picked: (Int) -> Void = { _ in }
    /// A row can be removed, as the model says: − and the item of a row's menu are there where it does.
    var removes: () -> Bool = { true }

    init(kind: Kind) {
        self.kind = kind
        add = ActionButton("", identifier: "\(kind.one).add", stands: kind.add.action) {}
        remove = ActionButton("", identifier: "\(kind.one).remove", stands: kind.remove.action) {}
        let buttons = listButtons(add: add, adding: kind.add.words, remove: remove, removing: kind.remove.words)
        view = column([scroll, buttons], spacing: 0)
        for part in [scroll, buttons] { part.widthAnchor.constraint(equalTo: view.widthAnchor).isActive = true }
        super.init()
        add.run = { [unowned self] in addRow() }
        remove.run = { [unowned self] in removeRow(table.selectedRow) }
        let nameColumn = NSTableColumn(identifier: .init("name"))
        nameColumn.resizingMask = .autoresizingMask
        table.addTableColumn(nameColumn)
        table.headerView = nil
        table.style = .plain
        table.rowHeight = Self.rowHeight
        table.allowsEmptySelection = true
        table.dataSource = self
        table.delegate = self
        table.setAccessibilityIdentifier(kind.list)
        table.setAccessibilityLabel(kind.label)
        table.registerForDraggedTypes([kind.dragged])
        table.draggingDestinationFeedbackStyle = .regular
        table.setDraggingSourceOperationMask(.move, forLocal: true)
        table.moved = { [unowned self] up in moveRow(table.selectedRow, up: up) }
        table.menuOf = { [unowned self] in menu(of: $0) }
        table.tabbed = { [unowned self] in editSelected() }
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .bezelBorder
        scroll.height(kind.shownRows * Self.rowHeight + 2)
    }

    /// Enables + and − as `shown` offers them.
    func render(_ shown: Shown) {
        self.shown = shown
        add.enable(shown)
        enableRemove()
    }

    /// Shows the rows `given`: the row being edited keeps its field, the others are drawn again
    /// where they changed; then the row `selection` names is selected, and the row a change waited
    /// for has the focus, selected where the shell holds the selection, its name edited where the
    /// change added it.
    func show(_ given: [Row], selection: Selection) {
        let edited = editedField(in: table).map { table.row(for: $0) } ?? -1
        let others = { (rows: [Row]) in rows.enumerated().filter { $0.offset != edited }.map(\.element.name) }
        if edited >= 0, given.count == rows.count, others(given) == others(rows) {
            rows = given
            for place in rows.indices {
                guard let cell = table.view(atColumn: 0, row: place, makeIfNecessary: false) as? NameCell else {
                    continue
                }
                cell.show(rows[place], place: place, of: kind, keepsName: place == edited)
            }
        } else if given != rows {
            rows = given
            table.reloadData()
        }
        if case let .model(selected) = selection {
            applying = true
            if let selected, rows.indices.contains(selected) {
                if table.selectedRow != selected { table.selectRowIndexes([selected], byExtendingSelection: false) }
            } else if table.selectedRow >= 0 {
                table.deselectAll(nil)
            }
            applying = false
        }
        if let wait = pending, wait.row < rows.count, wait.ready(rows) {
            pending = nil
            table.window?.makeFirstResponder(table)
            if case .shells = selection { table.selectRowIndexes([wait.row], byExtendingSelection: false) }
            table.scrollRowToVisible(wait.row)
            if wait.edits { table.editColumn(0, row: wait.row, with: nil, select: true) }
        }
    }

    /// − is enabled while the event offers it, a row can be removed and one is selected.
    private func enableRemove() {
        guard let shown else { return }
        remove.enable(shown)
        remove.isEnabled = remove.isEnabled && removes() && table.selectedRow >= 0
    }

    /// The row selected is edited; false where none is.
    func editSelected() -> Bool {
        let place = table.selectedRow
        guard rows.indices.contains(place) else { return false }
        table.scrollRowToVisible(place)
        table.editColumn(0, row: place, with: nil, select: true)
        return true
    }

    // ---- what the person does ----

    /// + adds a row last, after the field being edited is applied, which is selected and its name
    /// edited once the event has it.
    private func addRow() {
        table.window?.makeFirstResponder(table)
        let count = rows.count
        pending = (count, true, { $0.count == count + 1 })
        added()
    }

    /// − removes the row `place`, the list keeping the focus; the next is selected, else the one
    /// before.
    private func removeRow(_ place: Int) {
        guard rows.indices.contains(place), removes() else { return }
        table.window?.makeFirstResponder(table)
        let count = rows.count
        pending = (place < count - 1 ? place : place - 1, false, { $0.count == count - 1 })
        removed(place)
    }

    /// Moves the row `place` one up or down, as Move Up and Move Down do.
    private func moveRow(_ place: Int, up: Bool) {
        guard rows.indices.contains(place) else { return }
        if up {
            guard place > 0 else { return }
            move(place, before: place - 1)
        } else {
            guard place < rows.count - 1 else { return }
            move(place, before: place + 2)
        }
    }

    /// Moves the row `place` to the gap before the row `before`, or under the last row where it is
    /// their count; it stays selected where it lands.
    private func move(_ place: Int, before: Int) {
        guard shown?.can(kind.move) == true, rows.indices.contains(place),
              before >= 0, before <= rows.count, before != place, before != place + 1 else { return }
        // A name being edited is sent first.
        table.window?.makeFirstResponder(table)
        let lands = before > place ? before - 1 : before
        let name = rows[place].name
        pending = (lands, false, { $0.indices.contains(lands) && $0[lands].name == name })
        moves(place, before < rows.count ? before : nil)
    }

    /// The name of the row of `field` is sent as typed, where it changed. Its first change keeps
    /// what it held, for Escape.
    private func type(_ field: NSTextField, _ name: String) {
        let place = table.row(for: field)
        guard rows.indices.contains(place), rows[place].name != name else { return }
        if before == nil { before = rows[place].name }
        rows[place].name = name
        typed(place, name)
    }

    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField else { return }
        type(field, field.stringValue)
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        if let field = notification.object as? NSTextField { type(field, field.stringValue) }
        before = nil
        ended()
    }

    /// In a name: Escape gives back the name it had before it was edited, and Return ends the edit,
    /// each back to the list; Tab ends it and goes on to what follows the list, Shift-Tab back to
    /// the list.
    func control(_ control: NSControl, textView _: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard let field = control as? NSTextField else { return false }
        switch selector {
        case #selector(NSResponder.cancelOperation(_:)):
            if let before, field.stringValue != before {
                field.stringValue = before
                type(field, before)
            }
            table.window?.makeFirstResponder(table)
        case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertBacktab(_:)):
            table.window?.makeFirstResponder(table)
        case #selector(NSResponder.insertTab(_:)):
            table.window?.makeFirstResponder(table)
            table.window?.selectKeyView(following: table)
        default:
            return false
        }
        return true
    }

    // ---- the table ----

    func numberOfRows(in _: NSTableView) -> Int {
        rows.count
    }

    func tableView(_ table: NSTableView, viewFor _: NSTableColumn?, row: Int) -> NSView? {
        let id = NSUserInterfaceItemIdentifier("row")
        let cell = table.makeView(withIdentifier: id, owner: nil) as? NameCell ?? {
            let made = NameCell()
            made.identifier = id
            made.name.delegate = self
            return made
        }()
        cell.show(rows[row], place: row, of: kind, keepsName: false)
        return cell
    }

    func tableViewSelectionDidChange(_: Notification) {
        enableRemove()
        if !applying { picked(table.selectedRow) }
    }

    func tableView(_: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
        guard shown?.can(kind.move) == true else { return nil }
        let item = NSPasteboardItem()
        item.setString(String(row), forType: kind.dragged)
        return item
    }

    /// The row dragged of this list, by its place.
    private func dragged(_ info: NSDraggingInfo) -> Int? {
        guard (info.draggingSource as? NSTableView) === table,
              let said = info.draggingPasteboard.string(forType: kind.dragged), let place = Int(said),
              rows.indices.contains(place) else { return nil }
        return place
    }

    /// A row is dropped between two rows, over the first or under the last, where it moves.
    func tableView(_ table: NSTableView, validateDrop info: NSDraggingInfo, proposedRow row: Int,
                   proposedDropOperation operation: NSTableView.DropOperation) -> NSDragOperation {
        guard let place = dragged(info), shown?.can(kind.move) == true else { return [] }
        if operation == .on { table.setDropRow(row, dropOperation: .above) }
        return row == place || row == place + 1 ? [] : .move
    }

    func tableView(_: NSTableView, acceptDrop info: NSDraggingInfo, row: Int,
                   dropOperation _: NSTableView.DropOperation) -> Bool {
        guard let place = dragged(info), row != place, row != place + 1 else { return false }
        move(place, before: row)
        return true
    }

    // ---- a row's menu ----

    /// Move Up, Move Down and the list's Remove, of the row at `place`, each there where it
    /// applies, as a context menu hides what doesn't; none where none applies.
    private func menu(of place: Int) -> NSMenu? {
        guard let shown, rows.indices.contains(place) else { return nil }
        let menu = NSMenu()
        let one = kind.one
        if shown.can(kind.move) {
            if place > 0 {
                menu.addItem(MenuRun.item(title: text(GD_TEXT_move_up), id: "\(one).move.up") { [unowned self] in
                    moveRow(place, up: true)
                })
            }
            if place < rows.count - 1 {
                menu.addItem(MenuRun.item(title: text(GD_TEXT_move_down), id: "\(one).move.down") { [unowned self] in
                    moveRow(place, up: false)
                })
            }
        }
        if removes() {
            if !menu.items.isEmpty { menu.addItem(.separator()) }
            menu.addItem(MenuRun.item(title: kind.remove.words, id: "\(one).menu.remove") { [unowned self] in
                removeRow(place)
            })
        }
        return menu.items.isEmpty ? nil : CardMenu.tracked(menu)
    }
}

/// A row: its name, edited in place, and a red exclamation mark at its trailing end while it is
/// refused, the refusal its help.
private final class NameCell: NSTableCellView {
    let name = NSTextField(string: "")
    private let mark = symbol("exclamationmark.circle.fill", color: .systemRed)

    init() {
        super.init(frame: .zero)
        name.isBordered = false
        name.drawsBackground = false
        name.isEditable = true
        name.focusRingType = .none
        name.lineBreakMode = .byTruncatingTail
        name.cell?.isScrollable = true
        name.cell?.wraps = false
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textField = name
        let line = row([name, mark], spacing: 4)
        line.edgeInsets = NSEdgeInsets(top: 0, left: 4, bottom: 0, right: 6)
        line.alignment = .centerY
        line.pin(to: self)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// The mark, which has a colour of its own, turns white on the background of a selection that
    /// has the focus, as the table's own text does.
    override var backgroundStyle: NSView.BackgroundStyle {
        didSet {
            mark.contentTintColor = backgroundStyle == .emphasized ? .alternateSelectedControlTextColor : .systemRed
        }
    }

    /// Shows `entry` as the row at `place` of a list of `kind`; the name stays as typed where
    /// `keepsName`.
    func show(_ entry: ReorderedList.Row, place: Int, of kind: ReorderedList.Kind, keepsName: Bool) {
        if !keepsName, name.stringValue != entry.name { name.stringValue = entry.name }
        name.setAccessibilityIdentifier("\(kind.name):\(place)")
        mark.setAccessibilityIdentifier("\(kind.one).refused:\(place)")
        mark.isHidden = entry.refused == nil
        mark.toolTip = entry.refused
        mark.setAccessibilityLabel(entry.refused)
        setAccessibilityIdentifier("\(kind.row):\(place)")
    }
}
