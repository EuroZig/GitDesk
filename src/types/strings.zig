//! Texts compared by their bytes: the paths, names and hashes the types hold, as the machine's
//! conditions, the app core and the executors compare them.

const std = @import("std");

/// Whether `a` and `b` are the same text.
pub fn eql(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}

/// Whether `list` holds `item`.
pub fn contains(list: []const []const u8, item: []const u8) bool {
    for (list) |other| if (eql(other, item)) return true;
    return false;
}
