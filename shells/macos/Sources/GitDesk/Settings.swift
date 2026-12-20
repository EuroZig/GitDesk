// The view of the settings' window, `AppSettingsDialog`, as a settings window of macOS is drawn: a
// toolbar of the system's style of settings with a button per pane of the model, which can't be
// customized or hidden and marks the pane shown; the window titled by that pane and as large as
// it; and the pane, a column of its fields with the notice of a change that failed to save at its
// foot, in the red bar of a main view's notice (`NoticeBar`). Nothing saves or cancels: each
// control applies its field (`FormFields.settings`), and the window's close button, ⌘W and Escape
// close the window
// (docs/ux/macos-conventions.md, "Settings";
// docs/adr/0260-the-settings-apply-a-change-at-once-in-a-pane-per-region.md).

import AppKit
import CGitDesk

@MainActor
final class SettingsPanel: NSObject, Sheet, NSToolbarDelegate {
    /// The width of a pane: Templates and Repositories, whose lists stand beside their fields, are
    /// wider than the columns of the others.
    static let width: CGFloat = 480
    private static func width(of pane: gd_SettingsPane) -> CGFloat {
        pane == GD_SettingsPane_templates || pane == GD_SettingsPane_repositories ? 640 : width
    }
    /// The space between the edge of the window and the pane.
    private static let inset: CGFloat = 20
    /// The symbol of each pane's button.
    private static let symbols: [gd_SettingsPane: String] = [
        GD_SettingsPane_integrations: "puzzlepiece.extension",
        GD_SettingsPane_git: "arrow.triangle.branch",
        GD_SettingsPane_appearance: "circle.lefthalf.filled",
        GD_SettingsPane_prompts: "exclamationmark.bubble",
        GD_SettingsPane_templates: "doc.text",
        GD_SettingsPane_repositories: "folder",
    ]
    /// The identifier of each pane's button, which a UI script names it by.
    private static let identifiers: [gd_SettingsPane: NSToolbarItem.Identifier] = [
        GD_SettingsPane_integrations: NSToolbarItem.Identifier("settings.pane.integrations"),
        GD_SettingsPane_git: NSToolbarItem.Identifier("settings.pane.git"),
        GD_SettingsPane_appearance: NSToolbarItem.Identifier("settings.pane.appearance"),
        GD_SettingsPane_prompts: NSToolbarItem.Identifier("settings.pane.prompts"),
        GD_SettingsPane_templates: NSToolbarItem.Identifier("settings.pane.templates"),
        GD_SettingsPane_repositories: NSToolbarItem.Identifier("settings.pane.repositories"),
    ]

    let window = SheetWindow(width: SettingsPanel.width)
    private let core: Core
    private let panes: [gd_SettingsPane: [FormFields.Row]]
    /// The column of each pane's fields.
    private var columns: [gd_SettingsPane: NSStackView] = [:]
    private let content = NSView()
    /// What the window shows: the pane and the notice.
    private let root = NSView()
    /// The notice of a change that failed to save, as a main view shows its notice.
    private let notice = NoticeBar(identifier: "settings.notice")
    private let toolbar = NSToolbar(identifier: "settings")
    /// The panes in the order the model lists them, each a button of the toolbar.
    private var order: [gd_SettingsPane] = []
    private var shownPane: gd_SettingsPane?
    /// The window the view is drawn in, whose title, toolbar and size are the pane's.
    private weak var host: NSWindow?
    /// The width of what the window shows, the pane's.
    private var rootWidth: NSLayoutConstraint!

    init(core: Core) {
        self.core = core
        panes = FormFields.settings(core: core)
        super.init()
        for (pane, rows) in panes {
            let stack = column(rows.map(\.view), spacing: 16)
            let inner = SettingsPanel.width(of: pane) - 2 * SettingsPanel.inset
            for row in rows { row.view.widthAnchor.constraint(equalToConstant: inner).isActive = true }
            columns[pane] = stack
        }
        notice.text.preferredMaxLayoutWidth = SettingsPanel.width - 2 * SettingsPanel.inset - 41
        let stack = column([content, notice], spacing: 16, insets: SettingsPanel.inset)
        stack.pin(to: root)
        for part in stack.arrangedSubviews {
            part.widthAnchor.constraint(equalTo: root.widthAnchor, constant: -2 * SettingsPanel.inset).isActive = true
        }
        rootWidth = root.widthAnchor.constraint(equalToConstant: SettingsPanel.width)
        rootWidth.isActive = true
        // Escape closes the window, as its close button does.
        window.cancelled = { core.send(gd_send_window_close) }
        toolbar.delegate = self
        toolbar.allowsUserCustomization = false
        toolbar.displayMode = .iconAndLabel
    }

