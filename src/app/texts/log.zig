//! The words of the app's log: what an entry says of an action, a step of a call, its end and its
//! error, the time of an entry, the log as the file it is exported to, and that file's name. An
//! action is named with the values of its payload and an effect with those of its request, a URL
//! among them without its credentials, and a secret, what the person typed in a secret field or
//! the askpass helper was answered with, is never named. Their words in each language are in
//! `src/words/en/log.zig`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../../app.zig");
const M = core.M;
const t = core.t;
const must = uim.must;
const words = @import("gitdesk_machine").words;
const say = words.say;
const count = words.count;
const Language = t.Language;
const clock = @import("times.zig").clock;

/// The longest a value of a request is named with, in bytes; a longer one is cut, and ends with an
/// ellipsis.
const longest_value = 160;
/// The most texts of a list a request names; the others are counted.
const most_listed = 4;

/// An action the runtime took, named with its payload, a secret in it left out: "Sent
/// area.select area=history", "Sent commit.submit".
pub fn sent(a: Allocator, language: Language, comptime action: M.Action, payload: M.PayloadOf(action)) []const u8 {
    var out: std.ArrayList(u8) = .empty;
    must(out.appendSlice(a, say(a, language, .log_sent, .{ .action = @tagName(action) })));
    named(a, language, &out, null, payload);
    return out.items;
}

/// A call that started: "Op.Commit started", and of a task "Op.Fetch started by AutoFetch".
pub fn started(a: Allocator, language: Language, op: M.Operation, task: ?M.Task) []const u8 {
    const of_task = task orelse return say(a, language, .log_started, .{ .op = @tagName(op) });
    return say(a, language, .log_started_by, .{ .op = @tagName(op), .task = @tagName(of_task) });
}

/// A call that ended well: "Op.Commit done".
pub fn done(a: Allocator, language: Language, op: M.Operation) []const u8 {
    return say(a, language, .log_done, .{ .op = @tagName(op) });
}

/// A call that ended with `err`: "Op.Push failed: Remote.Failed: could not read from remote", and
/// "Op.ExportLog cancelled".
pub fn failed(a: Allocator, language: Language, op: M.Operation, err: M.OpError) []const u8 {
    const name = @tagName(op);
    if (err.name == .Cancelled) return say(a, language, .log_cancelled, .{ .op = name });
    if (err.cause.len == 0) return say(a, language, .log_failed, .{ .op = name, .name = @tagName(err.name) });
    const cause = oneLine(a, err.cause);
    return say(a, language, .log_failed_with, .{ .op = name, .name = @tagName(err.name), .cause = cause });
}

/// A step of a call of `op` that ended, its effect named with its request `request`, and how it
/// ended: "Git.Push remote=origin branch=main: done", "Git.Commit message=Fix: failed: Git.Failed:
/// nothing to commit". An effect not of git names the call it is a step of: "Op.ExportLog:
/// External.SaveAs name=GitDesk Log.txt: done". `Git.Answer` is named without its request, which
/// holds what the person typed, and `Log.Write` by its path alone.
pub fn stepEnded(
    a: Allocator,
    language: Language,
    op: M.Operation,
    comptime effect: M.Effect,
    request: M.RequestOf(effect),
    err: ?M.OpError,
) []const u8 {
    var out: std.ArrayList(u8) = .empty;
    if (!isGit(effect)) must(out.print(a, "{t}: ", .{op}));
    must(out.appendSlice(a, @tagName(effect)));
    switch (effect) {
        .@"Git.Answer" => {},
        // The log is named by the file it went to, not by what it holds.
        .@"Log.Write" => named(a, language, &out, "path", request.path),
        else => named(a, language, &out, null, request),
    }
    must(out.appendSlice(a, ended(a, language, err)));
    return out.items;
}

