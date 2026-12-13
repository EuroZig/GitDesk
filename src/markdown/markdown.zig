//! Markdown read into a document of blocks and styled runs
//! (docs/adr/0303-an-issues-text-is-a-document-read-from-markdown.md). It is pure: a text in, a
//! document out, with no executor. markdownz reads the text as CommonMark 0.31.2 with GitHub's
//! tasks, text struck through, tables and bare addresses
//! (docs/adr/0311-markdownz-reads-an-issues-text.md); what the editor of an issue's text doesn't
//! know, and what the reading is not sure GitHub reads so, is an opaque block, which holds its
//! source.
//!
//! markdownz's tree of nodes is flattened into a list of blocks, each deep in lists and in
//! quotes, a heading's children after it. A table is its cells
//! (docs/adr/0304-a-table-of-an-issues-text-is-cells-of-the-document.md). A block's source is
//! its lines whole, a list item's from its marker's line to the end of its first paragraph.
//!
//! What is opaque is a unit: a block of the text's top level, or an item of a list there, whole;
//! the blocks GitHub may read as one paragraph are one unit, a paragraph and a table under it, a
//! table and a line under it that starts no block after a paragraph, and the definitions of links
//! a paragraph starts with and what follows them. A unit is opaque where anything in it is: an
//! HTML block, a definition of a link, a list's item whose first block is no paragraph, an
//! ordered task or a task's marker with no text after it, an empty quote, a quote within a list,
//! code that holds NUL, and a paragraph, a heading or a table that holds what the document has
//! no run for or what `unsure.zig` says is not sure: an image, HTML, a link with a title, without
//! text or to no address, a link by reference, a strike of one tilde or of three, a bare address
//! GitHub may link otherwise, angle brackets that may be HTML, a reference to a character not
//! known, a character beside emphasis whose class is not known, and brackets in a text that
//! defines links. Of a table, what the reading is not sure of is opaque: a delimiter row without
//! a pipe, under a line other than a paragraph's first, or not of hyphens and colons alone, a
//! line of it taken in lazily, and a row that would start a block after a table where it doesn't
//! after a paragraph.

const std = @import("std");
const Allocator = std.mem.Allocator;
const markdownz = @import("markdownz");
const Node = markdownz.Node;
const Section = Node.Section;
const types = @import("gitdesk_machine").types;
const Document = types.Document;
const Block = types.Block;
const Run = types.Run;
const unsure = @import("unsure.zig");
const writing = @import("write.zig");
const read_runs = @import("runs.zig");
const Error = read_runs.Error;
const Reading = read_runs.Reading;

pub const Source = writing.Source;

/// A document as read, with the source of each block, by the place of the block.
pub const Read = struct { document: Document, sources: []const Source };

/// `text` as a document, allocated in `gpa`, which `free` frees. Each block's `readFrom` is its
/// place.
pub fn read(gpa: Allocator, text: []const u8) Allocator.Error!Document {
    const with = try readWithSources(gpa, text);
    gpa.free(with.sources);
    return with.document;
}

/// `read`, with the source of each block, which the caller frees with `gpa` too.
pub fn readWithSources(gpa: Allocator, text: []const u8) Allocator.Error!Read {
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const nodes = try markdownz.parse(arena, text, read_runs.options);
    var flat: Flat = .{ .arena = arena, .text = text, .definitions = definesLinks(text, nodes) };
    try flat.units(try flattened(arena, nodes));
    const document = try copy(gpa, flat.blocks.items);
    errdefer free(gpa, document);
    return .{ .document = document, .sources = try gpa.dupe(Source, flat.sources.items) };
}