    /// The window the view is drawn in takes the toolbar of the panes, in the system's style of a
    /// settings window, and the open panel of a field that picks a file is a sheet of it.
    func attach(to window: NSWindow) {
        host = window
        window.toolbarStyle = .preference
        window.toolbar = toolbar
        window.contentView = root
        for rows in panes.values { for row in rows { row.attach(to: window) } }
    }

    func render(_ shown: Shown) {
        guard let model = gd_model_as_FormDialogModel(shown.top)?.pointee else { return }
        let listed = model.has_panes != 0 ? Array(list(model.panes, model.panes_len)) : []
        if listed != order {
            for _ in order { toolbar.removeItem(at: 0) }
            order = listed
            for (index, pane) in order.enumerated() {
                toolbar.insertItem(withItemIdentifier: SettingsPanel.identifier(of: pane), at: index)
            }
        }
        let current = shown.form.map(core.includesEdits) ?? true
        for rows in panes.values { for row in rows { row.render(shown, current: current) } }
        let said = optional(model.has_notice, model.notice)
        notice.show(said.map { text($0.text) })
        if model.has_pane != 0 { show(model.pane) }
        host?.title = text(model.title)
        fit()
    }

    /// Shows the fields of `pane` and marks its button.
    private func show(_ pane: gd_SettingsPane) {
        toolbar.selectedItemIdentifier = SettingsPanel.identifier(of: pane)
        guard pane != shownPane, let fields = columns[pane] else { return }
        content.subviews.forEach { $0.removeFromSuperview() }
        let width = SettingsPanel.width(of: pane)
        rootWidth.constant = width
        notice.text.preferredMaxLayoutWidth = width - 2 * SettingsPanel.inset - 41
        fields.pin(to: content)
        shownPane = pane
    }

    /// Makes the window as large as the pane shown, its top where it was.
    private func fit() {
        root.layoutSubtreeIfNeeded()
        let size = root.fittingSize
        guard let host, host.contentLayoutRect.size != size else { return }
        var frame = host.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        frame.origin = NSPoint(x: host.frame.minX, y: host.frame.maxY - frame.height)
        host.setFrame(frame, display: true, animate: host.isVisible)
    }

    /// The identifier of the button of `pane`; a pane this shell doesn't know has its number.
    private static func identifier(of pane: gd_SettingsPane) -> NSToolbarItem.Identifier {
        let number = pane.rawValue
        return identifiers[pane] ?? NSToolbarItem.Identifier("settings.pane.\(number)")
    }

    private func pane(of identifier: NSToolbarItem.Identifier) -> gd_SettingsPane? {
        order.first { SettingsPanel.identifier(of: $0) == identifier }
    }

    // ---- the toolbar ----

    func toolbar(_: NSToolbar, itemForItemIdentifier identifier: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar _: Bool) -> NSToolbarItem? {
        guard let pane = pane(of: identifier) else { return nil }
        let item = NSToolbarItem(itemIdentifier: identifier)
        let name = text(gd_SettingsPane_text(language, pane))
        item.label = name
        item.image = NSImage(systemSymbolName: SettingsPanel.symbols[pane] ?? "gearshape",
                             accessibilityDescription: name)
        item.target = self
        item.action = #selector(picked(_:))
        return item
    }

    func toolbarAllowedItemIdentifiers(_: NSToolbar) -> [NSToolbarItem.Identifier] {
        order.map(SettingsPanel.identifier(of:))
    }

    func toolbarDefaultItemIdentifiers(_: NSToolbar) -> [NSToolbarItem.Identifier] {
        order.map(SettingsPanel.identifier(of:))
    }

    func toolbarSelectableItemIdentifiers(_: NSToolbar) -> [NSToolbarItem.Identifier] {
        order.map(SettingsPanel.identifier(of:))
    }

    /// A button of the toolbar asks the core to show its pane; the next event marks it.
    @objc private func picked(_ item: NSToolbarItem) {
        guard let pane = pane(of: item.itemIdentifier) else { return }
        host?.makeFirstResponder(nil)
        core.send(gd_SettingsPanePick(pane: pane), gd_send_settings_pane_select)
    }
}

