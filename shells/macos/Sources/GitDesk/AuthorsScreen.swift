// `AuthorsView`: the people who wrote the commits of every branch or worked on an issue, most
// commits first, under a search field that narrows them; beside them the page of the author
// selected: who they are, their commits and the issues they worked on, and a chart of their commits
// by week (`WeekChartView`), whose words are all the core's; or a placeholder while none is
// selected. A keystroke in the field sends `authors.search`, a click on a row `author.select`.
// Everything shown is of the last event.

import AppKit
import CGitDesk

@MainActor
final class AuthorsScreen: NSObject, Screen, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {
    /// The rows are read from the core this many at a time.
    private static let chunk = 2000
    private let listPane = NSView()
    private let detailPane = NSView()
    private let core: Core
    private var shown: Shown?
    private let search = NSSearchField()
    /// The text of the search sent last, or the model's.
    private var searchSent = ""
    private let scroll = NSScrollView()
    private let table = NSTableView()
    private let count: NSTextField = {
        let count = headerLabel("authors.count")
        count.setContentCompressionResistancePriority(.required, for: .horizontal)
        return count
    }()
    /// What the list says while the search finds no author, in its middle.
    private let noMatch = label()
    private let notice = NoticeBox(identifier: "authors.notice")
    private let page = AuthorPageView()
    private let placeholder = label()
    private let placeholderView = NSView()
    /// The rows of the list, as the model lists them.
    private var rows: [AuthorRow] = []
    /// What the rows drawn were made of: an event that says the same is not read again.
    private var rowsShown: UInt64?
    /// The selection of the rows is being set from an event, not by the user.
    private var applying = false

    /// A row of the list: an author, by the id `author.select` sends.
    struct AuthorRow: Equatable {
        let id: UInt32
        let name: String
        let email: String
        let commits: String
        let initials: String?

        init(_ row: gd_AuthorRow) {
            id = row.id
            name = text(row.name)
            email = text(row.email)
            commits = text(row.commits)
            initials = optional(row.has_initials, row.initials)
        }
    }

