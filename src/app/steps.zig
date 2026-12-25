//! The order of the steps of each operation: the effect a call asks for
//! first, and the one that follows each as it ended (`succeeded`) or failed
//! (`stepFailed`) (docs/adr/index.md#0060). The commands each operation runs
//! are the command table's (steps/commands.zig), and what the model takes
//! from each step, and from a call that is done, the folds'
//! (steps/folds.zig).
//!
//! Most operations run their commands in order and end with `Git.Status`,
//! the status they leave behind. A command that fails does not end the call
//! at once: the status it left is read, and then the operation fails with the
//! command's error, as `Git.MergeConflict` where the status has conflicts, or a
//! patch that is not applied, and the operation can stop at them. What a command does is read from
//! `call.request`, which `prepare` made once, and from what the call found on
//! the way, which it keeps in `call.kept` (`Kept`), never from a model that
//! changed while it ran. The steps that read the model read what it holds when they run, because
//! that is what they are for:
//! - the first step checks the call against the model as it is once its turn comes, which may
//!   be after other calls changed it (`refusal`, ADR 0079), and keeps in `call.kept` what the
//!   call needs of it (`started`): the repository a removal leaves open, the working trees a
//!   window opens, the tags that wait for a push, the branches pinned;
//! - every step asks whether the window still shows the working tree the call was made for
//!   (`Window.dropped`): a call made for another reads nothing more for the window;
//! - the status names the tags that wait, the branches pinned and the branches the window has
//!   counted, so it says which tags and pins are gone and counts no branch again (`status`);
//! - the reads after the status read again what the window shows then: the diff, as the selection
//!   asks for it (`shownAgain`, docs/adr/index.md#0082), the comparison asked for
//!   (`comparedAgain`, ADR 0149), the first page of the branch the history shows
//!   (`branchAgain`, ADR 0215), the search of the history listed from its newest commit
//!   (`searchAgain`), the reflog where the window read it (`reflogAgain`), every ref where the
//!   window read them and the sidebar shows them (`refsAgain`), the files of the stash selected
//!   where the selected one went and the area was shown (`stashAgain`), HEAD's tree, of the
//!   area Files with its file selected and the window's files of HEAD, where HEAD moved from the
//!   commit it read (`treeAgain` of files.zig), the authors where the window read them with the
//!   commits of the one selected by week (`authorsAgain`) and, last,
//!   the issues (`issuesAgain`,
//!   docs/adr/0286-issues-are-an-area-of-the-window.md). A call that only reads the repository
//!   runs beside one that changes it, and what it read may be a state between two commands of
//!   that one;
//! - a failure is worded with the names the model holds: the remote of the branch shown and the
//!   editor or terminal the settings name (`shownRemote`, `programName`).

const std = @import("std");
const uim = @import("uim");
const gitdesk = @import("gitdesk_machine");
const core = @import("../app.zig");
const forms = @import("forms.zig");
const check = @import("check.zig");
const texts = @import("texts.zig");
const plain = gitdesk.words.plain;
const refusals = gitdesk.refusals;
const dialogs = @import("dialogs.zig");
const commands = @import("steps/commands.zig");
const folds = @import("steps/folds.zig");
const arrival = @import("arrival.zig");
const command = commands.command;
const canAsk = commands.canAsk;
/// The model of the window a call was made in, or of no window (`core.Window`).
const Window = core.Window;
const M = core.M;
const Sometimes = uim.Sometimes(M);
const Always = uim.Always;
const t = core.t;
const Rt = core.Rt;
const OpError = Rt.OpError;
const must = uim.must;
const eql = core.eql;

/// What a call of an operation with effects keeps between its steps: the
/// `keeps` of each such operation.
const Kept = gitdesk.Kept;

/// The next step of a call of `op`, once `last` ended (null for the first).
/// A diff it asks for is numbered: one asked for later is newer.
pub fn next(app: *Window, comptime op: M.Operation, call: Rt.StepCall(op), last: ?M.Last(op)) M.Next(op) {
    const in_order = ordered(app, op, call, last);
    const asked = if (call.stopping) stopped(app, op, call, in_order) else in_order;
    if (comptime @hasField(M.Next(op), "Git.Diff")) if (asked == .@"Git.Diff") {
        app.diff_reads += 1;
        call.kept.diff_read = app.diff_reads;
        // A diff asked for now is newer than the one shown.
        Always.at(.diff_asked_newer_than_shown, app.selection.diff_read < call.kept.diff_read);
    };
    // The status after a command couldn't be read: the model says so (ADR 0137). A call that
    // failed for that alone, with a dialog to say so, says it in that dialog.
    if (comptime @TypeOf(call.kept.*) == Kept) if (asked == .fail) if (call.kept.status_unread) |cause| {
        const said = call.mode != .concurrent and call.kept.failure == null;
        if (!app.dropped(op, call.subject)) {
            app.statusNotRead(call.id, cause, if (said) asked.fail.cause else null);
        }
    };
    if (comptime @TypeOf(call.kept.*) == Kept) inOrder(op, call.kept, asked);
    return asked;
}

/// What holds of a call after each of its steps, `asked` being the next:
/// - while the saved state is made to name what the call opens, the status read for it is held and
///   not taken, no command failed, and the step asked for is that save or the call's failure;
/// - a stash is restored only where the call's own `Git.StashPush` made one and a command after it
///   failed;
/// - a call that is done had no command fail, and holds no status the model didn't take;
/// - once the status that ends its commands is read, a call asks for no command: for the reads
///   after the status, for what records what it did, or for its end.
fn inOrder(comptime op: M.Operation, kept: *const Kept, asked: M.Next(op)) void {
    if (kept.held != null) {
        Always.at(.held_status_untaken_and_nothing_failed, !kept.status_read and kept.failure == null);
    }
    if (kept.restoring) Always.at(.own_stash_restored_after_a_failure, kept.stashed != null and kept.failure != null);
    switch (asked) {
        .done => Always.at(.done_call_failed_nothing_and_holds_nothing, kept.failure == null and kept.held == null),
        .fail => {},
        inline else => |_, tag| {
            // A question is no effect: neither a save nor a read.
            const effect = comptime effectOf(tag);
            const saving = comptime if (effect) |e| saves(e) else false;
            const reading = comptime if (effect) |e| readsOnly(e) and e != .@"Git.Status" else false;
            if (kept.held != null) Always.at(.held_status_waits_for_the_save, saving);
            if (kept.status_read) Always.at(.no_command_after_the_status, saving or reading);
        },
    }
}

/// The effect the tag `tag` of a step a call asks for or of one that ended names (`M.Next`,
/// `M.Last`); null for the call's end, its failure and a question.
fn effectOf(comptime tag: anytype) ?M.Effect {
    return if (@hasField(M.Effect, @tagName(tag))) @field(M.Effect, @tagName(tag)) else null;
}

/// Whether the step of `effect` makes the saved state name, keep at another folder or forget a
/// repository.
fn saves(comptime effect: M.Effect) bool {
    return switch (effect) {
        .@"State.Open", .@"State.Forget", .@"State.Relocate" => true,
        else => false,
    };
}

fn ordered(app: *Window, comptime op: M.Operation, call: Rt.StepCall(op), last: ?M.Last(op)) M.Next(op) {
    // The history a request from outside GitDesk asks for reads pages until they hold its commit.
    if (comptime op == .@"Op.Arrive") return arrival.step(app, call, last);
    const ended = last orelse {
        // A call starts with nothing kept and no step asked for.
        Always.at(.call_starts_with_no_step, call.step == null);
        if (comptime @TypeOf(call.kept.*) == Kept) {
            const kept: *const Kept = call.kept;
            Always.at(
                .call_starts_with_nothing_kept,
                kept.taken == 0 and !kept.status_read and kept.failure == null and kept.held == null,
            );
            Always.at(
                .call_starts_with_nothing_kept,
                kept.candidates.len == 0 and !kept.restoring and kept.stashed == null,
            );
        }
        started(app, op, call);
        const refused = refusal(app, op, call);
        Sometimes.at(.refused_at_its_turn, refused != null);
        if (refused) |why| return .{ .fail = .{ .name = .@"Git.Failed", .cause = why } };
        // The history of the checked-out branch is HEAD's, which the status carries (ADR 0215).
        if (op == .@"Op.ShowBranch" and !app.showsOther()) return .done;
        // No text searches nothing, and a history without a commit has nothing to find; nor does a
        // file's history, nor Show All Commits without a text; nor one person's commits, nor Show
        // Everyone's Commits without a text or a file.
        const searches = op == .@"Op.SearchHistory" or op == .@"Op.ShowFileHistory" or op == .@"Op.ShowAuthorHistory";
        if (searches and app.history.search.from.get() == null) return .done;
        // The window of no repository reads nothing, nor one handed what a call read for it.
        if (comptime op == .@"Op.OpenWindow") if (call.kept.candidates.len == 0) return .done;
        // Nor does it read issues; showing the area reads them only where none were read
        // (docs/adr/0286-issues-are-an-area-of-the-window.md).
        if (op == .@"Op.ReadIssues") if ((call.subject orelse t.Subject{}).repository == null) return .done;
        if (op == .@"Op.ShowIssues") if (app.issues.get() != null) return .done;
        // A start that failed loaded no windows, nor one that has not read the saved state yet,
        // which a quit runs beside: the quit saves none over those saved.
        if (op == .@"Op.SaveWindows" and (app.shared.start_failed or !app.shared.loaded)) return .done;
        return first(app, op, call);
    };
    switch (ended) {
        inline else => |outcome, tag| {
            // What ended is an effect, or the question asked.
            if (comptime effectOf(tag) == null) return questionEnded(app, op, call, outcome);
            const effect = comptime effectOf(tag).?;
            // What ended is the step the call asked for last.
            Always.at(.step_ended_is_the_one_asked_last, M.effectOf(op, std.meta.activeTag(call.step.?)) == effect);
            switch (outcome) {
                .result => |result| {
                    if (check.problem(result)) |why| return .{ .fail = .{ .name = .@"Result.Invalid", .cause = why } };
                    return succeeded(app, op, call, effect, result);
                },
                .failure => |err| {
                    // A read of the signing keys that fails ends neither the repository settings
                    // nor the settings: they then list none (docs/decisions.md).
                    const reads_keys = op == .@"Op.LoadRepositorySettings" or op == .@"Op.ListPrograms";
                    if (comptime reads_keys and effect == .@"Git.SigningKeys") if (err.name != .Cancelled) {
                        app.shared.signing_keys.clear();
                        call.kept.taken += 1;
                        return if (comptime op == .@"Op.LoadRepositorySettings")
                            .@"Git.RepositorySettings"
                        else
                            .@"Git.CompareTools";
                    };
                    // A read of the programs or of the tools that fails opens the settings all the
                    // same, which then know of none found (ADR 0207); the editors and the
                    // terminals are read after tools that failed.
                    if (comptime op == .@"Op.ListPrograms") if (err.name != .Cancelled) switch (effect) {
                        .@"Git.CompareTools" => {
                            app.shared.compare_tools.clear();
                            call.kept.taken += 1;
                            return .@"External.Programs";
                        },
                        else => {
                            app.shared.programs.clear();
                            return .done;
                        },
                    };
                    // A read of the issues as the window opens that fails says nothing: the area
                    // says why once it is shown (`Op.ShowIssues`).
                    if (op == .@"Op.ReadIssues" or op == .@"Op.ReadArrivedIssues") return .done;
                    // Nor does a read of HEAD's files beside the area Issues: an issue's text
                    // completes and refers to the changed files alone until another read brings them.
                    if (op == .@"Op.ReadHeadFiles") return .done;
                    // Nor does a read of the commits that name the issues the graph shows: it shows
                    // the commits read before, or none, until another read brings them.
                    if (op == .@"Op.ReadNamingCommits") return .done;
                    return stepFailed(app, op, call, effect, err);
                },
            }
        },
    }
}

