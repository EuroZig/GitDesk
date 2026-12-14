//! The words of the area Files in English: how many files its tree has, and the bar over the tree of
//! a commit's files (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).

const Plural = @import("../plural.zig").Plural;

/// How many files a tree has.
file_count: Plural,
/// What the bar over the tree of a commit's files says: the commit by its short sha, and its summary
/// where it is known.
files_of_commit: []const u8,
files_of_named_commit: []const u8,

pub const en: @This() = .{
    .file_count = .{ .one = "{[count]d} file", .other = "{[count]d} files" },
    .files_of_commit = "Files of {[sha]s}",
    .files_of_named_commit = "Files of {[sha]s} {[summary]s}",
};