/// How a step ended, after its effect and its request: ": done", ": failed: Git.Failed: nothing to
/// commit".
fn ended(a: Allocator, language: Language, err: ?M.OpError) []const u8 {
    const e = err orelse return words.plain(language, .log_step_done);
    if (e.cause.len == 0) return say(a, language, .log_step_failed, .{ .name = @tagName(e.name) });
    return say(a, language, .log_step_failed_with, .{ .name = @tagName(e.name), .cause = oneLine(a, e.cause) });
}

/// Is `effect` a command of git?
pub fn isGit(effect: M.Effect) bool {
    return std.mem.startsWith(u8, @tagName(effect), "Git.");
}

/// The time of an entry, `at` milliseconds since 1970-01-01 00:00 UTC, as a clock shows it
/// `utc_offset` seconds ahead of UTC: "2026-11-17 14:03".
pub fn time(a: Allocator, at: i64, utc_offset: i32) []const u8 {
    return clock(a, @divFloor(at, std.time.ms_per_s), utc_offset);
}

/// A line of the log exported: its time, its kind and its text, a tab between each:
/// "2026-11-17 14:03\tgit\tGit.Status: done".
pub fn line(a: Allocator, entry: t.LogEntry) []const u8 {
    return must(a.print("{s}\t{t}\t{s}\n", .{ entry.time, entry.kind, entry.text }));
}

/// The name of the file Export Log… proposes, by the day of `now`, where the person is:
/// "GitDesk Log 2026-11-17.txt".
pub fn exportedName(a: Allocator, language: Language, now: i64, utc_offset: i32) []const u8 {
    const day = time(a, now, utc_offset);
    const end = std.mem.findScalar(u8, day, ' ') orelse day.len;
    return say(a, language, .log_file_name, .{ .day = day[0..end] });
}

/// `value`, a value of a request named `name`, null for the request itself, appended to `out`: a
/// text as " name=text", a flag that is on as " name", a number or a case of an enum as
/// " name=value", a list of texts as " name=a,b" and any other list by its count. A secret is left
/// out, a URL's credentials too, and a text is cut to one line of `longest_value` bytes at most.
fn named(a: Allocator, language: Language, out: *std.ArrayList(u8), name: ?[]const u8, value: anytype) void {
    const T = @TypeOf(value);
    if (T == uim.Secret) return;
    // A value of no field is named as the machine's requests name their values, in no language.
    const key = name orelse "value";
    switch (@typeInfo(T)) {
        .void, .null => {},
        .bool => if (value) {
            if (name) |n| must(out.print(a, " {s}", .{n}));
        },
        .int, .float => must(out.print(a, " {s}={d}", .{ key, value })),
        .@"enum" => must(out.print(a, " {s}={t}", .{ key, value })),
        .optional => if (value) |some| named(a, language, out, name, some),
        .pointer => |p| switch (p.size) {
            .slice => if (value.len == 0) {} else if (p.child == u8) {
                must(out.print(a, " {s}={s}", .{ key, shown(a, value) }));
            } else if (p.child == []const u8) {
                must(out.print(a, " {s}=", .{name orelse "values"}));
                for (value[0..@min(value.len, most_listed)], 0..) |each, i| {
                    if (i != 0) must(out.append(a, ','));
                    must(out.appendSlice(a, shown(a, each)));
                }
                if (value.len > most_listed) {
                    must(out.appendSlice(a, say(a, language, .log_more, .{ .count = count(value.len - most_listed) })));
                }
            } else {
                const items = say(a, language, .log_items, .{ .count = count(value.len) });
                must(out.print(a, " {s}={s}", .{ name orelse "values", items }));
            },
            .one => named(a, language, out, name, value.*),
            else => {},
        },
        .@"struct" => |s| inline for (s.field_names) |field| named(a, language, out, field, @field(value, field)),
        .@"union" => |u| if (u.tag_type != null) switch (value) {
            inline else => |payload, tag| if (@TypeOf(payload) == void) {
                must(out.print(a, " {s}={t}", .{ key, tag }));
            } else named(a, language, out, @tagName(tag), payload),
        },
        else => {},
    }
}

