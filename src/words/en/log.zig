//! The words of the app's log in English: what an entry says of an action, of a call that starts and
//! ends, and of a step of it, and the name of the file the log is exported to
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md). An action, an operation, an
//! effect and an error are named by their names in the machine, which no language translates.

const Plural = @import("../plural.zig").Plural;

/// An action the runtime took, named before the values of its payload.
log_sent: []const u8,
/// A call that started, of a task or not, that ended well, that was cancelled, and that failed
/// with an error, with what caused it or not.
log_started: []const u8,
log_started_by: []const u8,
log_done: []const u8,
log_cancelled: []const u8,
log_failed: []const u8,
log_failed_with: []const u8,
/// What follows a step of a call, its effect and its request: that it ended well, or failed with
/// an error, with what caused it or not.
log_step_done: []const u8,
log_step_failed: []const u8,
log_step_failed_with: []const u8,
/// The values of a list beyond those a request names, by their count, and a list by its count of
/// items.
log_more: []const u8,
log_items: Plural,

/// The name of the file Export Log… proposes, by the day it is exported.
log_file_name: []const u8,

pub const en: @This() = .{
    .log_sent = "Sent {[action]s}",
    .log_started = "{[op]s} started",
    .log_started_by = "{[op]s} started by {[task]s}",
    .log_done = "{[op]s} done",
    .log_cancelled = "{[op]s} cancelled",
    .log_failed = "{[op]s} failed: {[name]s}",
    .log_failed_with = "{[op]s} failed: {[name]s}: {[cause]s}",
    .log_step_done = ": done",
    .log_step_failed = ": failed: {[name]s}",
    .log_step_failed_with = ": failed: {[name]s}: {[cause]s}",
    .log_more = " and {[count]d} more",
    .log_items = .{ .one = "{[count]d} item", .other = "{[count]d} items" },

    .log_file_name = "GitDesk Log {[day]s}.txt",
};
