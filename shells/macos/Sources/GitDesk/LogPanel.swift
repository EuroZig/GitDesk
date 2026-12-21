// The window Log: what the person did and what happened in the app, as the core keeps and words it
// (`LogModel`), the oldest entry first, in a table of the time, the kind and the text, which follows
// the newest entry while it shows the last (docs/ux/macos-conventions.md, "The log").

import AppKit
import CGitDesk

/// `LogDialog`, the view of the window Log: a table of three columns without headings, the time,
/// the kind in secondary text and the text, which wraps, and Export Log… under it at the trailing
/// edge. Nothing in it is selected; the window's close button, ⌘W and Escape close it.
@MainActor
final class LogPanel: NSObject, Sheet, NSTableViewDataSource, NSTableViewDelegate {
    /// The size the window opens at, and the least it is resized to.
    static let size = NSSize(width: 760, height: 440)
    static let least = NSSize(width: 480, height: 240)
    let window = SheetWindow(width: LogPanel.size.width)
    private let table = EscapingTable()
    private let scroll = NSScrollView()
    private let textColumn = NSTableColumn(identifier: .init("text"))
    private let exportLog: ActionButton
    private var entries: [Entry] = []

    /// An entry as the model holds it.
    private struct Entry: Equatable {
        let time: String
        let kind: String
        let text: String
    }

    /// The space at either side of a cell's text, and over and under it.
    fileprivate static let inset: CGFloat = 4
    fileprivate static let font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
    fileprivate static let timeFont = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)

    init(core: Core) {
        // The core asks for the file in the save panel, and writes the log to it.
        exportLog = ActionButton(text(GD_TEXT_export_log_ellipsis), identifier: "log.export",
                                 stands: GD_ACTION_log_export) {
            core.send(gd_send_log_export)
        }
        super.init()
        let time = NSTableColumn(identifier: .init("time"))
        time.width = 132
        time.resizingMask = []
        let kind = NSTableColumn(identifier: .init("kind"))
        kind.width = 76
        kind.resizingMask = []
        textColumn.resizingMask = .autoresizingMask
        for column in [time, kind, textColumn] { table.addTableColumn(column) }
        table.headerView = nil
        table.style = .fullWidth
        table.usesAlternatingRowBackgroundColors = true
        table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        table.selectionHighlightStyle = .none
        table.allowsEmptySelection = true
        table.focusRingType = .none
        table.intercellSpacing = NSSize(width: 8, height: 0)
        table.dataSource = self
        table.delegate = self
        table.setAccessibilityIdentifier("log.list")
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false
        // A row is as tall as its text, which wraps at the width of its column.
        NotificationCenter.default.addObserver(self, selector: #selector(resized(_:)),
                                               name: NSTableView.columnDidResizeNotification, object: table)
        let buttons = row([NSView(), exportLog])
        buttons.edgeInsets = NSEdgeInsets(top: 12, left: 20, bottom: 20, right: 20)
        let stack = column([scroll, buttons], spacing: 0)
        stack.alignment = .width
        NSLayoutConstraint.activate([
            scroll.widthAnchor.constraint(greaterThanOrEqualToConstant: LogPanel.least.width),
            scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: LogPanel.least.height),
        ])
        window.hold(stack)
        window.setContentSize(LogPanel.size)
        window.cancelled = { core.send(gd_send_dialog_cancel) }
    }

    func render(_ shown: Shown) {
        guard let model = gd_model_LogDialog(shown.top)?.pointee else { return }
        // The window it is drawn in, once its shell holds it, is titled by the model.
        scroll.window?.title = text(model.title)
        exportLog.enable(shown)
        let now = list(model.entries, model.entries_len).map {
            Entry(time: text($0.time), kind: text(gd_LogKind_text(language, $0.kind)), text: text($0.text))
        }
        if now == entries { return }
        // The table follows the newest entry while it shows the last row, and stays where the
        // person scrolled to otherwise.
        let following = entries.isEmpty || scroll.contentView.bounds.maxY >= table.bounds.height - 1
        // Entries added after those drawn are added as rows; the table is drawn again otherwise.
        let before = entries.count
        let added = now.count > before && Array(now.prefix(before)) == entries
        entries = now
        if added {
            table.insertRows(at: IndexSet(integersIn: before ..< now.count), withAnimation: [])
        } else {
            table.reloadData()
        }
        if following, !entries.isEmpty { table.scrollRowToVisible(entries.count - 1) }
    }

    @objc private func resized(_: Notification) {
        table.noteHeightOfRows(withIndexesChanged: IndexSet(integersIn: 0 ..< entries.count))
    }

    func numberOfRows(in _: NSTableView) -> Int {
        entries.count
    }

    func tableView(_: NSTableView, shouldSelectRow _: Int) -> Bool {
        false
    }

    func tableView(_: NSTableView, heightOfRow row: Int) -> CGFloat {
        // A text field lays its text out 2 points in from either side.
        let width = textColumn.width - 2 * LogPanel.inset - 4
        let bounds = (entries[row].text as NSString).boundingRect(
            with: NSSize(width: max(width, 1), height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: LogPanel.font])
        return max(table.rowHeight, ceil(bounds.height) + 2 * LogPanel.inset)
    }

    func tableView(_ table: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        guard let column else { return nil }
        let cell = table.makeView(withIdentifier: column.identifier, owner: nil) as? LogCell
            ?? LogCell(column.identifier, wraps: column === textColumn)
        let entry = entries[row]
        switch column.identifier.rawValue {
        case "time": cell.shown.stringValue = entry.time
        case "kind": cell.shown.stringValue = entry.kind
        default: cell.shown.stringValue = entry.text
        }
        return cell
    }
}

/// A cell of the log's column `identifier`, which the table reuses for the rows it scrolls into
/// sight.
private final class LogCell: NSTableCellView {
    let shown = label()

    init(_ identifier: NSUserInterfaceItemIdentifier, wraps: Bool) {
        super.init(frame: .zero)
        self.identifier = identifier
        switch identifier.rawValue {
        case "time":
            shown.font = LogPanel.timeFont
            shown.setAccessibilityIdentifier("log.time")
        case "kind":
            shown.textColor = .secondaryLabelColor
            shown.setAccessibilityIdentifier("log.kind")
        default:
            shown.font = LogPanel.font
            shown.setAccessibilityIdentifier("log.text")
        }
        shown.maximumNumberOfLines = wraps ? 0 : 1
        shown.lineBreakMode = wraps ? .byWordWrapping : .byTruncatingTail
        shown.translatesAutoresizingMaskIntoConstraints = false
        addSubview(shown)
        NSLayoutConstraint.activate([
            shown.leadingAnchor.constraint(equalTo: leadingAnchor, constant: LogPanel.inset),
            shown.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -LogPanel.inset),
            shown.topAnchor.constraint(equalTo: topAnchor, constant: LogPanel.inset),
        ])
        // The text is as tall as its row, which `heightOfRow` measured for it.
        if wraps {
            shown.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
            shown.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -LogPanel.inset).isActive = true
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }
}