/// `document` as Markdown, allocated in `gpa`: `as_read`, the text it was read from, is read again
/// and compared, and a block whose content is as the block it names was read is written as that
/// block's source, the others anew (`write.zig`). Blocks are joined as they were where both are
/// where they were, and the text before the first and after the last stays with them; so a
/// document as read comes out as `as_read`, byte for byte. A paragraph with no text is written
/// as nothing.
///
/// What is written is read again: where a block doesn't read back as it is, the blocks beside
/// it that were written as read are written anew and their joins with them, until it does. A
/// document within what the editor knows reads back as it is but for spaces at the edges of
/// bold, italic and strike-through, which are written outside them, as `write.zig` says.
pub fn write(gpa: Allocator, document: Document, as_read: []const u8) Allocator.Error![]u8 {
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const old = try readWithSources(arena, as_read);
    const was: writing.AsRead = .{ .text = as_read, .blocks = old.document.blocks, .sources = old.sources };
    var written: std.ArrayList(Block) = .empty;
    var states: std.ArrayList(writing.State) = .empty;
    var unchanged = document.blocks.len == old.document.blocks.len;
    for (document.blocks) |block| {
        if (writing.isEmpty(block)) {
            unchanged = false;
            continue;
        }
        try written.append(arena, block);
    }
    // A unit's state is its first block's, which each of its blocks has.
    var i: usize = 0;
    while (i < written.items.len) {
        const end = writing.unitEnd(written.items, i);
        const state = try writing.stateOf(arena, written.items[i..end], old.document.blocks);
        unchanged = unchanged and state == .source and written.items[i].readFrom.? == i;
        try states.appendNTimes(arena, state, end - i);
        i = end;
    }
    if (unchanged) return gpa.dupe(u8, as_read);
    while (true) {
        const out = switch (try writing.attempt(arena, was, written.items, states.items)) {
            .demote => |at| {
                setUnit(written.items, states.items, at, .edited);
                continue;
            },
            .written => |out| out,
        };
        const again = try readWithSources(arena, out.text);
        const failed = (try firstFailure(arena, out, again)) orelse return gpa.dupe(u8, out.text);
        // The units beside it, one step each: from their source to anew, then to joined anew.
        const unit = writing.unitOf(written.items, failed);
        var at = if (unit.start > 0) writing.unitOf(written.items, unit.start - 1).start else unit.start;
        const last = if (unit.end < written.items.len) writing.unitEnd(written.items, unit.end) else unit.end;
        var demoted = false;
        while (at < last) : (at = writing.unitEnd(written.items, at)) {
            setUnit(written.items, states.items, at, switch (states.items[at]) {
                .source => .edited,
                .edited => .anew,
                .anew => continue,
            });
            demoted = true;
        }
        if (!demoted) return gpa.dupe(u8, out.text);
    }
}

/// Sets the state of the unit the block at `at` is in.
fn setUnit(written: []const Block, states: []writing.State, at: usize, state: writing.State) void {
    const unit = writing.unitOf(written, at);
    @memset(states[unit.start..unit.end], state);
}

/// The place of the first unit written that doesn't read back as it is: as no unit, as more
/// than one, or as another.
fn firstFailure(arena: Allocator, written: writing.Written, again: Read) Allocator.Error!?usize {
    const units = written.units;
    if (units.len == 0) return null;
    const count = try arena.alloc(usize, units.len);
    @memset(count, 0);
    var at: usize = 0;
    var i: usize = 0;
    const blocks_again = again.document.blocks;
    while (i < blocks_again.len) {
        const end = writing.unitEnd(blocks_again, i);
        defer i = end;
        while (at + 1 < units.len and units[at + 1].range.start <= again.sources[i].start) at += 1;
        count[at] += 1;
        const expected = units[at].expected orelse continue;
        if (count[at] > 1 or expected.len != end - i) return units[at].at;
        for (expected, blocks_again[i..end]) |want, got| {
            if (!try writing.same(arena, got, want)) return units[at].at;
        }
    }
    for (count, units) |n, unit| {
        if (unit.expected != null and n != 1) return unit.at;
    }
    return null;
}

/// Frees a document `read` allocated.
pub fn free(gpa: Allocator, document: Document) void {
    for (document.blocks) |block| freeBlock(gpa, block);
    gpa.free(document.blocks);
}

fn freeBlock(gpa: Allocator, block: Block) void {
    for (block.runs) |run| {
        gpa.free(run.text);
        gpa.free(run.link);
    }
    gpa.free(block.runs);
    gpa.free(block.language);
}

fn copy(gpa: Allocator, from: []const Block) Allocator.Error!Document {
    const out = try gpa.alloc(Block, from.len);
    var done: usize = 0;
    errdefer {
        for (out[0..done]) |block| freeBlock(gpa, block);
        gpa.free(out);
    }
    for (from, out) |block, *to| {
        to.* = try copyBlock(gpa, block);
        done += 1;
    }
    return .{ .blocks = out };
}

