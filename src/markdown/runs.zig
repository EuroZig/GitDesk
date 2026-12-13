//! The inlines of a paragraph, a heading or a table's cell as the document's runs, from the
//! sections markdownz reads them as, and the scan of their source for what the reading is not
//! sure GitHub reads so (`unsure.zig`), which is `error.Opaque`. `markdown.zig` reads a text's
//! blocks with it, and `write.zig` reads again the inlines it wrote for one block (`alone`).

const std = @import("std");
const Allocator = std.mem.Allocator;
const markdownz = @import("markdownz");
const Section = markdownz.Node.Section;
const Source = markdownz.Source;
const Run = @import("gitdesk_machine").types.Run;
const unsure = @import("unsure.zig");

pub const Error = Allocator.Error || error{Opaque};

/// markdownz's own inlines are off: `==a==`, `:name:` and `{id}` are text, as on GitHub.
pub const options: markdownz.Options = .{
    .highlight_extension = false,
    .emoji_shortcodes = false,
    .heading_ids = false,
};

/// What inlines `alone` reads: a paragraph's, a heading's, which are one line, or a table's
/// cell's, whose pipes are escaped.
pub const Of = enum { paragraph, heading, cell };

/// `text` as the runs of a block of its own, `of` saying which, read as `markdown.zig` reads a
/// block's: `error.Opaque` where the reading is not sure of it or where `text` reads as more
/// than that block or as another.
pub fn alone(arena: Allocator, text: []const u8, of: Of) Error![]const Run {
    const buffer = switch (of) {
        .paragraph => text,
        .heading => try std.mem.concat(arena, u8, &.{ "# ", text }),
        .cell => try std.mem.concat(arena, u8, &.{ "| ", text, " |\n| --- |" }),
    };
    const nodes = try markdownz.parse(arena, buffer, options);
    if (nodes.len == 0) return if (of == .paragraph) &.{} else error.Opaque;
    if (nodes.len > 1) return error.Opaque;
    const node = nodes[0];
    const sections = switch (of) {
        .paragraph => if (node.* == .text) node.text else return error.Opaque,
        .heading => if (node.* == .heading and node.heading.children.items.len == 0)
            node.heading.text
        else
            return error.Opaque,
        .cell => if (node.* == .table and node.table.len == 1) node.table[0].header else return error.Opaque,
    };
    var reading: Reading = .{ .arena = arena, .text = buffer, .cell = of == .cell };
    const out = try reading.runs(sections);
    const source = markdownz.sourceOf(node);
    try scan(buffer, source, reading.skips.items, false);
    return out;
}

/// Reads `source` of `text`, a block's, but for what `skips` names, for what the reading is not
/// sure of: NUL, an image, what may be HTML, a reference to a character not known, an email
/// address, a bare address markdownz didn't link, a character beside `*`, `_` or `~` whose class
/// is not known, a tilde or three that may strike through, brackets around an address, and,
/// where the text defines links (`definitions`), a pair of brackets.
pub fn scan(text: []const u8, source: Source, skips: []const Skip, definitions: bool) error{Opaque}!void {
    const s = text;
    var brackets: usize = 0;
    var k: usize = 0;
    var i = source.start;
    while (i < source.end) {
        if (k < skips.len and skips[k].start <= i) {
            const skip = skips[k];
            k += 1;
            switch (skip.kind) {
                .address => if (brackets > 0) return error.Opaque,
                .destination => try references(s[skip.start..skip.end]),
                .other => {},
            }
            i = @max(i, skip.end);
            continue;
        }
        const limit = if (k < skips.len) @min(skips[k].start, source.end) else source.end;
        switch (s[i]) {
            0 => return error.Opaque,
            '\\' => if (i + 1 < limit and std.ascii.isPunctuation(s[i + 1])) {
                i += 2;
                continue;
            },
            '*', '_', '~' => {
                i = try delimiterRun(s, i, limit);
                continue;
            },
            '!' => if (i + 1 < s.len and s[i + 1] == '[') return error.Opaque,
            '<' => if (i + 1 < s.len and (std.ascii.isAlphabetic(s[i + 1]) or
                std.mem.findScalar(u8, "/!?", s[i + 1]) != null)) return error.Opaque,
            '&' => if (unsure.reference(s[i..limit])) |ref| {
                if (!ref.known) return error.Opaque;
                i += ref.len;
                continue;
            },
            '@' => if (unsure.emailAround(s[0..limit], i)) return error.Opaque,
            'h', 'H', 'w', 'W', 'f', 'F' => {
                if (unsure.mayBeAddress(s[0..limit], i, source.start)) return error.Opaque;
            },
            '[' => brackets += 1,
            ']' => if (brackets > 0) {
                if (definitions) return error.Opaque;
                brackets -= 1;
            },
            else => {},
        }
        i += 1;
    }
}

