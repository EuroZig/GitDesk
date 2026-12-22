//! How the work of each effect runs, which the executors and the fake git both follow: what
//! becomes of it when its job is told to stop, and whether its command may ask. `src/machine.zig`
//! hands `Of` the compiled machine, so this file imports no machine.

const t = @import("../types.zig");

/// The rules of each effect, for the compiled machine `M`.
pub fn Of(comptime M: type) type {
    return struct {
        /// What becomes of the work of `effect` told to stop, by a cancel, a close or a quit
        /// (docs/adr/index.md#0200): a read and a command that talk to a remote are killed, and
        /// the others run to their end, shielded.
        pub fn stoppingOf(comptime effect: M.Effect) t.Stopping {
            return switch (effect) {
                .@"State.Read",
                .@"Git.Version",
                .@"Git.Identity",
                .@"Git.SigningKeys",
                .@"Git.Status",
                .@"Git.TopLevel",
                .@"Git.Locate",
                .@"Git.Diff",
                .@"Git.Log",
                .@"Git.Compare",
                // It writes the objects of its merge alone, each whole or not at all.
                .@"Git.MergeTree",
                .@"Git.Reflog",
                .@"Git.Refs",
                .@"Git.Files",
                .@"Git.FileContent",
                .@"Git.Blame",
                .@"Git.Authors",
                .@"Git.AuthorWeeks",
                .@"Git.RepositorySettings",
                .@"Git.Issues",
                .@"Git.IssueCommits",
                .@"Git.NamingCommits",
                .@"Git.Clone",
                .@"Git.Fetch",
                .@"Git.Push",
                // A pull kills its fetch only, and shields its merge or rebase (`remote.pull` of
                // the executors).
                .@"Git.Pull",
                // They clone and fetch as a fetch does, and git checks out a commit whole or not at
                // all; an add killed leaves no submodule staged, and a folder half cloned.
                .@"Git.SubmoduleUpdate",
                .@"Git.SubmoduleAdd",
                // The library writes each change of its refs in one transaction, which a kill
                // leaves whole.
                .@"Git.SyncIssues",
                // The answer the command of a fetch, a pull, a push or a clone goes on with.
                .@"Git.Answer",
                // The tools are read; a diff tool is started beside GitDesk, after a read; a merge
                // tool is waited for, and git, ended, has the file as it was (`tools.zig` of the
                // executors).
                .@"Git.CompareTools",
                .@"Git.DiffTool",
                .@"Git.MergeTool",
                => .killed,
                else => .shielded,
            };
        }

        /// Whether the command of `effect` with `request`, one that talks to a remote, may ask: a
        /// deletion of a branch only where it deletes it on its remote, and each where the request
        /// says its call can. Any other gets no helper, and git asks nothing.
        pub fn mayAsk(comptime effect: M.Effect, request: M.RequestOf(effect)) bool {
            return switch (effect) {
                .@"Git.BranchDelete" => request.deleteRemote and request.mayAsk,
                else => request.mayAsk,
            };
        }
    };
}