/// A list of names in a pane of the settings, as a list of macOS that people add to and remove
/// from: a table of the names in a bordered box, without a heading, as the window's title names
/// what it lists, and + and − under it, joined to its foot. A row clicked selects what it names,
/// whose details the fields beside the list show; + adds one and − removes the one selected,
/// enabled while the event offers it. The row selected is the model's. The pane Templates lists
/// GitDesk's commit templates, the pane Repositories the groups of the repositories, and the sheet
/// Custom Tools the tools the person added
/// (docs/ux/macos-conventions.md, "A list that people add to";
/// docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md;
/// docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md;
/// docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
@MainActor
final class NameList: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    /// What a list names, and what its buttons and rows send.
    struct Kind {
        /// What one row names, which its identifiers are made of: `settings.<one>s` the table,
        /// `settings.<one>.add` and `.remove` the buttons, `settings.<one>:<row>` a row.
        let one: String
        /// The name of the list, the pane's or the sheet's.
        let label: String
        let add: (action: gd_action_id, send: Send, words: String)
        let remove: (action: gd_action_id, send: Send, words: String)
        let names: (gd_FormDialogModel) -> [String]
        let selected: (gd_FormDialogModel) -> Int?
        let select: @MainActor (Core, UInt32) -> Void
        /// What a row takes dropped on it, the text of that type, and what the drop sends with the
        /// place of the row; none for a list that takes no drop.
        var drop: (type: NSPasteboard.PasteboardType, send: @MainActor (Core, String, UInt32) -> Void)? = nil

        static var templates: Kind { Kind(
            one: "template", label: text(gd_SettingsPane_text(language, GD_SettingsPane_templates)),
            add: (GD_ACTION_settings_template_add, gd_send_settings_template_add, text(GD_TEXT_add_template)),
            remove: (GD_ACTION_settings_template_remove, gd_send_settings_template_remove,
                     text(GD_TEXT_remove_template)),
            names: { $0.has_templates != 0 ? list($0.templates, $0.templates_len).map { text($0) } : [] },
            selected: { optional($0.has_selectedTemplate, $0.selectedTemplate).map(Int.init) },
            select: { $0.send(gd_TemplateChoice(place: $1), gd_send_settings_template_select) }) }

        static var groups: Kind { Kind(
            one: "group", label: text(gd_SettingsPane_text(language, GD_SettingsPane_repositories)),
            add: (GD_ACTION_settings_group_add, gd_send_settings_group_add, text(GD_TEXT_add_group)),
            remove: (GD_ACTION_settings_group_remove, gd_send_settings_group_remove, text(GD_TEXT_remove_group)),
            names: { $0.has_groups != 0 ? list($0.groups, $0.groups_len).map { text($0) } : [] },
            selected: { optional($0.has_selectedGroup, $0.selectedGroup).map(Int.init) },
            select: { $0.send(gd_GroupChoice(place: $1), gd_send_settings_group_select) },
            // A repository's row dropped on a group moves it there, as its pop-up does.
            drop: (GroupedRepositoryList.dragged, { GroupedRepositoryList.move($0, $1, $2) })) }

        static var customTools: Kind { Kind(
            one: "customTool", label: text(GD_TEXT_custom_tools),
            add: (GD_ACTION_customTool_add, gd_send_customTool_add, text(GD_TEXT_add_tool)),
            remove: (GD_ACTION_customTool_remove, gd_send_customTool_remove, text(GD_TEXT_remove_tool)),
            names: { $0.has_customTools != 0 ? list($0.customTools, $0.customTools_len).map { text($0) } : [] },
            selected: { optional($0.has_selectedCustomTool, $0.selectedCustomTool).map(Int.init) },
            select: { $0.send(gd_CustomToolChoice(place: $1), gd_send_customTool_select) }) }
    }

    /// How tall the list is with its buttons, which the fields beside it end with.
    static let height: CGFloat = 320
    /// Wide enough for a name such as Conventional Commits.
    static let width: CGFloat = 200
    let view: NSView
    private let core: Core
    private let kind: Kind
    private let table = NSTableView()
    private let scroll = NSScrollView()
    private let add: ActionButton
    private let remove: ActionButton
    /// The names the table shows, in their order.
    private var names: [String] = []
    /// The selection of the table is being set from an event, not by the user.
    private var applying = false

    /// `ending` runs before + and − send their action: it ends the editing of a field beside the
    /// list, which applies it to what it shows first. `height` is the list's with its buttons.
    init(core: Core, kind: Kind, height: CGFloat = NameList.height, ending: @escaping () -> Void = {}) {
        self.core = core
        self.kind = kind
        add = ActionButton("", identifier: "settings.\(kind.one).add", stands: kind.add.action) {
            ending()
            core.send(kind.add.send)
        }
        remove = ActionButton("", identifier: "settings.\(kind.one).remove", stands: kind.remove.action) {
            ending()
            core.send(kind.remove.send)
        }
        let buttons = listButtons(add: add, adding: kind.add.words, remove: remove, removing: kind.remove.words)
        view = column([scroll, buttons], spacing: 0)
        super.init()
        let nameColumn = NSTableColumn(identifier: .init("name"))
        nameColumn.resizingMask = .autoresizingMask
        table.addTableColumn(nameColumn)
        table.headerView = nil
        table.style = .plain
        table.rowSizeStyle = .default
        table.allowsEmptySelection = true
        table.dataSource = self
        table.delegate = self
        table.setAccessibilityIdentifier("settings.\(kind.one)s")
        table.setAccessibilityLabel(kind.label)
        if let drop = kind.drop {
            table.registerForDraggedTypes([drop.type])
            table.draggingDestinationFeedbackStyle = .regular
        }
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .bezelBorder
        scroll.height(height - 22)
        for part in view.subviews { part.widthAnchor.constraint(equalToConstant: NameList.width).isActive = true }
        view.width(NameList.width)
    }

    func render(_ shown: Shown) {
        guard let model = gd_model_as_FormDialogModel(shown.top)?.pointee else { return }
        let listed = kind.names(model)
        applying = true
        if listed != names {
            names = listed
            table.reloadData()
        }
        if let selected = kind.selected(model) {
            if table.selectedRow != selected { table.selectRowIndexes([selected], byExtendingSelection: false) }
            table.scrollRowToVisible(selected)
        } else if table.selectedRow >= 0 {
            table.deselectAll(nil)
        }
        applying = false
        add.enable(shown)
        remove.enable(shown)
    }

    func numberOfRows(in _: NSTableView) -> Int {
        names.count
    }

    func tableView(_ table: NSTableView, viewFor _: NSTableColumn?, row: Int) -> NSView? {
        let id = NSUserInterfaceItemIdentifier(kind.one)
        let cell = table.makeView(withIdentifier: id, owner: nil) as? NSTableCellView ?? {
            let made = NSTableCellView()
            made.identifier = id
            let name = NSTextField(labelWithString: "")
            name.lineBreakMode = .byTruncatingMiddle
            name.translatesAutoresizingMaskIntoConstraints = false
            made.addSubview(name)
            made.textField = name
            NSLayoutConstraint.activate([
                name.leadingAnchor.constraint(equalTo: made.leadingAnchor, constant: 4),
                name.trailingAnchor.constraint(equalTo: made.trailingAnchor, constant: -4),
                name.centerYAnchor.constraint(equalTo: made.centerYAnchor),
            ])
            return made
        }()
        cell.textField?.stringValue = names[row]
        cell.setAccessibilityIdentifier("settings.\(kind.one):\(row)")
        return cell
    }

    /// A row the person selects selects what it names in the core; the next event shows its fields.
    func tableViewSelectionDidChange(_: Notification) {
        guard !applying, table.selectedRow >= 0 else { return }
        kind.select(core, UInt32(table.selectedRow))
    }

    /// A drop is taken on a row, which the table highlights, and not between two rows.
    func tableView(_: NSTableView, validateDrop info: NSDraggingInfo, proposedRow row: Int,
                   proposedDropOperation operation: NSTableView.DropOperation) -> NSDragOperation {
        guard let drop = kind.drop, operation == .on, names.indices.contains(row),
              info.draggingPasteboard.string(forType: drop.type) != nil else { return [] }
        return .move
    }

    func tableView(_: NSTableView, acceptDrop info: NSDraggingInfo, row: Int,
                   dropOperation operation: NSTableView.DropOperation) -> Bool {
        guard let drop = kind.drop, operation == .on, names.indices.contains(row),
              let dropped = info.draggingPasteboard.string(forType: drop.type) else { return false }
        drop.send(core, dropped, UInt32(row))
        return true
    }
}