    init(core: Core) {
        self.core = core
        super.init()
        setUpList(table, in: scroll, column: "author")
        table.tableColumns[0].resizingMask = .autoresizingMask
        table.rowHeight = 44
        table.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
        table.allowsEmptySelection = true
        table.dataSource = self
        table.delegate = self
        table.setAccessibilityIdentifier("authors.list")
        scroll.automaticallyAdjustsContentInsets = false
        scroll.contentInsets = NSEdgeInsets(top: 4, left: 0, bottom: 8, right: 0)

        search.placeholderString = text(GD_TEXT_search_authors)
        search.sendsSearchStringImmediately = true
        search.delegate = self
        search.target = self
        search.action = #selector(searchAction)
        search.setAccessibilityIdentifier("authors.search")
        search.setAccessibilityLabel(text(GD_TEXT_search_authors))
        search.setContentHuggingPriority(.init(1), for: .horizontal)

        // The list: the search, then the title and the count over the authors.
        let title = headerLabel("authors.title")
        title.textColor = .labelColor
        title.stringValue = text(gd_Area_text(language, GD_Area_authors))
        let searchBar = row([search], spacing: 6)
        searchBar.edgeInsets = NSEdgeInsets(top: 8, left: Metrics.inset, bottom: 0, right: Metrics.inset)
        let stack = column([searchBar, paneHeader([title, count]), scroll], spacing: 0)
        for part in stack.arrangedSubviews {
            part.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        scroll.setContentHuggingPriority(.init(1), for: .vertical)
        noMatch.textColor = .secondaryLabelColor
        noMatch.alignment = .center
        noMatch.setAccessibilityIdentifier("authors.noMatch")
        noMatch.isHidden = true
        for part in [stack, noMatch] {
            part.translatesAutoresizingMaskIntoConstraints = false
            listPane.addSubview(part)
        }
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: listPane.safeAreaLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: listPane.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: listPane.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: listPane.bottomAnchor),
            noMatch.centerXAnchor.constraint(equalTo: scroll.centerXAnchor),
            noMatch.centerYAnchor.constraint(equalTo: scroll.centerYAnchor),
            noMatch.widthAnchor.constraint(lessThanOrEqualTo: scroll.widthAnchor, constant: -32),
        ])

        // The detail: the notice over the page of the author selected; the placeholder in the
        // middle while none is.
        let right = column([notice.view, page.view], spacing: 0)
        for part in [notice.view, page.view] {
            part.widthAnchor.constraint(equalTo: right.widthAnchor).isActive = true
        }
        let image = NSImageView()
        image.image = SidebarIcon.authors.image(.default)
        image.image?.size = NSSize(width: 44, height: 44)
        image.contentTintColor = .tertiaryLabelColor
        placeholder.textColor = .secondaryLabelColor
        placeholder.alignment = .center
        placeholder.setAccessibilityIdentifier("authors.placeholder")
        let middle = column([image, placeholder], spacing: 12)
        middle.alignment = .centerX
        middle.translatesAutoresizingMaskIntoConstraints = false
        placeholderView.addSubview(middle)
        for part in [right, placeholderView] {
            part.translatesAutoresizingMaskIntoConstraints = false
            detailPane.addSubview(part)
        }
        NSLayoutConstraint.activate([
            right.topAnchor.constraint(equalTo: detailPane.safeAreaLayoutGuide.topAnchor),
            right.leadingAnchor.constraint(equalTo: detailPane.leadingAnchor),
            right.trailingAnchor.constraint(equalTo: detailPane.trailingAnchor),
            right.bottomAnchor.constraint(lessThanOrEqualTo: detailPane.bottomAnchor),
            placeholderView.topAnchor.constraint(equalTo: notice.view.bottomAnchor),
            placeholderView.leadingAnchor.constraint(equalTo: detailPane.leadingAnchor),
            placeholderView.trailingAnchor.constraint(equalTo: detailPane.trailingAnchor),
            placeholderView.bottomAnchor.constraint(equalTo: detailPane.bottomAnchor),
            middle.centerXAnchor.constraint(equalTo: placeholderView.centerXAnchor),
            middle.centerYAnchor.constraint(equalTo: placeholderView.centerYAnchor),
            middle.widthAnchor.constraint(lessThanOrEqualTo: placeholderView.widthAnchor, constant: -40),
        ])
    }

    var content: ScreenContent {
        .panes(list: listPane, detail: detailPane, leastList: 240, leastDetail: 420)
    }

    func render(_ shown: Shown) {
        guard let model = gd_shown_AuthorsView(shown.window)?.pointee else { return }
        self.shown = shown
        notice.show(optional(model.has_notice, model.notice).map { text($0.text) })
        count.stringValue = text(model.count)
        if search.currentEditor() == nil, search.stringValue != text(model.search) {
            search.stringValue = text(model.search)
        }
        searchSent = text(model.search)
        search.enable(GD_ACTION_authors_search, in: shown)
        let said = optional(model.has_noMatch, model.noMatch)
        noMatch.stringValue = said ?? ""
        noMatch.isHidden = said == nil
        let key: UInt64? = model.has_rows != 0 ? model.rowsKey : nil
        applying = true
        if key != rowsShown {
            rowsShown = key
            readRows(model.has_rows != 0 ? Int(model.rows) : 0)
        }
        let selected = optional(model.has_selectedRow, model.selectedRow).map(Int.init)
        let wanted = selected.map { IndexSet(integer: $0) } ?? IndexSet()
        if wanted != table.selectedRowIndexes {
            table.selectRowIndexes(wanted, byExtendingSelection: false)
            if let selected { table.scrollRowToVisible(selected) }
        }
        applying = false
        let author = optional(model.has_page, model.page)
        page.show(author)
        page.view.isHidden = author == nil
        placeholder.stringValue = text(model.placeholder)
        placeholderView.isHidden = author != nil
    }

    /// Reads the rows of the list anew, `count` of them, and draws them.
    private func readRows(_ count: Int) {
        var read: [AuthorRow] = []
        read.reserveCapacity(count)
        var offset = 0
        while offset < count {
            guard let range = core.authorRows(offset: offset, limit: Self.chunk) else {
                // The view changed since the event: the next one reads them again.
                rowsShown = nil
                return
            }
            let items = list(gd_items_authors(range.c), range.c.pointee.items_len)
            if items.isEmpty { break }
            read.append(contentsOf: items.map(AuthorRow.init))
            offset += items.count
        }
        rows = read
        table.reloadData()
    }

    func numberOfRows(in _: NSTableView) -> Int {
        rows.count
    }

    func tableView(_: NSTableView, viewFor _: NSTableColumn?, row: Int) -> NSView? {
        let cell = table.makeView(withIdentifier: AuthorCell.id, owner: nil) as? AuthorCell ?? AuthorCell()
        if row < rows.count { cell.show(rows[row]) }
        return cell
    }

    func tableViewSelectionDidChange(_: Notification) {
        guard !applying else { return }
        let row = table.selectedRow
        if let shown, shown.can(GD_ACTION_author_select), row >= 0, row < rows.count {
            core.send(gd_AuthorPick(authorId: rows[row].id), gd_send_author_select)
        }
    }

    // ---- the search ----

    func controlTextDidChange(_: Notification) {
        sendSearch()
    }

    /// The field's action: the clear button and Escape empty the field and send it, which a
    /// keystroke does too, as the field sends its text at once (`sendsSearchStringImmediately`).
    @objc private func searchAction() {
        sendSearch()
    }

    /// Sends the text of the field, unless it was sent last or is the model's.
    private func sendSearch() {
        guard let shown, shown.can(GD_ACTION_authors_search), search.stringValue != searchSent else { return }
        searchSent = search.stringValue
        core.send(search.stringValue, gd_send_authors_search)
    }
}

