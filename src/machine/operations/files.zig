//! The operations of the area Files: its tree read, a file of it read with the commit that last
//! changed each of its lines, and that blame hidden and shown again (docs/decisions.md).

const uim = @import("uim");
const t = @import("../../types.zig");
const kept = @import("../kept.zig");

/// The operations of the area, those with effects keeping what `kept.Of` gives between their
/// steps.
pub const operations: []const uim.def.Operation = &.{
    // Show the area Files, its tree read again, and the file selected with it where one is, its
    // blame after it while the area shows it; what was read before shows until they arrive, but of
    // another commit. The params name the commit a commit's menu shows the files of.
    .{
        .name = .@"Op.ShowFiles",
        .then = .to(.FilesView),
        .mode = .concurrent,
        .params = t.MaybeSha,
        .request = t.FilesShown,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = &.{ .@"Git.Files", .@"Git.FileContent", .@"Git.Blame" },
    },
    // Select a file of the tree: its content, coloured by its language, then the commit that last
    // changed each of its lines while the area shows them. One the tree doesn't hold selects
    // nothing, and says nothing.
    .{
        .name = .@"Op.ShowFile",
        .then = .stay,
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .mode = .concurrent,
        .request = t.FileShown,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = &.{ .@"Git.FileContent", .@"Git.Blame" },
    },
    // Hide the commit that last changed each line of the file shown, or show it again, read of the
    // file selected; the window keeps the choice while it is open, unsaved (docs/decisions.md).
    .{
        .name = .@"Op.ShowBlame",
        .then = .stay,
        .mode = .concurrent,
        .request = t.BlameShown,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = &.{.@"Git.Blame"},
    },
};