/// The values of the placeholder selected in the Message of the pane Templates, under it, as a list
/// renamed in place and reordered: labelled as a form's field, a table of a value a row in a
/// bordered box, + and − joined under it, and the refusal of the value typed under them, as a form's
/// field has its error. The placeholder and the value selected are the model's. While no
/// placeholder is selected the list is empty and dimmed, its label too, the model's note in its
/// middle. A row selected selects its value, which a click on it, a double click, Return or Tab
/// edits in place, each keystroke sent as `templateValue` and applied once the edit ends; Escape
/// gives back the value it had. + adds a value, which is selected and edited, − removes the one
/// selected, and a drag, the row's menu or ⌥⌘↑ and ⌥⌘↓ move one
/// (docs/ux/macos-conventions.md, "A list renamed in place and reordered";
/// docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
@MainActor
final class PlaceholderValueList: NSObject {
    /// How many rows the list shows without scrolling.
    private static let shownRows: CGFloat = 4
    /// How tall the list is with its label and its buttons, without the refusal under them.
    static let height: CGFloat = 17 + 6 + shownRows * ReorderedList.rowHeight + 2 + 22

    let view: NSView
    private let core: Core
    private let title: NSTextField
    private let values: ReorderedList
    private let note = label(size: NSFont.smallSystemFontSize)
    private let refusal = errorLabel(identifier: "field:templateValue.error")
    /// The placeholder and the value the model selects.
    private var placeholder: Int?
    private var selected: Int?

