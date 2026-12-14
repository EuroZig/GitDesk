// The sheet Edit Mirrors, `EditMirrorsModel`: the mirrors of the work tree's `.gitissuez`, the
// forges the issues are mirrored to, in a table of fields edited in place, a row each with its
// name, address, alias and a radio button of the default, the pop-up of its forge where the model
// asks for one and its refusal under it, + and − joined under the table, and the core's note on
// the mirrors removed (docs/ux/macos-conventions.md, "A list that people add to"). The rows are
// the form's (`EditMirrorsFields`); a field typed in or a forge picked is sent as an edit of the
// whole list, each keystroke. Which row is selected is the shell's.

import AppKit
import CGitDesk

/// A row of the table, as the form holds it and the model says of it.
private struct MirrorEntry: Equatable {
    var name: String
    var address: String
    var alias: String
    var forge: gd_MirrorForge?
    /// The default as the form holds it, which an edit sends.
    let held: Bool
    /// The default as the model says it: the only row is.
    let isDefault: Bool
    /// A row added, whose name is edited.
    let added: Bool
    /// The host whose forge the row asks for; nil where the address says.
    let asksForge: String?
    let refused: String?

    init(_ row: gd_MirrorRow, _ item: gd_MirrorItem?) {
        name = text(row.name)
        address = text(row.address)
        alias = text(row.alias)
        forge = optional(row.has_forge, row.forge)
        held = row.isDefault != 0
        isDefault = item.map { $0.isDefault != 0 } ?? held
        added = item.map { $0.added != 0 } ?? false
        asksForge = item.flatMap { optional($0.has_asksForge, $0.asksForge) }
        refused = item.flatMap { optional($0.has_refused, $0.refused) }
    }

    /// The parts of the row that are edited, in the order Tab goes through them.
    var editable: [MirrorCell.Part] {
        added ? [.name, .address, .alias] : [.address, .alias]
    }
}

/// A forge the pop-up of a row offers, and its title.
private struct ForgeEntry: Equatable {
    let forge: gd_MirrorForge
    let title: String
}

final class MirrorsSheet: DialogFrame, NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate {
    /// The height of a row's line of fields, and of the line of its forge's pop-up and of its refusal.
    fileprivate static let lineHeight: CGFloat = 24
    fileprivate static let forgeHeight: CGFloat = 26
    fileprivate static let refusalHeight: CGFloat = 18
    /// How many rows of one line the table shows without scrolling.
    private static let shownRows: CGFloat = 5

    private let table = MirrorsTable()
    private let scroll = NSScrollView()
    private let add: ActionButton
    private let remove: ActionButton
    /// The core's note on the mirrors removed whose forges issues have ids on, after a symbol of
    /// warning.
    private let noteText = label(size: NSFont.smallSystemFontSize)
    private let note: NSStackView
    private let defaultColumn = NSTableColumn(identifier: .init(MirrorCell.Part.default.rawValue))
    private var entries: [MirrorEntry] = []
    private var forges: [ForgeEntry] = []
    /// What a change sent waits for of an event: the row to select once `ready` holds of the rows,
    /// and whether its address is then edited.
    private var pending: (row: Int, edits: Bool, ready: ([MirrorEntry]) -> Bool)?
    /// The text of the field being edited as its editing began, which Escape gives back.
    private var before: String?
    private var shown: Shown?

