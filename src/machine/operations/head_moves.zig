//! The operations that can move HEAD, and what each reads again after its status where the window
//! read it before: the history it lists and the search of it, HEAD's reflog, every ref, the tree of
//! the area Files with its file selected, the authors with the commits of the one selected by
//! week, and the files of the stash selected where it went and another is selected. The app core
//! asks for each read in its order after the status (`readAfter`, src/app/steps.zig). The lists of
//! effects that operations of more than one area share are named here.

const uim = @import("uim");
const Name = uim.def.Name;

/// What a call of an operation that can move HEAD may read again after its status.
const reads: []const Name = &.{
    .@"Git.Log",             .@"Git.Reflog", .@"Git.Refs",    .@"Git.Files",
    .@"Git.FileContent",     .@"Git.Blame",  .@"Git.Authors", .@"Git.AuthorWeeks",
    .@"Git.StashEntryFiles",
};

/// The effects of an operation that can move HEAD: `own`, then each of `reads` it doesn't list.
pub fn effects(comptime own: []const Name) []const Name {
    comptime {
        @setEvalBranchQuota(10_000);
        var out: []const Name = own;
        for (reads) |read| {
            if (!lists(out, read)) out = out ++ &[_]Name{read};
        }
        return out;
    }
}

/// The effects of a call that stashes the changes, runs `command`, and restores them.
pub fn stashed(comptime command: Name) []const Name {
    return effects(&.{ .@"Git.StashPush", command, .@"Git.StashPop", .@"Git.Status", .@"Git.Diff", .@"Git.Compare" });
}

/// The effects of a commit of the changes included that asks before it takes files over 100 MiB,
/// an amend's and a fixup's.
pub const commit = effects(&.{
    .@"Git.LargeFiles",
    .@"Git.ResetIndex",
    .@"Git.Add",
    .@"Git.Apply",
    .@"Git.Commit",
    .@"Git.Status",
    .@"Git.Compare",
});

fn lists(comptime names: []const Name, comptime name: Name) bool {
    for (names) |listed| if (listed == name) return true;
    return false;
}
