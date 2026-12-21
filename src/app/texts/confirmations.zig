//! What a dialog that asks before it acts says, and the boxes and choices
//! beside its words. Their words in each language are in `src/words/en/confirmations.zig`.

const std = @import("std");
const builtin = @import("builtin");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../../app.zig");
const t = core.t;
const must = uim.must;
const words = @import("gitdesk_machine").words;
const say = words.say;
const plain = words.plain;
const count = words.count;
const Language = t.Language;
const helpers = @import("words.zig");
const listed = helpers.listed;
const operationWords = helpers.operationWords;
const abortOf = helpers.abortOf;
const expectTitleCase = helpers.expectTitleCase;

/// What a dialog asks before it acts, with the values its words name.
pub const Asked = union(enum) {
    /// The changes of a file; null for a file not named.
    discardFile: ?[]const u8,
    /// The changes of several files selected together: how many.
    discardFiles: usize,
    /// Changed lines of a file: how many.
    discardLines: struct { path: []const u8, lines: usize },
    /// A hunk of a file, by the line of the new file it starts at.
    discardHunk: struct { path: []const u8, line: u32 },
    /// Every change of the repository `name`, of `files` changed files.
    discardAll: struct { name: []const u8, files: usize },
    /// A stash: the current branch's by the branch, another by its message
    /// (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
    discardStash: union(enum) { branch: []const u8, message: []const u8 },
    /// The branch whose stash a new one overwrites.
    overwriteStash: []const u8,
    /// A commit, by its name (`commitName`).
    checkoutCommit: []const u8,
    /// The branch that is force pushed.
    forcePush: []const u8,
    /// The summary of the last commit, if it is known.
    undoCommit: ?[]const u8,
    /// The worktree, by its path.
    removeWorktree: []const u8,
    /// The submodule, by its path in the working tree.
    removeSubmodule: []const u8,
    /// The remote, by its name, and the local branches that track it.
    removeRemote: struct { remote: []const u8, trackedBy: []const []const u8 },
    /// A commit of `files` included files to `branch`, some of which the filter hides.
    commitHidden: struct { files: usize, branch: []const u8 },
    /// A commit that takes files over 100 MiB that Git LFS doesn't store: how many, which the
    /// dialog lists.
    commitLarge: usize,
    /// The branch that is reset, and the commit it is reset to, by its name.
    resetToCommit: struct { branch: []const u8, commit: []const u8 },
    /// The branch that is reset to the commit of an entry of the reflog, null for a detached HEAD,
    /// and that commit, by its name.
    resetToEntry: struct { branch: ?[]const u8, commit: []const u8 },
    /// The tags of a commit that are deleted.
    deleteTag: []const []const u8,
    /// The published branch that is rewritten, and what rewrites it: a rebase, onto the base if
    /// one is picked, a reorder or a squash.
    rebaseForcePush: struct { branch: []const u8, base: ?[]const u8, rewrite: t.StashFor },
    /// The branch whose pushed last commit is amended.
    amendForcePush: []const u8,
    /// The branch whose push or publish the remote rejected, and whether it has an upstream: one
    /// without was being published.
    pushRejected: struct { branch: []const u8, published: bool },
    /// The operation that is aborted; null if none waits.
    abort: ?t.Operation,
    /// The repository GitDesk forgets, by its name and its path.
    removeRepository: struct { name: []const u8, path: []const u8 },
    /// The repository that couldn't be opened, as its folder is gone or holds no repository, by its
    /// name and its path (docs/adr/index.md#0223).
    removeMissingRepository: struct { name: []const u8, path: []const u8 },
    /// The branch that is deleted.
    deleteBranch: []const u8,
    /// The branch with changes that is switched from.
    switchBranch: []const u8,
    /// The branch whose changes are stashed before it is rewritten or pulled, what does it, and the
    /// changes in the way of a pull's merge.
    stashBeforeRebase: struct {
        branch: []const u8,
        stashFor: t.StashFor,
        inTheWay: []const []const u8 = &.{},
    },
    /// The SSH host seen for the first time, with its key's type and fingerprint.
    trustHost: t.HostPrompt,
};

/// A choice of the dialog that switches from the branch `current` to
/// `target` with changes.
pub fn leaveOrBring(
    a: Allocator,
    language: Language,
    choice: t.LeaveOrBring,
    current: []const u8,
    target: []const u8,
) []const u8 {
    return switch (choice) {
        .leave => say(a, language, .leave_changes_on, .{ .branch = current }),
        .bring => say(a, language, .bring_changes_to, .{ .branch = target }),
    };
}