/// `text` as an entry names it: on one line, a URL in it without its credentials, and cut to
/// `longest_value` bytes, ending with an ellipsis where it was cut.
fn shown(a: Allocator, text: []const u8) []const u8 {
    const clean = withoutCredentials(a, oneLine(a, text));
    if (clean.len <= longest_value) return clean;
    var end: usize = longest_value;
    while (end > 0 and (clean[end] & 0xC0) == 0x80) end -= 1;
    return must(a.print("{s}\u{2026}", .{clean[0..end]}));
}

/// `text` with each line break and tab as a space.
fn oneLine(a: Allocator, text: []const u8) []const u8 {
    const out = must(a.dupe(u8, text));
    for (out) |*c| if (c.* == '\n' or c.* == '\r' or c.* == '\t') {
        c.* = ' ';
    };
    return out;
}

/// `text` with the user and the password left out of each URL in it, "https://ada:secret@host/x"
/// as "https://host/x".
fn withoutCredentials(a: Allocator, text: []const u8) []const u8 {
    var out: std.ArrayList(u8) = .empty;
    var rest = text;
    while (std.mem.find(u8, rest, "://")) |scheme_end| {
        const host_start = scheme_end + 3;
        must(out.appendSlice(a, rest[0..host_start]));
        rest = rest[host_start..];
        const authority_end = std.mem.findAny(u8, rest, "/?# ") orelse rest.len;
        if (std.mem.findScalarLast(u8, rest[0..authority_end], '@')) |at| rest = rest[at + 1 ..];
    }
    must(out.appendSlice(a, rest));
    return out.items;
}

test "an entry's time is worded whatever offset the shell gives" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // 2026-11-17 13:03 UTC, in milliseconds.
    const at: i64 = 1794920580 * std.time.ms_per_s;
    try std.testing.expectEqualStrings("2026-11-17 14:03", time(a, at, 3600));
    try std.testing.expectEqualStrings("2094-12-05 16:17", time(a, at, std.math.maxInt(i32)));
    try std.testing.expectEqualStrings("1958-10-30 09:48", time(a, at, std.math.minInt(i32)));
}

test "a URL is named without its user and its password" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings(
        "clone https://host/x.git into /r and https://other/y",
        withoutCredentials(a, "clone https://ada:s3cret@host/x.git into /r and https://tok@other/y"),
    );
    try std.testing.expectEqualStrings("git@host:x.git", withoutCredentials(a, "git@host:x.git"));
}

test "an action names its payload's values, and never a secret" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const selected = sent(a, .english, .@"area.select", .{ .area = .history });
    try std.testing.expectEqualStrings("Sent area.select area=history", selected);
    try std.testing.expectEqualStrings("Sent app.log.open", sent(a, .english, .@"app.log.open", {}));
    var out: std.ArrayList(u8) = .empty;
    named(a, .english, &out, null, struct { username: []const u8, password: ?uim.Secret }{
        .username = "ada",
        .password = .{ .text = "hunter2" },
    });
    try std.testing.expectEqualStrings(" username=ada", out.items);
}

test "a step names its request's values, and never a secret" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const commit = stepEnded(a, .english, .@"Op.Commit", .@"Git.Commit", .{
        .summary = "Fix",
        .description = "the\nbug",
        .amend = true,
        .allowEmpty = false,
        .options = &.{},
    }, null);
    try std.testing.expectEqualStrings("Git.Commit summary=Fix description=the bug amend: done", commit);
    const answered = stepEnded(a, .english, .@"Op.Push", .@"Git.Answer", .{ .secret = .{ .text = "hunter2" } }, .{
        .name = .@"Remote.Failed",
        .cause = "denied",
    });
    try std.testing.expectEqualStrings("Git.Answer: failed: Remote.Failed: denied", answered);
}
