// The popover that finds a value of an issue's field by typing some characters of it: an issue by
// its title or its short id, for Parent and Blocked by, and a branch or a tag by its name, for
// Branches and tags, in the sheet New Issue and in the detail of an issue
// (docs/ux/macos-conventions.md, "An issue found by typing"): a search field over the list of the
// core's matches, the closest first. The core matches and orders; the shell sends what is typed
// as an edit of the form and what is picked.

import AppKit
import CGitDesk

/// The button that opens a picker: drawn as a pop-up button, as wide as a form's fields and titled
/// by what the field holds, or, with an `image`, as the detail's small borderless chevron. A click
/// runs `opens` in place of a menu.
final class PopoverButton: NSPopUpButton {
    var opens: () -> Void = {}

    convenience init(identifier: String, image: String? = nil) {
        self.init(frame: .zero, pullsDown: false)
        setAccessibilityIdentifier(identifier)
        let item = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        if let image { showSymbol(image, on: item) }
        menu?.addItem(item)
    }

    /// The title the button shows.
    func show(title: String) {
        if item(at: 0)?.title != title { item(at: 0)?.title = title }
    }

    override func mouseDown(with _: NSEvent) {
        if isEnabled { opens() }
    }

    override func performClick(_: Any?) {
        if isEnabled { opens() }
    }

    override func accessibilityPerformPress() -> Bool {
        performClick(nil)
        return true
    }
}

