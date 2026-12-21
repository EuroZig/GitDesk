// What the history, the stash and the reflog share: the list pane, its header over the rows, and
// the detail pane, the notice and the details of the row selected over the files and the diff of
// the file picked; and the selection of the rows, set from an event.

import AppKit
import CGitDesk

/// The panes of a list of commits, or of stashes or entries that name one, beside the details of
/// the one selected over its files and the diff. The screen that owns them gives the rows and the
/// details, and tells the table what the user selects.
@MainActor
final class CommitPanes {
    /// The list: its header over the rows.
    let listPane = NSView()
    /// The detail: the notice and the details over the files and the diff.
    let detailPane = NSView()
    /// The rows. A right click on one hands it to `asked`.
    let table = MenuTable()
    let scroll = NSScrollView()
    /// The notice, which shows while the model has one.
    let notice: NoticeBox
    /// The line under the details, which shows with them.
    let detailsLine = separator(vertical: false)
    let files: CommittedFileList
    private let filesLabel: NSTextField
    private let filesColumn = NSView()
    private let diff: DiffPane
    /// The files and the diff, side by side.
    private let bottom: SplitView
    /// The detail reaches the foot of the pane while the files and the diff show, taking the room
    /// under the details; while they don't, it is as tall as what it holds.
    private var fills: NSLayoutConstraint?
    /// The selection of the rows is being set from an event, not by the user: the table's
    /// delegate sends nothing for it.
    private(set) var applying = false
    /// What the rows drawn were made of: rows of the same are not drawn again.
    private var rowsShown: UInt64?

    /// The panes of the screen `name`, which prefixes the identifiers of their parts; a click on a
    /// file sends `select` with its path, the identifier of a file's path prefixed by `filePrefix`.
    init(core: Core, name: String, filePrefix: String, select: @escaping (String) -> Void) {
        notice = NoticeBox(identifier: "\(name).notice")
        filesLabel = headerLabel("\(name).filesLabel")
        files = CommittedFileList(identifier: "\(name).files", prefix: filePrefix, select: select)
        diff = DiffPane(core: core)
        bottom = SplitView("\(name).files", [filesColumn, diff.view], minimums: [180, 320], positions: [260])

        // The files, under their count, which lines up with the names of the files.
        files.files.scroll.automaticallyAdjustsContentInsets = false
        files.files.scroll.contentInsets = NSEdgeInsets(top: 4, left: 0, bottom: 8, right: 0)
        let filesHeader = paneHeader([filesLabel], leading: 24)
        for part in [filesHeader, files.files.scroll] as [NSView] {
            part.translatesAutoresizingMaskIntoConstraints = false
            filesColumn.addSubview(part)
        }
        NSLayoutConstraint.activate([
            filesHeader.topAnchor.constraint(equalTo: filesColumn.topAnchor),
            filesHeader.leadingAnchor.constraint(equalTo: filesColumn.leadingAnchor),
            filesHeader.trailingAnchor.constraint(equalTo: filesColumn.trailingAnchor),
            files.files.scroll.topAnchor.constraint(equalTo: filesHeader.bottomAnchor),
            files.files.scroll.leadingAnchor.constraint(equalTo: filesColumn.leadingAnchor),
            files.files.scroll.trailingAnchor.constraint(equalTo: filesColumn.trailingAnchor),
            files.files.scroll.bottomAnchor.constraint(equalTo: filesColumn.bottomAnchor),
        ])
    }

    /// Makes the table a list of rows 44 points tall, of one column, `column` its identifier and
    /// `identifier` the table's, whose rows `owner` gives and whose selection it is told of; and
    /// puts `header` over them in the list pane, under its safe area. Returns their column.
    @discardableResult
    func showList(of owner: some NSTableViewDataSource & NSTableViewDelegate, column rowsColumn: String,
                  identifier: String, header: [NSView]) -> NSStackView {
        setUpRows(table, in: scroll, of: owner, column: rowsColumn, identifier: identifier)
        return placeList(scroll, under: header, in: listPane)
    }

