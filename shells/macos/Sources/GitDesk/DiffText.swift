// What the shell keeps of the rows of a diff once it has read them: the bytes of a side's text,
// and what it draws and sends of each line.

import AppKit
import CGitDesk

/// What the lines of a side's text are made of: their bytes, a line break after each, the kind,
/// the changed part, the parts its language colours and the words it marks of each, and whether
/// the row after the last hunk follows them.
/// The bytes and the parts are the shell's own copy of the core's: the lines of a side point into
/// them.
struct DiffText {
    private var stored: [UInt8] = []
    /// For each line its kind and changed part, then how many parts its language colours and how
    /// many words it marks.
    private var kinds: [UInt64] = []
    /// The parts each line's language colours, three numbers a part: its first byte, the byte after
    /// it and its scope (`gd_SyntaxScope`).
    private var syntax: [UInt32] = []
    /// The words each row of the layout Words marks, three numbers a word: its first byte, the byte
    /// after it and whether it was removed or added, or is a removed line break (`gd_WordKind`).
    private var words: [UInt32] = []
    private var end = false

    init() {}

    /// What `rows` are made of, and `end`, and the line of each row, which points into it.
    static func read(_ rows: [gd_DiffRow?], end: Bool) -> (DiffText, [Line?]) {
        var made = DiffText()
        made.end = end
        made.kinds.reserveCapacity(rows.count)
        var lines: [Line?] = []
        lines.reserveCapacity(rows.count)
        for row in rows {
            let start = made.stored.count
            let bytes = utf8(row?.text)
            made.stored.append(contentsOf: bytes)
            let length = bytes.count
            made.stored.append(0x0A)
            made.kinds.append(DiffText.kind(row))
            let first = made.syntax.count
            for part in list(row?.syntax, row?.syntax_len ?? 0) {
                made.syntax.append(contentsOf: [part.span.start, part.span.end, part.scope.rawValue])
            }
            let firstWord = made.words.count
            for word in list(row?.words, row?.words_len ?? 0) {
                made.words.append(contentsOf: [word.span.start, word.span.end, word.kind.rawValue])
            }
            made.kinds.append(UInt64(made.syntax.count - first) << 32 | UInt64(made.words.count - firstWord))
            lines.append(row.map {
                Line($0, at: start, length: length, syntax: first ..< made.syntax.count,
                     words: firstWord ..< made.words.count)
            })
        }
        return (made, lines)
    }

    /// The kind of `row` and its part that changed, or that it is none.
    private static func kind(_ row: gd_DiffRow?) -> UInt64 {
        let changed = row.flatMap { optional($0.has_changed, $0.changed) }
        return UInt64(row?.kind.rawValue ?? 0xFFFF) << 48 | UInt64(changed?.start ?? 0) << 24
            | UInt64(changed?.end ?? 0)
    }

    /// Whether `other` has the same text: what a text view shows of it is the same.
    func sameText(_ other: DiffText) -> Bool {
        end == other.end && kinds == other.kinds && syntax == other.syntax && words == other.words
            && stored == other.stored
    }

    /// The parts of the text of `line` its language colours, as UTF-16 offsets of its text, each
    /// with its scope: the bytes of the core's parts walked once, as the text view shows them.
    func syntax(_ line: Line) -> [(units: Range<Int>, scope: gd_SyntaxScope)] {
        spans(line, of: syntax, line.syntax).map { ($0.units, gd_SyntaxScope(rawValue: $0.what)) }
    }

    /// The words `line` marks, as UTF-16 offsets of its text, each removed or added.
    func words(_ line: Line) -> [(units: Range<Int>, kind: gd_WordKind)] {
        spans(line, of: words, line.words).map { ($0.units, gd_WordKind(rawValue: $0.what)) }
    }

    /// The parts of `all` in `range`, three numbers each, of the text of `line` (its first byte, the
    /// byte after it and what it is), as UTF-16 offsets of its text: the bytes walked once.
    private func spans(_ line: Line, of all: [UInt32], _ range: Range<Int>) -> [(units: Range<Int>, what: UInt32)] {
        guard !range.isEmpty else { return [] }
        return walking(line) { walk in
            stride(from: range.lowerBound, to: range.upperBound, by: 3).map { index in
                (walk.units(at: all[index], to: all[index + 1]), all[index + 2])
            }
        }
    }

    /// The text of `line`, as the text view shows it.
    func text(_ line: Line) -> String {
        stored.withUnsafeBufferPointer { String(decoding: bytes(of: line, in: $0), as: UTF8.self) }
    }

    /// The bytes of the text of `line` in `all`, the side's.
    private func bytes(of line: Line, in all: UnsafeBufferPointer<UInt8>) -> UnsafeBufferPointer<UInt8> {
        UnsafeBufferPointer(rebasing: all[Int(line.start) ..< Int(line.start + line.length)])
    }

    /// What `body` makes of a walk through the text of `line`.
    private func walking<Made>(_ line: Line, _ body: (inout UTF8Walk) -> Made) -> Made {
        stored.withUnsafeBufferPointer { all in
            var walk = UTF8Walk(bytes(of: line, in: all))
            return body(&walk)
        }
    }