/// What a call changes in the model when it starts, at its first step. A call
/// that waits for one of its subject starts once its turn comes, so the model
/// may have changed since its request was made (ADR 0079). A call that only
/// reads the repository waits for none and starts when it is made (ADR 0081).
fn started(app: *Window, comptime op: M.Operation, call: Rt.StepCall(op)) void {
    // A call made from a confirmation whose box "Do not show this message again" is ticked turns
    // its prompt off first
    // (docs/adr/index.md#0119). A call that runs beside the person holds the box in its request,
    // as it was confirmed: another confirmation, whose box opens clear, may open while it waits
    // for its turn. A blocking call's window waits with the confirmation shown, so the box is as
    // it was confirmed. The box is of a window's dialog, and a window's stack holds its main view
    // at least.
    if (comptime @hasField(M.Next(op), "State.PromptOff")) {
        if (comptime M.OpRequestOf(op) == t.ForcePushRequest) {
            call.kept.prompt_off = call.request.promptOff;
        } else {
            Always.at(.blocking_call_keeps_its_confirmation, call.mode == .blocking);
            if (app.dont_show_again) call.kept.prompt_off = dialogs.promptOf(call.stack[call.stack.len - 1]);
        }
    }
    // Back and Forward move the window along its trail once the call has read the place it goes to,
    // before its view opens (src/app/trail.zig).
    defer if (comptime Window.goesAlong(op)) if (Window.trailWay(call.action)) |way| app.goAlong(way);
    // Another call that shows a place, or selects in one, adds it to the trail once it has changed
    // what the window shows.
    defer app.showsPlace(op, call);
    switch (op) {
        .@"Op.OpenFromOutside" => arrival.starts(app, call),
        .@"Op.LoadDiff" => {
            selectDiff(app, call);
            app.selection.asked.set(app.gpa, call.request);
        },
        // The stash is selected as its call starts, before its files arrive, so its row is
        // highlighted without waiting for them (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
        .@"Op.ShowStash", .@"Op.SelectStash" => app.selectStash(call.request.sha),
        // A comparison asked for ends the search, whose list it takes the place of.
        .@"Op.LoadCompare" => {
            app.history.compare_asked.setMaybe(app.gpa, call.request.branch);
            if (call.request.branch != null) app.clearSearch();
        },
        // The search is of the text typed last, from the history as it is now; its first page
        // is asked for. A comparison still loading, asked for before, is shown no more: the
        // search is offered while none is shown.
        // Of a file's history, of its commits, or all of them as the text is emptied.
        .@"Op.SearchHistory" => {
            app.startSearch(call.request);
            if (call.request.searches()) app.clearComparison();
        },
        // A file's history, asked for in the changes, is of HEAD's: History is selected. It takes
        // the place of a comparison, a move and a search, as one by a text does. Show All Commits
        // lists the commits of the search's text, or every commit, and leaves none selected: the
        // file's diff of one was shown without the others of the commit.
        .@"Op.ShowFileHistory" => {
            switch (call.action) {
                // Back and Forward go to a file's history of HEAD's (src/app/trail.zig).
                .@"file.history", .@"window.back", .@"window.forward" => {
                    const in_history = call.action == .@"file.history" and core.Window.madeInHistory(call.stack);
                    if (!in_history) app.showHistory();
                    app.clearComparison();
                    app.endMove();
                },
                .@"fileHistory.end" => app.clearCommitSelection(),
            }
            app.startSearch(call.request);
            app.history.consistent();
        },
        // One person's commits take the place of a comparison and a move, as a file's history does.
        // Show Everyone's Commits lists the commits of the search's text and of the file, or every
        // commit; the commits selected stay, as they are every author's commits too.
        .@"Op.ShowAuthorHistory" => {
            if (call.action == .@"history.author") {
                app.clearComparison();
                app.endMove();
            }
            app.startSearch(call.request);
            app.history.consistent();
        },
        // The dialog checks for conflicts until the read of the branch picked last arrives.
        .@"Op.PreviewMerge" => app.merge_preview.set(app.gpa, .{ .branch = call.request.branch }),
        // The branch is selected when the call starts, before its page arrives (ADR 0215).
        .@"Op.ShowBranch" => {
            const shown = core.BranchOf.shownBy(app, call.action);
            // `prepare` refused a branch the status doesn't hold, in the same message.
            Always.at(.branch_shown_is_in_the_status, shown.inStatus(app));
            app.showBranch(shown);
        },
        // The milestone shown is the one asked for, before the issues arrive.
        .@"Op.ShowIssues" => Window.showIssues(call.keep, app, call.action),
        // The history shows the commit selected before its page and its diff arrive.
        .@"Op.ShowCommit" => app.showCommit(Window.commitShownBy(app, call.action), call.request),
        // The file is selected before its content arrives.
        .@"Op.ShowFile" => app.selectTreeFile(call.request.file.path),
        .@"Op.ShowFiles" => app.filesShowStarts(call.request),
        // The blame is hidden or shown before its read arrives.
        .@"Op.ShowBlame" => app.showBlame(call.request),
        // The author is selected before their commits arrive.
        .@"Op.SelectAuthor" => app.selectAuthor(call.action.@"author.select".authorId),
        // So is a person an issue mentions, as the area is shown, and the one Back or Forward goes
        // to, where the area lists them.
        .@"Op.ShowAuthors" => switch (call.action) {
            .@"issue.person.show" => |chosen| app.selectAuthorAddress(chosen.author),
            .@"window.back" => if (app.trailAuthor(.back)) |email| app.selectAuthorAddress(email),
            .@"window.forward" => if (app.trailAuthor(.forward)) |email| app.selectAuthorAddress(email),
            else => {},
        },
        // The worktree the repository had open, then its own folder if that one is gone.
        .@"Op.SwitchRepository" => {
            const r = call.request;
            var candidates: std.ArrayList(t.OpenRepository) = .empty;
            if (r.worktree != null) must(candidates.append(call.keep, r));
            must(candidates.append(call.keep, .{ .repository = r.repository }));
            call.kept.candidates = candidates.items;
            ownFolderLast(candidates.items, r.repository);
        },
        // The repository of the window opens with what was read for it, else is read: the worktree
        // it had open, then its own folder; one whose folder is gone leaves the window with none.
        .@"Op.OpenWindow" => if (call.params.repository) |repository| {
            // The window's start opens the repository the window was opened for.
            Always.at(.window_opens_what_it_was_opened_for, eql(app.opened_for.get().?, repository));
            // The step of Git LFS that failed after the clone handed over, which the notice says
            // once the window shows it.
            const handed = app.handed.get();
            const lfs_failed = if (handed) |h| if (h.lfsFailed) |f| uim.typed.clone(call.keep, f) else null else null;
            if (folds.takeHanded(app, repository)) {
                if (lfs_failed) |failed| app.lfsFailed(call.id, failed);
                return;
            }
            var candidates: std.ArrayList(t.OpenRepository) = .empty;
            openOrOwn(app, op, call, &candidates, repository);
            call.kept.candidates = candidates.items;
            ownFolderLast(candidates.items, repository);
            call.kept.saved = savedOpen(app, op, call, repository);
        },
        .@"Op.RemoveRepository" => removing(app, call),
        // Commits moved by the keyboard are dropped: the move ends, whatever git does (ADR 0184).
        .@"Op.ReorderCommits", .@"Op.StashAndReorder" => app.endMove(),
        .@"Op.CreateTag", .@"Op.DeleteTag" => tagsOfCall(app, op, call),
        // A push the remote rejects is said of the branch it pushed, and fetched from where it went.
        .@"Op.Push", .@"Op.ForcePush", .@"Op.PublishBranch" => {
            app.branch_pushed.clear();
            tagsOfCall(app, op, call);
        },
        .@"Op.PushBranch" => {
            app.branch_pushed.set(app.gpa, call.request);
            tagsOfCall(app, op, call);
        },
        .@"Op.SaveRepositorySettings" => if (call.request.publish != null) {
            app.branch_pushed.clear();
            tagsOfCall(app, op, call);
        },
        .@"Op.PinBranch", .@"Op.UnpinBranch", .@"Op.RenameBranch", .@"Op.DeleteBranch" => pinsOfCall(app, op, call),
        .@"Op.DeleteBranches" => pinsOfDeletions(app, op, call),
        else => {},
    }
}

/// The branches pinned to the top of the sidebar once the call `call` is done, as it starts: a
/// branch pinned is added, one unpinned or deleted leaves them, and one renamed keeps its pin on
/// its new name. A call that changes none of them leaves `pins_after` null
/// (docs/adr/0293-a-branch-is-pinned-to-the-top-of-the-sidebar.md).
fn pinsOfCall(app: *const Window, comptime op: M.Operation, call: Rt.StepCall(op)) void {
    const kept = call.kept;
    const repository = repositoryOfCall(app, op, call) orelse return;
    const pinned = app.shared.pinnedOf(repository);
    const branch = call.request.branch;
    if (op != .@"Op.PinBranch" and !forms.contains(pinned, branch)) return;
    var after: std.ArrayList([]const u8) = .empty;
    for (pinned) |name| if (!eql(name, branch)) must(after.append(call.keep, keep(op, call, name)));
    switch (op) {
        .@"Op.PinBranch" => if (forms.contains(pinned, branch)) return else {
            must(after.append(call.keep, keep(op, call, branch)));
        },
        .@"Op.RenameBranch" => if (!forms.contains(after.items, call.request.name)) {
            must(after.append(call.keep, keep(op, call, call.request.name)));
        },
        else => {},
    }
    kept.pins_of = repository;
    kept.pins_after = after.items;
}

/// The branches pinned once the review's deletions `call` are done, as it starts: those it deletes
/// leave them; a call that deletes none of them leaves `pins_after` null.
fn pinsOfDeletions(app: *const Window, comptime op: M.Operation, call: Rt.StepCall(op)) void {
    const kept = call.kept;
    const repository = repositoryOfCall(app, op, call) orelse return;
    const pinned = app.shared.pinnedOf(repository);
    var after: std.ArrayList([]const u8) = .empty;
    for (pinned) |name| if (!forms.contains(call.request.branches, name)) {
        must(after.append(call.keep, keep(op, call, name)));
    };
    if (after.items.len == pinned.len) return;
    kept.pins_of = repository;
    kept.pins_after = after.items;
}

/// The tags the call `call` pushes, or changes the list of, as it starts: those of the repository
/// of its subject that wait for a push, and those that wait once it is done. A tag made waits; one
/// deleted waits no more; a push that succeeds takes them all, whichever remote it goes to, as
/// `clearTagsToPush` of GitHub Desktop forgets them
/// (docs/adr/0253-a-tag-made-in-gitdesk-waits-for-the-next-push.md).
fn tagsOfCall(app: *const Window, comptime op: M.Operation, call: Rt.StepCall(op)) void {
    const kept = call.kept;
    const repository = repositoryOfCall(app, op, call) orelse return;
    const waiting = uim.typed.clone(call.keep, app.shared.tagsWaiting(repository));
    kept.tags_of = repository;
    kept.tags_waiting = waiting;
    var after: std.ArrayList([]const u8) = .empty;
    switch (op) {
        .@"Op.CreateTag" => {
            must(after.appendSlice(call.keep, waiting));
            const name = call.request.name;
            if (!forms.contains(waiting, name)) must(after.append(call.keep, keep(op, call, name)));
        },
        .@"Op.DeleteTag" => {
            for (waiting) |tag| if (!forms.contains(call.request.tags, tag)) must(after.append(call.keep, tag));
            if (after.items.len == waiting.len) return;
        },
        // A push with none waiting changes none.
        else => if (waiting.len == 0) return,
    }
    kept.tags_after = after.items;
}

/// The repository of the list the working tree of the call `call` is of, kept for the call; null
/// for a call made for none.
fn repositoryOfCall(app: *const Window, comptime op: M.Operation, call: Rt.StepCall(op)) ?[]const u8 {
    const tree = (call.subject orelse return null).repository orelse return null;
    return keep(op, call, listedOf(app, tree).repository);
}

/// What holds of the working trees a call that opens `repository` reads, in their order: the
/// worktree the repository had open, if it had one, and then its own folder, which opens where
/// that worktree is gone.
fn ownFolderLast(candidates: []const t.OpenRepository, repository: []const u8) void {
    Always.at(.a_worktree_then_the_own_folder, candidates.len == 1 or candidates.len == 2);
    for (candidates, 0..) |candidate, i| {
        Always.at(.candidates_of_the_repository_opened, eql(candidate.repository, repository));
        Always.at(.a_worktree_then_the_own_folder, (candidate.worktree == null) == (i == candidates.len - 1));
    }
}

/// The repository a removal reads. Another one removed leaves the current one, with the worktree
/// it has open, which the saved state names already: the one removed is forgotten among the
/// commands, and the status of the current one is read after them. The current one removed, or
/// one removed while none is current, reads none: the saved state forgets it as the last the call
/// does, and the window shows none (docs/adr/index.md#0138).
fn removing(app: *const Window, call: Rt.StepCall(.@"Op.RemoveRepository")) void {
    const op = .@"Op.RemoveRepository";
    const r = call.request;
    const current = app.current.get() orelse return;
    // The repository of the window removed, the window shows none.
    if (eql(current, r.repository)) return;
    const open = keptOpen(app, op, call, current, app.worktree.get());
    call.kept.candidates = must(call.keep.dupe(t.OpenRepository, &.{open}));
    call.kept.saved = open;
}