fn copyBlock(gpa: Allocator, block: Block) Allocator.Error!Block {
    const language = try gpa.dupe(u8, block.language);
    errdefer gpa.free(language);
    const runs = try gpa.alloc(Run, block.runs.len);
    var done: usize = 0;
    errdefer {
        for (runs[0..done]) |run| {
            gpa.free(run.text);
            gpa.free(run.link);
        }
        gpa.free(runs);
    }
    for (block.runs, runs) |run, *to| {
        const text = try gpa.dupe(u8, run.text);
        errdefer gpa.free(text);
        to.* = run;
        to.text = text;
        to.link = try gpa.dupe(u8, run.link);
        done += 1;
    }
    var out = block;
    out.language = language;
    out.runs = runs;
    return out;
}

fn sourceOf(node: *const Node) Source {
    const source = markdownz.sourceOf(node);
    return .{ .start = source.start, .end = source.end };
}

fn elementSourceOf(element: *const Node.Element) Source {
    const source = markdownz.elementSourceOf(element);
    return .{ .start = source.start, .end = source.end };
}

/// `nodes` with each heading's children after it, in the text's order.
fn flattened(arena: Allocator, nodes: []const *Node) Allocator.Error![]const *Node {
    var out: std.ArrayList(*Node) = .empty;
    for (nodes) |node| try appendFlat(arena, &out, node);
    return out.items;
}

fn appendFlat(arena: Allocator, out: *std.ArrayList(*Node), node: *Node) Allocator.Error!void {
    try out.append(arena, node);
    if (node.* == .heading) for (node.heading.children.items) |child| try appendFlat(arena, out, child);
}

/// Whether the text may define a link by reference, or a footnote: it has a definition, or a
/// paragraph that may be one (`unsure.mayDefine`). A pair of brackets anywhere may then use it.
fn definesLinks(text: []const u8, nodes: []const *Node) bool {
    for (nodes) |node| {
        const source = sourceOf(node);
        switch (node.*) {
            .link_definition => return true,
            .text => if (unsure.mayDefine(text[source.start..source.end])) return true,
            .heading => |heading| {
                if (!atx(text, source) and unsure.mayDefine(text[source.start..source.end])) return true;
                if (definesLinks(text, heading.children.items)) return true;
            },
            .block_quote => |quote| if (definesLinks(text, quote.items)) return true,
            .list => |list| for (list.elements.items) |element| {
                if (definesLinks(text, element.children.items)) return true;
            },
            else => {},
        }
    }
    return false;
}

/// Whether a heading is an ATX heading, `#` first, and not one underlined.
fn atx(text: []const u8, source: Source) bool {
    const line = std.mem.trimStart(u8, text[source.start..source.end], " \t");
    return line.len > 0 and line[0] == '#';
}

/// Where the line `at` is in starts.
fn lineStart(text: []const u8, at: usize) usize {
    var i = at;
    while (i > 0 and text[i - 1] != '\n' and text[i - 1] != '\r') i -= 1;
    return i;
}

/// Where the line `at` is in ends, before its line ending.
fn lineEnd(text: []const u8, at: usize) usize {
    var i = at;
    while (i < text.len and text[i] != '\n' and text[i] != '\r') i += 1;
    return i;
}

/// Where the line after the one that ends at `end` starts.
fn lineAfter(text: []const u8, end: usize) usize {
    if (end < text.len and text[end] == '\r') {
        return if (end + 1 < text.len and text[end + 1] == '\n') end + 2 else end + 1;
    }
    return @min(end + 1, text.len);
}

/// The line of `text` at `pos`, and where the next starts, or null at the end.
fn nextLine(text: []const u8, pos: *usize) ?[]const u8 {
    if (pos.* >= text.len) return null;
    const end = lineEnd(text, pos.*);
    defer pos.* = if (end < text.len) lineAfter(text, end) else text.len + 1;
    return text[pos.*..end];
}

/// Whether a line holds nothing but spaces and the marks of quotes.
fn blank(line: []const u8) bool {
    return std.mem.findNone(u8, line, " \t>") == null;
}

/// Whether a block starts a block after a paragraph, which ends the paragraph: a quote, a
/// heading, a rule, fenced code, HTML of CommonMark's first six kinds, and a list of bullets or
/// that counts from 1 whose first item holds a block.
fn interrupts(text: []const u8, node: *const Node) bool {
    return switch (node.*) {
        .block_quote, .horizontal_rule => true,
        .heading => atx(text, sourceOf(node)),
        .code_block => |code| code.fence_len > 0,
        .html_block => |html| html.kind <= 6,
        .list => |list| list.elements.items.len > 0 and list.elements.items[0].children.items.len > 0 and
            switch (list.marker) {
                .bullet => true,
                .ordered => |ordered| ordered.start == 1,
            },
        else => false,
    };
}

