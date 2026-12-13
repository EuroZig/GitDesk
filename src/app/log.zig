//! The app's log (`Log`): what the person did and what happened in the app, as the app core hears
//! of it, the oldest first, which the window Log lists and Export Log… writes to a file. It keeps
//! the newest `kept` entries, each with the time the app core was told last, its kind and its
//! words (app/texts/log.zig). It is kept while the app runs, and not saved.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../app.zig");
const texts = @import("texts.zig");
const t = core.t;
const must = uim.must;
const Always = uim.Always;

/// The most entries the log keeps: an entry past them takes the place of the oldest.
pub const kept = 2000;

pub const Entry = struct {
    /// When it happened, in milliseconds since 1970-01-01 00:00 UTC: the time the app core was
    /// told last, which a minute passed or the start gave it.
    at: i64,
    kind: t.LogKind,
    /// Owned by the log.
    text: []const u8,
};

pub const Log = struct {
    /// The entries, `kept` at most, in a ring: the oldest is at `first` once it is full.
    entries: std.ArrayList(Entry) = .empty,
    first: usize = 0,

    pub fn deinit(log: *Log, gpa: Allocator) void {
        for (log.entries.items) |entry| gpa.free(entry.text);
        log.entries.deinit(gpa);
        log.* = .{};
    }

    /// Adds an entry of `kind` that says `words`, a copy of them, at `when`; the oldest goes where
    /// the log holds `kept` entries.
    pub fn add(log: *Log, gpa: Allocator, when: i64, kind: t.LogKind, words: []const u8) void {
        const entry: Entry = .{ .at = when, .kind = kind, .text = must(gpa.dupe(u8, words)) };
        if (log.entries.items.len < kept) {
            must(log.entries.append(gpa, entry));
        } else {
            gpa.free(log.entries.items[log.first].text);
            log.entries.items[log.first] = entry;
            log.first = (log.first + 1) % kept;
        }
        // The ring is full before its oldest moves from the front.
        const held = log.entries.items.len;
        Always.at(.log_kept_bounded, held <= kept and (log.first == 0 or held == kept));
    }

    pub fn len(log: *const Log) usize {
        return log.entries.items.len;
    }

    /// The entry `i`, the oldest being 0.
    pub fn at(log: *const Log, i: usize) Entry {
        return log.entries.items[(log.first + i) % log.entries.items.len];
    }

    /// The entries as the window Log lists them, the oldest first, each with its time worded where
    /// the person is, in `a`.
    pub fn shown(log: *const Log, a: Allocator, utc_offset: i32) []const t.LogEntry {
        const out = must(a.alloc(t.LogEntry, log.len()));
        for (out, 0..) |*entry, i| {
            const of = log.at(i);
            entry.* = .{ .time = texts.log.time(a, of.at, utc_offset), .kind = of.kind, .text = of.text };
        }
        return out;
    }

    /// The log as the file it is exported to holds it: a line of each entry, the oldest first, in
    /// `a` (`texts.log.line`).
    pub fn text(log: *const Log, a: Allocator, utc_offset: i32) []const u8 {
        var out: std.ArrayList(u8) = .empty;
        for (log.shown(a, utc_offset)) |entry| must(out.appendSlice(a, texts.log.line(a, entry)));
        return out.items;
    }
};

test "the log keeps the newest entries, the oldest first" {
    const gpa = std.testing.allocator;
    var log: Log = .{};
    defer log.deinit(gpa);
    var i: usize = 0;
    while (i < kept + 3) : (i += 1) {
        var buffer: [16]u8 = undefined;
        log.add(gpa, 0, .action, std.fmt.bufPrint(&buffer, "{d}", .{i}) catch unreachable);
    }
    try std.testing.expectEqual(kept, log.len());
    try std.testing.expectEqualStrings("3", log.at(0).text);
    try std.testing.expectEqualStrings("2002", log.at(kept - 1).text);
}