    init(core: Core) {
        add = ActionButton("", identifier: "mirrors.add", stands: GD_ACTION_issues_mirrors_add) {}
        remove = ActionButton("", identifier: "mirrors.remove", stands: GD_ACTION_issues_mirrors_remove) {}
        noteText.textColor = .secondaryLabelColor
        noteText.preferredMaxLayoutWidth = DialogFrame.wide - 64
        noteText.setAccessibilityIdentifier("mirrors.note")
        note = row([symbol("exclamationmark.triangle.fill", color: .systemYellow), noteText], spacing: 4)
        note.alignment = .firstBaseline
        let buttons = row([add, remove, NSView()], spacing: 0)
        let list = column([scroll, buttons], spacing: 0)
        for part in [scroll, buttons] { part.widthAnchor.constraint(equalTo: list.widthAnchor).isActive = true }
        super.init(core: core, body: [list, note], width: DialogFrame.wide)
        add.run = { [unowned self] in addRow() }
        remove.run = { [unowned self] in removeRow(table.selectedRow) }
        for (button, image, words) in [(add, NSImage.addTemplateName, text(GD_TEXT_add_mirror)),
                                       (remove, NSImage.removeTemplateName, text(GD_TEXT_remove_mirror))] {
            button.bezelStyle = .smallSquare
            button.image = NSImage(named: image)
            button.imagePosition = .imageOnly
            button.setAccessibilityLabel(words)
            button.help = words
            button.width(24)
            button.height(22)
        }
        // Name, Address, Alias and Default, the address taking what the others leave.
        let columns: [(NSTableColumn, String, CGFloat)] = [
            (NSTableColumn(identifier: .init(MirrorCell.Part.name.rawValue)), text(GD_TEXT_mirror_name), 120),
            (NSTableColumn(identifier: .init(MirrorCell.Part.address.rawValue)), text(GD_TEXT_mirror_address), 290),
            (NSTableColumn(identifier: .init(MirrorCell.Part.alias.rawValue)), text(GD_TEXT_mirror_alias), 80),
            (defaultColumn, text(GD_TEXT_mirror_default), 56),
        ]
        for (tableColumn, heading, width) in columns {
            tableColumn.title = heading
            tableColumn.width = width
            tableColumn.minWidth = 40
            tableColumn.resizingMask = tableColumn === columns[1].0 ? .autoresizingMask : .userResizingMask
            table.addTableColumn(tableColumn)
        }
        defaultColumn.headerCell.alignment = .center
        table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        table.style = .plain
        table.usesAlternatingRowBackgroundColors = true
        table.allowsColumnReordering = false
        table.allowsEmptySelection = true
        table.dataSource = self
        table.delegate = self
        table.setAccessibilityIdentifier("mirrors.list")
        table.setAccessibilityLabel(text(gd_EditMirrorsDialog_label(language, GD_EditMirrorsDialog_mirrors)))
        table.tabbed = { [unowned self] in editSelected() }
        table.returned = { [unowned self] in if primary.isEnabled { primary.performClick(nil) } }
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .bezelBorder
        let header = table.headerView?.frame.height ?? 0
        scroll.height(Self.shownRows * Self.lineHeight + header + 2)
        window.initialFirstResponder = table
    }

    override func render(_ shown: Shown) {
        guard let model = gd_model_as_EditMirrorsModel(shown.top)?.pointee else { return }
        self.shown = shown
        // The form and the model drawn from it, once the event has every edit sent; till then the
        // rows stay as typed.
        let current = shown.form.map(core.includesEdits) ?? true
        if current, let fields = gd_form_EditMirrorsDialog(shown.window)?.pointee {
            let items = list(model.mirrors, model.mirrors_len)
            let rows = list(fields.mirrors, fields.has_mirrors != 0 ? fields.mirrors_len : 0)
            let given = rows.enumerated().map { place, row in
                MirrorEntry(row, place < items.count ? items[place] : nil)
            }
            let offered = list(model.forges, model.forges_len).map {
                ForgeEntry(forge: $0.forge, title: text($0.title))
            }
            show(given, forges: offered)
        }
        // The radio buttons of the default while one is picked of several.
        defaultColumn.isHidden = model.picksDefault == 0
        add.enable(shown)
        enableRemove()
        let said = optional(model.has_note, model.note)
        noteText.stringValue = said ?? ""
        note.isHidden = said == nil
        show(shown, title: text(model.title), message: nil, notice: optional(model.has_notice, model.notice),
             primary: text(model.primary), canSubmit: shown.can(GD_ACTION_dialog_submit))
    }

    /// Shows the rows `given`: where the table has as many, each cell is drawn again in place, the
    /// field being edited keeping its text, else the table is reloaded; then the row a change
    /// waited for is selected.
    private func show(_ given: [MirrorEntry], forges offered: [ForgeEntry]) {
        if given.count == entries.count, offered == forges {
            let resized = IndexSet(given.indices.filter { height(given[$0]) != height(entries[$0]) })
            entries = given
            let edited = editedField
            for place in entries.indices {
                for column in table.tableColumns.indices {
                    guard let cell = table.view(atColumn: column, row: place, makeIfNecessary: false) as? MirrorCell
                    else { continue }
                    cell.show(entries[place], place: place, forges: forges, keepsText: cell.holds(edited))
                }
            }
            // A row whose height changed is scrolled into view, so its forge and its refusal are seen.
            if let last = resized.last {
                table.noteHeightOfRows(withIndexesChanged: resized)
                table.scrollRowToVisible(last)
            }
        } else {
            entries = given
            forges = offered
            let selected = table.selectedRow
            table.reloadData()
            if entries.indices.contains(selected) {
                table.selectRowIndexes([selected], byExtendingSelection: false)
            }
        }
        // The list has the focus after a change of its rows, the address of a row added edited.
        if let wait = pending, wait.row < entries.count, wait.ready(entries) {
            pending = nil
            window.makeFirstResponder(table)
            table.selectRowIndexes([wait.row], byExtendingSelection: false)
            table.scrollRowToVisible(wait.row)
            if wait.edits { edit(.address, of: wait.row) }
        }
    }

