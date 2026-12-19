//! The operations of the area Authors: the authors of every branch read, one of them selected with
//! their commits by week, and the list narrowed by a search (docs/decisions.md).

const uim = @import("uim");
const t = @import("../../types.zig");
const kept = @import("../kept.zig");

/// The operations of the area, those with effects keeping what `kept.Of` gives between their
/// steps.
pub const operations: []const uim.def.Operation = &.{
    // Show the area Authors, its authors read again, and the commits of the author selected by week
    // with them; what was read before shows until they arrive. A person an issue's text mentions,
    // or a person of the graph of the issues, is the author selected; one neither names shows
    // nothing, and says nothing.
    .{
        .name = .@"Op.ShowAuthors",
        .then = .to(.AuthorsView),
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .mode = .concurrent,
        .request = t.AuthorsShown,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = &.{ .@"Git.Authors", .@"Git.AuthorWeeks" },
    },
    // Select an author of the list: their commits by week are read, where they wrote any. One the
    // area lists none of selects nothing, and says nothing.
    .{
        .name = .@"Op.SelectAuthor",
        .then = .stay,
        .errors = &.{.{ .name = .@"Input.Invalid", .do = .stay, .quiet = true }},
        .mode = .concurrent,
        .request = t.AuthorsShown,
        .keeps_of = kept.Of,
        .subject = true,
        .reads = true,
        .effects = &.{.@"Git.AuthorWeeks"},
    },
    // Set the search text of the list, which narrows it to the authors whose name or address holds
    // it.
    .{
        .name = .@"Op.FilterAuthors",
        .then = .stay,
        .mode = .concurrent,
    },
};
