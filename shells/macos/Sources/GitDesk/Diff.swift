// The diff of a file, as the changes, the history and the stash show it: a pane with the file's
// path over the text of the diff, or a placeholder that says why there are none.

import AppKit
import CGitDesk

/// A diff area, `DiffArea`: the path of the file over the text of a diff, its case `lines`, or a
/// placeholder that says why there are none.
@MainActor
final class DiffPane {
    let view = NSView()
    private let lines = DiffLines()
    private let images = DiffImages()
    private let header: NSView
    private let path = FileName(size: NSFont.smallSystemFontSize, weight: .medium)
    private let empty: NSStackView
    private let placeholder = label(size: NSFont.systemFontSize)
    /// The symbol over the placeholder: of several documents while several files are selected, as
    /// GitHub Desktop draws several files over its words, and of a document searched otherwise.
    private let emptyImage = NSImageView()
    private static let noFile = DiffPane.emptySymbol("doc.text.magnifyingglass")
    private static let severalFiles = DiffPane.emptySymbol("doc.on.doc")
    /// The window's notice, between the path and the text, which it pushes down; the changes show
    /// it here, as the find bar takes its own room over the text.
    private let noticeBar: NoticeBar?
    /// What the diff warns of, under the path and the notice, which pushes the text down.
    private let warnings = DiffWarnings()
    private var linesUnderHeader: NSLayoutConstraint!
    private var linesUnderNotice: NSLayoutConstraint?
    private var linesUnderWarnings: NSLayoutConstraint!
    private var warningsUnderHeader: NSLayoutConstraint!
    private var warningsUnderNotice: NSLayoutConstraint?

    /// `notice` names the notice's text where the pane shows one.
    init(core: Core, notice: String? = nil) {
        noticeBar = notice.map { NoticeBar(identifier: $0) }
        lines.core = core
        images.core = core
        header = paneHeader([symbol("doc.text"), path], spacing: 6)
        placeholder.textColor = .secondaryLabelColor
        placeholder.alignment = .center
        placeholder.setAccessibilityIdentifier("diff.placeholder")
        emptyImage.image = DiffPane.noFile
        emptyImage.contentTintColor = .tertiaryLabelColor
        emptyImage.setContentHuggingPriority(.required, for: .horizontal)
        emptyImage.setContentCompressionResistancePriority(.required, for: .horizontal)
        empty = column([emptyImage, placeholder], spacing: 12)
        empty.alignment = .centerX
        for part in [header, warnings, lines, images, empty] as [NSView] {
            part.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(part)
        }
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            warnings.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            warnings.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            images.topAnchor.constraint(equalTo: header.bottomAnchor),
            images.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            images.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            images.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            lines.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            lines.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            lines.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            empty.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            empty.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
            empty.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -48),
        ])
        linesUnderHeader = lines.topAnchor.constraint(equalTo: header.bottomAnchor)
        linesUnderWarnings = lines.topAnchor.constraint(equalTo: warnings.bottomAnchor, constant: 8)
        warningsUnderHeader = warnings.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 8)
        if let noticeBar {
            noticeBar.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(noticeBar)
            NSLayoutConstraint.activate([
                noticeBar.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 8),
                noticeBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
                noticeBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            ])
            linesUnderNotice = lines.topAnchor.constraint(equalTo: noticeBar.bottomAnchor, constant: 8)
            warningsUnderNotice = warnings.topAnchor.constraint(equalTo: noticeBar.bottomAnchor, constant: 8)
        }
        place()
    }

    /// Shows the window's notice over the text, which moves down under it, or none.
    func show(notice: String?) {
        guard let noticeBar else { return }
        noticeBar.show(notice)
        place()
    }

    /// Sets the text under the path, under the notice where it shows and under the warnings where
    /// there are any; the warnings stand under the path, or under the notice.
    private func place() {
        let all = [linesUnderHeader, linesUnderNotice, linesUnderWarnings, warningsUnderHeader, warningsUnderNotice]
        NSLayoutConstraint.deactivate(all.compactMap { $0 })
        let notice = noticeBar.map { !$0.isHidden } ?? false
        (notice ? warningsUnderNotice : warningsUnderHeader)?.isActive = true
        (warnings.isHidden ? (notice ? linesUnderNotice : linesUnderHeader) : linesUnderWarnings)?.isActive = true
    }

    /// Shows `area`, which `shown` holds: the folder and the name of its file over its text. The
    /// diff is of the file of `commit` where the history names one.
    func render(_ area: gd_DiffArea, of shown: Shown, commit: String? = nil) {
        let diff = area.lines?.pointee
        let image = area.image?.pointee
        let file = diff.map { text($0.path) }
        lines.render(diff, of: shown, path: file, commit: commit)
        lines.isHidden = diff == nil
        warnings.show(diff.map { list($0.warnings, $0.warnings_len).map { text($0) } } ?? [])
        place()
        if let diff, let file {
            path.show(folder: optional(diff.has_folder, diff.folder), name: text(diff.name), path: file,
                      prefix: "diff.name")
        }
        images.isHidden = image == nil
        if let image {
            images.render(image, of: shown)
            path.show(folder: optional(image.has_folder, image.folder), name: text(image.name),
                      path: text(image.path), prefix: "diff.name")
        }
        header.isHidden = diff == nil && image == nil
        // A file stored with Git LFS has words of its own, with its size, and the files selected
        // together how many they are.
        let several = area.severalSelected?.pointee
        placeholder.stringValue = text(several?.text ?? area.lfs?.pointee.text ?? gd_DiffArea_text(language, area.tag))
        let over = several == nil ? DiffPane.noFile : DiffPane.severalFiles
        if emptyImage.image !== over { emptyImage.image = over }
        empty.isHidden = diff != nil || image != nil
    }

    private static func emptySymbol(_ name: String) -> NSImage? {
        NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 32, weight: .light))
    }
}

/// What a diff warns of over its rows, `DiffView.warnings`: a box tinted yellow with a line for
/// each warning, a symbol of warning before the core's words, which wrap and VoiceOver reads; the
/// symbol is left out of what it reads, as the words say what they warn of. Hidden where there is
/// none (docs/ux/macos-conventions.md, "A diff's warnings").
@MainActor
final class DiffWarnings: NSView {
    private let lines = column([], spacing: 8)
    private var shown: [String] = []

    init() {
        super.init(frame: .zero)
        Fill(NSColor.systemYellow.withAlphaComponent(0.14), radius: Metrics.radius).pin(to: self)
        lines.edgeInsets = NSEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        lines.pin(to: self)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// Shows a line for each of `warnings`, or hides the box where there are none.
    func show(_ warnings: [String]) {
        isHidden = warnings.isEmpty
        guard warnings != shown else { return }
        shown = warnings
        for line in lines.arrangedSubviews { line.removeFromSuperview() }
        for (place, warning) in warnings.enumerated() {
            let words = WidthWrappedLabel(wrappingLabelWithString: warning)
            words.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            words.isSelectable = false
            words.setAccessibilityIdentifier("diff.warning.\(place)")
            words.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            let mark = symbol("exclamationmark.triangle.fill", size: 13, color: .systemYellow)
            mark.setAccessibilityElement(false)
            let line = row([mark, words], spacing: 8)
            line.alignment = .firstBaseline
            lines.addArrangedSubview(line)
            line.trailingAnchor.constraint(equalTo: lines.trailingAnchor, constant: -10).isActive = true
        }
    }
}

/// A side of a row of a diff: the old file's or the new file's. A row of the unified layout is one
/// line, whose gutter is the old side's.
enum DiffSide {
    case old, new
}