    /// The UTF-16 units of the first `bytes` bytes of the text of `line`.
    func units(_ line: Line, upTo bytes: UInt32) -> Int {
        walking(line) { $0.units(at: bytes) }
    }

    /// The bytes of the characters of the text of `line` within its first `units` UTF-16 units.
    func bytes(_ line: Line, upTo units: Int) -> UInt32 {
        walking(line) { UInt32($0.bytes(at: units)) }
    }
}

/// The bytes of the UTF-8 text `text`, a C string, without its zero; none for nil. They point into
/// it.
func utf8(_ text: UnsafePointer<CChar>?) -> UnsafeBufferPointer<UInt8> {
    guard let text else { return UnsafeBufferPointer(start: nil, count: 0) }
    return UnsafeBufferPointer(start: UnsafeRawPointer(text).assumingMemoryBound(to: UInt8.self), count: strlen(text))
}

/// A walk forward through UTF-8 text a character at a time, as a text view shows it, an invalid
/// sequence one replacement character: it turns the offsets of bytes into offsets of UTF-16 units
/// and back, the offsets asked for rising, so the text is walked once whatever is asked of it. An
/// offset within a character counts that character, and one past the text's end is its end.
struct UTF8Walk {
    private var iterator: UnsafeBufferPointer<UInt8>.Iterator
    private var parser = Unicode.UTF8.ForwardParser()
    private var ended = false
    /// How many bytes and how many UTF-16 units it walked.
    private var walked = (bytes: 0, units: 0)

    init(_ text: UnsafeBufferPointer<UInt8>) {
        iterator = text.makeIterator()
    }

    /// Walks on until `done` says of how many bytes and units it walked, or to the end.
    private mutating func walk(until done: (Int, Int) -> Bool) {
        while !ended, !done(walked.bytes, walked.units) {
            switch parser.parseScalar(from: &iterator) {
            case let .valid(scalar):
                walked.bytes += scalar.count
                walked.units += Unicode.UTF8.decode(scalar).utf16.count
            case let .error(length):
                walked.bytes += length
                walked.units += 1
            case .emptyInput:
                ended = true
            }
        }
    }

    /// The UTF-16 units of the first `bytes` bytes, or of all walked where it walked past them.
    mutating func units(at bytes: UInt32) -> Int {
        walk { these, _ in these >= bytes }
        return walked.units
    }

    /// The UTF-16 units of the bytes from `start` to `end`, a part of the text.
    mutating func units(at start: UInt32, to end: UInt32) -> Range<Int> {
        let from = units(at: start)
        return from ..< units(at: end)
    }

    /// The bytes of the characters within the first `units` UTF-16 units, or of all walked where
    /// it walked past them.
    mutating func bytes(at units: Int) -> Int {
        walk { _, these in these >= units }
        return walked.bytes
    }
}

/// A line of a side's text, as the shell keeps a row of the core's (`gd_DiffRow`) once it is read:
/// what the side draws and sends of it, and where its text is in the side's bytes (`DiffText`).
struct Line {
    let kind: gd_DiffRowKind
    let hunk: UInt32
    let expansion: gd_HunkExpansion
    let above: UInt32
    /// Its place in the list of rows shown: `diffLines`, of the split layout too, or `diffWords`.
    let row: UInt32
    /// The rows of `diffLines` it stands for, which the gestures of its gutter name: its own `row`,
    /// or of a row of `diffWords` its `lines`.
    let span: ClosedRange<UInt32>
    let oldLine: UInt32?
    let newLine: UInt32?
    let noNewline: Bool
    let inclusion: gd_Inclusion?
    let toggles: Bool
    let changed: gd_TextSpan?
    let selected: gd_TextSpan?
    /// The first byte of its text and how many it has.
    let start: UInt32
    let length: UInt32
    /// Where the parts its language colours and the words it marks are in the side's
    /// (`DiffText.syntax`, `DiffText.words`).
    let syntax: Range<Int>
    let words: Range<Int>

    init(_ row: gd_DiffRow, at start: Int, length: Int, syntax: Range<Int> = 0 ..< 0, words: Range<Int> = 0 ..< 0) {
        kind = row.kind
        hunk = row.hunk
        expansion = row.expansion
        above = row.above
        self.row = row.row
        span = optional(row.has_lines, row.lines).map { $0.from ... max($0.from, $0.to) } ?? row.row ... row.row
        oldLine = optional(row.has_oldLine, row.oldLine)
        newLine = optional(row.has_newLine, row.newLine)
        noNewline = row.noNewline == 1
        inclusion = optional(row.has_inclusion, row.inclusion)
        toggles = row.toggles == 1
        changed = optional(row.has_changed, row.changed)
        selected = optional(row.has_selected, row.selected)
        self.start = UInt32(start)
        self.length = UInt32(length)
        self.syntax = syntax
        self.words = words
    }
}