/// Whether `node` starts on the line after the one `end` ends.
fn directlyAfter(text: []const u8, end: usize, node: *const Node) bool {
    return end < text.len and lineAfter(text, end) == lineStart(text, sourceOf(node).start);
}

/// Whether the last block a block holds, or the block itself, is a table.
fn endsInTable(node: *const Node) bool {
    return switch (node.*) {
        .table => true,
        .block_quote => |quote| quote.items.len > 0 and endsInTable(lastOf(quote.items)),
        .heading => |heading| heading.children.items.len > 0 and endsInTable(lastOf(heading.children.items)),
        else => false,
    };
}

fn lastOf(nodes: []const *Node) *const Node {
    return nodes[nodes.len - 1];
}

const Flat = struct {
    arena: Allocator,
    text: []const u8,
    definitions: bool,
    blocks: std.ArrayList(Block) = .empty,
    sources: std.ArrayList(Source) = .empty,

    /// The blocks of the text's top level, each a unit, or each item of a list there.
    fn units(f: *Flat, nodes: []const *Node) Allocator.Error!void {
        var i: usize = 0;
        while (i < nodes.len) {
            if (nodes[i].* == .list) {
                const list = nodes[i].list;
                for (list.elements.items, 0..) |element, at| try f.itemUnit(list, element, at);
                i += 1;
                continue;
            }
            var last = i;
            while (last + 1 < nodes.len and f.joins(nodes[last], nodes[last + 1])) last += 1;
            if (last > i) {
                try f.addOpaque(.{ .start = sourceOf(nodes[i]).start, .end = sourceOf(nodes[last]).end });
            } else try f.unit(nodes, i);
            i = last + 1;
        }
    }

    /// Whether GitHub may read `next`, on the line under `node`, as part of the same paragraph:
    /// what follows the definitions of links a paragraph starts with, a table under a paragraph,
    /// and a line under a table, in a quote or not, that starts no block after a paragraph. Both
    /// are then one opaque unit.
    fn joins(f: *const Flat, node: *const Node, next: *const Node) bool {
        if (!directlyAfter(f.text, sourceOf(node).end, next)) return false;
        return switch (node.*) {
            .link_definition => switch (next.*) {
                .link_definition, .text => true,
                .heading => !atx(f.text, sourceOf(next)),
                else => false,
            },
            .text => next.* == .table,
            else => endsInTable(node) and !interrupts(f.text, next),
        };
    }

    /// A block of the top level as blocks, or as one opaque block.
    fn unit(f: *Flat, nodes: []const *Node, i: usize) Allocator.Error!void {
        const mark = f.blocks.items.len;
        f.block(nodes, i, 0, 0) catch |err| switch (err) {
            error.Opaque => {
                f.blocks.shrinkRetainingCapacity(mark);
                f.sources.shrinkRetainingCapacity(mark);
                try f.addOpaque(sourceOf(nodes[i]));
            },
            error.OutOfMemory => return error.OutOfMemory,
        };
    }

    /// An item of a list of the top level as blocks, or as one opaque block.
    fn itemUnit(f: *Flat, list: Node.List, element: *const Node.Element, at: usize) Allocator.Error!void {
        const mark = f.blocks.items.len;
        f.item(list, element, at, 1, 0) catch |err| switch (err) {
            error.Opaque => {
                f.blocks.shrinkRetainingCapacity(mark);
                f.sources.shrinkRetainingCapacity(mark);
                try f.addOpaque(elementSourceOf(element));
            },
            error.OutOfMemory => return error.OutOfMemory,
        };
    }

    /// `source` as an opaque block, its lines whole.
    fn addOpaque(f: *Flat, source: Source) Allocator.Error!void {
        const whole = f.lines(source);
        try f.add(.{ .kind = .@"opaque", .runs = try f.oneRun(f.text[whole.start..whole.end]) }, whole);
    }

    /// `source` from the start of its first line.
    fn lines(f: *const Flat, source: Source) Source {
        return .{ .start = lineStart(f.text, source.start), .end = source.end };
    }

    fn add(f: *Flat, new: Block, source: Source) Allocator.Error!void {
        var with = new;
        with.readFrom = @intCast(f.blocks.items.len);
        try f.blocks.append(f.arena, with);
        try f.sources.append(f.arena, source);
    }

    fn oneRun(f: *Flat, text: []const u8) Allocator.Error![]const Run {
        if (text.len == 0) return &.{};
        const one = try f.arena.alloc(Run, 1);
        one[0] = .{ .text = text };
        return one;
    }

    /// The block `siblings[i]` as blocks, after its depths.
    fn block(f: *Flat, siblings: []const *Node, i: usize, list_depth: u32, quote_depth: u32) Error!void {
        const node = siblings[i];
        const source = sourceOf(node);
        var at: Block = .{ .kind = .paragraph, .listDepth = list_depth, .quoteDepth = quote_depth };
        switch (node.*) {
            .text => |sections| {
                try f.sure(source, false);
                at.runs = try f.runs(sections, source);
            },
            .heading => |heading| {
                if (!atx(f.text, source)) try f.sure(source, true);
                at.kind = .heading;
                at.level = heading.level;
                at.runs = try f.runs(heading.text, source);
            },
            .horizontal_rule => at.kind = .rule,
            .code_block => |code| {
                at.kind = .codeBlock;
                if (code.fence_len > 0) {
                    try f.infoSure(source, code.fence_len);
                    at.language = code.language;
                }
                const joined = try std.mem.join(f.arena, "\n", code.lines.items);
                if (std.mem.findScalar(u8, joined, 0) != null) return error.Opaque;
                at.runs = try f.oneRun(joined);
            },
            .block_quote => |quote| {
                if (list_depth > 0 or quote.items.len == 0) return error.Opaque;
                const children = try flattened(f.arena, quote.items);
                for (0..children.len) |c| try f.block(children, c, list_depth, quote_depth + 1);
                return;
            },
            .list => |list| {
                for (list.elements.items, 0..) |element, n| try f.item(list, element, n, list_depth + 1, quote_depth);
                return;
            },
            .table => |columns| return f.table(siblings, i, columns, at),
            .html_block, .link_definition, .footnote, .alert, .container => return error.Opaque,
        }
        try f.add(at, f.lines(source));
    }

    /// An item of `list`, its `n`th, as blocks: its first paragraph as the item, what else it
    /// holds after it.
    fn item(
        f: *Flat,
        list: Node.List,
        element: *const Node.Element,
        n: usize,
        list_depth: u32,
        quote_depth: u32,
    ) Error!void {
        const ordered = list.marker == .ordered;
        var at: Block = .{
            .kind = .listItem,
            .listDepth = list_depth,
            .quoteDepth = quote_depth,
            .marker = if (ordered) .number else .bullet,
            .number = switch (list.marker) {
                .ordered => |o| @intCast(@min(o.start +| n, std.math.maxInt(u32))),
                .bullet => 0,
            },
        };
        const element_source = elementSourceOf(element);
        const start = lineStart(f.text, element_source.start);
        const children = try flattened(f.arena, element.children.items);
        if (children.len == 0) {
            if (element.task != null) return error.Opaque;
            return f.add(at, .{ .start = start, .end = lineEnd(f.text, element_source.start) });
        }
        if (children[0].* != .text) return error.Opaque;
        const source = sourceOf(children[0]);
        try f.sure(source, true);
        if (try unsure.task(f.text[source.start..source.end])) |done| {
            if (ordered) return error.Opaque;
            at.marker = if (done) .taskDone else .task;
        }
        if ((element.task != null) != (at.marker == .task or at.marker == .taskDone)) return error.Opaque;
        at.runs = try f.runs(children[0].text, source);
        try f.add(at, .{ .start = start, .end = source.end });
        for (1..children.len) |c| try f.block(children, c, list_depth, quote_depth);
    }

    /// The cells of a table, after `at`'s depths, each with the table's source.
    fn table(f: *Flat, siblings: []const *Node, i: usize, columns: []const Node.Column, at: Block) Error!void {
        const source = sourceOf(siblings[i]);
        try f.tableSure(siblings, i, source);
        const first: u32 = @intCast(f.blocks.items.len);
        const rows = if (columns.len > 0) columns[0].values.len else 0;
        var reading: Reading = .{ .arena = f.arena, .text = f.text, .cell = true };
        for (0..rows + 1) |row| {
            for (columns, 0..) |column, c| {
                var with = at;
                with.kind = .tableCell;
                with.row = @intCast(row);
                with.column = @intCast(c);
                with.columnAlign = switch (column.alignment) {
                    .none => .none,
                    .left => .left,
                    .center => .center,
                    .right => .right,
                };
                with.readFrom = first;
                with.runs = try reading.runs(if (row == 0) column.header else column.values[row - 1]);
                try f.blocks.append(f.arena, with);
                try f.sources.append(f.arena, f.lines(source));
            }
        }
        try f.scan(source, reading.skips.items);
    }

    /// Whether a table is one the reading is sure of: its delimiter row has a pipe, it is under
    /// no paragraph, none of its rows is `unsure.unsureRow` or taken in lazily from outside its
    /// quote, and the line under it is blank or starts a block after a paragraph.
    fn tableSure(f: *const Flat, siblings: []const *Node, i: usize, source: Source) error{Opaque}!void {
        const text = f.text;
        if (i > 0 and siblings[i - 1].* == .text and directlyAfter(text, sourceOf(siblings[i - 1]).end, siblings[i])) {
            return error.Opaque;
        }
        const prefix = text[lineStart(text, source.start)..source.start];
        const quotes = std.mem.count(u8, prefix, ">");
        var pos = lineStart(text, source.start);
        var n: usize = 0;
        while (pos <= source.end) : (n += 1) {
            const line = nextLine(text[0..source.end], &pos) orelse break;
            if (n == 0) continue;
            const lead = std.mem.findNone(u8, line, " \t>") orelse line.len;
            if (std.mem.count(u8, line[0..lead], ">") < quotes) return error.Opaque;
            const content = if (line.len >= prefix.len and std.mem.findNone(u8, line[0..prefix.len], " \t>") == null)
                line[prefix.len..]
            else
                line[lead..];
            if (n == 1 and std.mem.findScalar(u8, content, '|') == null) return error.Opaque;
            if (n >= 2 and unsure.unsureRow(content)) return error.Opaque;
        }
        if (source.end >= text.len) return;
        var after = lineAfter(text, source.end);
        const next = nextLine(text, &after) orelse return;
        if (blank(next)) return;
        if (i + 1 < siblings.len and directlyAfter(text, source.end, siblings[i + 1]) and
            interrupts(text, siblings[i + 1])) return;
        return error.Opaque;
    }

    /// Whether a paragraph, or a heading underlined, is one the reading is sure of: it defines
    /// no link, and none of its lines looks like a table's delimiter row, but for its second
    /// where it heads no table of as many cells (`headless` says it may head none).
    fn sure(f: *const Flat, source: Source, headless: bool) error{Opaque}!void {
        const text = f.text[source.start..source.end];
        if (unsure.mayDefine(text)) return error.Opaque;
        var pos: usize = 0;
        const head = nextLine(text, &pos) orelse return;
        var n: usize = 1;
        while (nextLine(text, &pos)) |raw| : (n += 1) {
            const line = std.mem.trimStart(u8, raw, " \t>");
            if (!unsure.looksLikeDelimiter(line)) continue;
            if (n == 1 and !headless) {
                const count = unsure.delimiterCount(line) orelse return error.Opaque;
                if ((unsure.cellCount(head) orelse 0) != count) continue;
            }
            return error.Opaque;
        }
    }

    /// Whether the info string after a code block's opening fence holds no reference to a
    /// character the reading is not sure of.
    fn infoSure(f: *const Flat, source: Source, fence_len: usize) error{Opaque}!void {
        const line = f.text[source.start..lineEnd(f.text, source.start)];
        const fence = std.mem.findNone(u8, line, " \t") orelse line.len;
        try read_runs.references(line[@min(fence + fence_len, line.len)..]);
    }

    /// The runs of a paragraph's or a heading's inlines, whose block is `source`.
    fn runs(f: *Flat, sections: []const Section, source: Source) Error![]const Run {
        var reading: Reading = .{ .arena = f.arena, .text = f.text, .cell = false };
        const out = try reading.runs(sections);
        try f.scan(source, reading.skips.items);
        return out;
    }

    /// Reads the text of a block, `source`, but for what `skips` names (`runs.zig`).
    fn scan(f: *const Flat, source: Source, skips: []const read_runs.Skip) error{Opaque}!void {
        return read_runs.scan(f.text, .{ .start = source.start, .end = source.end }, skips, f.definitions);
    }
};

test {
    _ = @import("read_test.zig");
    _ = @import("write_test.zig");
    _ = @import("unsure.zig");
}