    /// − is enabled while the event offers it and a row is selected.
    private func enableRemove() {
        guard let shown else { return }
        remove.enable(shown)
        remove.isEnabled = remove.isEnabled && table.selectedRow >= 0
    }

    // ---- what the person does ----

    /// + adds a row last, which is selected and its address edited once the event has it.
    private func addRow() {
        window.makeFirstResponder(table)
        let count = entries.count
        pending = (count, true, { $0.count == count + 1 })
        core.send(gd_send_issues_mirrors_add)
    }

    /// − removes the row `place`, and the next is selected, else the one before.
    private func removeRow(_ place: Int) {
        guard entries.indices.contains(place) else { return }
        window.makeFirstResponder(table)
        let count = entries.count
        pending = (place < count - 1 ? place : place - 1, false, { $0.count == count - 1 })
        core.send(gd_MirrorChoice(mirror: UInt32(place)), gd_send_issues_mirrors_remove)
    }

    /// The radio button of the row `place` makes it the default.
    private func pickDefault(_ place: Int) {
        guard entries.indices.contains(place), !entries[place].isDefault,
              shown?.can(GD_ACTION_issues_mirrors_default) == true else { return }
        core.send(gd_MirrorChoice(mirror: UInt32(place)), gd_send_issues_mirrors_default)
    }

    /// The pop-up of the row `place` picks its forge.
    private func pickForge(_ place: Int, _ forge: gd_MirrorForge) {
        guard entries.indices.contains(place), entries[place].forge != forge else { return }
        entries[place].forge = forge
        send()
    }

    /// Sends the list with the part of the row edited in `field` as typed.
    private func typed(_ field: NSTextField) {
        guard let at = place(of: field) else { return }
        let place = at.row
        let value = field.stringValue
        switch at.part {
        case .name where entries[place].added && entries[place].name != value: entries[place].name = value
        case .address where entries[place].address != value: entries[place].address = value
        case .alias where entries[place].alias != value: entries[place].alias = value
        default: return
        }
        send()
    }

    /// Sends the list as the table holds it.
    private func send() {
        core.edit(GD_FORM_EditMirrorsDialog,
                  mirrors: entries.map { ($0.name, $0.address, $0.alias, $0.forge, $0.held) },
                  gd_edit_EditMirrorsDialog_mirrors)
    }

    /// The row and the part of the field `field` of the table.
    private func place(of field: NSTextField) -> (row: Int, part: MirrorCell.Part)? {
        let place = table.row(for: field)
        let column = table.column(for: field)
        guard entries.indices.contains(place), table.tableColumns.indices.contains(column),
              let part = MirrorCell.Part(rawValue: table.tableColumns[column].identifier.rawValue) else { return nil }
        return (place, part)
    }