/// A row of the authors: their initials, their name over their address, and their commits at its
/// trailing end.
final class AuthorCell: NSTableCellView {
    static let id = NSUserInterfaceItemIdentifier("authorRow")
    private let avatar = Avatar(size: 24)
    private let name = NSTextField(labelWithString: "")
    private let email = NSTextField(labelWithString: "")
    private let commits = NSTextField(labelWithString: "")

    init() {
        super.init(frame: .zero)
        identifier = AuthorCell.id
        for text in [name, email] {
            text.lineBreakMode = .byTruncatingTail
            text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        name.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        email.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        email.textColor = .secondaryLabelColor
        commits.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        commits.textColor = .secondaryLabelColor
        commits.setContentHuggingPriority(.required, for: .horizontal)
        commits.setContentCompressionResistancePriority(.required, for: .horizontal)
        let lines = column([name, email], spacing: 2)
        name.widthAnchor.constraint(lessThanOrEqualTo: lines.widthAnchor).isActive = true
        email.widthAnchor.constraint(lessThanOrEqualTo: lines.widthAnchor).isActive = true
        lines.setContentHuggingPriority(.init(1), for: .horizontal)
        lines.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let stack = row([avatar, lines, commits], spacing: 10)
        stack.distribution = .fill
        // An author without initials keeps their place, so the lines of the rows line up.
        stack.detachesHiddenViews = false
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
        stack.pin(to: self)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// The initials turn white on the background of a selection that has the focus.
    override var backgroundStyle: NSView.BackgroundStyle {
        didSet { avatar.emphasize(backgroundStyle == .emphasized) }
    }

    func show(_ author: AuthorsScreen.AuthorRow) {
        name.stringValue = author.name
        name.setAccessibilityIdentifier("author:\(author.id)")
        email.stringValue = author.email
        email.setAccessibilityIdentifier("authorEmail:\(author.id)")
        commits.stringValue = author.commits
        commits.setAccessibilityIdentifier("authorCommits:\(author.id)")
        avatar.show(author.initials)
        avatar.emphasize(backgroundStyle == .emphasized)
    }
}

/// The page of the author selected: their initials, name and address, their commits and the
/// issues they worked on, and under a separator the chart of their commits by week, after its
/// summary, or the core's sentence of why no chart shows.
@MainActor
final class AuthorPageView {
    let view: NSStackView
    private let avatar = Avatar(size: 48)
    private let name = NSTextField(labelWithString: "")
    private let email = NSTextField(labelWithString: "")
    private let commits = NSTextField(labelWithString: "")
    private let issues = NSTextField(labelWithString: "")
    private let summary = NSTextField(wrappingLabelWithString: "")
    private let chart = WeekChartView()
    /// What shows in place of the chart: it is read, it couldn't be, or there are no commits.
    private let chartNote = label()

    init() {
        name.font = .systemFont(ofSize: 22, weight: .semibold)
        email.textColor = .secondaryLabelColor
        for text in [name, email] {
            text.isSelectable = true
            text.lineBreakMode = .byTruncatingTail
            text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        for text in [commits, issues] {
            text.textColor = .secondaryLabelColor
            text.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        }
        name.setAccessibilityIdentifier("author.name")
        email.setAccessibilityIdentifier("author.email")
        commits.setAccessibilityIdentifier("author.commits")
        issues.setAccessibilityIdentifier("author.issues")
        summary.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        summary.isSelectable = false
        summary.setAccessibilityIdentifier("author.summary")
        chartNote.textColor = .secondaryLabelColor
        chartNote.setAccessibilityIdentifier("author.chartNote")
        chart.setAccessibilityIdentifier("author.chart")

        let who = column([name, email], spacing: 2)
        let header = row([avatar, who], spacing: 14)
        header.alignment = .centerY
        let facts = row([commits, issues], spacing: 16)
        let line = separator(vertical: false)
        view = column([header, facts, line, summary, chart, chartNote], spacing: 12, insets: 20)
        view.setCustomSpacing(16, after: facts)
        view.setCustomSpacing(16, after: line)
        for part in [line, summary, chart] {
            part.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -40).isActive = true
        }
        who.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -102).isActive = true
        chart.heightAnchor.constraint(equalToConstant: 196).isActive = true
    }

    /// Shows `page`, which is nil while no author is selected.
    func show(_ page: gd_AuthorPage?) {
        guard let page else { return }
        avatar.show(optional(page.has_initials, page.initials))
        name.stringValue = text(page.name)
        email.stringValue = text(page.email)
        commits.stringValue = text(page.commits)
        let worked = optional(page.has_issues, page.issues)
        issues.stringValue = worked ?? ""
        issues.isHidden = worked == nil
        let weeks = page.chart.tag == GD_WeekChartArea_weeks ? page.chart.weeks?.pointee : nil
        // An author without a commit has an empty chart, whose summary says so in its place.
        let drawn = weeks.flatMap { $0.weeks_len != 0 ? $0 : nil }
        chart.show(drawn)
        chart.isHidden = drawn == nil
        summary.stringValue = drawn.map { text($0.summary) } ?? ""
        summary.isHidden = drawn == nil
        chartNote.stringValue = weeks.map { text($0.summary) } ?? text(gd_WeekChartArea_text(language, page.chart.tag))
        chartNote.isHidden = drawn != nil
    }
}

/// An author's commits by week as bars, drawn by AppKit from the core's `WeekChart`: a bar a week
/// from a baseline at zero up to the week with the most at the plot's top, under the core's words
/// for that top over a grid line, and over the core's ticks of the axis of time. Each week's column
/// has its bar's help as its tooltip, and to accessibility each bar is an element labelled by it,
/// in a group labelled by the summary; the axis' words say nothing there.
final class WeekChartView: NSView, NSViewToolTipOwner {
    private struct Bar {
        let commits: UInt32
        let help: String
    }

