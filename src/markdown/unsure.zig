//! What the reading of an issue's text is not sure GitHub reads as markdownz does, told from the
//! text itself: the classes of characters beside emphasis, the references to characters, the
//! rows of a table, the bare addresses, the definitions of links and the tasks. `markdown.zig`
//! makes a unit opaque where one of them says so.

const std = @import("std");

pub const Class = enum { whitespace, punctuation, other, unknown };

/// The class of the character before `at` in `text`; the start of the text is whitespace.
pub fn before(text: []const u8, at: usize) Class {
    if (at == 0) return .whitespace;
    var start = at - 1;
    while (start > 0 and at - start < 4 and text[start] & 0xC0 == 0x80) start -= 1;
    return classOf(text[start..at]);
}

/// The class of the character at `at` in `text`; the end of the text is whitespace.
pub fn after(text: []const u8, at: usize) Class {
    if (at >= text.len) return .whitespace;
    const len = std.unicode.utf8ByteSequenceLength(text[at]) catch return .unknown;
    if (at + len > text.len) return .unknown;
    return classOf(text[at .. at + len]);
}

fn classOf(bytes: []const u8) Class {
    if (bytes.len == 1) {
        const c = bytes[0];
        if (c == ' ' or c == '\t' or c == '\n' or c == '\r' or c == 0x0C) return .whitespace;
        if (std.ascii.isPunctuation(c)) return .punctuation;
        return if (c < 0x80) .other else .unknown;
    }
    const cp = decode(bytes) orelse return .unknown;
    return classOfCodepoint(cp);
}

/// The character `bytes`, one UTF-8 sequence, encode; null where they are not one.
pub fn decode(bytes: []const u8) ?u21 {
    const len = std.unicode.utf8ByteSequenceLength(bytes[0]) catch return null;
    if (len != bytes.len) return null;
    var cp: u21 = switch (len) {
        2 => bytes[0] & 0x1F,
        3 => bytes[0] & 0x0F,
        4 => bytes[0] & 0x07,
        else => return null,
    };
    for (bytes[1..]) |b| {
        if (b & 0xC0 != 0x80) return null;
        cp = (cp << 6) | (b & 0x3F);
    }
    return cp;
}

/// What is known of a character beyond ASCII: Unicode's spaces, its punctuation and symbols in
/// the blocks a text in Latin, Greek, Cyrillic or East Asian script and its emoji use, and the
/// letters of those scripts. The rest is unknown.
fn classOfCodepoint(cp: u21) Class {
    return switch (cp) {
        0xA0, 0x1680, 0x2000...0x200A, 0x202F, 0x205F, 0x3000 => .whitespace,
        // Latin-1: its punctuation and symbols, not its letters, digits and fractions.
        0xA1...0xA9, 0xAB, 0xAC, 0xAE...0xB1, 0xB4, 0xB6...0xB8, 0xBB, 0xBF, 0xD7, 0xF7 => .punctuation,
        0xAA, 0xAD, 0xB2, 0xB3, 0xB5, 0xB9, 0xBA, 0xBC...0xBE => .other,
        0xC0...0xD6, 0xD8...0xF6, 0xF8...0x24F => .other,
        // Combining marks, Greek and Cyrillic letters.
        0x300...0x36F, 0x391...0x3A1, 0x3A3...0x3F5, 0x3F7...0x3FF, 0x400...0x481, 0x483...0x52F => .other,
        // General punctuation, currency, letterlike symbols to dingbats, arrows and the
        // supplemental symbols.
        0x2010...0x2027, 0x2030...0x205E, 0x20A0...0x20C0 => .punctuation,
        0x2190...0x23FF, 0x25A0...0x2775, 0x2794...0x27BF, 0x2900...0x2B73 => .punctuation,
        // The zero width joiner and the variation selectors, within emoji.
        0x200D, 0xFE00...0xFE0F => .other,
        // CJK punctuation; kana, ideographs and Hangul.
        0x3001...0x3003, 0x3008...0x3011, 0x3014...0x301F => .punctuation,
        0x3041...0x3096, 0x30A1...0x30FA, 0x4E00...0x9FFF, 0xAC00...0xD7A3 => .other,
        // Fullwidth punctuation.
        0xFF01...0xFF0F, 0xFF1A...0xFF20, 0xFF3B...0xFF40, 0xFF5B...0xFF65 => .punctuation,
        // Emoji and pictographs.
        0x1F300...0x1F64F, 0x1F680...0x1F6FF, 0x1F900...0x1F9FF, 0x1FA70...0x1FAFF => .punctuation,
        else => .unknown,
    };
}

