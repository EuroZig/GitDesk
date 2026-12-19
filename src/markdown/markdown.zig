//! An issue's text as the machine's document, and the document as Markdown again. markdownz's
//! module `markdown-document` reads the text into a document of its own and writes it
//! (docs/adr/0313-markdownz-holds-the-document-and-its-writer.md): what the document has no block
//! or run for, and what the reading is not sure GitHub reads so, is an opaque block of its source,
//! and a block that is as it was read is written as its source. This file copies markdownz's
//! document into the machine's and back. It is pure, and the app core alone imports it.
//!
//! The two documents are of one shape: a field and a tag of the one is named as the other's,
//! in snake_case in markdownz and in camelCase in the machine. A run's reference is the
//! machine's alone, which `src/app/references.zig` sets: none in a document read, and dropped
//! from one written. A field or a tag that one has and the other lacks fails to compile here.

const std = @import("std");
const Allocator = std.mem.Allocator;
const markdownz = @import("markdownz");
const types = @import("gitdesk_machine").types;
const Document = types.Document;
const Block = types.Block;
const Run = types.Run;

/// How markdownz reads: what it is not sure GitHub reads so is opaque, as by default.
const options: markdownz.Options = .{};

/// `text` as a document, allocated in `gpa`, which `free` frees. Each block's `readFrom` is its
/// place, and each run's reference none.
pub fn read(gpa: Allocator, text: []const u8) Allocator.Error!Document {
    const theirs = try markdownz.read(gpa, text, options);
    defer markdownz.free(gpa, theirs);
    const blocks = try gpa.alloc(Block, theirs.blocks.len);
    var done: usize = 0;
    errdefer {
        for (blocks[0..done]) |block| freeBlock(gpa, block);
        gpa.free(blocks);
    }
    for (theirs.blocks, blocks) |from, *to| {
        to.* = try blockOf(gpa, from);
        done += 1;
    }
    return .{ .blocks = blocks };
}

/// `document` as Markdown, allocated in `gpa`, as markdownz writes it: `as_read` is the text it
/// was read from, and a block that is as the block it names was read is written as that block's
/// source, the others anew, so that a document as read comes out as `as_read`, byte for byte.
pub fn write(gpa: Allocator, document: Document, as_read: []const u8) Allocator.Error![]u8 {
    var arena_state: std.heap.ArenaAllocator = .init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const blocks = try arena.alloc(markdownz.Block, document.blocks.len);
    for (document.blocks, blocks) |from, *to| {
        const runs = try arena.alloc(markdownz.Run, from.runs.len);
        for (from.runs, runs) |run, *into| into.* = copied(markdownz.Run, run);
        to.* = copied(markdownz.Block, from);
        to.runs = runs;
    }
    return markdownz.write(gpa, .{ .blocks = blocks }, as_read, options);
}

/// Frees a document `read` allocated.
pub fn free(gpa: Allocator, document: Document) void {
    for (document.blocks) |block| freeBlock(gpa, block);
    gpa.free(document.blocks);
}

fn freeBlock(gpa: Allocator, block: Block) void {
    for (block.runs) |run| freeRun(gpa, run);
    gpa.free(block.runs);
    gpa.free(block.language);
}

fn freeRun(gpa: Allocator, run: Run) void {
    gpa.free(run.text);
    gpa.free(run.link);
}

/// A block of markdownz's document as the machine's, its text and its runs allocated in `gpa`.
fn blockOf(gpa: Allocator, from: markdownz.Block) Allocator.Error!Block {
    const language = try gpa.dupe(u8, from.language);
    errdefer gpa.free(language);
    const runs = try gpa.alloc(Run, from.runs.len);
    var done: usize = 0;
    errdefer {
        for (runs[0..done]) |run| freeRun(gpa, run);
        gpa.free(runs);
    }
    for (from.runs, runs) |run, *to| {
        const text = try gpa.dupe(u8, run.text);
        errdefer gpa.free(text);
        to.* = copied(Run, run);
        to.text = text;
        to.link = try gpa.dupe(u8, run.link);
        done += 1;
    }
    var block = copied(Block, from);
    block.language = language;
    block.runs = runs;
    return block;
}

