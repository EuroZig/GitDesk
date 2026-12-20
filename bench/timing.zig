//! The timing the benches share: a call timed over many calls, each in an arena of its own.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;

/// Nanoseconds per call of `call(arena, context)`, over `calls` calls, each in an arena of its own
/// as an event's, after two that let the arena grow to what a call takes.
pub fn timeCalls(io: Io, gpa: Allocator, calls: usize, context: anytype, comptime call: anytype) f64 {
    var arena: std.heap.ArenaAllocator = .init(gpa);
    defer arena.deinit();
    for (0..2) |_| {
        std.mem.doNotOptimizeAway(call(arena.allocator(), context));
        _ = arena.reset(.retain_capacity);
    }
    var ns: i96 = 0;
    for (0..calls) |_| {
        const began = Io.Timestamp.now(io, .awake);
        std.mem.doNotOptimizeAway(call(arena.allocator(), context));
        ns += began.durationTo(Io.Timestamp.now(io, .awake)).nanoseconds;
        _ = arena.reset(.retain_capacity);
    }
    return @as(f64, @floatFromInt(ns)) / @as(f64, @floatFromInt(calls));
}