/// Why git would refuse a call of `op` that starts now, as the model says: the core asks for no
/// command git refuses. A call that waits for its turn starts once the calls before it changed the
/// repository, so this is checked when it starts, not when its request is made. Null for a call
/// the model doesn't refuse, and for one made for a repository that is no longer the current one,
/// whose status the model doesn't hold.
fn refusal(app: *const Window, comptime op: M.Operation, call: Rt.StepCall(op)) ?[]const u8 {
    if (app.dropped(op, call.subject)) return null;
    const r = call.request;
    return switch (op) {
        // docs/adr/index.md#0107; a commit adds a file resolved by hand, as a continue does.
        .@"Op.Commit", .@"Op.CommitFixup" => if (app.st().unresolved() != 0)
            plain(app.shared.language, .commit_conflicted)
        else
            null,
        .@"Op.AmendCommit" => if (app.st().conflicts.len != 0) plain(app.shared.language, .commit_conflicted) else null,
        // docs/adr/index.md#0108
        // Those that stash first are checked before the stash and before the rewrite; the pop after
        // the rewrite is not one (docs/adr/index.md#0210).
        .@"Op.ReorderCommits", .@"Op.SquashCommits", .@"Op.StashAndReorder", .@"Op.StashAndSquash" => {
            const reorder = op == .@"Op.ReorderCommits" or op == .@"Op.StashAndReorder";
            const stashes = op == .@"Op.StashAndReorder" or op == .@"Op.StashAndSquash";
            if (stashes and call.kept.taken > 1) return null;
            const named: ?[]const u8 = if (reorder) r.before else r.onto;
            if (!writesMergeAgain(app, r.shas, named)) return null;
            return plain(app.shared.language, .rewrites_merge);
        },
        // An edit of an older commit's message is a rebase from it, as a reorder of it is; HEAD's
        // is an amend, which writes no other commit.
        .@"Op.EditCommitMessage", .@"Op.StashAndEditMessage" => {
            if (op == .@"Op.StashAndEditMessage" and call.kept.taken > 1) return null;
            if (!writesMergeAgain(app, &.{r.sha}, null)) return null;
            return plain(app.shared.language, .rewrites_merge);
        },
        else => null,
    };
}

/// Whether a reorder or a squash of `shas` that names the commit `also` too, the one a reorder
/// moves them right before or the one a squash squashes them into, writes a merge again, as the
/// loaded history says: the rebase writes again the commits from the oldest it names up to HEAD.
/// A commit that is not loaded is older than those loaded, which are then all written again; a
/// merge among the commits not loaded is git's to refuse. A reorder names only loaded commits,
/// the place under the last row too, so it is counted exactly.
fn writesMergeAgain(app: *const Window, shas: []const []const u8, also: ?[]const u8) bool {
    const loaded = app.loadedCommits();
    var oldest: usize = 0;
    var all_loaded = true;
    for (shas) |sha| {
        if (app.commitIndex(sha)) |i| oldest = @max(oldest, i) else all_loaded = false;
    }
    if (also) |target| {
        if (app.commitIndex(target)) |i| oldest = @max(oldest, i) else all_loaded = false;
    }
    const written = if (!all_loaded) loaded.len else oldest + 1;
    return app.rewritableCount() < @min(written, loaded.len);
}

/// A file the user selects is selected when its call starts, before its diff
/// arrives, so its row is highlighted without waiting for it; so are the
/// commits of the history, which the diff of a file of theirs is asked with.
fn selectDiff(app: *Window, call: Rt.StepCall(.@"Op.LoadDiff")) void {
    const selection = &app.selection;
    const of: core.FileOf, const path = switch (call.action) {
        .@"commit.select" => |picked| {
            // `prepare` refused a selection of no commits (check.zig), and one that names a
            // commit twice (requests.zig).
            const once = !core.namesTwice(app.gpa, picked.shas);
            Always.at(.commits_selected_some_once_each, picked.shas.len != 0 and once);
            app.selectCommits(picked.shas);
            // The window has one selection: the entry of the reflog selected is so no more.
            app.reflog_selected = null;
            // Of a file's history, one commit is shown with the diff of that file alone
            // (requests.zig).
            if (call.request.of().path()) |path| {
                selection.file.set(app.gpa, path);
                selection.file_of = .commit;
            }
            return;
        },
        // An entry of the reflog selects its commit, whose files come with its diff; the request
        // names it, of the entry the reflog read holds (requests.zig).
        .@"reflog.entry.select" => |choice| {
            app.selectCommits(call.request.extent.plain.commits.shas);
            app.selectReflogEntry(choice.entry);
            return;
        },
        .@"diff.expandWholeFile", .@"diff.collapseExpanded", .@"diff.expand" => return,
        .@"commitFile.select" => |file| .{ .commit, file.path },
        .@"stashFile.select" => |file| .{ .stash, file.path },
        .@"changes.file.select" => |file| .{ .working, file.path },
    };
    app.clearFileSelection();
    // `prepare` refused a file without a path (check.zig), and a changed file or a file of the
    // stash the status doesn't hold, or a file of commits the history doesn't list, in the same
    // message: a call that reads starts when it is made.
    Always.at(.selected_file_has_a_path, path.len != 0);
    switch (of) {
        .working => Always.at(.selected_file_is_changed, app.isChanged(path)),
        .stash => Always.at(.selected_file_is_of_the_stash, app.stashChanges(path)),
        .commit => Always.at(.selected_file_is_of_the_commits, app.listsCommitFile(path)),
    }
    selection.file.set(app.gpa, path);
    selection.file_of = of;
}

/// The first step: the first command, or the status, or nothing at all.
fn first(app: *const Window, comptime op: M.Operation, call: Rt.StepCall(op)) M.Next(op) {
    if (comptime @typeInfo(M.EffectOf(op)).@"enum".field_names.len == 0) return .done;
    if (comptime actsOnCurrent(op)) {
        const subject = call.subject orelse return noRepository(op, app.shared.language);
        if (subject.repository == null) return noRepository(op, app.shared.language);
    }
    // Clearing a comparison reads nothing.
    if (op == .@"Op.LoadCompare") {
        if (call.request.branch == null) return .done;
    }
    return command(op, call, 0) orelse status(app, op, call) orelse noneOpened(op, call);
}

/// `text`, copied to live as long as the call.
fn keep(comptime op: M.Operation, call: Rt.StepCall(op), text: []const u8) []const u8 {
    return must(call.keep.dupe(u8, text));
}

fn noRepository(comptime op: M.Operation, language: t.Language) M.Next(op) {
    return .{ .fail = .{ .name = .@"Git.Failed", .cause = plain(language, .no_repository_cause) } };
}

/// A step ended with `result`: the model takes it, and the call goes on.
fn succeeded(
    app: *Window,
    comptime op: M.Operation,
    call: Rt.StepCall(op),
    comptime effect: M.Effect,
    result: M.ResultOf(effect),
) M.Next(op) {
    const kept = call.kept;
    // The command given up went through before, as its helper went while its question waited: the
    // call goes on as after the answer, whatever the dialog was answered with. The sync of the
    // issues behind a fetch, a pull or a push that couldn't ask failed already, with no failure
    // of the call's (`ofSync`), and stays failed.
    if (comptime effect == .@"Git.GiveUp") if (result.ended) |ended| if (kept.failure != null) {
        kept.failure = null;
        return succeeded(app, op, call, .@"Git.Answer", ended);
    };
    const dropped = app.dropped(op, call.subject);
    // The saved state forgot the repository removed: so does the model (ADR 0138).
    if (comptime op == .@"Op.RemoveRepository" and effect == .@"State.Forget") {
        folds.forgotten(app, call);
        if (kept.status_read) return end(op, call);
        // Another than the window's was forgotten, among the commands: the window's own is
        // forgotten as the last the call does.
        Always.at(.removal_of_another_keeps_the_own_saved, kept.saved != null);
    }
    // The saved state names what the call opens: the model takes the status held for it (ADR 0138).
    if (kept.held) |held| {
        // The step that ended is the one that saved it.
        Always.at(.held_status_waits_for_the_save, comptime saves(effect));
        return taken(app, op, call, held);
    }
    // The saved state names the worktree moved where the window shows it, whose status couldn't be
    // read there.
    if (unreadWhereMoved(op, call, effect)) |fails| return .{ .fail = fails };
    // git asked, and waits: the call asks the person with the dialog of the question. One that
    // can't ask gives git up, and fails as git does where nothing answers (ADR 0252).
    if (comptime M.ResultOf(effect) == t.RemoteEnd) if (result.prompt) |prompt| {
        if (comptime M.asks(op)) if (canAsk(op, call)) return .{ .ask = questionOf(op, call, prompt) };
        const in = app.shared.language;
        const said = texts.askedOf(call.keep, in, prompt, app.shared.home.get());
        const cause = texts.lastingFailure(call.keep, in, .@"Remote.Failed", lastingOf(app, op, call), said);
        // The sync of the issues behind a fetch, a pull or a push that can't ask, the
        // background's: it is given up and fails as a sync does, and the call goes on past it.
        if (ofSync(op, call, effect)) {
            if (!dropped) app.issuesNotSynced(op, call.id, call.task, .{ .name = .@"Remote.Failed", .cause = cause });
            kept.taken += 1;
            return .@"Git.GiveUp";
        }
        kept.failure = .{ .name = .@"Remote.Failed", .cause = cause };
        return .@"Git.GiveUp";
    };
    // git made the clone, and a step of Git LFS after it failed: the clone opens, and its window
    // says which step failed, and why.
    if (comptime effect == .@"Git.Clone") if (result.lfsFailed) |failed| {
        kept.lfs_failed = uim.typed.clone(call.keep, failed);
    };
    // A pull fetched, and merged nothing, as changes are in the way of its merge, or git refused a
    // revert or a cherry-pick over changes in its way, and nothing moved: the status is read, and
    // the call fails in the app's words. A pull, a revert or a cherry-pick of its own asks to stash
    // them (`Pull.ChangesInTheWay`, `Revert.ChangesInTheWay`, `CherryPick.ChangesInTheWay`), and
    // the model keeps what is in the way for the question; one that stashed first restores the
    // stash, as after any command that did nothing (`restoresAfter`), and says why.
    if (comptime M.ResultOf(effect) == t.RemoteEnd or M.ResultOf(effect) == t.PickEnd) if (result.inTheWay.len != 0) {
        const asking: ?M.Error = switch (op) {
            .@"Op.Pull" => .@"Pull.ChangesInTheWay",
            .@"Op.RevertCommit" => .@"Revert.ChangesInTheWay",
            .@"Op.CherryPick" => .@"CherryPick.ChangesInTheWay",
            else => null,
        };
        const asks = asking != null and !dropped;
        if (asks) app.in_the_way.set(app.gpa, result.inTheWay);
        const refused: texts.Refused = comptime switch (effect) {
            .@"Git.Revert" => .revert,
            .@"Git.CherryPick" => .cherryPick,
            else => .merge,
        };
        kept.failure = .{
            .name = if (asks) asking.? else .@"Git.Failed",
            .cause = texts.inTheWay(call.keep, app.shared.language, refused, result.inTheWay),
        };
        return status(app, op, call) orelse end(op, call);
    };
    // A call that stops recorded what it made with no status read (`recordOf`): the list of every
    // window takes it, and no window opens it, the one of the call closing or the app quitting.
    if (comptime effect == .@"State.Open") if (call.stopping) folds.listed(app, call.step.?.@"State.Open", true);
    // A git older than the oldest GitDesk runs with ends the start (ADR 0162).
    if (comptime effect == .@"Git.Version") {
        if (tooOld(op, app.shared.language, call, result)) |err| return .{ .fail = err };
    }
    // A commit takes files over 100 MiB that Git LFS doesn't store: it fails before it changed
    // anything, with the files, and its error route asks first (docs/decisions.md).
    if (comptime effect == .@"Git.LargeFiles") if (result.paths.len != 0) {
        const kept_paths = uim.typed.clone(call.keep, result);
        const failure: M.Failure = .{ .@"Commit.LargeFiles" = kept_paths };
        return .{ .fail = .of(failure, texts.largeFiles(call.keep, app.shared.language, kept_paths.paths)) };
    };
    if (effect == .@"Git.Status") {
        // The status read is of the first of the working trees left that may open.
        if (comptime looksAmongCandidates(op)) {
            const candidate = kept.candidates[0];
            const read = call.step.?.@"Git.Status";
            const first_candidate = candidate.worktree orelse candidate.repository;
            Always.at(.status_read_of_the_first_candidate, eql(read.worktree, first_candidate));
            Always.at(.status_read_of_the_first_candidate, eql(read.repository, candidate.repository));
        }
        // The worktree git said it failed to move is at its new folder: the call opens it there as
        // after a move that went through, and fails with git's error once the status is taken.
        if (readWhereMoved(op, call)) kept.failure = null;
        // What a call opens, the saved state names first, unless it does already. A removal reads
        // the status of the current repository alone, which the saved state names (`removing`).
        if (comptime core.isRepositoryOp(op) and op != .@"Op.RemoveRepository") if (kept.failure == null) {
            if (opening(op, call, result)) |open| if (!names(kept.saved, open) and !folds.madeKnown(app, op, open)) {
                kept.held = uim.typed.clone(call.keep, result);
                return saveOf(op, call, uim.typed.clone(call.keep, open));
            };
        };
        return taken(app, op, call, result);
    }
    // Whether `Git.StashPush` made a stash is the call's, whatever repository is shown (ADR 0218),
    // and the call restores it by its commit (docs/adr/0309-every-stash-of-the-repository-is-listed.md).
    if (comptime effect == .@"Git.StashPush") kept.stashed = if (result.made) |sha| keep(op, call, sha) else null;
    // A prompt turned off, the tags that wait for a push, the branches pinned and the groups of
    // the repositories are the app's, whatever repository is shown.
    const apps = effect == .@"State.PromptOff" or effect == .@"State.TagsToPush" or
        effect == .@"State.PinnedBranches" or effect == .@"State.RepositoryGroups";
    if (!dropped or apps) folds.fold(app, op, call, effect, result);
    // What the folder of a request from outside GitDesk holds is the request's.
    if (comptime op == .@"Op.OpenFromOutside" and effect == .@"Git.Locate") arrival.found(app, call, result);
    // The folder located holds a repository the list holds already, another than the one located:
    // nothing is saved, and the call fails.
    if (comptime op == .@"Op.RelocateRepository" and effect == .@"Git.TopLevel") {
        const located = call.request.repository;
        if (!eql(result.path, located) and forms.contains(app.repositoryList(), result.path)) {
            const said = texts.listedAlready(call.keep, app.shared.language, app.repositoryName(result.path));
            return .{ .fail = .{ .name = .@"Git.Failed", .cause = said } };
        }
    }
    // A sync of the issues went through, or the answer to its question: one that fails after it
    // says so again, and the notice that the issues were not synced goes.
    if (!dropped and syncStep(op, call, effect)) app.issuesSynced();
    if (op == .@"Op.LoadAppState" and effect == .@"Git.Identity") return status(app, op, call) orelse .done;
    // The issues read as the area Issues shows, and HEAD's files beside them, end their calls.
    if (op == .@"Op.ShowIssues" or op == .@"Op.ReadHeadFiles") return .done;
    // A write of the issues reads every ref after it, then the issues, which end the call
    // (`issuesAfterWrite`).
    if (comptime writesIssues(op) and effect == .@"Git.Refs") return .@"Git.Issues";
    // A command given up did not end: a stash pushed before it is restored as after one that failed
    // (`restoresAfter`).
    if (effect != .@"Git.GiveUp") kept.taken += 1;
    if (kept.status_read) return readAfter(app, op, call, effect);
    // A sync of the issues given up as it asked may have merged some: they are read again.
    if (comptime writesIssues(op) and effect == .@"Git.GiveUp") {
        if (kept.failure != null) return issuesAfterWrite(app, op, call);
    }
    // The index was set back after a command failed: the status follows.
    if (kept.failure != null) return status(app, op, call) orelse end(op, call);
    const next_command = command(op, call, kept.taken) orelse return status(app, op, call) orelse noneOpened(op, call);
    // What the model learned since the call started, from a call that reads beside it, can make git
    // refuse the next command: the call fails as if it had, once the status is read.
    if (refusal(app, op, call)) |why| {
        Sometimes.at(.refused_between_commands, true);
        kept.failure = .{ .name = .@"Git.Failed", .cause = why };
        if (filledIndex(op, call)) if (indexSetBack(op, call)) |reset| return reset;
        return status(app, op, call) orelse .{ .fail = kept.failure.? };
    }
    if (comptime writesIssues(op)) if (next_command == .@"Git.Issues") return issuesAfterWrite(app, op, call);
    return next_command;
}