    func controlTextDidBeginEditing(_ notification: Notification) {
        before = (notification.object as? NSTextField)?.stringValue
    }

    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField else { return }
        typed(field)
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        before = nil
        guard let field = notification.object as? NSTextField else { return }
        typed(field)
    }

    /// The field being edited, whose delegate the field editor is; none while no field is.
    private var editedField: NSTextField? {
        guard let field = (window.firstResponder as? NSTextView)?.delegate as? NSTextField,
              field.isDescendant(of: table) else { return nil }
        return field
    }

    /// Return saves, but while a field is edited it ends that edit and leaves the sheet open; a
    /// click on Save saves at once.
    override func submit() {
        if NSApp.currentEvent?.type == .keyDown, editedField != nil {
            window.makeFirstResponder(table)
            return
        }
        super.submit()
    }

    /// In a field: Escape gives back the text it had as its editing began, and Return ends the
    /// edit, each back to the list; Tab goes on to the next field of the row, then of the next row,
    /// and from the last to what follows the list; Shift-Tab back, from the first to the list.
    func control(_ control: NSControl, textView _: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard let field = control as? NSTextField else { return false }
        switch selector {
        case #selector(NSResponder.cancelOperation(_:)):
            if let before {
                field.stringValue = before
                typed(field)
            }
            window.makeFirstResponder(table)
        case #selector(NSResponder.insertNewline(_:)):
            window.makeFirstResponder(table)
        case #selector(NSResponder.insertTab(_:)), #selector(NSResponder.insertBacktab(_:)):
            let forward = selector == #selector(NSResponder.insertTab(_:))
            window.makeFirstResponder(table)
            if let at = place(of: field), let next = neighbour(of: at.part, in: at.row, forward: forward) {
                table.selectRowIndexes([next.row], byExtendingSelection: false)
                edit(next.part, of: next.row)
            } else if forward {
                window.selectKeyView(following: table)
            }
        default:
            return false
        }
        return true
    }

    /// The field after the part `part` of the row `place`, or before it, in the order Tab goes;
    /// nil past the last or before the first.
    private func neighbour(of part: MirrorCell.Part, in place: Int,
                           forward: Bool) -> (row: Int, part: MirrorCell.Part)? {
        let parts = entries.indices.flatMap { row in entries[row].editable.map { (row: row, part: $0) } }
        guard let at = parts.firstIndex(where: { $0.row == place && $0.part == part }) else { return nil }
        let next = at + (forward ? 1 : -1)
        return parts.indices.contains(next) ? parts[next] : nil
    }

    /// Edits the part `part` of the row `place`, its text selected.
    private func edit(_ part: MirrorCell.Part, of place: Int) {
        guard let column = table.tableColumns.firstIndex(where: { $0.identifier.rawValue == part.rawValue }) else {
            return
        }
        table.scrollRowToVisible(place)
        table.editColumn(column, row: place, with: nil, select: true)
    }

    /// Tab from the list edits the first field of the row selected.
    private func editSelected() -> Bool {
        let place = table.selectedRow
        guard entries.indices.contains(place), let first = entries[place].editable.first else { return false }
        edit(first, of: place)
        return true
    }

    // ---- the table ----

    func numberOfRows(in _: NSTableView) -> Int {
        entries.count
    }

    /// A row is its line of fields, with the line of its forge's pop-up and its refusal under it
    /// where it has them.
    private func height(_ entry: MirrorEntry) -> CGFloat {
        Self.lineHeight + (entry.asksForge == nil ? 0 : Self.forgeHeight)
            + (entry.refused == nil ? 0 : Self.refusalHeight)
    }

    func tableView(_: NSTableView, heightOfRow row: Int) -> CGFloat {
        height(entries[row])
    }

    func tableView(_ table: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        guard let id = column?.identifier else { return nil }
        let cell = table.makeView(withIdentifier: id, owner: nil) as? MirrorCell ?? {
            let made = MirrorCell(MirrorCell.Part(rawValue: id.rawValue) ?? .name)
            made.identifier = id
            made.field.delegate = self
            made.picked = { [unowned self, unowned made] in pickDefault(table.row(for: made)) }
            made.forgePicked = { [unowned self, unowned made] in pickForge(table.row(for: made), $0) }
            return made
        }()
        cell.show(entries[row], place: row, forges: forges, keepsText: false)
        return cell
    }

    func tableViewSelectionDidChange(_: Notification) {
        enableRemove()
    }
}