/// The box of the dialog that removes a repository, which also moves its folder to the trash of
/// the operating system `os`: the Recycle Bin on Windows, the Trash on any other, as GitHub
/// Desktop's `TrashNameLabel` (ADR 0256).
pub fn moveToTrash(language: Language, os: std.Target.Os.Tag) []const u8 {
    return if (os == .windows) plain(language, .move_to_recycle_bin) else plain(language, .move_to_trash);
}

/// That box on the platform the core is built for.
pub fn moveToTrashHere(language: Language) []const u8 {
    return moveToTrash(language, builtin.target.os.tag);
}

/// A confirmation whose title is its primary button.
fn titled(title: []const u8, message: []const u8, destructive: bool) t.Confirmation {
    return .{ .title = title, .message = message, .primary = title, .destructive = destructive };
}

/// What a dialog that asks before it acts says, and how its primary button looks.
pub fn confirmation(a: Allocator, language: Language, asked: Asked) t.Confirmation {
    const in = language;
    return switch (asked) {
        .discardFile => |path| titled(plain(in, .discard_changes), if (path) |file|
            say(a, in, .discard_file_message, .{ .path = file })
        else
            plain(in, .discard_these_message), true),
        .discardFiles => |files| titled(
            plain(in, .discard_changes),
            say(a, in, .discard_files_message, .{ .count = count(files) }),
            true,
        ),
        .discardLines => |lines| titled(
            plain(in, .discard_changes),
            say(a, in, .discard_lines_message, .{ .count = count(lines.lines), .path = lines.path }),
            true,
        ),
        .discardHunk => |lines| titled(
            plain(in, .discard_changes),
            say(a, in, .discard_hunk_message, .{ .line = lines.line, .path = lines.path }),
            true,
        ),
        .discardAll => |all| titled(
            plain(in, .discard_all_changes),
            say(a, in, .discard_all_message, .{ .count = count(all.files), .name = all.name }),
            true,
        ),
        .discardStash => |stash| .{
            .title = plain(in, .discard_stash),
            .message = switch (stash) {
                .branch => |branch| say(a, in, .discard_branch_stash_message, .{ .branch = branch }),
                .message => |message| say(a, in, .discard_named_stash_message, .{ .message = message }),
            },
            .primary = plain(in, .discard),
            .destructive = true,
        },
        // As GitHub Desktop's `overwrite-stashed-changes-dialog.tsx`, with the branch named (ADR 0247).
        .overwriteStash => |branch| .{
            .title = plain(in, .overwrite_stash),
            .message = say(a, in, .overwrite_stash_message, .{ .branch = branch }),
            .primary = plain(in, .overwrite),
            .destructive = true,
        },
        .checkoutCommit => |commit| titled(
            plain(in, .check_out_commit),
            say(a, in, .check_out_commit_message, .{ .commit = commit }),
            false,
        ),
        // GitHub Desktop's title, a whole question (`confirm-force-push.tsx`); the button says what
        // it does.
        .forcePush => |branch| .{
            .title = plain(in, .force_push_question),
            .message = say(a, in, .force_push_message, .{ .branch = branch }),
            .primary = plain(in, .force_push),
            .destructive = true,
        },
        .undoCommit => |summary| .{
            .title = plain(in, .undo_commit),
            .message = if (summary) |said|
                say(a, in, .undo_commit_message, .{ .summary = said })
            else
                plain(in, .undo_last_commit_message),
            .primary = plain(in, .undo),
            .destructive = false,
        },
        .removeWorktree => |path| .{
            .title = plain(in, .remove_worktree),
            .message = say(a, in, .remove_worktree_message, .{ .path = path }),
            .primary = plain(in, .remove),
            .destructive = true,
        },
        // git takes it out of the working tree, the index and .gitmodules; its repository stays in
        // .git/modules.
        .removeSubmodule => |path| .{
            .title = plain(in, .remove_submodule),
            .message = say(a, in, .remove_submodule_message, .{ .path = path }),
            .primary = plain(in, .remove),
            .destructive = true,
        },
        // git deletes what it knows of the remote's branches, and the upstreams on it.
        .removeRemote => |remote| .{
            .title = plain(in, .remove_remote),
            .message = if (remote.trackedBy.len == 0)
                say(a, in, .remove_remote_message, .{ .remote = remote.remote })
            else
                say(a, in, .remove_tracked_remote_message, .{
                    .count = count(remote.trackedBy.len),
                    .remote = remote.remote,
                    .branches = listed(a, in, remote.trackedBy),
                }),
            .primary = plain(in, .remove),
            .destructive = true,
        },
        .commitHidden => |commit| .{
            .title = plain(in, .commit_hidden_changes),
            .message = say(a, in, .commit_hidden_message, .{ .count = count(commit.files), .branch = commit.branch }),
            .primary = plain(in, .commit_hidden_button),
            .destructive = false,
        },
        // GitHub Desktop's `OversizedFiles`, which names no host here (docs/decisions.md).
        .commitLarge => |files| .{
            .title = plain(in, .large_files),
            .message = say(a, in, .large_files_message, .{ .count = count(files) }),
            .primary = plain(in, .large_files_button),
            .destructive = true,
        },
        .resetToCommit => |reset| .{
            .title = plain(in, .reset_to_commit),
            .message = say(a, in, .reset_to_commit_message, .{ .branch = reset.branch, .commit = reset.commit }),
            .primary = plain(in, .reset),
            .destructive = true,
        },
        // Tower's Reset of an entry keeps the changes of the working tree; the commits the branch
        // leaves stay in the reflog (docs/decisions.md).
        .resetToEntry => |reset| .{
            .title = plain(in, .reset_to_entry),
            .message = say(a, in, .reset_to_entry_message, .{
                .branch = reset.branch orelse "HEAD",
                .commit = reset.commit,
            }),
            .primary = plain(in, .reset),
            .destructive = true,
        },
        .deleteTag => |tags| .{
            // A commit whose tags are not named is titled as one tag is.
            .title = say(a, in, .delete_tags_title, .{ .count = count(@max(tags.len, 1)) }),
            .message = if (tags.len == 0)
                plain(in, .delete_these_tags_message)
            else
                say(a, in, .delete_tags_message, .{ .count = count(tags.len), .tags = listed(a, in, tags) }),
            .primary = plain(in, .delete),
            .destructive = true,
        },
        // GitHub Desktop's title and button on macOS, by the operation (`warn-force-push-dialog.tsx`).
        .rebaseForcePush => |rebase| switch (rebase.rewrite) {
            .rebase, .rebaseOntoCompared => .{
                .title = plain(in, .rebase_force_push),
                .message = if (rebase.base) |base|
                    say(a, in, .rebase_onto_force_push_message, .{ .branch = rebase.branch, .base = base })
                else
                    say(a, in, .rebase_force_push_message, .{ .branch = rebase.branch }),
                .primary = plain(in, .begin_rebase),
                .destructive = false,
            },
            .reorder => forcePush(a, in, .reorder, rebase.branch),
            .squash => forcePush(a, in, .squash, rebase.branch),
            .editMessage => forcePush(a, in, .edit, rebase.branch),
            .autosquash => forcePush(a, in, .autosquash, rebase.branch),
            // As a rebase's, of the line of branches it rewrites (ADR 0299).
            .restack => forcePush(a, in, .restack, rebase.branch),
            // The warning is of a rewrite of the branch alone.
            .pull, .pullMerge, .revert, .cherryPick, .stash, .checkout => unreachable,
        },
        .amendForcePush => |branch| forcePush(a, in, .amend, branch),
        // A rejected publish: the remote kept a branch of the name, which a fetch brings as the
        // remote's branch, not as the upstream of this one
        // (docs/adr/index.md#0109).
        .pushRejected => |rejected| .{
            .title = plain(in, .newer_commits_on_remote),
            .message = if (rejected.published)
                say(a, in, .push_rejected_message, .{ .branch = rejected.branch })
            else
                say(a, in, .publish_rejected_message, .{ .branch = rejected.branch }),
            .primary = plain(in, .fetch),
            .destructive = false,
        },
        .abort => |operation| abort(a, in, operation),
        .removeRepository => |repository| .{
            .title = plain(in, .remove_repository),
            .message = say(a, in, .remove_repository_message, .{ .name = repository.name, .path = repository.path }),
            .primary = plain(in, .remove),
            .destructive = true,
        },
        // Nothing on the disk goes: the folder is not there, or holds no repository.
        .removeMissingRepository => |repository| .{
            .title = plain(in, .repository_not_found),
            .message = say(a, in, .remove_missing_message, .{ .name = repository.name, .path = repository.path }),
            .primary = plain(in, .remove),
            .destructive = false,
        },
        .deleteBranch => |branch| .{
            .title = plain(in, .delete_branch),
            .message = say(a, in, .delete_branch_message, .{ .branch = branch }),
            .primary = plain(in, .delete),
            .destructive = true,
        },
        .switchBranch => |branch| titled(
            plain(in, .switch_branch),
            say(a, in, .switch_branch_message, .{ .branch = branch }),
            false,
        ),
        // Worded by what was asked (docs/adr/index.md#0210).
        .stashBeforeRebase => |rewrite| stashBeforeRebase(a, in, rewrite.branch, rewrite.stashFor, rewrite.inTheWay),
        // ssh's question, in GitHub Desktop's words of it (`add-ssh-host.tsx`), with the key's type
        // and fingerprint as ssh prints them (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md).
        .trustHost => |host| .{
            .title = say(a, in, .trust_host, .{ .host = host.host }),
            .message = say(a, in, .trust_host_message, .{
                .host = host.host,
                .key_type = host.keyType,
                .fingerprint = host.fingerprint,
            }),
            .primary = plain(in, .trust),
            .destructive = false,
        },
    };
}