// ---- git's questions (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md) ----

/// The dialog that asks `prompt`, git's question, with its params.
fn questionOf(comptime op: M.Operation, call: Rt.StepCall(op), prompt: t.GitPrompt) M.AskOf(op) {
    const a = call.keep;
    return switch (prompt) {
        .credentials => |asked| .{ .SignInDialog = uim.typed.clone(a, asked) },
        .passphrase => |asked| .{ .PassphraseDialog = uim.typed.clone(a, asked) },
        .host => |asked| .{ .TrustHostDialog = uim.typed.clone(a, asked) },
        .other => |asked| .{ .GitQuestionDialog = uim.typed.clone(a, asked) },
    };
}

/// The question a call asked ended. Answered, the answer is handed to git, as the form of the
/// dialog holds it while it is still open. Cancelled, by the person, by the driver, or by the
/// close of its window or a quit, git is given up, and the call ends as a cancel does: the status
/// the command left is read where the call doesn't stop, and it fails with `Cancelled`, whose route
/// is quiet. A command that ended before, as its helper went while the dialog was open, ends the
/// call as it ended, answered or cancelled (`Git.GiveUp`'s `ended`).
fn questionEnded(app: *const Window, comptime op: M.Operation, call: Rt.StepCall(op), how: M.Asked(op)) M.Next(op) {
    // It asked after a command that asked, and took no step since.
    Always.at(.question_asked_with_no_step_since, call.step == null);
    switch (how) {
        .failure => |err| {
            call.kept.failure = .{ .name = err.name, .cause = keep(op, call, err.cause) };
            return .@"Git.GiveUp";
        },
        .result => |answered| switch (answered) {
            inline else => |_, tag| return .{ .@"Git.Answer" = answerIn(app, op, call, @field(M.View, @tagName(tag))) },
        },
    }
}

/// The answer the dialog `view` hands to git, from its form, copied for the call.
fn answerIn(app: *const Window, comptime op: M.Operation, call: Rt.StepCall(op), comptime view: M.View) t.Answer {
    const a = call.keep;
    const secret = struct {
        fn of(arena: std.mem.Allocator, typed: ?uim.Secret) uim.Secret {
            return .{ .text = must(arena.dupe(u8, if (typed) |s| s.text else "")) };
        }
    }.of;
    return switch (view) {
        .SignInDialog => {
            const values = app.formValues(.SignInDialog);
            return .{ .credentials = .{
                .username = keep(op, call, values.username orelse ""),
                .password = secret(a, values.password),
            } };
        },
        .PassphraseDialog => {
            const values = app.formValues(.PassphraseDialog);
            return .{ .secret = secret(a, values.passphrase) };
        },
        .TrustHostDialog => .trust,
        .GitQuestionDialog => {
            const values = app.formValues(.GitQuestionDialog);
            return .{ .secret = secret(a, values.answer) };
        },
        else => @compileError(@tagName(view) ++ " asks no question of git's"),
    };
}

/// The request of the command whose question a call asked or gave up: the call's command at
/// `kept.taken`, which counts those that ended before it.
fn askedBy(comptime op: M.Operation, call: Rt.StepCall(op)) ?M.Request {
    const asking = command(op, call, call.kept.taken) orelse return null;
    switch (asking) {
        inline else => |value, tag| {
            const name = @tagName(tag);
            if (comptime !@hasField(M.Request, name)) return null;
            return @unionInit(M.Request, name, value);
        },
    }
}

/// The status that ends a call's commands is read: the model takes it, and the reads after it
/// follow.
fn taken(app: *Window, comptime op: M.Operation, call: Rt.StepCall(op), result: t.Status) M.Next(op) {
    const kept = call.kept;
    // The status that ends a call's commands is taken once.
    Always.at(.status_taken_once, !kept.status_read);
    kept.held = null;
    kept.status_read = true;
    if (!app.dropped(op, call.subject)) takeStatus(app, op, call, result);
    // A worktree followed to the folder git moved it to, though it said it failed, fails with that.
    if (comptime op == .@"Op.RenameWorktree") if (kept.failure == null) {
        kept.failure = kept.moved_failing;
    };
    if (comptime core.restoresStash(op)) if (restoresAfter(kept, result)) {
        kept.restoring = true;
        kept.status_read = false;
        return .{ .@"Git.StashPop" = .{ .sha = kept.stashed.? } };
    };
    if (kept.failure) |failure| {
        const restored = kept.restoring or switchedAndRestored(op, call, result);
        kept.failure = conflictOr(op, failure, result, restored);
    }
    return readAfter(app, op, call, .@"Git.Status");
}

/// Whether a switch that brings the changes failed on the branch it switched to, `after` says:
/// the executor stashed the changes git refused to carry, switched, and restored them there, which
/// conflicted where `after` has conflicts, as GitHub Desktop's `checkoutAndBringChanges` leaves
/// them (docs/adr/0248-the-conflicts-a-stash-pop-left-are-resolved-and-not-aborted.md).
fn switchedAndRestored(comptime op: M.Operation, call: Rt.StepCall(op), after: t.Status) bool {
    if (comptime op == .@"Op.CheckoutBranch") return eql(after.branch, call.request.branch);
    return false;
}

/// Whether a call of an operation that stashes before its command restores the stash once the
/// status `after` is read: the push stashed, the command after it failed or was refused, and
/// nothing waits, so nothing was rewritten or switched
/// (docs/adr/index.md#0218).
/// A command that stopped leaves the stash, as ADR 0210 decides.
fn restoresAfter(kept: *const Kept, after: t.Status) bool {
    if (kept.failure == null or kept.stashed == null or kept.restoring) return false;
    // The push ended, and the command after it did not.
    if (kept.taken != 1) return false;
    // A status names what waits wherever a file is conflicted or a patch is not applied
    // (`t.Operation`).
    return after.operation == null;
}

/// The error a call of `op` fails with once git's version is `found`: `Git.TooOld`, with the git
/// found, where it is older than the oldest GitDesk runs with; null where it is not
/// (docs/adr/index.md#0162).
fn tooOld(comptime op: M.Operation, language: t.Language, call: Rt.StepCall(op), found: t.GitVersion) ?OpError {
    if (found.version.order(core.oldest_git) != .lt) return null;
    const kept = uim.typed.clone(call.keep, found);
    const failure: M.Failure = .{ .@"Git.TooOld" = kept };
    return .of(failure, texts.gitTooOld(call.keep, language, kept, core.oldest_git));
}

/// The working tree a call of `op` opens once `read`, the status of it, was read: the repository
/// and the worktree open in it, with the URL of its default remote as `read` names it. Null for an
/// operation that opens none. A removal leaves the one open, with the URL saved of it: it saves
/// nothing but the removal.
fn opening(comptime op: M.Operation, call: Rt.StepCall(op), read: t.Status) ?t.OpenRepository {
    var open: t.OpenRepository = switch (op) {
        .@"Op.RemoveRepository" => return call.kept.candidates[0],
        .@"Op.OpenWindow", .@"Op.SwitchRepository" => call.kept.candidates[0],
        .@"Op.SwitchWorktree", .@"Op.ArriveInWorktree" => call.request,
        // The worktree the window shows, renamed, opens at its new folder.
        .@"Op.RenameWorktree" => .{
            .repository = call.request.keptOpenBy orelse return null,
            .worktree = call.request.path,
        },
        .@"Op.CreateRepository",
        .@"Op.AddLocalRepository",
        .@"Op.CloneRepository",
        .@"Op.RelocateRepository",
        => .{ .repository = read.repository orelse return null },
        else => return null,
    };
    open.url = forms.defaultRemoteUrl(call.keep, read);
    return open;
}

/// The operations that read the status of the first of the working trees their call keeps as
/// those that may open (`Kept.candidates`).
fn looksAmongCandidates(comptime op: M.Operation) bool {
    return switch (op) {
        .@"Op.OpenWindow", .@"Op.RemoveRepository", .@"Op.SwitchRepository" => true,
        else => false,
    };
}

/// The step that makes the saved state name `open` as the current working tree: a relocation keeps
/// the repository there, and another operation opens it.
fn saveOf(comptime op: M.Operation, call: Rt.StepCall(op), open: t.OpenRepository) M.Next(op) {
    if (comptime op == .@"Op.RelocateRepository") {
        const r = call.request;
        return .{ .@"State.Relocate" = .{ .repository = r.repository, .to = open.repository, .url = open.url } };
    }
    return .{ .@"State.Open" = open };
}

/// Whether the saved state names `open` as the current working tree, with the URL of its default
/// remote, as far as the call knows.
fn names(saved: ?t.OpenRepository, open: t.OpenRepository) bool {
    const named = saved orelse return false;
    return eql(named.repository, open.repository) and core.optionalEql(named.worktree, open.worktree) and
        core.optionalEql(named.url, open.url);
}

/// Whether the command a call of `op` took last filled the index: a commit's `Git.Add` or
/// `Git.Apply`, after which a refusal sets it back.
fn filledIndex(comptime op: M.Operation, call: Rt.StepCall(op)) bool {
    if (comptime !commands.fillsIndex(op)) return false;
    if (call.kept.taken == 0) return false;
    const last = command(op, call, call.kept.taken - 1) orelse return false;
    return last == .@"Git.Add" or last == .@"Git.Apply";
}

/// The step that sets the index back to the last commit after a command of a commit failed, or
/// was refused, once the commit began to fill the index: GitDesk leaves nothing in it between its
/// calls (docs/adr/index.md#0113). Null
/// for another operation, and for a commit that keeps the index of an operation that waits.
fn indexSetBack(comptime op: M.Operation, call: Rt.StepCall(op)) ?M.Next(op) {
    if (comptime !commands.fillsIndex(op)) return null;
    if (call.request.keepIndex) return null;
    return .{ .@"Git.ResetIndex" = .{} };
}