    init(core: Core) {
        self.core = core
        title = label(text(gd_AppSettingsDialog_label(language, GD_AppSettingsDialog_templateValue)))
        title.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        values = ReorderedList(kind: .init(
            one: "settings.value", list: "settings.values", row: "settings.valueRow", name: "settings.value",
            label: title.stringValue, dragged: .init("org.gitdesk.placeholder-value"), shownRows: Self.shownRows,
            add: (GD_ACTION_settings_value_add, text(GD_TEXT_add_value)),
            remove: (GD_ACTION_settings_value_remove, text(GD_TEXT_remove_value)),
            move: GD_ACTION_settings_value_move))
        let stack = column([title, values.view, refusal], spacing: 4)
        stack.setCustomSpacing(6, after: title)
        for part in [values.view, refusal] { part.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true }
        view = stack
        super.init()
        values.added = { core.send(gd_send_settings_value_add) }
        // − removes the value selected, which the model selects first where a row's menu removes
        // another; the model then selects the next, else the one before.
        values.removed = { [unowned self] place in
            if place != selected { select(place) }
            core.send(gd_send_settings_value_remove)
        }
        values.moves = { place, before in
            core.send(gd_ValueMove(value: UInt32(place), has_beforeValue: before != nil ? 1 : 0,
                                   beforeValue: UInt32(before ?? 0)), gd_send_settings_value_move)
        }
        values.typed = { [unowned self] in typed($0, $1) }
        // The edit ended applies the value, as a field of a pane left does.
        values.ended = { core.send(gd_SettingsApply(field: GD_SettingsField_templateValue), gd_send_settings_apply) }
        values.picked = { [unowned self] place in
            if place >= 0, place != selected { select(place) }
        }
        // The settings have no default button: Return edits the value selected, as Finder's renames.
        values.table.returned = { [unowned self] in _ = values.editSelected() }
        // The note while no placeholder is selected, in the middle of the empty list.
        note.textColor = .tertiaryLabelColor
        note.alignment = .center
        note.maximumNumberOfLines = 0
        note.setAccessibilityIdentifier("settings.values.note")
        note.translatesAutoresizingMaskIntoConstraints = false
        values.view.addSubview(note)
        NSLayoutConstraint.activate([
            note.centerXAnchor.constraint(equalTo: values.scroll.centerXAnchor),
            note.centerYAnchor.constraint(equalTo: values.scroll.centerYAnchor),
            note.widthAnchor.constraint(lessThanOrEqualTo: values.scroll.widthAnchor, constant: -24),
        ])
    }