/// The names of HTML's references a reading is sure of; any other is not, as HTML has some two
/// thousand.
const named = [_][]const u8{
    "amp",    "lt",    "gt",     "quot",  "apos",  "nbsp",  "copy",  "reg",   "trade",  "hellip",
    "mdash",  "ndash", "lsquo",  "rsquo", "ldquo", "rdquo", "laquo", "raquo", "middot", "times",
    "divide", "deg",   "plusmn", "para",  "sect",  "euro",  "pound", "yen",   "cent",   "bull",
};

/// A reference to a character at the start of `text`, `&` first: its length, and whether it is
/// one the reading is sure of. Null where `text` starts none.
pub const Reference = struct { len: usize, known: bool };

pub fn reference(text: []const u8) ?Reference {
    if (text.len < 3 or text[0] != '&') return null;
    if (text[1] == '#') {
        const hex = text[2] == 'x' or text[2] == 'X';
        const digits_at: usize = if (hex) 3 else 2;
        const most: usize = if (hex) 6 else 7;
        var end = digits_at;
        while (end < text.len and end - digits_at < most and
            (if (hex) std.ascii.isHex(text[end]) else std.ascii.isDigit(text[end]))) end += 1;
        if (end == digits_at or end >= text.len or text[end] != ';') return null;
        return .{ .len = end + 1, .known = true };
    }
    if (!std.ascii.isAlphabetic(text[1])) return null;
    var end: usize = 2;
    while (end < text.len and end < 33 and std.ascii.isAlphanumeric(text[end])) end += 1;
    // HTML names no character with one letter.
    if (end >= text.len or text[end] != ';' or end == 2) return null;
    const name = text[1..end];
    for (named) |known| if (std.mem.eql(u8, known, name)) return .{ .len = end + 1, .known = true };
    return .{ .len = end + 1, .known = false };
}

/// Whether a line of a paragraph looks like the row under a table's head: pipes, colons, hyphens
/// and spaces, with a hyphen and a pipe or a colon.
pub fn looksLikeDelimiter(line: []const u8) bool {
    var hyphen = false;
    var marks = false;
    for (line) |c| switch (c) {
        '-' => hyphen = true,
        '|', ':' => marks = true,
        ' ', '\t' => {},
        else => return false,
    };
    return hyphen and marks;
}

/// The cells of a row, as an iterator of each cell without the spaces around it; null for a row
/// of none, a pipe alone.
fn cells(line: []const u8) ?CellIterator {
    var s = std.mem.trim(u8, line, " \t");
    if (std.mem.eql(u8, s, "|")) return null;
    if (s.len > 0 and s[0] == '|') s = s[1..];
    if (s.len > 0 and s[s.len - 1] == '|' and !(s.len >= 2 and s[s.len - 2] == '\\')) s = s[0 .. s.len - 1];
    return .{ .s = s };
}

const CellIterator = struct {
    s: []const u8,
    at: usize = 0,
    done: bool = false,

    fn next(it: *CellIterator) ?[]const u8 {
        if (it.done) return null;
        var i = it.at;
        while (i < it.s.len) : (i += 1) {
            if (it.s[i] != '|' or (i > 0 and it.s[i - 1] == '\\')) continue;
            defer it.at = i + 1;
            return std.mem.trim(u8, it.s[it.at..i], " \t");
        }
        it.done = true;
        return std.mem.trim(u8, it.s[it.at..], " \t");
    }
};

/// How many cells a row has; null for a pipe alone.
pub fn cellCount(line: []const u8) ?usize {
    var it = cells(line) orelse return null;
    var n: usize = 0;
    while (it.next()) |_| n += 1;
    return n;
}