/// `from`, a block or a run of the one document, as `To`, of the other: each field from the one
/// of its name there, an enum's tag by its name too, and a string shared. A block's runs are left
/// empty, and a run's reference in the machine none.
fn copied(comptime To: type, from: anytype) To {
    const into_machine = To == Block or To == Run;
    const info = @typeInfo(To).@"struct";
    var to: To = undefined;
    inline for (info.field_names, info.field_types, info.field_attrs) |name, Field, attrs| {
        @field(to, name) = if (comptime byDefault(To, name)) attrs.defaultValue(Field).? else value: {
            const value = @field(from, spelled(!into_machine, name));
            break :value switch (@typeInfo(Field)) {
                .@"enum" => switch (value) {
                    inline else => |tag| @field(Field, spelled(into_machine, @tagName(tag))),
                },
                else => value,
            };
        };
    }
    return to;
}

/// Whether `copied` leaves the field `name` of `To` as it is by default: a block's runs, and the
/// reference of the machine's run, which markdownz's has not.
fn byDefault(comptime To: type, comptime name: []const u8) bool {
    if (std.mem.eql(u8, name, "runs")) return true;
    return To == Run and (std.mem.eql(u8, name, "reference") or std.mem.eql(u8, name, "refersTo"));
}

/// `name` as the machine spells it, or as markdownz does.
fn spelled(comptime in_machine: bool, comptime name: []const u8) []const u8 {
    return if (in_machine) camel(name) else snake(name);
}

/// `name` in camelCase, as the machine names it: `read_from` as `readFrom`.
fn camel(comptime name: []const u8) []const u8 {
    return comptime named: {
        var out: []const u8 = "";
        var upper = false;
        for (name) |c| {
            if (c == '_') {
                upper = true;
                continue;
            }
            out = out ++ &[_]u8{if (upper) std.ascii.toUpper(c) else c};
            upper = false;
        }
        break :named out;
    };
}

/// `name` in snake_case, as markdownz names it: `readFrom` as `read_from`.
fn snake(comptime name: []const u8) []const u8 {
    return comptime named: {
        var out: []const u8 = "";
        for (name) |c| {
            out = out ++ if (std.ascii.isUpper(c)) &[_]u8{ '_', std.ascii.toLower(c) } else &[_]u8{c};
        }
        break :named out;
    };
}

const gpa_test = std.testing.allocator;