/// A field's picker of issues, or of branches and tags: what opens it, its popover, the search
/// field and the list.
@MainActor
final class IssuePicker: NSObject, NSSearchFieldDelegate, NSTableViewDataSource, NSTableViewDelegate,
    NSPopoverDelegate {
    /// How many values the field holds: a pick of one sets it and closes the popover, a pick of
    /// several adds or takes away that one and leaves it open.
    enum Holds {
        case one, several
    }

    /// A value the list shows, read out of the event: an issue, or a branch or a tag.
    struct Match: Equatable {
        /// What a pick hands on, and what names its row: an issue's id and short id, a branch's or
        /// a tag's name.
        let id: String
        let key: String
        let title: String
        /// An issue's short id, in monospaced secondary text before its title.
        var code: String?
        /// The symbol before it and what it says, nil for a mark that says nothing the title
        /// doesn't; nil for none.
        var mark: String?
        var markLabel: String?
        /// The repository has none of it: the title dimmed, as an item that is unavailable, with
        /// what the core says of it as its help.
        var missing: String?
        let picked: Bool
    }

    /// What the list shows, read out of `gd_IssuePicker` or `gd_RefPicker`.
    struct Model: Equatable {
        var matches: [Match] = []
        var none = false
        var empty: String?

        init() {}

        init(_ picker: gd_IssuePicker) {
            matches = list(picker.matches, picker.matches_len).map {
                let state = text(gd_IssueState_text(language, $0.state))
                return Match(id: text($0.id), key: text($0.shortId), title: text($0.title), code: text($0.shortId),
                             mark: $0.state.symbol, markLabel: state,
                             picked: $0.picked != 0)
            }
            none = picker.none != 0
            empty = optional(picker.has_empty, picker.empty)
        }

        /// The branches and tags of `picker`, each the repository has none of with its help of
        /// `missing`, by its name, as the field's values say it.
        init(_ picker: gd_RefPicker, missing: [String: String]) {
            matches = list(picker.matches, picker.matches_len).map {
                let name = text($0.name)
                let mark: String? = switch optional($0.has_kind, $0.kind) {
                case GD_RefKind_branch?: "arrow.triangle.branch"
                case GD_RefKind_remoteBranch?: "cloud"
                case GD_RefKind_tag?: "tag"
                default: nil
                }
                return Match(id: name, key: name, title: name, mark: mark,
                             missing: $0.has_kind == 0 ? missing[name] ?? "" : nil, picked: $0.picked != 0)
            }
            empty = optional(picker.has_empty, picker.empty)
        }
    }

    /// The popover open, of any picker, for the script that drives the app.
    private(set) static weak var opened: NSPopover?

    private let holds: Holds
    /// The name its views are identified by: `<name>.search`, `<name>.matches`, `<name>.empty`,
    /// a row `<name>.match:<key>` and `<name>.match.none`, its checkmark `….checked`.
    private let name: String
    private let search = NSSearchField()
    private let table = NSTableView()
    private let empty = label()
    private let popover = NSPopover()
    private var model = Model()
    /// What is typed, sent as an edit; and the value picked, by its id, or nil for None.
    private let typed: (String) -> Void
    private let picked: (String?) -> Void
    /// The text of the search sent last, or the core's.
    private var sent = ""
    /// The height of the list: as tall as its rows, up to `rows` of them, or one row's for what it
    /// says while it lists none.
    private var listHeight: NSLayoutConstraint!

    private static let width: CGFloat = 380
    private static let rowHeight: CGFloat = 24
    private static let rows = 8

    init(name: String, label words: String, placeholder: String, holds: Holds,
         typed: @escaping (String) -> Void, picked: @escaping (String?) -> Void) {
        self.name = name
        self.holds = holds
        self.typed = typed
        self.picked = picked
        super.init()
        search.placeholderString = placeholder
        search.setAccessibilityLabel(words)
        search.setAccessibilityIdentifier("\(name).search")
        search.sendsSearchStringImmediately = true
        search.delegate = self
        let scroll = NSScrollView()
        setUpList(table, in: scroll, column: "issue")
        table.rowHeight = IssuePicker.rowHeight
        table.setAccessibilityIdentifier("\(name).matches")
        table.setAccessibilityLabel(words)
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.action = #selector(clicked)
        table.refusesFirstResponder = true
        empty.textColor = .secondaryLabelColor
        empty.alignment = .center
        empty.setAccessibilityIdentifier("\(name).empty")
        let list = NSView()
        scroll.pin(to: list)
        empty.translatesAutoresizingMaskIntoConstraints = false
        list.addSubview(empty)
        let view = column([search, list], spacing: 8, insets: 10)
        listHeight = list.heightAnchor.constraint(equalToConstant: IssuePicker.rowHeight)
        NSLayoutConstraint.activate([
            view.widthAnchor.constraint(equalToConstant: IssuePicker.width),
            search.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -20),
            list.widthAnchor.constraint(equalTo: search.widthAnchor),
            listHeight,
            empty.centerXAnchor.constraint(equalTo: list.centerXAnchor),
            empty.centerYAnchor.constraint(equalTo: list.centerYAnchor),
            empty.widthAnchor.constraint(lessThanOrEqualTo: list.widthAnchor, constant: -20),
        ])
        let controller = NSViewController()
        controller.view = view
        popover.contentViewController = controller
        popover.behavior = .transient
        popover.delegate = self
    }

    /// Whether the popover is closing: it is shown until its animation of closing ends.
    private var closing = false

    /// Whether the popover is open, and not closing: one that closes is not shown again as a page
    /// is laid out anew.
    var isOpen: Bool { popover.isShown && !closing }

    /// Opens the popover below `anchor`, the field's button, the search field taking the focus
    /// with its text selected, so typing replaces it; while it is open, shows it there again, as
    /// an event may have laid it out anew. In a sheet, the last field's opens above its button,
    /// as below it would cover the sheet's buttons. With `field`, the popover stands below the
    /// field's rows rather than the button, its arrow still at the button, so a row a pick adds
    /// stays in sight. Where the button may leave the window as a page is laid out again, which
    /// would close the popover, it is positioned on `host`, a view that stays, at that place. It
    /// opens at the top of its list, its first row selected.
    func open(under anchor: NSView, below field: NSView? = nil, in host: NSView? = nil) {
        guard anchor.window != nil else { return }
        // One that is closing opens again, as one that is closed does.
        let opening = !isOpen
        closing = false
        let on = host ?? anchor
        var place = anchor.convert(anchor.bounds, to: on)
        if let field, field.window != nil {
            let rows = field.convert(field.bounds, to: on)
            place = NSRect(x: place.minX, y: rows.minY, width: place.width, height: rows.height)
        }
        let above = (anchor.window as? SheetWindow)?.isLast(anchor) ?? false
        // Whichever way the view counts its height: a control's runs down.
        popover.show(relativeTo: place, of: on, preferredEdge: above != on.isFlipped ? .maxY : .minY)
        guard opening else { return }
        IssuePicker.opened = popover
        // It opens at the closest, on this issue as on another, so Return picks it: a pick keeps
        // the row only while the popover stays open.
        if table.numberOfRows > 0 {
            table.selectRowIndexes([0], byExtendingSelection: false)
            table.scrollRowToVisible(0)
        }
        // The popover takes the keys, so Return and Escape are its own, not the window's under it.
        let window = popover.contentViewController?.view.window
        window?.makeKey()
        window?.makeFirstResponder(search)
        search.selectText(nil)
    }

    /// Shows what the core matched of `search`, the text it holds, which the field shows where the
    /// event includes every edit sent (`current`) and the field is not typed into.
    func show(_ next: Model, search value: String, current: Bool) {
        if current, search.currentEditor() == nil, search.stringValue != value { search.stringValue = value }
        if current { sent = value }
        guard next != model else { return }
        // A pick changes only the checkmarks: the same rows keep the selection and the place in the
        // list, so the next pick goes on from there.
        let same = next.none == model.none && next.matches.map(\.id) == model.matches.map(\.id)
        let selection = table.selectedRowIndexes
        model = next
        table.reloadData()
        if same {
            table.selectRowIndexes(selection, byExtendingSelection: false)
        } else if table.numberOfRows > 0 {
            // Otherwise the closest is selected, so Return picks it.
            table.selectRowIndexes([0], byExtendingSelection: false)
            table.scrollRowToVisible(0)
        }
        empty.stringValue = model.empty ?? ""
        empty.isHidden = model.empty == nil
        fit()
    }

    /// Makes the popover as tall as its search field and its rows, up to `rows` of them, after which
    /// the list scrolls; the one line of what it says while it lists none.
    private func fit() {
        let shown = min(table.numberOfRows, IssuePicker.rows)
        let height: CGFloat
        if shown == 0 {
            height = IssuePicker.rowHeight
        } else {
            // The table's own margins over its first row and under its last, as its style lays them.
            let first = table.rect(ofRow: 0)
            height = table.rect(ofRow: shown - 1).maxY + first.minY
        }
        guard listHeight.constant != height else { return }
        listHeight.constant = height
        guard let view = popover.contentViewController?.view else { return }
        view.layoutSubtreeIfNeeded()
        popover.contentSize = view.fittingSize
    }

    /// The match of a row, or nil for None.
    private func match(at row: Int) -> Match? {
        let place = row - (model.none ? 1 : 0)
        return place >= 0 && place < model.matches.count ? model.matches[place] : nil
    }

    private func pick(row: Int) {
        guard row >= 0, row < table.numberOfRows else { return }
        let match = match(at: row)
        picked(match?.id)
        if holds == .one { popover.performClose(nil) }
    }

    @objc private func clicked() {
        pick(row: table.clickedRow)
    }

    // ---- the search field ----

    func controlTextDidChange(_: Notification) {
        guard search.stringValue != sent else { return }
        sent = search.stringValue
        typed(search.stringValue)
    }

    /// ↓ and ↑ move the selection of the list, Return picks the row selected, Escape closes.
    func control(_: NSControl, textView _: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.moveDown(_:)), #selector(NSResponder.moveUp(_:)):
            let rows = table.numberOfRows
            guard rows > 0 else { return true }
            let step = selector == #selector(NSResponder.moveDown(_:)) ? 1 : -1
            let next = min(max(table.selectedRow + step, 0), rows - 1)
            table.selectRowIndexes([next], byExtendingSelection: false)
            table.scrollRowToVisible(next)
            return true
        case #selector(NSResponder.insertNewline(_:)):
            pick(row: table.selectedRow)
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            popover.performClose(nil)
            return true
        default:
            return false
        }
    }

    // ---- the list ----

    func numberOfRows(in _: NSTableView) -> Int {
        model.matches.count + (model.none ? 1 : 0)
    }

    func tableView(_: NSTableView, viewFor _: NSTableColumn?, row index: Int) -> NSView? {
        let match = match(at: index)
        let cell = table.makeView(withIdentifier: MatchCell.id, owner: nil) as? MatchCell ?? MatchCell()
        // None is checked while the field holds no value the list shows.
        cell.show(match, of: name, checked: match?.picked ?? !model.matches.contains(where: \.picked))
        return cell
    }

    // ---- the popover ----

    func popoverWillClose(_: Notification) {
        closing = true
    }

    func popoverDidClose(_: Notification) {
        closing = false
        if IssuePicker.opened === popover { IssuePicker.opened = nil }
    }
}