/// The end of a call whose status was read: it fails with the error of a
/// command that failed, if one did.
fn end(comptime op: M.Operation, call: Rt.StepCall(op)) M.Next(op) {
    return if (call.kept.failure) |failure| .{ .fail = failure } else .done;
}

/// The reads after the status that ends a call's commands, in their order: the diff that is
/// shown, the comparison asked for, the first page of the branch the history shows, the search of
/// the history listed, the reflog, every ref, the files of the stash selected, the tree of the area Files with
/// the content and the blame of its file selected, the authors with the commits of the one selected
/// by week, and last the issues. Each is read where the call can have changed it and the window
/// shows it.
const ReadAgain = enum {
    diff,
    comparison,
    branch,
    search,
    reflog,
    refs,
    stash,
    tree,
    content,
    blame,
    authors,
    weeks,
    issues,
};

/// The read that follows `after`, the status that ends a call's commands or a read after it: the
/// first of the reads after the one that ended that is wanted; the end of the call once none is,
/// or once the call is made for a working tree that is not open any more.
fn readAfter(app: *const Window, comptime op: M.Operation, call: Rt.StepCall(op), comptime after: M.Effect) M.Next(op) {
    const dropped = app.dropped(op, call.subject);
    Sometimes.at(.dropped_after_its_status, dropped);
    if (dropped) return end(op, call);
    const ended = readEnded(op, call, after);
    inline for (comptime std.enums.values(ReadAgain)) |read| {
        const follows = if (ended) |last| @backingInt(read) > @backingInt(last) else true;
        if (follows) if (readAgain(app, op, call, read, ended)) |next_read| return next_read;
    }
    return end(op, call);
}

/// The read after the status that `after` is, the step that ended; null for the status itself.
fn readEnded(comptime op: M.Operation, call: Rt.StepCall(op), comptime after: M.Effect) ?ReadAgain {
    const read = comptime readOf(after);
    // A page of the search names what it searches; one of the branch shown, nothing.
    if (comptime read == ReadAgain.branch) if (call.step.?.@"Git.Log".searches()) return .search;
    return read;
}

/// The read after the status that a step of `effect` is, as its effect says: a page of the history
/// is of the branch shown, which `readEnded` tells from one of the search.
fn readOf(comptime effect: M.Effect) ?ReadAgain {
    return switch (effect) {
        .@"Git.Diff" => .diff,
        .@"Git.Compare" => .comparison,
        .@"Git.Log" => .branch,
        .@"Git.Reflog" => .reflog,
        .@"Git.Refs" => .refs,
        .@"Git.StashEntryFiles" => .stash,
        .@"Git.Files" => .tree,
        .@"Git.FileContent" => .content,
        .@"Git.Blame" => .blame,
        .@"Git.Authors" => .authors,
        .@"Git.AuthorWeeks" => .weeks,
        .@"Git.Issues" => .issues,
        else => null,
    };
}

/// The step that reads `read` again for a call of `op`, once `ended` did; null where it is not
/// wanted. The file selected in the area Files is read right after its tree was read again, and its
/// blame right after its content, where the area shows it.
fn readAgain(
    app: *const Window,
    comptime op: M.Operation,
    call: Rt.StepCall(op),
    comptime read: ReadAgain,
    ended: ?ReadAgain,
) ?M.Next(op) {
    if (comptime !readsAgainOf(op, read)) return null;
    // The settings saved move a ref only where they removed the remote or published a branch.
    if (comptime op == .@"Op.SaveRepositorySettings") {
        if (!call.request.removeRemote and call.request.publish == null) return null;
    }
    return switch (read) {
        .diff => .{ .@"Git.Diff" = shownAgain(op, call, app) orelse return null },
        .comparison => comparedAgain(op, call, app),
        .branch => branchAgain(op, call, app),
        .search => searchAgain(op, call, app),
        .reflog => reflogAgain(op, app),
        .refs => refsAgain(op, app),
        .stash => stashAgain(op, call, app),
        .tree => .{ .@"Git.Files" = app.treeAgain() orelse return null },
        .content => {
            // A tree of HEAD read for the window's files alone leaves the area's commit as it is.
            if (ended != .tree or app.files.at.get() != null) return null;
            return .{ .@"Git.FileContent" = Window.treeFileAgain(call.keep, app) orelse return null };
        },
        .blame => {
            if (ended != .content or !app.files.blame_shown) return null;
            return .{ .@"Git.Blame" = Window.treeFileAgain(call.keep, app) orelse return null };
        },
        .authors => authorsAgain(op, app),
        // The commits of the author selected by week, right after the authors were read again.
        .weeks => {
            if (ended != .authors) return null;
            return .{ .@"Git.AuthorWeeks" = Window.authorWeeksAgain(call.keep, app) orelse return null };
        },
        .issues => issuesAgain(op, call),
    };
}

/// The authors read again after the status of a call that can have moved HEAD, or of a refresh,
/// whether its command failed or not, where the window read them and HEAD moved since, as the
/// history of HEAD is read again: the operations that list `Git.Authors` among their effects, as
/// `head_moves.effects` of the machine lists it (`readsAuthorsAgain`). Null while the window has
/// read none, and while HEAD is where it was.
fn authorsAgain(comptime op: M.Operation, app: *const Window) ?M.Next(op) {
    if (!app.authorsMoved()) return null;
    return .@"Git.Authors";
}

/// Whether a call of `op` reads the authors, and the commits of the one selected by week, again
/// after its status. Showing the area reads its own, and so does an author selected.
fn readsAuthorsAgain(comptime op: M.Operation) bool {
    return op != .@"Op.ShowAuthors" and op != .@"Op.SelectAuthor" and @hasField(M.Next(op), "Git.Authors");
}

/// Whether a call of `op` reads the tree of the area Files, and its file selected, again after its
/// status: the operations that list `Git.Files` among their effects, as `head_moves.effects` of the
/// machine lists it. Showing the area reads its own, and so does a file selected; the task
/// `ReadHeadFiles` reads HEAD's files alone.
fn readsTreeAgain(comptime op: M.Operation) bool {
    return op != .@"Op.ShowFiles" and op != .@"Op.ShowFile" and op != .@"Op.ReadHeadFiles" and
        @hasField(M.Next(op), "Git.Files");
}

/// HEAD's reflog read again after the status of a call that can have moved HEAD, or of a refresh,
/// whether its command failed or not, where the window read it: the operations that list
/// `Git.Reflog` among their effects, as `head_moves.effects` of the machine lists it
/// (docs/decisions.md, `readsReflogAgain`). Null while the window has read none.
fn reflogAgain(comptime op: M.Operation, app: *const Window) ?M.Next(op) {
    if (app.reflog.get() == null) return null;
    return .@"Git.Reflog";
}

/// Whether a call of `op` reads the reflog again after its status. Showing it reads its own.
fn readsReflogAgain(comptime op: M.Operation) bool {
    return op != .@"Op.ShowReflog" and @hasField(M.Next(op), "Git.Reflog");
}

/// Every ref read again after the status of a call that can have moved HEAD or another ref, or of
/// a refresh, whether its command failed or not, where the window read them and the sidebar shows
/// the area Refs, as the reflog is: the operations that list `Git.Refs` among their effects, as
/// `head_moves.effects` of the machine lists it, and those that move a ref and not HEAD, a fetch, a
/// push, a branch, a tag or a stash made, renamed or deleted, list it. A write of the issues reads
/// them before the issues (`issuesAfterWrite`). Null for another operation, while the window has read
/// none, and while the area is hidden, which reads them again as it is shown.
fn refsAgain(comptime op: M.Operation, app: *const Window) ?M.Next(op) {
    if (comptime !readsRefsAgain(op)) return null;
    if (app.refs.read.get() == null or !app.shared.shows(.refs)) return null;
    return .@"Git.Refs";
}

/// What a write of the issues reads after its write, whether it failed or not: every ref where
/// they are wanted, as after the status of another call that moves a ref (`refsAgain`), since the
/// issues are refs under `refs/issues/`, and then the issues, which end the call. The refs are not
/// read while the window shows another working tree than the call's.
fn issuesAfterWrite(app: *const Window, comptime op: M.Operation, call: Rt.StepCall(op)) M.Next(op) {
    if (!app.dropped(op, call.subject)) if (refsAgain(op, app)) |refs| return refs;
    return .@"Git.Issues";
}

/// Whether a call of `op` reads every ref again after its status. Showing them reads its own.
fn readsRefsAgain(comptime op: M.Operation) bool {
    return op != .@"Op.ShowRefs" and @hasField(M.Next(op), "Git.Refs");
}

/// The files of the stash selected, read after the status of a call that can have changed the
/// stashes: the operations that list `Git.StashEntryFiles` among their effects, as
/// `head_moves.effects` of the machine lists it. Read where the stash selected went, and the newest
/// is selected in its place, whose files are not held
/// (docs/adr/0309-every-stash-of-the-repository-is-listed.md, `readsStashAgain`). Null while the
/// area Stashed Changes was not shown.
fn stashAgain(comptime op: M.Operation, call: Rt.StepCall(op), app: *const Window) ?M.Next(op) {
    const sha = app.stashFilesWanted() orelse return null;
    return .{ .@"Git.StashEntryFiles" = .{ .sha = keep(op, call, sha) } };
}

/// Whether a call of `op` reads the files of the stash selected again after its status. Showing
/// the area and selecting a stash read their own.
fn readsStashAgain(comptime op: M.Operation) bool {
    return op != .@"Op.ShowStash" and op != .@"Op.SelectStash" and @hasField(M.Next(op), "Git.StashEntryFiles");
}

/// The issues read again, last, after the status of a refresh, whether something before failed
/// or not: a change from outside, as `git issue` makes, shows in the area Issues and in the count
/// of the sidebar, whether the area was shown or not
/// (docs/adr/0286-issues-are-an-area-of-the-window.md); and after the status of a fetch, a pull or
/// a push that synced them, which each does once its command went through, whether the sync
/// failed or not (`readsIssuesAgain`). Null for one that synced nothing.
fn issuesAgain(comptime op: M.Operation, call: Rt.StepCall(op)) ?M.Next(op) {
    if (comptime @hasField(M.Next(op), "Git.SyncIssues")) {
        if (call.kept.failure != null) return null;
    }
    // A commit reads them where its message closes some, whether its closes went through or not.
    if (comptime commands.closesIssues(op)) if (call.request.closes.len == 0) return null;
    // A fetch of the remote a Push Branch pushed to synced none.
    if (comptime op == .@"Op.Fetch") if (call.request.remote != null) return null;
    return .@"Git.Issues";
}

/// Whether a call of `op` reads the issues again after its status. Reading them as a window
/// opens, and showing them, read their own, and so does a write of them, which reads no status.
fn readsIssuesAgain(comptime op: M.Operation) bool {
    return op != .@"Op.ReadIssues" and op != .@"Op.ReadArrivedIssues" and op != .@"Op.ShowIssues" and
        !writesIssues(op) and
        @hasField(M.Next(op), "Git.Issues");
}

/// Whether `op` writes the issues the repository keeps, and reads them after its write: a write
/// of one or of a milestone, and Sync Issues. A commit that closes some reads them after its status, and so does a
/// write of the workflow states or of the mirrors, to `.gitissuez` of the working tree.
fn writesIssues(comptime op: M.Operation) bool {
    if (commands.closesIssues(op)) return false;
    return @hasField(M.Next(op), "Git.CreateIssue") or @hasField(M.Next(op), "Git.EditIssue") or
        @hasField(M.Next(op), "Git.EditMilestone") or op == .@"Op.SyncIssues";
}

/// The first page of the branch the history shows, read again after the status of a call that can
/// have moved it or switched away from it, whether its command failed or not: the operations that
/// list `Git.Log` among their effects
/// (docs/adr/index.md#0215, `readsBranchAgain`). It reads as many commits as are loaded of it where
/// more are, so the tags and the marks of a remote of each follow, as a status reads those of HEAD's
/// history. Null where the history shows no branch that is not checked out, and for a call that
/// reads nothing (`readsNothing`).
fn branchAgain(comptime op: M.Operation, call: Rt.StepCall(op), app: *const Window) ?M.Next(op) {
    if (!app.showsOther()) return null;
    if (readsNothing(op, call)) return null;
    const loaded: []const t.CommitInfo = app.history.branch_commits.get() orelse &.{};
    Sometimes.at(.branch_read_again, true);
    const limit = @max(t.page_size, @as(u32, @intCast(loaded.len)));
    return .{ .@"Git.Log" = .{
        .from = app.shownRef(call.keep).?,
        .offset = 0,
        .limit = limit,
        .order = app.shared.history_options.order,
    } };
}