/// How many columns a delimiter row names, null where the line is none: each cell hyphens, with
/// a colon before them, after them or both, and a pipe among them.
pub fn delimiterCount(line: []const u8) ?usize {
    if (std.mem.findScalar(u8, line, '|') == null or indented(line)) return null;
    var it = cells(line) orelse return null;
    var n: usize = 0;
    while (it.next()) |cell| : (n += 1) {
        const left = cell.len > 0 and cell[0] == ':';
        const right = cell.len > 1 and cell[cell.len - 1] == ':';
        const hyphens = cell[@intFromBool(left) .. cell.len - @intFromBool(right)];
        if (hyphens.len == 0 or std.mem.findNone(u8, hyphens, "-") != null) return null;
    }
    return n;
}

/// Whether a line under a table's delimiter row is one the reading is not sure is a row: one
/// that would start a block after a table where it doesn't after a paragraph, an item of a list
/// and HTML, or is indented as code.
pub fn unsureRow(line: []const u8) bool {
    if (indented(line)) return true;
    const s = std.mem.trimStart(u8, line, " ");
    if (s.len == 0) return false;
    return switch (s[0]) {
        '<' => true,
        '-', '+', '*' => s.len == 1 or s[1] == ' ' or s[1] == '\t',
        '0'...'9' => {
            const digits = std.mem.findNone(u8, s, "0123456789") orelse return false;
            if (digits > 9 or (s[digits] != '.' and s[digits] != ')')) return false;
            return digits + 1 == s.len or s[digits + 1] == ' ' or s[digits + 1] == '\t';
        },
        else => false,
    };
}

/// Whether a line starts with four spaces or more, or with a tab among its spaces.
fn indented(line: []const u8) bool {
    const lead = std.mem.findNone(u8, line, " \t") orelse line.len;
    return lead >= 4 or std.mem.findScalar(u8, line[0..lead], '\t') != null;
}

/// The length of the `<br>` that starts `s`, in any case and with a slash or a space and one,
/// which a table's cell reads as a line break.
pub fn lineBreak(s: []const u8) ?usize {
    for ([_][]const u8{ "<br>", "<br/>", "<br />" }) |form| {
        if (std.ascii.startsWithIgnoreCase(s, form)) return form.len;
    }
    return null;
}

const prefixes = [_][]const u8{ "https://", "http://", "www.", "ftp://" };

/// Whether a bare address of GitHub's may start at `i` in `s`, whose text starts at `start`:
/// `https://`, `http://`, `www.` or `ftp://` in any case, after the text's start, a space, or `*`,
/// `_`, `~` or `(`.
pub fn mayBeAddress(s: []const u8, i: usize, start: usize) bool {
    if (i > start and std.mem.findScalar(u8, " \t\r\n*_~(", s[i - 1]) == null) return false;
    for (prefixes) |prefix| if (std.ascii.startsWithIgnoreCase(s[i..], prefix)) return true;
    return false;
}

/// The end of the bare address at `i` in `s`, as GitHub links it; null where the reading is not
/// sure of it: an address in capitals or of FTP, a host without a period or beyond ASCII, and one
/// a quote ends.
pub fn bareEnd(s: []const u8, i: usize) ?usize {
    const prefix = for (prefixes) |prefix| {
        if (std.mem.startsWith(u8, s[i..], prefix)) break prefix;
    } else return null;
    if (prefix[0] == 'f') return null;
    var end = i;
    while (end < s.len and s[end] != '<' and !std.ascii.isWhitespace(s[end])) end += 1;
    end = trimAddress(s, i, end) orelse return null;
    const www = prefix[0] == 'w';
    const host_start = i + if (www) 0 else prefix.len;
    var host_end = host_start;
    while (host_end < end and (std.ascii.isAlphanumeric(s[host_end]) or
        std.mem.findScalar(u8, "._-", s[host_end]) != null)) host_end += 1;
    const host = s[host_start..host_end];
    if (host_end < end and s[host_end] >= 0x80) return null;
    if (host.len == 0 or (www and host.len == prefix.len)) return null;
    // A host of segments of letters, digits and hyphens, with a period between two at least.
    if (std.mem.findScalar(u8, host, '.') == null or std.mem.findScalar(u8, host, '_') != null or
        host[0] == '.' or host[host.len - 1] == '.' or std.mem.find(u8, host, "..") != null)
    {
        return null;
    }
    return end;
}

