// The sheet Edit Mirrors, `EditMirrorsModel`: the mirrors of the work tree's `.gitissuez`, the
// forges the issues are mirrored to, in a table of fields, a row each with its name, address, alias
// and a radio button of the default, the pop-up of its forge where the model asks for one and its
// refusal under it, + and − joined under the table, and the core's note on the mirrors removed
// (docs/ux/macos-conventions.md, "A list that people add to"). It draws the rows as the model
// says them, and sends Cancel. Which row is selected is the shell's.

import AppKit
import CGitDesk

/// A row of the table, as the model says it.
private struct MirrorEntry: Equatable {
    let name: String
    let address: String
    let alias: String
    let isDefault: Bool
    /// The host whose forge the row asks for; nil where the address says.
    let asksForge: String?
    let forge: gd_MirrorForge?
    let refused: String?

    init(_ item: gd_MirrorItem) {
        name = text(item.name)
        address = text(item.address)
        alias = text(item.alias)
        isDefault = item.isDefault != 0
        asksForge = optional(item.has_asksForge, item.asksForge)
        forge = optional(item.has_forge, item.forge)
        refused = optional(item.has_refused, item.refused)
    }
}

/// A forge the pop-up of a row offers, and its title.
private struct ForgeEntry: Equatable {
    let forge: gd_MirrorForge
    let title: String
}

final class MirrorsSheet: DialogFrame, NSTableViewDataSource, NSTableViewDelegate {
    /// The height of a row's line of fields, and of the line of its forge's pop-up and of its refusal.
    fileprivate static let lineHeight: CGFloat = 24
    fileprivate static let forgeHeight: CGFloat = 26
    fileprivate static let refusalHeight: CGFloat = 18
    /// How many rows of one line the table shows without scrolling.
    private static let shownRows: CGFloat = 5

    private let table = NSTableView()
    private let scroll = NSScrollView()
    private let add: ActionButton
    private let remove: ActionButton
    /// The core's note on the mirrors removed whose forges issues have ids on, after a symbol of
    /// warning.
    private let noteText = label(size: NSFont.smallSystemFontSize)
    private let note: NSStackView
    private let defaultColumn = NSTableColumn(identifier: .init("default"))
    private var entries: [MirrorEntry] = []
    private var forges: [ForgeEntry] = []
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
            (NSTableColumn(identifier: .init("name")), text(GD_TEXT_mirror_name), 120),
            (NSTableColumn(identifier: .init("address")), text(GD_TEXT_mirror_address), 290),
            (NSTableColumn(identifier: .init("alias")), text(GD_TEXT_mirror_alias), 80),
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
        let given = list(model.mirrors, model.mirrors_len).map(MirrorEntry.init)
        let offered = list(model.forges, model.forges_len).map { ForgeEntry(forge: $0.forge, title: text($0.title)) }
        // The radio buttons of the default while one is picked of several.
        defaultColumn.isHidden = model.picksDefault == 0
        if given != entries || offered != forges {
            entries = given
            forges = offered
            let selected = table.selectedRow
            table.reloadData()
            if entries.indices.contains(selected) {
                table.selectRowIndexes([selected], byExtendingSelection: false)
            }
        }
        add.enable(shown)
        enableRemove()
        let said = optional(model.has_note, model.note)
        noteText.stringValue = said ?? ""
        note.isHidden = said == nil
        show(shown, title: text(model.title), message: nil, notice: optional(model.has_notice, model.notice),
             primary: text(model.primary), canSubmit: shown.can(GD_ACTION_dialog_submit))
    }

    /// − is enabled while the event offers it and a row is selected.
    private func enableRemove() {
        guard let shown else { return }
        remove.enable(shown)
        remove.isEnabled = remove.isEnabled && table.selectedRow >= 0
    }

    // ---- the table ----

    func numberOfRows(in _: NSTableView) -> Int {
        entries.count
    }

    /// A row is its line of fields, with the line of its forge's pop-up and its refusal under it
    /// where it has them.
    func tableView(_: NSTableView, heightOfRow row: Int) -> CGFloat {
        let entry = entries[row]
        return Self.lineHeight + (entry.asksForge == nil ? 0 : Self.forgeHeight)
            + (entry.refused == nil ? 0 : Self.refusalHeight)
    }

    func tableView(_ table: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        guard let id = column?.identifier else { return nil }
        let cell = table.makeView(withIdentifier: id, owner: nil) as? MirrorCell ?? {
            let made = MirrorCell(MirrorCell.Part(rawValue: id.rawValue) ?? .name)
            made.identifier = id
            return made
        }()
        cell.show(entries[row], place: row, forges: forges)
        return cell
    }

    func tableViewSelectionDidChange(_: Notification) {
        enableRemove()
    }
}

/// A cell of a row, top-aligned in it: the name, the address with the pop-up of its forge and the
/// row's refusal under it, the alias, or the radio button of the default.
private final class MirrorCell: NSTableCellView {
    enum Part: String { case name, address, alias, `default` }

    private let part: Part
    private let field = NSTextField(labelWithString: "")
    private let radio = NSButton(radioButtonWithTitle: "", target: nil, action: nil)
    private let forgeLabel = label(text(GD_TEXT_mirror_forge), size: NSFont.smallSystemFontSize)
    private let forge = NSPopUpButton(frame: .zero, pullsDown: false)
    private let forgeLine: NSStackView
    private let refusal = errorLabel(identifier: "")
    /// The row's default as the model says it, which a click on the radio button doesn't change.
    private var isDefault = false

    init(_ part: Part) {
        self.part = part
        forgeLabel.textColor = .secondaryLabelColor
        forge.controlSize = .small
        forge.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        forge.setAccessibilityLabel(text(GD_TEXT_mirror_forge))
        forgeLine = row([forgeLabel, forge, NSView()], spacing: 6)
        forgeLine.alignment = .firstBaseline
        super.init(frame: .zero)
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
            field.lineBreakMode = part == .address ? .byTruncatingMiddle : .byTruncatingTail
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
        refusal.height(MirrorsSheet.refusalHeight)
        let parts = part == .address ? [line, forgeLine, refusal] : [line]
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

    /// Shows the part of `entry`, the row at `place`, whose forge's pop-up offers `forges`.
    func show(_ entry: MirrorEntry, place: Int, forges: [ForgeEntry]) {
        setAccessibilityIdentifier("mirrors.row:\(place)")
        if part != .default { field.setAccessibilityIdentifier("mirrors.\(part.rawValue):\(place)") }
        switch part {
        case .name: field.stringValue = entry.name
        case .alias: field.stringValue = entry.alias
        case .address:
            field.stringValue = entry.address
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
            refusal.setAccessibilityIdentifier("mirrors.refused:\(place)")
        case .default:
            isDefault = entry.isDefault
            radio.state = isDefault ? .on : .off
            radio.setAccessibilityIdentifier("mirrors.default:\(place)")
        }
    }

    /// The radio button shows the default the model says.
    @objc private func clicked() {
        radio.state = isDefault ? .on : .off
    }
}