/// The first page of the search of the history listed, read again after the status of a call that
/// can have moved HEAD or the branch the history shows, or after that branch's first page read
/// again: from the newest commit of the history listed, where the search started from another. It
/// reads as many commits as it found where more were, as `branchAgain` does. Null while no search
/// is shown.
fn searchAgain(comptime op: M.Operation, call: Rt.StepCall(op), app: *const Window) ?M.Next(op) {
    if (!app.searching()) return null;
    const tip = app.searchFrom(call.keep) orelse return null;
    if (eql(tip, app.history.search.from.get() orelse "")) return null;
    const found: []const t.CommitInfo = app.history.search.found.get() orelse &.{};
    return .{ .@"Git.Log" = uim.typed.clone(call.keep, t.HistoryPage{
        .from = tip,
        .offset = 0,
        .limit = @max(t.page_size, @as(u32, @intCast(found.len))),
        .search = app.searchText(),
        .file = app.fileHistory(),
        .author = app.authorHistory(),
    }) };
}

/// Whether a call of `op` reads the first page of the branch the history shows, and the search of
/// the history listed, again after its status: the operations that list `Git.Log` among their
/// effects. Loading a page reads its own, and so do a search, a file's history and one person's.
fn readsBranchAgain(comptime op: M.Operation) bool {
    return op != .@"Op.LoadHistory" and op != .@"Op.ShowBranch" and op != .@"Op.SearchHistory" and
        op != .@"Op.ShowFileHistory" and op != .@"Op.ShowAuthorHistory" and @hasField(M.Next(op), "Git.Log");
}

/// The comparison asked for, read again after the status of a call that can have changed the
/// commits of either branch, whether its command failed or not: the operations that list
/// `Git.Compare` among their effects
/// (docs/adr/index.md#0149, `readsComparisonAgain`).
/// Null while no comparison is asked for.
fn comparedAgain(comptime op: M.Operation, call: Rt.StepCall(op), app: *const Window) ?M.Next(op) {
    const branch = app.history.compare_asked.get() orelse return null;
    return .{ .@"Git.Compare" = .{ .branch = keep(op, call, branch) } };
}

/// Whether a call of `op` reads the comparison asked for again after its status. Loading a
/// comparison reads its own.
fn readsComparisonAgain(comptime op: M.Operation) bool {
    return op != .@"Op.LoadCompare" and @hasField(M.Next(op), "Git.Compare");
}

/// Whether a call of `op` reads the diff that is shown again after its status:
/// a refresh does, and so does an operation that can change what it shows.
/// Loading a diff reads its own, and so does reading the diff of the file left selected alone.
fn readsAgain(comptime op: M.Operation) bool {
    return op != .@"Op.LoadDiff" and op != .@"Op.ReadDiffLeft" and @hasField(M.Next(op), "Git.Diff");
}

/// Whether a call of `op` reads `read` again after its status.
fn readsAgainOf(comptime op: M.Operation, comptime read: ReadAgain) bool {
    return switch (read) {
        .diff => readsAgain(op),
        .comparison => readsComparisonAgain(op),
        .branch, .search => readsBranchAgain(op),
        .reflog => readsReflogAgain(op),
        .refs => readsRefsAgain(op),
        .stash => readsStashAgain(op),
        .tree, .content, .blame => readsTreeAgain(op),
        .authors, .weeks => readsAuthorsAgain(op),
        .issues => readsIssuesAgain(op),
    };
}

/// The diff that is shown, as the selection asks for it now and hiding white space as the diff
/// settings say, if it can have changed: the diff of a file of the working tree that is still a
/// change, or of a file of the stash while there is one. The diff of commits names them by their
/// shas, and reads the same whenever it is read, until white space is hidden or shown: then the
/// diff of a file of theirs is read again too, and a change of the layout reads none. It is asked
/// for while it loads too: what the call that loads it reads may be older.
fn shownAgain(comptime op: M.Operation, call: Rt.StepCall(op), app: *const Window) ?t.DiffRequest {
    const selection = &app.selection;
    const asked = selection.asked.get() orelse return null;
    const path = asked.of().path() orelse return null;
    if (readsNothing(op, call)) return null;
    const whitespace_toggled = comptime op == .@"Op.SaveDiffSettings";
    switch (selection.file_of) {
        .working => if (!app.isChanged(path)) return null,
        .stash => if (!app.stashChanges(path)) return null,
        .commit => if (!whitespace_toggled) return null,
    }
    return app.diffRequest(uim.typed.clone(call.keep, asked.extent));
}

/// The name of the editor or the terminal the request of an open names, as the settings keep it or
/// the shell listed it; null for a request that names none, or one of an id the model doesn't know
/// (docs/adr/index.md#0207).
fn programName(app: *const Window, request: M.Request) ?[]const u8 {
    const open = switch (request) {
        .@"External.Open" => |open| open,
        else => return null,
    };
    const kind: forms.ProgramKind, const id = switch (open) {
        .editor => |in| .{ .editor, in.program orelse return null },
        .terminal => |in| .{ .terminal, in.program orelse return null },
        .gitConfig => |in| .{ .editor, in.program orelse return null },
        else => return null,
    };
    const program = forms.programOf(app.shared.found(), app.shared.settings, kind, id) orelse return null;
    return program.name;
}

/// The folder of the repository, as git names it, that `failed` says git refused as another user's;
/// null for another failure.
fn otherOwner(failed: OpError) ?[]const u8 {
    const data = failed.data orelse return null;
    return switch (data) {
        .@"Repository.OtherOwner" => |folder| folder.path,
        else => null,
    };
}

/// Why git refused the repository at `folder` as another user's, then what git said, if `said` is
/// not empty. The text is allocated in `a`.
fn otherOwnerCause(a: std.mem.Allocator, language: t.Language, folder: []const u8, said: []const u8) []const u8 {
    const why = texts.otherOwner(a, language, folder);
    if (said.len == 0) return why;
    return must(a.print("{s} {s}", .{ why, said }));
}

/// A step ended with `failed`. A command's error waits until the status it
/// left is read, if the operation reads one. A failure of the platform is
/// worded here, from the effect's request and what the platform said
/// (ADR 0065), and so is a failure whose cause lasts, from what the call
/// knows of it and what git said (ADR 0165). A status that fails with
/// `Git.Failed`, `Repository.Missing`, `Repository.Locked` or
/// `Repository.OtherOwner` skips a repository that is gone; only `Git.Failed`
/// becomes a conflict.
fn stepFailed(
    app: *Window,
    comptime op: M.Operation,
    call: Rt.StepCall(op),
    comptime effect: M.Effect,
    failed: OpError,
) M.Next(op) {
    const kept = call.kept;
    const asked = M.requestOf(op, call.step.?);
    const language = app.shared.language;
    const err: OpError = if (texts.shellFailure(
        call.keep,
        language,
        failed.name,
        asked,
        programName(app, asked),
        failed.cause,
    )) |cause| .{
        .name = failed.name,
        .cause = cause,
    } else if (texts.lasts(failed.name)) |lasting| .{
        .name = failed.name,
        .cause = texts.lastingFailure(call.keep, language, lasting, lastingOf(app, op, call), failed.cause),
    } else if (otherOwner(failed)) |folder| .{
        .name = failed.name,
        .cause = otherOwnerCause(call.keep, language, folder, failed.cause),
        // Kept by the call, as its cause is: it may fail with it after a step more.
        .data = .{ .@"Repository.OtherOwner" = .{ .path = keep(op, call, folder) } },
    } else if (refusalWords(call.keep, language, effect, failed)) |words| .{
        .name = failed.name,
        .cause = words,
    } else failed;
    // git refused the repository as another user's: the view of the window that can't open it,
    // and the dialog that adds it while it names the path asked, say so and offer to trust it.
    if (otherOwner(failed)) |folder| switch (op) {
        .@"Op.OpenWindow" => app.untrusted.set(app.gpa, folder),
        .@"Op.AddLocalRepository" => app.adds_untrusted.set(app.gpa, .{ .asked = call.request.path, .folder = folder }),
        else => {},
    };
    // The executor refused the mirrors: the dialog says why on the row it refused, while its list is
    // the one refused.
    if (comptime effect == .@"Git.EditMirrors") if (refusals.mirrorRefusal(failed.name, failed.cause)) |refused| {
        if (!app.dropped(op, call.subject)) app.mirrorsRefused(asked.@"Git.EditMirrors", refused);
    };
    // A fetch or a push of the branch went through, and the sync of the issues after it failed, or
    // the answer to its question: the fetch or the push counts as done, and a notice says the
    // issues were not synced, and why (decided by the person, issue cd5e39f). A cancel ends the
    // call as one does.
    if (err.name != .Cancelled and ofSync(op, call, effect)) {
        if (!app.dropped(op, call.subject)) app.issuesNotSynced(op, call.id, call.task, err);
        return status(app, op, call) orelse end(op, call);
    }
    // The sync's git given up failed, as its helper went just before: the call goes on as after
    // the give-up, which is a cancel of the sync where the person cancelled its question, and the
    // sync that failed already where it couldn't ask.
    if (comptime effect == .@"Git.GiveUp") if (syncGivenUp(op, call)) return succeeded(app, op, call, effect, .{});
    // A close of an issue after a commit that went through failed: the commit counts as done, a
    // notice says the issue was not closed, and why, and the next close follows.
    if (comptime commands.closesIssues(op) and effect == .@"Git.EditIssue") {
        const issue = call.step.?.@"Git.EditIssue".issue;
        if (!app.dropped(op, call.subject)) app.issueNotClosed(op, call.id, call.task, issue, err);
        kept.taken += 1;
        return command(op, call, kept.taken) orelse status(app, op, call) orelse end(op, call);
    }
    // The saved state couldn't be made to name what the call opens: nothing opens (ADR 0138). The
    // status read for it is taken where it is of the working tree the window shows, as of the
    // repository open picked again: it is newer than the one the window holds.
    if (kept.held) |held| {
        app.takeStatus(held);
        return .{ .fail = err };
    }
    // Nor could it be made to name the worktree moved, whose status was unread.
    if (unreadWhereMoved(op, call, effect)) |fails| return .{ .fail = fails };
    if (effect == .@"Git.Status") {
        // A repository that is gone stays in the list. The window's start, and a switch to a
        // repository whose worktree is gone, read its own folder next.
        const looks_for_one = op == .@"Op.OpenWindow" or
            (op == .@"Op.SwitchRepository" and kept.candidates.len > 1);
        const skips = switch (err.name) {
            .@"Git.Failed", .@"Repository.Missing", .@"Repository.Locked", .@"Repository.OtherOwner" => true,
            else => false,
        };
        if (looks_for_one and skips and kept.candidates.len != 0) {
            kept.candidates = kept.candidates[1..];
            return status(app, op, call) orelse noneOpened(op, call);
        }
        if (comptime op == .@"Op.RenameWorktree") if (movedAnyway(app, call, err)) |there| return there;
        // After a command that happened, the status is read once more, and then the call says it
        // is not read: what is shown is from before the command
        // (docs/adr/index.md#0137).
        // A command that was cancelled may have done part of its work; the user stopped the call,
        // so it is not read again.
        if (commandHappened(op, kept)) {
            const cancelled = if (kept.failure) |failure| failure.name == .Cancelled else false;
            if (!kept.status_retried and !cancelled) {
                kept.status_retried = true;
                if (status(app, op, call)) |again| return again;
            }
            // Of the working tree shown, the model says so; one a call makes or opens isn't shown.
            const shown = app.workTree() orelse "";
            if (eql(call.step.?.@"Git.Status".worktree, shown)) kept.status_unread = keep(op, call, err.cause);
            const fails = kept.failure orelse OpError{
                .name = if (texts.lasts(err.name) != null) err.name else .@"Git.Failed",
                .cause = texts.statusUnread(call.keep, app.shared.language, err.cause),
            };
            if (comptime op == .@"Op.RenameWorktree") if (unsavedWhereMoved(app, call)) |open| {
                kept.unread_where_moved = fails;
                return .{ .@"State.Open" = open };
            };
            return .{ .fail = fails };
        }
        return .{ .fail = kept.failure orelse err };
    }
    if (kept.status_read) {
        // The diff that is shown, or the comparison, read again after the commands of an operation
        // that changes the repository says nothing of them: it stays as it is, and the call ends as
        // they did.
        const after_commands = comptime if (readOf(effect)) |read|
            readsAgainOf(op, read) and (read != .diff or op != .@"Op.RefreshStatus")
        else
            false;
        if (after_commands) return readAfter(app, op, call, effect);
        return .{ .fail = err };
    }
    // A write of the issues that failed reads them again, as they are now, which another may have
    // changed, and the call fails with its error; a read after a write that failed fails with the
    // write's, and one after a write that ended ends the call, which keeps what was read; the refs
    // are read between the write and the issues where they are wanted (`issuesAfterWrite`)
    // (docs/adr/0286-issues-are-an-area-of-the-window.md).
    if (comptime writesIssues(op)) {
        // The refs read after the write say nothing of themselves: the issues follow.
        if (effect == .@"Git.Refs") return .@"Git.Issues";
        if (effect != .@"Git.Issues") {
            // A description edited since it was read is worded for the person, who sees it next.
            const changed = err.name == .@"Issue.Changed";
            const cause = if (changed) plain(app.shared.language, .description_changed) else keep(op, call, err.cause);
            kept.failure = .{ .name = err.name, .cause = cause };
            return issuesAfterWrite(app, op, call);
        }
        return end(op, call);
    }
    // A removal whose folder stays, or that the saved state didn't take, changed nothing to read
    // (docs/adr/index.md#0122).
    if (op == .@"Op.RemoveRepository") return .{ .fail = err };
    // A command of a commit that fills the index failed: the index is set back before the status
    // is read. If that fails too, the call fails with the first error.
    const setting_back = effect == .@"Git.ResetIndex" and kept.failure != null;
    // A restore after a command that failed fails too: the call ends with the command's error, and
    // its cause says both (ADR 0218).
    if (kept.restoring) if (kept.failure) |command_failed| {
        const both = must(call.keep.print("{s}\n{s}", .{ command_failed.cause, err.cause }));
        kept.failure = .{ .name = command_failed.name, .cause = both };
        return status(app, op, call) orelse .{ .fail = kept.failure.? };
    };
    // A command given up that failed before, as its helper went while its question waited, fails
    // the call with its own failure, as after the answer.
    if (!setting_back) kept.failure = .{
        .name = err.name,
        .cause = keep(op, call, err.cause),
        .data = err.data,
    };
    // The sizes of the files, read before the index is touched, leave nothing in it to set back.
    if (effect != .@"Git.ResetIndex" and effect != .@"Git.LargeFiles") {
        if (indexSetBack(op, call)) |reset| return reset;
    }
    return status(app, op, call) orelse .{ .fail = kept.failure.? };
}