/// The warning that a rewrite of the published `branch`, `rewrite`, will require a force push: its
/// texts `<rewrite>_force_push`, `<rewrite>_force_push_message` and `begin_<rewrite>`.
fn forcePush(
    a: Allocator,
    language: Language,
    comptime rewrite: enum { reorder, squash, edit, autosquash, restack, amend },
    branch: []const u8,
) t.Confirmation {
    const name = @tagName(rewrite);
    return .{
        .title = plain(language, comptime @field(words.PlainId, name ++ "_force_push")),
        .message = say(a, language, comptime @field(words.Id, name ++ "_force_push_message"), .{ .branch = branch }),
        .primary = plain(language, comptime @field(words.PlainId, "begin_" ++ name)),
        .destructive = false,
    };
}

/// The confirmation that stashes the changes of `branch` before what `stash_for` names rewrites it.
fn stashBeforeRebase(
    a: Allocator,
    language: Language,
    branch: []const u8,
    stash_for: t.StashFor,
    in_the_way: []const []const u8,
) t.Confirmation {
    const in = language;
    const title, const what = switch (stash_for) {
        .rebase, .rebaseOntoCompared => .{ plain(in, .stash_and_rebase), plain(in, .what_rebase) },
        .reorder => .{ plain(in, .stash_and_reorder), plain(in, .what_reorder) },
        .squash => .{ plain(in, .stash_and_squash), plain(in, .what_squash) },
        .editMessage => .{ plain(in, .stash_and_edit_message), plain(in, .what_edit) },
        .autosquash => .{ plain(in, .stash_and_autosquash), plain(in, .what_autosquash) },
        .restack => .{ plain(in, .stash_and_restack), plain(in, .what_restack) },
        .pull, .pullMerge => .{ plain(in, .stash_and_pull), plain(in, .what_pull) },
        .revert => .{ plain(in, .stash_and_revert), plain(in, .what_revert) },
        .cherryPick => .{ plain(in, .stash_and_cherry_pick), plain(in, .what_cherry_pick) },
        // The dialog asks before a rewrite, a pull, a revert or a cherry-pick alone; a stash of its own or before
        // a switch asks nothing there (ADR 0247).
        .stash, .checkout => unreachable,
    };
    // A pull that fetched says why it merged nothing, and a revert or a cherry-pick git refused why it did
    // nothing, as GitHub Desktop names the files that would be overwritten (`local-changes-overwritten-dialog.tsx`).
    const refused = stash_for == .pullMerge or stash_for == .revert or stash_for == .cherryPick;
    return titled(title, if (refused and in_the_way.len != 0) say(a, in, .stash_before_refused_message, .{
        .what = what,
        .files = filesNamed(a, in, in_the_way),
        .branch = branch,
    }) else say(a, in, .stash_before_message, .{ .branch = branch, .what = what }), false);
}