/// A delimiter run of `*`, `_` or `~` at `i`, up to `limit`: its end, or `error.Opaque` where the
/// class of a character beside it is not known, or where one tilde or three may open or close.
fn delimiterRun(s: []const u8, i: usize, limit: usize) error{Opaque}!usize {
    const c = s[i];
    var end = i;
    while (end < limit and s[end] == c) end += 1;
    const before = unsure.before(s, i);
    const after = unsure.after(s, end);
    if (before == .unknown or after == .unknown) return error.Opaque;
    if (c == '~' and end - i != 2) {
        const left = after != .whitespace and
            (after != .punctuation or before == .whitespace or before == .punctuation);
        const right = before != .whitespace and
            (before != .punctuation or after == .whitespace or after == .punctuation);
        if (left or right) return error.Opaque;
    }
    return end;
}

/// `error.Opaque` where `text` holds a reference to a character not known, outside backslash
/// escapes.
pub fn references(text: []const u8) error{Opaque}!void {
    var i: usize = 0;
    while (i < text.len) : (i += 1) {
        if (text[i] == '\\' and i + 1 < text.len and std.ascii.isPunctuation(text[i + 1])) {
            i += 1;
        } else if (text[i] == '&') {
            const ref = unsure.reference(text[i..]) orelse continue;
            if (!ref.known) return error.Opaque;
        }
    }
}

/// What the scan of a block's text passes over: code, an address, a link's destination, whose
/// references it reads, and the other marks of a link and a cell's line break.
pub const Skip = struct { start: usize, end: usize, kind: enum { other, address, destination } };