/// The end of a bare address from `start` to `end` without what GitHub leaves out of it: the
/// punctuation that ends it, a `)` it doesn't open, and a reference to a character; null where a
/// quote ends it.
fn trimAddress(s: []const u8, start: usize, end_in: usize) ?usize {
    var end = end_in;
    while (end > start) {
        const last = s[end - 1];
        if (std.mem.findScalar(u8, "?!.,:*_~", last) != null) {
            end -= 1;
        } else if (last == '\'' or last == '"') {
            return null;
        } else if (last == ';') {
            var name = end - 1;
            while (name > start and std.ascii.isAlphabetic(s[name - 1])) name -= 1;
            end = if (name > start and name < end - 1 and s[name - 1] == '&') name - 1 else end - 1;
        } else if (last == ')') {
            const opening = std.mem.count(u8, s[start..end], "(");
            const closing = std.mem.count(u8, s[start..end], ")");
            if (closing <= opening) break;
            end -= 1;
        } else break;
    }
    return end;
}

/// Whether the `@` at `i` is within what GitHub links as an email address: a letter, a digit or
/// one of `.+_-` before it, and after it a host with a period.
pub fn emailAround(s: []const u8, i: usize) bool {
    if (i == 0 or !(std.ascii.isAlphanumeric(s[i - 1]) or std.mem.findScalar(u8, ".+_-", s[i - 1]) != null)) {
        return false;
    }
    var end = i + 1;
    var period = false;
    while (end < s.len and (std.ascii.isAlphanumeric(s[end]) or std.mem.findScalar(u8, "._-", s[end]) != null)) {
        if (s[end] == '.' and end > i + 1 and end + 1 < s.len and std.ascii.isAlphanumeric(s[end + 1])) period = true;
        end += 1;
    }
    return period;
}

/// Whether a paragraph, its source from its first character, may define a link by reference or
/// a footnote: one that starts with `[`, whose first `]` not escaped is followed by `:`.
pub fn mayDefine(text: []const u8) bool {
    if (!std.mem.startsWith(u8, std.mem.trimStart(u8, text, " \t"), "[")) return false;
    var i: usize = 0;
    while (i < text.len) : (i += 1) {
        if (text[i] == '\\') {
            i += 1;
        } else if (text[i] == ']') return i + 1 < text.len and text[i + 1] == ':';
    }
    return false;
}

/// Whether the first paragraph of an item, its source from its first character, starts with a
/// task's marker, and whether it is done; `error.Opaque` where which spaces GitHub takes within
/// the brackets, or a marker with no text after it on its line, is not sure.
pub fn task(text: []const u8) error{Opaque}!?bool {
    if (text.len < 3 or text[0] != '[' or text[2] != ']') return null;
    const done = switch (text[1]) {
        ' ' => false,
        'x', 'X' => true,
        '\t' => return error.Opaque,
        else => return null,
    };
    if (text.len == 3 or text[3] == '\n' or text[3] == '\r') return error.Opaque;
    if (text[3] != ' ' and text[3] != '\t') return null;
    return done;
}

test "what the reading is not sure of" {
    try std.testing.expectEqual(Class.unknown, after("\u{0E01}", 0));
    try std.testing.expectEqual(Class.punctuation, before("a😀", 5));
    try std.testing.expectEqual(Reference{ .len = 5, .known = true }, reference("&amp;").?);
    try std.testing.expectEqual(Reference{ .len = 7, .known = false }, reference("&AElig;").?);
    try std.testing.expectEqual(null, reference("&x;"));
    try std.testing.expectEqual(3, cellCount(" | a | b \\| c |  | ").?);
    try std.testing.expectEqual(null, cellCount(" | "));
    try std.testing.expectEqual(4, delimiterCount("--- | :-- | :-: | -:").?);
    try std.testing.expectEqual(null, delimiterCount(":--"));
    try std.testing.expectEqual(null, delimiterCount("| : |"));
    try std.testing.expect(unsureRow("- a") and unsureRow("2. b") and unsureRow("    c") and unsureRow("<d"));
    try std.testing.expect(!unsureRow("1 | 2") and !unsureRow("-a | b") and !unsureRow("bar"));
    try std.testing.expectEqual(15, bareEnd("www.a.example/x).", 0).?);
    try std.testing.expectEqual(null, bareEnd("https://localhost:3000", 0));
    try std.testing.expectEqual(null, bareEnd("https://a.example/x\"", 0));
}