    func render(_ shown: Shown, current: Bool) {
        guard let model = gd_model_as_FormDialogModel(shown.top)?.pointee else { return }
        placeholder = optional(model.has_selectedPlaceholder, model.selectedPlaceholder).map(Int.init)
        selected = optional(model.has_selectedValue, model.selectedValue).map(Int.init)
        let named = model.has_templatePlaceholders != 0
            ? list(model.templatePlaceholders, model.templatePlaceholders_len) : list(nil, 0)
        var given = placeholder.flatMap { named.indices.contains($0) ? named[$0] : nil }
            .map { list($0.values, $0.values_len).map { text($0) } } ?? []
        // The value selected as the form holds it, renamed and not applied, or refused.
        if current, let selected, given.indices.contains(selected),
           let fields = gd_form_AppSettingsDialog(shown.window)?.pointee,
           let typed = optional(fields.has_templateValue, fields.templateValue) {
            given[selected] = typed
        }
        values.show(given.map { .init(name: $0) }, selection: .model(selected))
        let said = optional(model.has_valuesNote, model.valuesNote)
        note.stringValue = said ?? ""
        note.isHidden = said == nil
        title.textColor = said == nil ? .labelColor : .disabledControlTextColor
        values.table.isEnabled = placeholder != nil
        values.render(shown)
        refusal.stringValue = text(gd_AppSettingsDialog_error(shown.formEntry, GD_AppSettingsDialog_templateValue))
        refusal.isHidden = refusal.stringValue.isEmpty
    }

    /// What the Message's selection selects: the pill selected alone, or none, sent where it is
    /// not the model's already.
    func messageSelected(_ place: Int?) {
        guard place != placeholder else { return }
        placeholder = place
        core.send(gd_PlaceholderChoice(has_placeholder: place != nil ? 1 : 0, placeholder: UInt32(place ?? 0)),
                  gd_send_settings_placeholder_select)
    }

    /// Selects the value `place` in the core.
    private func select(_ place: Int) {
        selected = place
        core.send(gd_ValueChoice(value: UInt32(place)), gd_send_settings_value_select)
    }

    /// The value typed is sent as the one selected: a row edited before the model selects it is
    /// selected first.
    private func typed(_ place: Int, _ value: String) {
        if place != selected { select(place) }
        core.edit(GD_FORM_AppSettingsDialog, value, gd_edit_AppSettingsDialog_templateValue)
    }
}

/// The sheet Custom Tools over the settings, `CustomToolsDialog`: the list of the tools the person
/// added with + and − under it, beside the Name, the Diff command, the Merge command and the box
/// of the merge command's exit code of the one selected, which can't be edited while none is. Each
/// field applies as it is left, the box as it changes, as a pane's do; Done, the default button,
/// closes the sheet, after the field being edited is applied, and so does Escape
/// (docs/ux/macos-conventions.md, "A list that people add to";
/// docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
final class CustomToolsSheet: DialogFrame {
    private let list: NameList
    private let fields: [FormFields.Row]

    init(core: Core) {
        var ending: () -> Void = {}
        let list = NameList(core: core, kind: .customTools) { ending() }
        let fields = FormFields.of(GD_FORM_CustomToolsDialog, core: core)
        // The fields as wide as the column beside the list, and as tall as they are, at its top:
        // what height the list leaves goes to a space under them.
        let group = FormFields.group(fields).view
        let space = NSView()
        space.setContentHuggingPriority(.init(1), for: .vertical)
        space.setContentCompressionResistancePriority(.init(1), for: .vertical)
        let column = GitDesk.column([group, space], spacing: 0)
        column.distribution = .fill
        group.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true
        let body = row([list.view, column], spacing: 16)
        body.alignment = .top
        body.distribution = .fill
        column.setContentHuggingPriority(.init(1), for: .horizontal)
        self.list = list
        self.fields = fields
        super.init(core: core, body: [body], width: DialogFrame.wide)
        ending = { [unowned self] in window.makeFirstResponder(nil) }
        cancel.isHidden = true
        window.cancelled = { [unowned self] in submit() }
    }

    /// Done: the field being edited is applied first, then the sheet closes.
    override func submit() {
        window.makeFirstResponder(nil)
        core.send(gd_send_dialog_cancel)
    }

    override func render(_ shown: Shown) {
        guard let model = gd_model_as_FormDialogModel(shown.top)?.pointee else { return }
        let current = shown.form.map(core.includesEdits) ?? true
        list.render(shown)
        for field in fields { field.render(shown, current: current) }
        show(shown, title: text(model.title), message: nil, notice: optional(model.has_notice, model.notice),
             primary: text(GD_TEXT_done), canSubmit: shown.can(GD_ACTION_dialog_cancel))
    }
}

