//! What a window reads of its local branches from the status it holds: the tip of each, the
//! stack it is in and a restack of it (docs/adr/0299-a-branch-is-stacked-on-its-parent.md), and
//! the review of the branches, those fully merged or stale, with the branches it has picked
//! (docs/decisions.md). The functions are the window's (`core.Window`), which names each.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../app.zig");
const forms = @import("forms.zig");
const t = core.t;
const must = uim.must;
const eql = core.eql;
/// The model of the window whose branches these are.
const Window = core.Window;

/// How long a branch goes without a commit before it is stale: six months, Tower's default
/// (docs/decisions.md).
const stale_after: i64 = 183 * std.time.ms_per_day;

/// What the status says of the tip of the local branch `branch`: when it was committed and whether
/// it is fully merged into the default branch; null for a branch without a commit.
pub fn branchTip(app: *const Window, branch: []const u8) ?t.BranchTip {
    for (app.st().branchTips) |tip| if (eql(tip.branch, branch)) return tip;
    return null;
}

/// The branch the local branch `branch` is stacked on, its parent, as git's config names it; null
/// for none (docs/adr/0299-a-branch-is-stacked-on-its-parent.md).
pub fn parentOf(app: *const Window, branch: []const u8) ?[]const u8 {
    return (branchTip(app, branch) orelse return null).parent;
}

/// Whether `branch` can be stacked on `parent`: another local branch, not stacked on `branch`,
/// itself or through others, as a stack has no loop.
pub fn canStackOn(app: *const Window, branch: []const u8, parent: []const u8) bool {
    if (eql(branch, parent) or !forms.contains(app.st().branches, parent)) return false;
    var at: []const u8 = parent;
    // Each step goes down to a parent; a loop in git's config, which GitDesk wrote not, ends it.
    for (0..app.st().branchTips.len + 1) |_| {
        at = parentOf(app, at) orelse return true;
        if (eql(at, branch)) return false;
    }
    return false;
}

/// The steps of the line of `branch`, the highest first: `branch` onto its parent, and each
/// parent onto its own, down to the first whose parent has no parent; none where `branch` has
/// none.
const Line = struct {
    app: *const Window,
    /// The branch of the next step; null once the line ends.
    at: ?[]const u8,
    /// The steps it may take yet: a loop in git's config, which GitDesk wrote not, ends it.
    left: usize,

    fn of(app: *const Window, branch: []const u8) Line {
        return .{ .app = app, .at = branch, .left = app.st().branchTips.len };
    }

    fn next(line: *Line) ?t.RestackStep {
        const at = line.at orelse return null;
        if (line.left == 0) return null;
        line.left -= 1;
        const tip = branchTip(line.app, at) orelse return null;
        const parent = tip.parent orelse return null;
        line.at = if (parentOf(line.app, parent) == null) null else parent;
        return .{ .branch = at, .parent = parent, .base = tip.base };
    }
};

/// The branches a restack of `branch` brings onto their parents, the lowest first: `branch` and
/// those under it, down to the first whose parent has no parent; none where `branch` has none.
pub fn restackLine(app: *const Window, a: Allocator, branch: []const u8) []const t.RestackStep {
    var steps: std.ArrayList(t.RestackStep) = .empty;
    var line: Line = .of(app, branch);
    while (line.next()) |step| must(steps.append(a, step));
    std.mem.reverse(t.RestackStep, steps.items);
    return steps.items;
}

/// What keeps a restack of `branch` from starting: none to restack, a
/// branch of its line checked out in another worktree, which git's rebase can't check out, or
/// every branch of it on its parent's tip, at the commit it was last on its parent at; null where
/// nothing does.
pub fn restackWithheld(app: *const Window, branch: []const u8) ?t.RestackHeld {
    if (parentOf(app, branch) == null) return .noParent;
    var behind = false;
    var line: Line = .of(app, branch);
    while (line.next()) |step| {
        if (!eql(step.branch, app.st().branch) and app.otherWorktreeOf(step.branch) != null) return .inWorktree;
        if (!eql(tipOf(app, step.parent), step.base orelse "")) behind = true;
    }
    return if (behind) null else .upToDate;
}

/// Whether a restack of `branch` writes again a branch of its line that tracks a branch of a
/// remote, as a rebase warns of the force push a push of it then requires; false for none.
pub fn restackRewritesUpstream(app: *const Window, branch: []const u8) bool {
    var line: Line = .of(app, branch);
    while (line.next()) |step| if (app.isPublished(step.branch)) return true;
    return false;
}

/// The commit the local branch `branch` points to, as the status counted it; empty where it
/// didn't.
fn tipOf(app: *const Window, branch: []const u8) []const u8 {
    for (app.st().branchCounts) |count| if (eql(count.branch, branch)) return count.tip;
    return "";
}

/// The tip `tip` was committed `stale_after` or more before the model's time.
pub fn isStale(app: *const Window, tip: t.BranchTip) bool {
    return tip.committed != 0 and app.shared.now -| tip.committed *| std.time.ms_per_s >= stale_after;
}

/// The branches the review of the branches lists, in git's order: those fully merged into the
/// default one and those stale, but the default one and those a working tree has checked out,
/// the one open or another, which git deletes not (docs/decisions.md).
pub fn reviewedBranches(app: *const Window, a: Allocator) []const t.BranchTip {
    var out: std.ArrayList(t.BranchTip) = .empty;
    for (app.st().branchTips) |tip| if (reviews(app, tip)) must(out.append(a, tip));
    return out.items;
}

/// The branches the review of the branches has picked that it lists, in its order.
pub fn reviewPicks(app: *const Window, a: Allocator) []const t.BranchTip {
    const picks = app.review_picks.get() orelse &.{};
    var out: std.ArrayList(t.BranchTip) = .empty;
    for (app.reviewedBranches(a)) |tip| if (forms.contains(picks, tip.branch)) must(out.append(a, tip));
    return out.items;
}

/// The review of the branches opens with the branches it lists that are fully merged picked, as
/// Tower deletes those with one click.
pub fn pickMergedForReview(app: *Window) void {
    var merged: std.ArrayList([]const u8) = .empty;
    defer merged.deinit(app.gpa);
    for (app.st().branchTips) |tip| if (tip.merged and reviews(app, tip)) must(merged.append(app.gpa, tip.branch));
    app.review_picks.set(app.gpa, merged.items);
}

/// The review of the branches has a branch picked that it lists.
pub fn reviewPicked(app: *const Window) bool {
    const picks = app.review_picks.get() orelse return false;
    for (app.st().branchTips) |tip| if (forms.contains(picks, tip.branch) and reviews(app, tip)) return true;
    return false;
}

/// The review of the branches lists the branch of `tip`: fully merged or stale, and neither the
/// default branch nor one a working tree has checked out.
fn reviews(app: *const Window, tip: t.BranchTip) bool {
    const s = app.st();
    if (!tip.merged and !app.isStale(tip)) return false;
    if (eql(tip.branch, s.defaultBranch) or eql(tip.branch, s.branch)) return false;
    return app.otherWorktreeOf(tip.branch) == null;
}

/// The box of `branch` in the review of the branches ticked, or cleared where it is ticked. A
/// branch the review doesn't list is left as it is.
pub fn toggleReviewPick(app: *Window, branch: []const u8) void {
    const tip = app.branchTip(branch) orelse return;
    if (!reviews(app, tip)) return;
    const picked = forms.contains(app.review_picks.get() orelse &.{}, branch);
    app.review_picks.setAllBut(app.gpa, &.{}, branch, if (picked) null else branch);
}