/// The files `paths` in a sentence: each, up to three, else the first two and how many more.
fn filesNamed(a: Allocator, language: Language, paths: []const []const u8) []const u8 {
    if (paths.len <= 3) return listed(a, language, paths);
    return say(a, language, .files_and_others, .{
        .first = paths[0],
        .second = paths[1],
        .count = count(paths.len - 2),
    });
}

/// What git refused over changes of the working tree in its way: the merge of a pull, a revert or
/// a cherry-pick.
pub const Refused = enum { merge, revert, cherryPick };

/// Why a pull merged nothing, or a revert or a cherry-pick did nothing, as the cause of its failure:
/// the changes in the way of what git refused, `paths`, in a sentence the error dialog shows as its
/// message.
pub fn inTheWay(a: Allocator, language: Language, refused: Refused, paths: []const []const u8) []const u8 {
    const what = switch (refused) {
        .merge => plain(language, .what_merge),
        .revert => plain(language, .what_revert),
        .cherryPick => plain(language, .what_cherry_pick),
    };
    return say(a, language, .in_the_way, .{ .what = what, .files = filesNamed(a, language, paths) });
}

/// Why a commit failed before it changed anything, as the cause of `Commit.LargeFiles`, whose
/// question no error dialog shows: `paths`, over 100 MiB, which Git LFS doesn't store.
pub fn largeFiles(a: Allocator, language: Language, paths: []const []const u8) []const u8 {
    return say(a, language, .large_files_cause, .{
        .count = count(paths.len),
        .files = filesNamed(a, language, paths),
    });
}