/// The inlines of a block as runs, and what the scan of its text passes over.
pub const Reading = struct {
    arena: Allocator,
    /// The text the sections were read from.
    text: []const u8,
    /// Whether the inlines are a table's cell's, where `<br>` is a line break.
    cell: bool,
    skips: std.ArrayList(Skip) = .empty,
    out: std.ArrayList(Run) = .empty,
    /// The text of the run being read.
    pending: std.ArrayList(u8) = .empty,
    shape: Run = .{ .text = "" },
    /// How many bolds, italics and strikes the text is in.
    styles: [3]usize = .{ 0, 0, 0 },
    link: []const u8 = "",
    in_link: bool = false,

    pub fn runs(r: *Reading, sections: []const Section) Error![]const Run {
        r.out = .empty;
        r.pending = .empty;
        try r.walk(sections);
        if (r.pending.items.len > 0) {
            r.shape.text = try r.pending.toOwnedSlice(r.arena);
            try r.out.append(r.arena, r.shape);
        }
        return r.out.items;
    }

    fn skip(r: *Reading, start: usize, end: usize, kind: @FieldType(Skip, "kind")) Allocator.Error!void {
        try r.skips.append(r.arena, .{ .start = start, .end = end, .kind = kind });
    }

    fn walk(r: *Reading, sections: []const Section) Error!void {
        const sources = markdownz.sourcesOf(sections);
        for (sections, sources) |section, source| switch (section) {
            .default => |text| try r.piece(text, false),
            .code => |text| {
                try r.skip(source.start, source.end, .other);
                try r.piece(text, true);
            },
            .bold => |inner| try r.styled(0, inner),
            .italic => |inner| try r.styled(1, inner),
            .strike_through => |inner| {
                const written = r.text[source.start..source.end];
                if (!std.mem.startsWith(u8, written, "~~") or std.mem.startsWith(u8, written, "~~~")) {
                    return error.Opaque;
                }
                try r.styled(2, inner);
            },
            .soft_break => try r.piece(" ", false),
            .hard_break => try r.piece("\n", false),
            .html => |html| {
                if (!r.cell or unsure.lineBreak(html) != html.len) return error.Opaque;
                try r.skip(source.start, source.end, .other);
                try r.piece("\n", false);
            },
            .link => |link| try r.linked(link.title, link.url, link.hover_text, source),
            .image, .underline, .highlight, .subscript, .superscript, .emoji_shortcode, .typographic => {
                return error.Opaque;
            },
        };
    }

    fn styled(r: *Reading, style: usize, inner: []const Section) Error!void {
        r.styles[style] += 1;
        try r.walk(inner);
        r.styles[style] -= 1;
    }

    /// A link: inline, `[a](url)`, an autolink, `<url>`, or a bare address. One with a title,
    /// without text or to no address, by reference, within a link, and an email address written
    /// bare or a bare address GitHub may link otherwise, is opaque.
    fn linked(r: *Reading, title: []const Section, url: []const u8, hover: []const u8, source: Source) Error!void {
        if (r.in_link or title.len == 0 or url.len == 0 or hover.len > 0) return error.Opaque;
        const text = r.text;
        const written = text[source.start..source.end];
        switch (written[0]) {
            '[' => {
                if (written[written.len - 1] != ')') return error.Opaque;
                try r.skip(source.start, source.start + 1, .other);
            },
            '<' => try r.skip(source.start, source.end, .address),
            else => {
                if (std.mem.startsWith(u8, url, "mailto:")) return error.Opaque;
                if (unsure.bareEnd(text, source.start) != source.end) return error.Opaque;
                // A `www.` address links to `http://` before it.
                const scheme = if (std.mem.startsWith(u8, written, "www.")) "http://" else "";
                if (url.len != scheme.len + written.len or !std.mem.startsWith(u8, url, scheme) or
                    !std.mem.endsWith(u8, url, written)) return error.Opaque;
                try r.skip(source.start, source.end, .address);
            },
        }
        r.in_link = true;
        r.link = url;
        try r.walk(title);
        r.in_link = false;
        r.link = "";
        if (written[0] != '[') return;
        // The destination, from the `]` after the link's text.
        const titles = markdownz.sourcesOf(title);
        const destination = titles[titles.len - 1].end;
        if (r.cell and std.mem.startsWith(u8, text[destination..source.end], "](") and
            unsure.lineBreak(text[destination + 2 .. source.end]) != null) return error.Opaque;
        try r.skip(destination, source.end, .destination);
    }

    fn piece(r: *Reading, text: []const u8, code: bool) Allocator.Error!void {
        if (text.len == 0) return;
        const next: Run = .{
            .text = "",
            .bold = r.styles[0] > 0,
            .italic = r.styles[1] > 0,
            .strike = r.styles[2] > 0,
            .code = code,
            .link = r.link,
        };
        if (r.pending.items.len > 0 and !sameStyle(r.shape, next)) {
            r.shape.text = try r.pending.toOwnedSlice(r.arena);
            try r.out.append(r.arena, r.shape);
        }
        r.shape = next;
        try r.pending.appendSlice(r.arena, text);
    }
};

fn sameStyle(a: Run, b: Run) bool {
    return a.bold == b.bold and a.italic == b.italic and a.strike == b.strike and a.code == b.code and
        std.mem.eql(u8, a.link, b.link);
}