/// The read of the status at the new folder of the worktree a call of `Op.RenameWorktree` moves,
/// where git said the move failed and the status of the old folder, which the window shows, failed
/// with `failed` as one that is gone: git moves the folder before it writes where the worktree is,
/// and a write that fails after it leaves the folder moved. Null where the call reads it there
/// already, and where the window shows another working tree.
fn movedAnyway(
    app: *const Window,
    call: Rt.StepCall(.@"Op.RenameWorktree"),
    failed: OpError,
) ?M.Next(.@"Op.RenameWorktree") {
    const kept = call.kept;
    const r = call.request;
    if (kept.moved_failing != null or failed.name != .@"Repository.Missing") return null;
    const failure = kept.failure orelse return null;
    if (kept.taken != 0) return null;
    if (!eql(call.step.?.@"Git.Status".worktree, r.worktree)) return null;
    const repository = r.keptOpenBy orelse return null;
    kept.moved_failing = failure;
    return statusOf(app, .@"Op.RenameWorktree", call, .{ .repository = repository, .worktree = r.path });
}

/// What a call of `Op.RenameWorktree` fails with once the saved state was made to name the worktree
/// moved, or couldn't be: the failure of the read of its status at its new folder, as it would
/// have failed without the save. Null for another step, and where that read went through.
fn unreadWhereMoved(comptime op: M.Operation, call: Rt.StepCall(op), comptime effect: M.Effect) ?OpError {
    if (comptime op != .@"Op.RenameWorktree" or effect != .@"State.Open") return null;
    return call.kept.unread_where_moved;
}

/// What the saved state is made to name where the status of the worktree a call of
/// `Op.RenameWorktree` moved couldn't be read at its new folder, which the window shows: the worktree
/// there, as after a read there that went through, with the URL the saved state holds of its
/// repository. Null where it was asked once already, where the window shows another working tree,
/// and where the saved state names it there.
fn unsavedWhereMoved(app: *const Window, call: Rt.StepCall(.@"Op.RenameWorktree")) ?t.OpenRepository {
    const op = .@"Op.RenameWorktree";
    const kept = call.kept;
    const r = call.request;
    if (kept.unread_where_moved != null) return null;
    if (!eql(call.step.?.@"Git.Status".worktree, r.path)) return null;
    if (!eql(app.workTree() orelse return null, r.path)) return null;
    const repository = r.keptOpenBy orelse return null;
    const open = keptOpen(app, op, call, repository, r.path);
    if (names(kept.saved, open)) return null;
    return open;
}

/// Whether the step of a call of `op` that ended is the read of the status at the new folder of a
/// worktree git said it failed to move (`movedAnyway`).
pub fn readWhereMoved(comptime op: M.Operation, call: Rt.StepCall(op)) bool {
    if (comptime op != .@"Op.RenameWorktree") return false;
    if (call.kept.moved_failing == null) return false;
    return switch (call.step orelse return false) {
        .@"Git.Status" => |read| eql(read.worktree, call.request.path),
        else => false,
    };
}

/// Whether the step `effect` that ended of a call of `op` is the sync of the issues behind a fetch,
/// a pull or a push, or the answer to its question: one whose failure leaves the call done.
fn ofSync(comptime op: M.Operation, call: Rt.StepCall(op), comptime effect: M.Effect) bool {
    if (comptime writesIssues(op)) return false;
    return syncStep(op, call, effect);
}

/// Whether the `Git.GiveUp` that ended of a call of `op` gave up the sync of the issues behind a
/// fetch, a pull or a push: one whose question ended with the call's failure, and is still the
/// command at `kept.taken`, or one that couldn't ask, which failed as a sync does and counted as
/// taken, with no failure of the call's.
fn syncGivenUp(comptime op: M.Operation, call: Rt.StepCall(op)) bool {
    if (comptime writesIssues(op) or !@hasField(M.Next(op), "Git.SyncIssues")) return false;
    const kept = call.kept;
    const given_up = if (kept.failure != null) kept.taken else if (kept.taken != 0) kept.taken - 1 else return false;
    const asking = command(op, call, given_up) orelse return false;
    return asking == .@"Git.SyncIssues";
}

/// Whether the step `effect` that ended of a call of `op` is a sync of the issues, or the answer to
/// its question: Sync Issues' own, or one behind a fetch, a pull or a push.
fn syncStep(comptime op: M.Operation, call: Rt.StepCall(op), comptime effect: M.Effect) bool {
    if (comptime !@hasField(M.Next(op), "Git.SyncIssues")) return false;
    return switch (effect) {
        .@"Git.SyncIssues" => true,
        .@"Git.Answer" => if (askedBy(op, call)) |command_asked| command_asked == .@"Git.SyncIssues" else false,
        else => false,
    };
}

/// The words in `language`, allocated in `a`, of the refusal `failed` is, of an edit of the mirrors
/// or of the workflow states, which the executor of `effect` refused with the error of its reason
/// and the name it refused as its cause (`refusals`); null for a failure that is none.
fn refusalWords(a: std.mem.Allocator, language: t.Language, comptime effect: M.Effect, failed: OpError) ?[]const u8 {
    return switch (effect) {
        .@"Git.EditMirrors" => if (refusals.mirrorRefusal(failed.name, failed.cause)) |refused|
            texts.mirrorRefusal(a, language, refused)
        else
            null,
        .@"Git.EditWorkflowStates" => if (refusals.workflowRefusal(failed.name, failed.cause)) |refused|
            texts.workflowRefusal(a, language, refused)
        else
            null,
        else => null,
    };
}

/// What a failure whose cause lasts is about, as the call knows it (ADR 0165): the working tree the
/// step ran in; the command that talks to a remote, with the branch a push or a deletion on the
/// remote is of; and the remote it talked to, the URL a clone names, the remote a fetch of one
/// remote names, or the remote of the branch the model shows where a fetch, a pull or a push is of
/// that branch.
fn lastingOf(app: *const Window, comptime op: M.Operation, call: Rt.StepCall(op)) texts.Lasting {
    const stepped = M.requestOf(op, call.step.?);
    const request = switch (stepped) {
        // The answer to a command's question, and its giving up, fail as the command does (ADR 0252).
        .@"Git.Answer", .@"Git.GiveUp" => askedBy(op, call) orelse stepped,
        else => stepped,
    };
    const of_subject = if (call.subject) |subject| subject.repository else null;
    return switch (request) {
        .@"Git.Status" => |read| .{ .repository = read.worktree },
        .@"Git.Clone" => |clone| .{ .remote = .{ .url = clone.source }, .command = .clone },
        .@"Git.Fetch", .@"Git.Pull" => |of| .{
            .repository = of_subject,
            .remote = switch (of.remotes) {
                .ofBranch => shownRemote(app, op, call, of.branch),
                .named => |name| .{ .name = name },
                .all => null,
            },
            .command = .fetch,
        },
        .@"Git.Push" => |push| .{
            .repository = of_subject,
            .remote = if (push.to) |to| .{ .name = to.remote } else shownRemote(app, op, call, push.branch),
            .command = .push,
            .branch = push.branch,
        },
        .@"Git.BranchDelete" => |deletion| .{
            .repository = of_subject,
            .command = if (deletion.deleteRemote) .deletion else null,
            .branch = deletion.branch,
        },
        .@"Git.SyncIssues" => |of| .{
            .repository = of_subject,
            .remote = shownRemote(app, op, call, of.branch),
            .command = .syncIssues,
        },
        else => .{ .repository = of_subject },
    };
}

/// The remote of `branch`, as the model's status names it, where the call is made for the working
/// tree shown and `branch` is its current branch.
fn shownRemote(
    app: *const Window,
    comptime op: M.Operation,
    call: Rt.StepCall(op),
    branch: ?[]const u8,
) ?texts.Lasting.Remote {
    if (app.dropped(op, call.subject)) return null;
    const s = app.st();
    if (!s.remote or !eql(s.branch, branch orelse "")) return null;
    return .{ .name = s.remoteName orelse return null };
}

/// Whether a command of a call of `op` happened before the status it reads: one ended, or failed,
/// or was cancelled, which may have left part of its work. Loading the app's state, opening a window
/// and loading a diff run no command.
fn commandHappened(comptime op: M.Operation, kept: *const Kept) bool {
    switch (op) {
        .@"Op.LoadAppState", .@"Op.OpenWindow", .@"Op.LoadDiff" => return false,
        else => return kept.failure != null or kept.taken != 0,
    }
}

/// No repository opened of those a call looked for, or there was none to look for. A removal is
/// saved with none current (ADR 0138); the start leaves the one the saved state names, which
/// opens once its folder is back.
fn noneOpened(comptime op: M.Operation, call: Rt.StepCall(op)) M.Next(op) {
    if (comptime op == .@"Op.RemoveRepository") if (!call.kept.status_read) {
        call.kept.status_read = true;
        return .{ .@"State.Forget" = .{ .repository = call.request.repository } };
    };
    return .done;
}

/// The step a call asks for in place of `asked` once it stops, its window closing or the app
/// quitting (docs/adr/0237-a-call-of-a-window-that-closes-hears-how-its-effect-ended.md): no
/// read, since the status of a working tree no window shows is read when one shows it, and in
/// its place what records what the call did, else the end. A command it asks for runs: told to
/// stop, the executor runs one that writes to its end, and kills one that talks to a remote. The
/// sync of the issues behind a fetch, a pull or a push, the last of its commands, is left out too:
/// no window waits for it.
fn stopped(app: *const Window, comptime op: M.Operation, call: Rt.StepCall(op), asked: M.Next(op)) M.Next(op) {
    if (comptime @TypeOf(call.kept.*) != Kept) return asked;
    const read = switch (asked) {
        inline else => |_, tag| comptime if (effectOf(tag)) |effect|
            readsOnly(effect) or (effect == .@"Git.SyncIssues" and !writesIssues(op))
        else
            false,
    };
    if (!read) return asked;
    return recordOf(app, op, call) orelse end(op, call);
}

/// Whether the step of `effect` is a read that follows a call's commands: the status, the diff
/// shown, the comparison, the history, the reflog, every ref, the files of the stash selected, the
/// files of the area Files, the authors, the issues, the commits related to one and those that name
/// them.
fn readsOnly(comptime effect: M.Effect) bool {
    return switch (effect) {
        .@"Git.Status",
        .@"Git.Diff",
        .@"Git.Log",
        .@"Git.Compare",
        .@"Git.Reflog",
        .@"Git.Refs",
        .@"Git.Files",
        .@"Git.FileContent",
        .@"Git.Blame",
        .@"Git.Authors",
        .@"Git.StashEntryFiles",
        .@"Git.Issues",
        .@"Git.IssueCommits",
        .@"Git.NamingCommits",
        .@"Git.AuthorWeeks",
        => true,
        else => false,
    };
}