/// A row of a picker's list: a checkmark where it is picked, the symbol of a value and what it
/// says, an issue's short id, and the title, or None's.
final class MatchCell: NSTableCellView {
    static let id = NSUserInterfaceItemIdentifier("pickerMatch")
    private let check = symbol("checkmark", size: 11, weight: .semibold, color: .labelColor)
    private let mark = symbol("circle", size: 11)
    private let shortId = NSTextField(labelWithString: "")
    private let title = NSTextField(labelWithString: "")

    init() {
        super.init(frame: .zero)
        identifier = MatchCell.id
        shortId.font = .monospacedSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        shortId.textColor = .secondaryLabelColor
        shortId.keepsWidth()
        title.lineBreakMode = .byTruncatingTail
        title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let line = row([check, mark, shortId, title], spacing: 6)
        line.alignment = .firstBaseline
        line.edgeInsets = NSEdgeInsets(top: 0, left: 4, bottom: 0, right: 4)
        line.translatesAutoresizingMaskIntoConstraints = false
        addSubview(line)
        NSLayoutConstraint.activate([
            line.leadingAnchor.constraint(equalTo: leadingAnchor),
            line.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            line.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// Shows `match`, or None for nil, of the picker named `name`, with its checkmark where it is
    /// `checked`.
    func show(_ match: IssuePicker.Match?, of name: String, checked: Bool) {
        let id = match.map(\.key).map { key in "\(name).match:\(key)" } ?? "\(name).match.none"
        check.alphaValue = checked ? 1 : 0
        check.setAccessibilityElement(checked)
        check.setAccessibilityIdentifier(checked ? "\(id).checked" : "")
        // The mark keeps its place where a value has none, so the titles stand in one line; None
        // has no place for it.
        mark.isHidden = match == nil
        mark.image = NSImage(systemSymbolName: match?.mark ?? "circle", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 11, weight: .regular))
        mark.alphaValue = match?.mark == nil ? 0 : 1
        mark.setAccessibilityElement(match?.markLabel != nil)
        mark.setAccessibilityLabel(match?.markLabel)
        mark.toolTip = match?.markLabel
        shortId.isHidden = match?.code == nil
        shortId.stringValue = match?.code ?? ""
        title.stringValue = match?.title ?? text(GD_TEXT_none)
        title.setAccessibilityIdentifier(id)
        let missing = match?.missing
        title.textColor = missing == nil ? .labelColor : .disabledControlTextColor
        title.toolTip = missing?.isEmpty == false ? missing : nil
        title.setAccessibilityHelp(missing?.isEmpty == false ? missing : nil)
    }
}