    /// Puts the notice and `details`, the details of the row selected, with `under` under them,
    /// over the line and the files and the diff in the detail pane, under its safe area. Returns
    /// their column.
    @discardableResult
    func showDetail(_ details: NSView, under: [NSView] = []) -> NSStackView {
        let stack = column([notice.view, details] + under + [detailsLine, bottom], spacing: 0)
        for part in [notice.view, details, detailsLine, bottom] {
            part.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        bottom.setContentHuggingPriority(.init(1), for: .vertical)
        // The files and the diff keep room under a description expanded, which scrolls in the rest.
        bottom.heightAnchor.constraint(greaterThanOrEqualToConstant: 160).isActive = true
        details.setContentHuggingPriority(.required, for: .vertical)
        stack.translatesAutoresizingMaskIntoConstraints = false
        detailPane.addSubview(stack)
        let fills = stack.bottomAnchor.constraint(equalTo: detailPane.bottomAnchor)
        self.fills = fills
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: detailPane.safeAreaLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: detailPane.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: detailPane.trailingAnchor),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: detailPane.bottomAnchor),
            fills,
        ])
        return stack
    }

    /// Shows the files and the diff under the details, or hides them, the detail then as tall as
    /// what it holds.
    func showFiles(_ visible: Bool) {
        bottom.isHidden = !visible
        fills?.isActive = visible
    }

    /// Shows `given` under `label`, the files of the row selected, of which a click selects one
    /// where `canSelect`, the column hidden while there are neither; and beside them `diff`, of the
    /// commit `commit` where it is one, all of `shown`.
    func render(files given: UnsafeBufferPointer<gd_CommittedFile>?, label: String?, canSelect: Bool,
                diff area: gd_DiffArea, commit: String? = nil, of shown: Shown) {
        filesLabel.stringValue = label ?? ""
        files.render(given ?? list(nil, 0), of: shown, canSelect: canSelect)
        bottom.hide(0, given == nil && label == nil)
        diff.render(area, of: shown, commit: commit)
    }

    /// Draws the rows again, the selection the table keeps meanwhile not the user's.
    func reload() {
        applying = true
        table.reloadData()
        applying = false
    }

    /// Draws the rows again where `key`, what they are made of, differs from the rows drawn.
    func reload(rows key: UInt64?) {
        guard key != rowsShown else { return }
        rowsShown = key
        reload()
    }

    /// Selects `rows`, where the table has others selected: true where it did.
    @discardableResult
    func select(_ rows: IndexSet) -> Bool {
        guard rows != table.selectedRowIndexes else { return false }
        applying = true
        table.selectRowIndexes(rows, byExtendingSelection: false)
        applying = false
        return true
    }

    /// Selects the row `row` alone, or none, and scrolls it into sight.
    func select(row: Int?) {
        guard select(row.map { IndexSet(integer: $0) } ?? IndexSet()), let row else { return }
        table.scrollRowToVisible(row)
    }

    /// Selects the row of `rows` the model says is selected, or none.
    func select(selectedOf rows: UnsafeBufferPointer<some SelectedRow>) {
        select(row: rows.firstIndex { $0.selected != 0 })
    }

    /// What the screen puts in the window: the list beside the detail, at least `leastDetail` wide.
    func content(leastDetail: CGFloat) -> ScreenContent {
        .panes(list: listPane, detail: detailPane, leastList: 240, leastDetail: leastDetail)
    }

    /// The cell of the row `row` of `rows`, a cell the table holds to reuse where it has one.
    func cell<Cell: RowCell>(_: Cell.Type, of rows: UnsafeBufferPointer<Cell.Row>, at row: Int) -> Cell {
        let cell = table.makeView(withIdentifier: Cell.id, owner: nil) as? Cell ?? Cell()
        if row < rows.count { cell.show(rows[row]) }
        return cell
    }

    /// The selection of the rows changed: where the person changed it and `shown` offers `action`,
    /// `send` sends it, true where it is on a row; else nothing is sent, and `sync` selects again
    /// what the model selects.
    func selectionChanged(_ action: gd_action_id, in shown: Shown?, sync: () -> Void, send: () -> Bool) {
        guard !applying else { return }
        if shown?.can(action) == true, send() { return }
        sync()
    }

    /// The selection of the rows `rows`, one at a time, changed: the row selected is handed to
    /// `send` where the person selected it and `shown` offers `action`; a click on no row sends
    /// nothing, and what the model selects stays selected.
    func selectionChanged<Row: SelectedRow>(of rows: UnsafeBufferPointer<Row>, _ action: gd_action_id,
                                            in shown: Shown?, send: (Row) -> Void) {
        selectionChanged(action, in: shown, sync: { select(selectedOf: rows) }, send: {
            let row = table.selectedRow
            guard row >= 0, row < rows.count else { return false }
            send(rows[row])
            return true
        })
    }
}

/// A row of a list of `CommitPanes`, which the model says is selected or not.
protocol SelectedRow {
    var selected: UInt8 { get }
}

/// The cell of a row of a list of `CommitPanes`, which shows a `Row`.
@MainActor
protocol RowCell: NSTableCellView {
    associatedtype Row
    static var id: NSUserInterfaceItemIdentifier { get }
    init()
    func show(_ row: Row)
}