/// The repositories GitDesk keeps, in the pane Repositories, as a table in a bordered box: each row
/// the repository's name, its folder as its help, and a pop-up button of its group, None and the
/// groups by name, the one it is in shown. A choice moves it there at once, and the next event
/// shows it; a pop-up is reached by the keyboard and VoiceOver as by the pointer. A row dragged
/// onto a group of the list of groups moves it there too
/// (docs/ux/macos-conventions.md, "Settings";
/// docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md).
@MainActor
final class GroupedRepositoryList: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    /// What a drag of a row carries: the repository's path.
    nonisolated static let dragged = NSPasteboard.PasteboardType("org.gitdesk.repository")

    /// Moves the repository `path` into the group at `place`, as its pop-up's choice does.
    static func move(_ core: Core, _ path: String, _ place: UInt32?) {
        core.send(gd_send_settings_repository_group) { c in
            gd_GroupMove(repository: c(path), has_group: place != nil ? 1 : 0, group: place ?? 0)
        }
    }

    private struct Listed: Equatable {
        let path: String
        let name: String
        let group: Int?
    }

    let view = NSScrollView()
    private let core: Core
    private let table = NSTableView()
    /// The repositories the table shows, and the names of the groups each pop-up lists.
    private var rows: [Listed] = []
    private var groups: [String] = []

    init(core: Core, height: CGFloat) {
        self.core = core
        super.init()
        let column = NSTableColumn(identifier: .init("repository"))
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.headerView = nil
        table.style = .plain
        table.rowSizeStyle = .large
        table.selectionHighlightStyle = .none
        table.dataSource = self
        table.delegate = self
        table.setAccessibilityIdentifier("settings.groupedRepositories")
        table.setAccessibilityLabel(text(GD_TEXT_group_repositories))
        table.setDraggingSourceOperationMask(.move, forLocal: true)
        view.documentView = table
        view.hasVerticalScroller = true
        view.autohidesScrollers = true
        view.borderType = .bezelBorder
        view.height(height)
    }

    func render(_ shown: Shown) {
        guard let model = gd_model_as_FormDialogModel(shown.top)?.pointee else { return }
        let names = NameList.Kind.groups.names(model)
        let grouped = model.has_groupedRepositories == 0
            ? [] : Array(list(model.groupedRepositories, model.groupedRepositories_len))
        let listed = grouped.map {
            Listed(path: text($0.path), name: text($0.name), group: optional($0.has_group, $0.group).map(Int.init))
        }
        guard names != groups || listed != rows else { return }
        groups = names
        rows = listed
        table.reloadData()
    }

    func numberOfRows(in _: NSTableView) -> Int {
        rows.count
    }

    func tableView(_: NSTableView, viewFor _: NSTableColumn?, row: Int) -> NSView? {
        let repository = rows[row]
        let name = GitDesk.label(repository.name)
        name.lineBreakMode = .byTruncatingMiddle
        name.toolTip = repository.path
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let popup = NSPopUpButton(frame: .zero, pullsDown: false)
        popup.addItem(withTitle: text(GD_TEXT_no_group))
        // Each item by its place: two groups' names differ, though AppKit would merge equal titles.
        for group in groups {
            popup.menu?.addItem(NSMenuItem(title: group, action: nil, keyEquivalent: ""))
        }
        popup.selectItem(at: (repository.group ?? -1) + 1)
        popup.setAccessibilityIdentifier("settings.repositoryGroup:\(repository.path)")
        popup.setAccessibilityLabel(repository.name)
        popup.target = self
        popup.action = #selector(moved(_:))
        popup.tag = row
        let cell = GitDesk.row([name, NSView(), popup])
        cell.edgeInsets = NSEdgeInsets(top: 0, left: 4, bottom: 0, right: 4)
        cell.setAccessibilityIdentifier("settings.groupedRepository:\(repository.path)")
        return cell
    }

    /// A row is dragged while there is a group to drop it on.
    func tableView(_: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
        guard rows.indices.contains(row), !groups.isEmpty else { return nil }
        let item = NSPasteboardItem()
        item.setString(rows[row].path, forType: Self.dragged)
        return item
    }

    /// A group chosen moves the repository there, None out of every group.
    @objc private func moved(_ popup: NSPopUpButton) {
        guard rows.indices.contains(popup.tag) else { return }
        let place = popup.indexOfSelectedItem - 1
        Self.move(core, rows[popup.tag].path, place >= 0 ? UInt32(place) : nil)
    }
}