    private struct Tick {
        let week: Int
        let text: String
    }

    /// The room over the plot, for the words of its top, and under it, for the ticks.
    private static let top: CGFloat = 18
    private static let bottom: CGFloat = 18
    private var bars: [Bar] = []
    private var ticks: [Tick] = []
    private var most: UInt32 = 0
    private var topWords = ""
    private var summary = ""
    private var elements: [NSAccessibilityElement] = []

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        // The bars are in the accent colour, which people change in the system's settings.
        NotificationCenter.default.addObserver(self, selector: #selector(coloursChanged),
                                               name: NSColor.systemColorsDidChangeNotification, object: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    @objc private func coloursChanged() {
        needsDisplay = true
    }

    /// Shows the weeks of `chart`, or none.
    func show(_ chart: gd_WeekChart?) {
        let read = chart.map { list($0.weeks, $0.weeks_len).map { Bar(commits: $0.commits, help: text($0.help)) } }
            ?? []
        let readTicks = chart.map {
            list($0.ticks, $0.ticks_len).map { Tick(week: Int($0.week), text: text($0.text)) }
        } ?? []
        let readSummary = chart.map { text($0.summary) } ?? ""
        let same = read.map(\.help) == bars.map(\.help) && read.map(\.commits) == bars.map(\.commits)
            && readTicks.map(\.text) == ticks.map(\.text) && readSummary == summary
        guard !same else { return }
        bars = read
        ticks = readTicks
        most = chart?.most ?? 0
        topWords = chart.map { text($0.top) } ?? ""
        summary = readSummary
        elements = bars.enumerated().map { index, bar in
            let element = NSAccessibilityElement()
            element.setAccessibilityRole(.staticText)
            element.setAccessibilityLabel(bar.help)
            element.setAccessibilityParent(self)
            element.setAccessibilityIndex(index)
            return element
        }
        placeElements()
        needsLayout = true
        needsDisplay = true
    }

    /// The area of the bars.
    private var plot: NSRect {
        NSRect(x: 0, y: Self.top, width: bounds.width, height: max(0, bounds.height - Self.top - Self.bottom))
    }

    /// The width of a week's column, and the gap a bar leaves in it.
    private var slot: (width: CGFloat, gap: CGFloat) {
        let width = bars.isEmpty ? 0 : bounds.width / CGFloat(bars.count)
        let gap = width / 5
        return (width, gap >= 2 ? gap : 0)
    }

    /// The column of the week at `index`, the whole height of the plot.
    private func column(_ index: Int) -> NSRect {
        let (width, _) = slot
        return NSRect(x: CGFloat(index) * width, y: plot.minY, width: width, height: plot.height)
    }

    override func layout() {
        super.layout()
        removeAllToolTips()
        for index in bars.indices { addToolTip(column(index), owner: self, userData: nil) }
        placeElements()
    }

    private func placeElements() {
        for (index, element) in elements.enumerated() { element.setAccessibilityFrameInParentSpace(column(index)) }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    func view(_: NSView, stringForToolTip _: NSView.ToolTipTag, point: NSPoint,
              userData _: UnsafeMutableRawPointer?) -> String {
        let (width, _) = slot
        guard width > 0 else { return "" }
        let index = Int(point.x / width)
        return bars.indices.contains(index) ? bars[index].help : ""
    }

    override func draw(_: NSRect) {
        guard !bars.isEmpty, most > 0 else { return }
        let area = plot
        let small: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.secondaryLabelColor,
        ]
        // The top of the axis of the counts: its words over a grid line, light beside the bars.
        (topWords as NSString).draw(at: NSPoint(x: 0, y: 0), withAttributes: small)
        NSColor.separatorColor.setFill()
        NSRect(x: 0, y: area.minY, width: area.width, height: 1).fill()
        // The bars, from the baseline up.
        let (width, gap) = slot
        NSColor.controlAccentColor.setFill()
        for (index, bar) in bars.enumerated() where bar.commits > 0 {
            let tall = max(1, (area.height * CGFloat(bar.commits) / CGFloat(most)).rounded())
            let rect = NSRect(x: CGFloat(index) * width + gap / 2, y: area.maxY - tall, width: width - gap,
                              height: tall)
            backingAlignedRect(rect, options: .alignAllEdgesNearest).fill()
        }
        NSColor.tertiaryLabelColor.setFill()
        NSRect(x: 0, y: area.maxY, width: area.width, height: 1).fill()
        // The ticks of the axis of time, at their weeks, each where the one before it leaves room.
        var free: CGFloat = 0
        for tick in ticks {
            let x = (CGFloat(tick.week) * width + gap / 2).rounded()
            let words = tick.text as NSString
            let size = words.size(withAttributes: small)
            guard x >= free, x + size.width <= area.width else { continue }
            NSRect(x: x, y: area.maxY, width: 1, height: 4).fill()
            words.draw(at: NSPoint(x: x + 3, y: area.maxY + 3), withAttributes: small)
            free = x + 3 + size.width + 8
        }
    }

    // ---- accessibility ----

    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityLabel() -> String? { summary }
    override func accessibilityChildren() -> [Any]? { elements }
}