/// What records what a call that stops did, where the status would have come first: the saved
/// state names a repository a clone, a new repository or one added made, once its git ended
/// with no error, which the list then holds and no window opens. Null where nothing is to be
/// recorded, or it was. A removal reads a status only where it removes another repository than
/// the window's, which it forgot among its commands; it forgets the window's own with no status
/// read (`noneOpened`). A switch
/// of repository or worktree records nothing here: it runs no command and knows what opens from
/// its status alone, so one stopped before the status showed nothing and wrote nothing, and the
/// saved state names what is shown (ADR 0138); one that read it asks `State.Open`, which is no
/// read, as it would have, and its window takes nothing of it. A repository GitDesk knows is
/// recorded already, with the worktree it keeps open.
fn recordOf(app: *const Window, comptime op: M.Operation, call: Rt.StepCall(op)) ?M.Next(op) {
    const kept = call.kept;
    // A status held waits for the saved state to name what it opens, which is no read.
    Always.at(.held_status_waits_for_the_save, kept.held == null);
    if (kept.failure != null) return null;
    if (comptime op == .@"Op.RemoveRepository") {
        // The status read is of the window's repository, which a removal of another reads: the
        // one removed was forgotten among the commands.
        Always.at(.removal_of_another_keeps_the_own_saved, kept.saved != null);
        return null;
    }
    if (comptime !@hasField(M.Next(op), "State.Open")) return null;
    const made: []const u8 = switch (op) {
        .@"Op.CloneRepository" => if (kept.taken != 0) call.request.path else return null,
        .@"Op.CreateRepository", .@"Op.AddLocalRepository" => kept.top orelse return null,
        else => return null,
    };
    // A call that records reads nothing after its status, nor after it recorded: it comes here
    // before either.
    Always.at(.recorded_before_the_status_is_read, !kept.status_read);
    if (folds.madeKnown(app, op, .{ .repository = made })) return null;
    kept.status_read = true;
    // A clone's remote is the URL it cloned from; what another made is read once it opens.
    const url = if (op == .@"Op.CloneRepository") forms.savedUrl(call.keep, call.request.source) else null;
    return .{ .@"State.Open" = .{ .repository = made, .url = url } };
}

/// The error a call fails with after the status `after` was read: a conflict
/// if the command stopped at one, or at a patch that is not applied, and the operation can
/// (docs/adr/index.md#0177), or a stash restored
/// after a command that failed left conflicts (`restored`, ADR 0218).
fn conflictOr(comptime op: M.Operation, failure: OpError, after: t.Status, restored: bool) OpError {
    if (!canConflict(op) and !restored) return failure;
    if (failure.name != .@"Git.Failed") return failure;
    if (after.conflicts.len == 0 and !after.patchNotApplied) return failure;
    return .{ .name = .@"Git.MergeConflict", .cause = failure.cause };
}

// ---- the status that ends a call's commands ----

/// Whether a call of `op` reads nothing, neither the status nor what follows it: a change of the
/// layout of a diff, whose rows are made of the diff held, and the graph shown or hidden, whose
/// rows are made of the commits held.
fn readsNothing(comptime op: M.Operation, call: Rt.StepCall(op)) bool {
    return switch (op) {
        .@"Op.SaveDiffSettings" => call.action != .@"diffSettings.hideWhitespace.toggle",
        .@"Op.SaveHistoryOptions" => call.action != .@"history.order.set",
        else => false,
    };
}

/// The status that ends a call of `op`, once its commands ended: of the
/// repository it acts on or makes current. Null for an operation without one,
/// and once it was read.
fn status(app: *const Window, comptime op: M.Operation, call: Rt.StepCall(op)) ?M.Next(op) {
    if (comptime !@hasField(M.Next(op), "Git.Status")) return null;
    const kept = call.kept;
    if (kept.status_read) return null;
    if (readsNothing(op, call)) return null;
    // The working tree read in, and the repository of the list it is of (ADR 0244).
    if (comptime looksAmongCandidates(op)) {
        if (kept.candidates.len == 0) return null;
        return statusOf(app, op, call, kept.candidates[0]);
    }
    const read: ?t.OpenRepository = switch (op) {
        .@"Op.CreateRepository",
        .@"Op.AddLocalRepository",
        .@"Op.RelocateRepository",
        => if (kept.top) |top| .{ .repository = top } else null,
        .@"Op.CloneRepository" => .{ .repository = call.request.path },
        .@"Op.SwitchWorktree", .@"Op.ArriveInWorktree" => call.request,
        // The working tree the window shows, at its new folder where it was the one moved.
        .@"Op.RenameWorktree" => listedOf(app, app.workTree() orelse return null),
        else => if ((call.subject orelse return null).repository) |tree| listedOf(app, tree) else null,
    };
    return statusOf(app, op, call, read orelse return null);
}

/// The read of the status of the working tree `of`, of the repository of the list `of.repository`,
/// that ends a call of `op`.
fn statusOf(app: *const Window, comptime op: M.Operation, call: Rt.StepCall(op), of: t.OpenRepository) M.Next(op) {
    const worktree = of.worktree orelse of.repository;
    // A path that came in empty was refused where it came in (check.zig).
    Always.at(.paths_opened_not_empty, worktree.len != 0 and of.repository.len != 0);
    // The status says which of the tags that wait for a push are gone (ADR 0253): of the repository
    // located, those it had at its old folder, which go with it to the new one.
    const listed = if (comptime op == .@"Op.RelocateRepository") call.request.repository else of.repository;
    const tags = ofListings(call.keep, app, .tags, listed, worktree);
    // And which of the branches pinned are (ADR 0293).
    const pinned = ofListings(call.keep, app, .pinned, listed, worktree);
    // The counts of the branches the window holds of this working tree are not counted again.
    const counted = uim.typed.clone(call.keep, app.countedBranches(call.keep, worktree));
    return .{ .@"Git.Status" = .{
        .worktree = worktree,
        .repository = of.repository,
        .tags = tags,
        .pinned = pinned,
        .counted = counted,
        .commits = app.commitsToRead(worktree),
        .order = app.shared.history_options.order,
    } };
}

/// The tags that wait for a push, or the branches pinned, that the list keeps of the working tree
/// `worktree`, in `a`: of `listed`, the repository of the list it is read as, and of each other a
/// window may show it as, the one listed at its folder and those that keep it open. Every window
/// that shows the working tree takes the status read (`App.shareStatus`), and finds which of its
/// own are gone among them.
fn ofListings(
    a: std.mem.Allocator,
    app: *const Window,
    kind: enum { tags, pinned },
    listed: []const u8,
    worktree: []const u8,
) []const []const u8 {
    var repositories: std.ArrayList([]const u8) = .empty;
    must(repositories.append(a, listed));
    if (!eql(worktree, listed)) must(repositories.append(a, worktree));
    for (app.shared.open_worktrees.get() orelse &.{}) |open| {
        if (eql(open.worktree, worktree) and !forms.contains(repositories.items, open.repository))
            must(repositories.append(a, open.repository));
    }
    var all: std.ArrayList([]const u8) = .empty;
    for (repositories.items) |repository| {
        const kept = switch (kind) {
            .tags => app.shared.tagsWaiting(repository),
            .pinned => app.shared.pinnedOf(repository),
        };
        for (kept) |name| if (!forms.contains(all.items, name)) must(all.append(a, must(a.dupe(u8, name))));
    }
    return all.items;
}

/// The working tree `tree` with the repository of the list it is of: the current repository where
/// `tree` is the one open, else the repository a window has it open in, else `tree` itself.
fn listedOf(app: *const Window, tree: []const u8) t.OpenRepository {
    if (app.workTree()) |shown| if (eql(shown, tree)) {
        const current = app.current.get().?;
        return .{ .repository = current, .worktree = if (eql(current, tree)) null else tree };
    };
    for (app.shared.open_worktrees.get() orelse &.{}) |open| {
        if (eql(open.worktree, tree)) return .{ .repository = open.repository, .worktree = tree };
    }
    return .{ .repository = tree };
}

/// What the saved state names of the repository `repository`: that one with the worktree the model
/// knows it keeps open, and the URL of its default remote, where the list holds it; null where it
/// doesn't.
fn savedOpen(
    app: *const Window,
    comptime op: M.Operation,
    call: Rt.StepCall(op),
    repository: []const u8,
) ?t.OpenRepository {
    if (!forms.contains(app.repositoryList(), repository)) return null;
    return keptOpen(app, op, call, repository, app.openWorktreeOf(repository));
}

/// The repository `repository` with the worktree `worktree` open, or its own folder for null, and
/// the URL of its default remote, which the saved state names: kept for the call.
fn keptOpen(
    app: *const Window,
    comptime op: M.Operation,
    call: Rt.StepCall(op),
    repository: []const u8,
    worktree: ?[]const u8,
) t.OpenRepository {
    const url = app.shared.remoteUrlOf(repository);
    return .{
        .repository = keep(op, call, repository),
        .worktree = if (worktree) |w| keep(op, call, w) else null,
        .url = if (url) |u| keep(op, call, u) else null,
    };
}

/// Adds to `candidates` the repository `repository` with the worktree it had open, if any, and then
/// with its own folder, which opens if that worktree is gone.
fn openOrOwn(
    app: *const Window,
    comptime op: M.Operation,
    call: Rt.StepCall(op),
    candidates: *std.ArrayList(t.OpenRepository),
    repository: []const u8,
) void {
    const path = keep(op, call, repository);
    if (app.openWorktreeOf(repository)) |worktree| {
        must(candidates.append(call.keep, .{ .repository = path, .worktree = keep(op, call, worktree) }));
    }
    must(candidates.append(call.keep, .{ .repository = path }));
}

/// The status that ends a call. An operation that makes a repository
/// current makes it so first, unless a command of it failed; one that reopens its window with it
/// hands it over to that window.
fn takeStatus(app: *Window, comptime op: M.Operation, call: Rt.StepCall(op), s: t.Status) void {
    if (call.kept.failure == null) if (opening(op, call, s)) |open| {
        // The repository located is kept at its folder, as the saved state keeps it now.
        if (comptime op == .@"Op.RelocateRepository") folds.relocated(app, .{
            .repository = call.request.repository,
            .to = open.repository,
        });
        if (comptime folds.handsOver(op)) {
            // What a clone, a create or an add made, its window takes once the call is done.
            if (comptime op != .@"Op.SwitchRepository") call.kept.opens = keep(op, call, open.repository);
            if (folds.madeKnown(app, op, open)) return if (!call.stopping) folds.openedAgain(app);
            // Stopping, its window closes or the app quits: the list takes it, and no window opens it.
            if (call.stopping) return folds.listed(app, open, true);
            folds.handOver(app, open, s);
            // The window that opens a clone says the step of Git LFS that failed after it.
            if (comptime op == .@"Op.CloneRepository") if (call.kept.lfs_failed) |failed| {
                var handed = app.shared.handoff.get().?;
                handed.lfsFailed = failed;
                app.shared.handoff.set(app.gpa, handed);
            };
            return;
        }
        // A window that opens one the list doesn't hold, as a removal that ran before its start
        // forgot it, saved it first: the list holds it again, as the saved state does.
        folds.opened(app, open, op != .@"Op.RemoveRepository");
    };
    // The branch the history shows, renamed, is shown by its new name (ADR 0215).
    if (op == .@"Op.RenameBranch" and call.kept.failure == null) if (app.shownLocal()) |shown| {
        const r = call.request;
        if (eql(shown, r.branch) and forms.contains(s.branches, r.name)) app.history.branch.set(app.gpa, r.name);
    };
    app.takeStatus(s);
}

// ---- what the operations are ----

/// Operations that act on the repository that is current when they are made:
/// without one, they fail at their first step.
fn actsOnCurrent(comptime op: M.Operation) bool {
    return switch (op) {
        .@"Op.LoadAppState",
        .@"Op.SaveWindows",
        .@"Op.CompleteWelcome",
        .@"Op.SaveSettings",
        .@"Op.CompareImages",
        .@"Op.ListPrograms",
        .@"Op.OpenExternal",
        .@"Op.OpenHelp",
        .@"Op.OpenLink",
        .@"Op.CopyToClipboard",
        .@"Op.OpenConflictExternally",
        .@"Op.OpenFromOutside",
        .@"Op.InstallCommandLineTool",
        .@"Op.ExportLog",
        .@"Op.TrustRepository",
        .@"Op.TrustMissingRepository",
        => false,
        else => !core.isRepositoryOp(op),
    };
}

/// Operations that can stop at conflicts and say so with `Git.MergeConflict`: those whose errors
/// route it, but a switch, whose `Git.Switch` stops at no conflict of its own and conflicts only
/// where the changes it restores do (`conflictOr`'s `restored`).
fn canConflict(comptime op: M.Operation) bool {
    return routesError(op, .@"Git.MergeConflict") and !@hasField(M.Next(op), "Git.Switch");
}

/// Whether an error route of `op`'s own routes `err`.
fn routesError(comptime op: M.Operation, comptime err: M.Error) bool {
    for (M.machine.operations[@backingInt(op)].errors) |route| {
        if (route.@"error") |routed| if (routed == @backingInt(err)) return true;
    }
    return false;
}