/// The table of the rows, which takes Tab to edit the row selected and Return for the sheet's
/// default button while it has the focus.
private final class MirrorsTable: NSTableView {
    /// Tab: the first field of the row selected is edited; false where none is, and Tab goes on.
    var tabbed: () -> Bool = { false }
    /// Return: the sheet's default button, which a table would take to edit the row selected.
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

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let keys = event.modifierFlags.intersection([.command, .option, .shift, .control])
        if window?.firstResponder === self, keys.isEmpty, event.charactersIgnoringModifiers == "\r" {
            returned()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

/// A cell of a row, top-aligned in it: the name, the address with the pop-up of its forge and the
/// row's refusal under it, the alias, or the radio button of the default. A field is edited where
/// it stands; the name of a mirror of the file is not.
private final class MirrorCell: NSTableCellView {
    enum Part: String { case name, address, alias, `default` }

    private let part: Part
    let field = NSTextField(string: "")
    private let radio = NSButton(radioButtonWithTitle: "", target: nil, action: nil)
    private let forgeLabel = label(text(GD_TEXT_mirror_forge), size: NSFont.smallSystemFontSize)
    private let forge = NSPopUpButton(frame: .zero, pullsDown: false)
    private let forgeLine: NSStackView
    private let refusal = errorLabel(identifier: "")
    private let warning = symbol("exclamationmark.triangle.fill", size: 11, color: .systemRed)
    /// The refusal after its warning symbol, so that red is not its only sign.
    private let refusalLine: NSStackView
    /// The row's default as the model says it, which a click on the radio button doesn't change.
    private var isDefault = false
    /// A click on the radio button.
    var picked: () -> Void = {}
    /// A forge picked of the pop-up.
    var forgePicked: (gd_MirrorForge) -> Void = { _ in }

    init(_ part: Part) {
        self.part = part
        forgeLabel.textColor = .secondaryLabelColor
        forge.controlSize = .small
        forge.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        forge.setAccessibilityLabel(text(GD_TEXT_mirror_forge))
        forgeLine = row([forgeLabel, forge, NSView()], spacing: 6)
        forgeLine.alignment = .firstBaseline
        refusalLine = row([warning, refusal], spacing: 4)
        refusalLine.alignment = .centerY
        super.init(frame: .zero)
        forge.target = self
        forge.action = #selector(forgeChosen)
        let line: NSView
        switch part {
        case .default:
            radio.target = self
            radio.action = #selector(clicked)
            radio.setAccessibilityLabel(text(GD_TEXT_mirror_default))
            let centered = row([NSView(), radio, NSView()], spacing: 0)
            centered.distribution = .equalCentering
            line = centered
        case .name, .address, .alias:
            field.isBordered = false
            field.drawsBackground = false
            field.focusRingType = .none
            field.lineBreakMode = part == .address ? .byTruncatingMiddle : .byTruncatingTail
            field.cell?.isScrollable = true
            field.cell?.wraps = false
            field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            textField = field
            // The text centred in the line, as the radio button is.
            let centered = row([field], spacing: 0)
            centered.alignment = .centerY
            line = centered
        }
        line.height(MirrorsSheet.lineHeight)
        refusal.maximumNumberOfLines = 1
        refusal.lineBreakMode = .byTruncatingTail
        refusal.cell?.wraps = false
        refusal.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        forgeLine.height(MirrorsSheet.forgeHeight)
        refusalLine.height(MirrorsSheet.refusalHeight)
        let parts = part == .address ? [line, forgeLine, refusalLine] : [line]
        let stack = column(parts, spacing: 0)
        stack.alignment = .leading
        for view in parts { view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true }
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// The refusal and the label of the forge, which have colours of their own, turn white on the
    /// background of a selection that has the focus, as the table's own text does.
    override var backgroundStyle: NSView.BackgroundStyle {
        didSet {
            let emphasized = backgroundStyle == .emphasized
            let selected = NSColor.alternateSelectedControlTextColor
            refusal.textColor = emphasized ? selected : .systemRed
            warning.contentTintColor = emphasized ? selected : .systemRed
            forgeLabel.textColor = emphasized ? selected : .secondaryLabelColor
        }
    }

    /// Whether `edited`, the field being edited, is this cell's.
    func holds(_ edited: NSTextField?) -> Bool {
        edited != nil && edited === field && part != .default
    }

    /// Shows the part of `entry`, the row at `place`, whose forge's pop-up offers `forges`; its
    /// text stays as typed where `keepsText`.
    func show(_ entry: MirrorEntry, place: Int, forges: [ForgeEntry], keepsText: Bool) {
        setAccessibilityIdentifier("mirrors.row:\(place)")
        if part != .default { field.setAccessibilityIdentifier("mirrors.\(part.rawValue):\(place)") }
        func shows(_ value: String) {
            if !keepsText, field.stringValue != value { field.stringValue = value }
        }
        switch part {
        case .name:
            shows(entry.name)
            field.isEditable = entry.added
            field.isSelectable = entry.added
        case .alias:
            shows(entry.alias)
            field.isEditable = true
        case .address:
            shows(entry.address)
            field.isEditable = true
            field.toolTip = entry.address
            forgeLine.isHidden = entry.asksForge == nil
            if forge.itemTitles != forges.map(\.title) {
                forge.removeAllItems()
                for offered in forges {
                    forge.addItem(withTitle: offered.title)
                    forge.lastItem?.tag = Int(offered.forge.rawValue)
                }
            }
            if let picked = entry.forge { forge.selectItem(withTag: Int(picked.rawValue)) } else { forge.select(nil) }
            forge.setAccessibilityIdentifier("mirrors.forge:\(place)")
            refusal.stringValue = entry.refused ?? ""
            refusal.toolTip = entry.refused
            refusal.isHidden = entry.refused == nil
            refusalLine.isHidden = entry.refused == nil
            refusal.setAccessibilityIdentifier("mirrors.refused:\(place)")
        case .default:
            isDefault = entry.isDefault
            radio.state = isDefault ? .on : .off
            radio.setAccessibilityIdentifier("mirrors.default:\(place)")
        }
    }

    /// The radio button shows the default the model says, and asks for its row to be it.
    @objc private func clicked() {
        radio.state = isDefault ? .on : .off
        picked()
    }

    @objc private func forgeChosen() {
        guard let item = forge.selectedItem else { return }
        forgePicked(gd_MirrorForge(rawValue: UInt32(item.tag)))
    }
}