test "a text is read as the machine's document, each block and run as markdownz reads it" {
    const text =
        \\# Title
        \\
        \\- a **b** *c* ~~d~~ `e` [f](https://example.com)
        \\- [ ] g
        \\- [x] h
        \\
        \\> 2. i
        \\
        \\```zig
        \\j
        \\```
        \\
        \\---
        \\
        \\| k | l | m | n |
        \\| --- | :-- | :-: | --: |
        \\
        \\<div>o</div>
    ;
    const document = try read(gpa_test, text);
    defer free(gpa_test, document);
    try std.testing.expectEqualDeep(Document{ .blocks = &.{
        .{ .kind = .heading, .level = 1, .readFrom = 0, .runs = &.{.{ .text = "Title" }} },
        .{ .kind = .listItem, .listDepth = 1, .readFrom = 1, .runs = &.{
            .{ .text = "a " },
            .{ .text = "b", .bold = true },
            .{ .text = " " },
            .{ .text = "c", .italic = true },
            .{ .text = " " },
            .{ .text = "d", .strike = true },
            .{ .text = " " },
            .{ .text = "e", .code = true },
            .{ .text = " " },
            .{ .text = "f", .link = "https://example.com" },
        } },
        .{ .kind = .listItem, .listDepth = 1, .marker = .task, .readFrom = 2, .runs = &.{.{ .text = "g" }} },
        .{ .kind = .listItem, .listDepth = 1, .marker = .taskDone, .readFrom = 3, .runs = &.{.{ .text = "h" }} },
        .{
            .kind = .listItem,
            .listDepth = 1,
            .quoteDepth = 1,
            .marker = .number,
            .number = 2,
            .readFrom = 4,
            .runs = &.{.{ .text = "i" }},
        },
        .{ .kind = .codeBlock, .language = "zig", .readFrom = 5, .runs = &.{.{ .text = "j" }} },
        .{ .kind = .rule, .readFrom = 6 },
        .{ .kind = .tableCell, .readFrom = 7, .runs = &.{.{ .text = "k" }} },
        .{ .kind = .tableCell, .column = 1, .columnAlign = .left, .readFrom = 7, .runs = &.{.{ .text = "l" }} },
        .{ .kind = .tableCell, .column = 2, .columnAlign = .center, .readFrom = 7, .runs = &.{.{ .text = "m" }} },
        .{ .kind = .tableCell, .column = 3, .columnAlign = .right, .readFrom = 7, .runs = &.{.{ .text = "n" }} },
        .{ .kind = .@"opaque", .readFrom = 11, .runs = &.{.{ .text = "<div>o</div>" }} },
    } }, document);
}

test "a document is written as markdownz writes it, a run's reference dropped" {
    const text = "Read `src/a.zig` and **this**.\n\n- [ ] then\n";
    const document = try read(gpa_test, text);
    defer free(gpa_test, document);
    // A reference is no content: the document as read is written as it was.
    var runs = try gpa_test.dupe(Run, document.blocks[0].runs);
    defer gpa_test.free(runs);
    runs[1].reference = .path;
    runs[1].refersTo = "src/a.zig";
    var blocks = try gpa_test.dupe(Block, document.blocks);
    defer gpa_test.free(blocks);
    blocks[0].runs = runs;
    const same = try write(gpa_test, .{ .blocks = blocks }, text);
    defer gpa_test.free(same);
    try std.testing.expectEqualStrings(text, same);
    // An item ticked is written anew, the paragraph before it as it was.
    blocks[1].marker = .taskDone;
    const ticked = try write(gpa_test, .{ .blocks = blocks }, text);
    defer gpa_test.free(ticked);
    try std.testing.expectEqualStrings("Read `src/a.zig` and **this**.\n\n- [x] then\n", ticked);
}

test "a run's text with Markdown's marks reads back as typed, an opaque block's as Markdown reads it" {
    // Runs typed one after another into a paragraph, and the same text into an opaque block, which
    // is Markdown: the paragraph's marks are escaped, the opaque block's are its source.
    const typed: Document = .{ .blocks = &.{
        .{ .kind = .paragraph, .runs = &.{ .{ .text = "See #a0" }, .{ .text = "*marks* and `code`" } } },
        .{ .kind = .@"opaque", .runs = &.{ .{ .text = "See #a0" }, .{ .text = "*marks* and `code`" } } },
    } };
    const text = try write(gpa_test, typed, "");
    defer gpa_test.free(text);
    try std.testing.expectEqualStrings("See #a0\\*marks\\* and \\`code\\`\n\nSee #a0*marks* and `code`", text);
    const back = try read(gpa_test, text);
    defer free(gpa_test, back);
    try std.testing.expectEqualDeep(Document{ .blocks = &.{
        .{ .kind = .paragraph, .readFrom = 0, .runs = &.{.{ .text = "See #a0*marks* and `code`" }} },
        .{ .kind = .paragraph, .readFrom = 1, .runs = &.{
            .{ .text = "See #a0" },
            .{ .text = "marks", .italic = true },
            .{ .text = " and " },
            .{ .text = "code", .code = true },
        } },
    } }, back);
}

fn readAndFree(gpa: Allocator, text: []const u8) !void {
    free(gpa, try read(gpa, text));
}

test "a reading that runs out of memory leaves nothing allocated" {
    const text = "# a *b*\n\n```zig\nc\n```\n\n- [x] d [e](f)\n";
    try std.testing.checkAllAllocationFailures(gpa_test, readAndFree, .{text});
}
