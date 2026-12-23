//! The entries of git's index as `git ls-files -z` prints them with `--stage`, `--unmerged` or
//! `--resolve-undo`: `<mode> <object> <stage>\t<path>`, each ended by a NUL; and the modes of
//! git's index and trees (docs/architecture-executors.md).

const std = @import("std");

/// The mode of an entry of git's index or of a tree, as git writes it.
pub const Mode = enum {
    /// `100644`, and any mode not named below.
    file,
    /// `100755`.
    executable,
    /// `120000`: a symbolic link.
    link,
    /// `160000`: a gitlink, the commit of a submodule.
    submodule,

    /// The mode git writes as `text`.
    pub fn of(text: []const u8) Mode {
        const named = [_]struct { []const u8, Mode }{
            .{ "100755", .executable },
            .{ "120000", .link },
            .{ "160000", .submodule },
        };
        for (named) |pair| if (std.mem.eql(u8, text, pair[0])) return pair[1];
        return .file;
    }
};

/// An entry of the index: a stage of a file.
pub const Entry = struct {
    mode: Mode,
    object: []const u8,
    /// 0 for a file merged; of a conflicted file 1 the base, 2 the head side (git's ours), 3 the
    /// incoming side (git's theirs).
    stage: u2,
    /// The whole path, whatever it holds: a NUL alone ends it.
    path: []const u8,
};

/// The entries of `text`, as `git ls-files -z` prints them, in its order: git lists the stages of
/// a path one after the other.
pub fn iterate(text: []const u8) Iterator {
    return .{ .entries = std.mem.splitScalar(u8, text, 0) };
}

pub const Iterator = struct {
    entries: std.mem.SplitIterator(u8, .scalar),

    /// The next entry: its mode, its object and its stage, each before a space but the last,
    /// which a tab ends, then its path. One that is not so is left out.
    pub fn next(it: *Iterator) ?Entry {
        while (it.entries.next()) |entry| {
            const tab = std.mem.findScalar(u8, entry, '\t') orelse continue;
            const path = entry[tab + 1 ..];
            if (path.len == 0) continue;
            var fields = std.mem.splitScalar(u8, entry[0..tab], ' ');
            const mode = fields.first();
            const object = fields.next() orelse continue;
            const stage = fields.next() orelse continue;
            if (fields.next() != null or object.len == 0 or stage.len != 1) continue;
            return .{
                .mode = .of(mode),
                .object = object,
                .stage = switch (stage[0]) {
                    '0'...'3' => |digit| @intCast(digit - '0'),
                    else => continue,
                },
                .path = path,
            };
        }
        return null;
    }
};

const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

test "an entry of the index is its mode, its object, its stage and its whole path; one not so is left out" {
    const object = "0123456789012345678901234567890123456789";
    var entries = iterate("160000 " ++ object ++ " 2\tlibs/a\tb\x00\tno mode\x00" ++
        "100644 " ++ object ++ "\tno stage\x00100644 " ++ object ++ " 4\tno such stage\x00" ++
        "100755 " ++ object ++ " 0\tstaged\nline\x00120000 " ++ object ++ " 3\tlink\x00" ++
        "100644 " ++ object ++ " 1\t\x00");
    const first = entries.next().?;
    try expectEqual(.submodule, first.mode);
    try expectEqualStrings(object, first.object);
    try expectEqual(2, first.stage);
    try expectEqualStrings("libs/a\tb", first.path);
    const staged = entries.next().?;
    try expectEqual(.executable, staged.mode);
    try expectEqual(0, staged.stage);
    try expectEqualStrings("staged\nline", staged.path);
    const last = entries.next().?;
    try expectEqual(.link, last.mode);
    try expectEqual(3, last.stage);
    try expectEqualStrings("link", last.path);
    try expect(entries.next() == null);
    var none = iterate("");
    try expect(none.next() == null);
}

test "a mode is a file's but for those of an executable, a link and a submodule" {
    try expectEqual(.file, Mode.of("100644"));
    try expectEqual(.file, Mode.of("100664"));
    try expectEqual(.executable, Mode.of("100755"));
    try expectEqual(.link, Mode.of("120000"));
    try expectEqual(.submodule, Mode.of("160000"));
}