/// The dialog that confirms aborting `operation`. The conflicts a command left that is over have
/// nothing to abort, as where nothing waits: the dialog says so where an outside change left them
/// while it is open
/// (docs/adr/0248-the-conflicts-a-stash-pop-left-are-resolved-and-not-aborted.md).
fn abort(a: Allocator, language: Language, operation: ?t.Operation) t.Confirmation {
    const nothing = titled(plain(language, .abort), plain(language, .nothing_to_abort), true);
    const waiting = operation orelse return nothing;
    const title = abortOf(a, language, waiting) orelse return nothing;
    const named = operationWords(language, waiting).?;
    // Patches are applied one by one: the sentence names when.
    return titled(
        title,
        if (waiting == .am)
            plain(language, .abort_patches_message)
        else
            say(a, language, .abort_message, .{ .operation = named.object }),
        true,
    );
}

test "a confirmation's title and button are in title case, but a title that is a whole question" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var asked: std.ArrayList(Asked) = .empty;
    const each = [_]Asked{
        .{ .discardFile = "a.txt" },
        .{ .discardFiles = 3 },
        .{ .discardLines = .{ .path = "a.txt", .lines = 2 } },
        .{ .discardHunk = .{ .path = "a.txt", .line = 3 } },
        .{ .discardAll = .{ .name = "demo", .files = 2 } },
        .{ .discardStash = .{ .branch = "main" } },
        .{ .discardStash = .{ .message = "Draft the menu" } },
        .{ .overwriteStash = "main" },
        .{ .checkoutCommit = "a1" },
        .{ .forcePush = "main" },
        .{ .undoCommit = "Fix it" },
        .{ .removeWorktree = "/r/review" },
        .{ .removeSubmodule = "libs/core" },
        .{ .removeRemote = .{ .remote = "fork", .trackedBy = &.{} } },
        .{ .removeRemote = .{ .remote = "fork", .trackedBy = &.{ "main", "topic" } } },
        .{ .commitHidden = .{ .files = 2, .branch = "main" } },
        .{ .commitLarge = 1 },
        .{ .commitLarge = 2 },
        .{ .resetToCommit = .{ .branch = "main", .commit = "a1" } },
        .{ .resetToEntry = .{ .branch = "main", .commit = "a1" } },
        .{ .resetToEntry = .{ .branch = null, .commit = "a1" } },
        .{ .deleteTag = &.{"v1"} },
        .{ .deleteTag = &.{ "v1", "v2" } },
        .{ .amendForcePush = "main" },
        .{ .pushRejected = .{ .branch = "main", .published = true } },
        .{ .abort = null },
        .{ .removeRepository = .{ .name = "demo", .path = "/r/demo" } },
        .{ .removeMissingRepository = .{ .name = "demo", .path = "/r/demo" } },
        .{ .deleteBranch = "main" },
        .{ .switchBranch = "main" },
        .{ .trustHost = .{ .host = "example.com", .keyType = "ED25519", .fingerprint = "SHA256:x" } },
    };
    try asked.appendSlice(a, &each);
    for (std.enums.values(t.Operation)) |operation| try asked.append(a, .{ .abort = operation });
    for (std.enums.values(t.StashFor)) |stash_for| switch (stash_for) {
        .stash, .checkout => {},
        else => try asked.append(a, .{ .stashBeforeRebase = .{ .branch = "main", .stashFor = stash_for } }),
    };
    // Each rewrite that warns of a force push, of the branch alone.
    for (std.enums.values(t.StashFor)) |rewrite| switch (rewrite) {
        .pull, .pullMerge, .revert, .cherryPick, .stash, .checkout => {},
        else => try asked.append(a, .{ .rebaseForcePush = .{ .branch = "main", .base = null, .rewrite = rewrite } }),
    };
    const en: Language = .english;
    for (asked.items) |one| {
        const said = confirmation(a, en, one);
        if (!std.mem.endsWith(u8, said.title, "?")) try expectTitleCase(en, said.title);
        try expectTitleCase(en, said.primary);
    }
}
