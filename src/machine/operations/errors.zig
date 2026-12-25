//! The routes of errors that operations of more than one area take.

const uim = @import("uim");

/// A payload that names what the view doesn't hold, as a part of a text that is no link: the view
/// stays as it was, and says nothing.
pub const invalid_input_stays: []const uim.def.ErrorRoute = &.{
    .{ .name = .@"Input.Invalid", .do = .stay, .quiet = true },
};

/// A save panel or an open panel cancelled ends the call, and closes what it was asked from, with no
/// error.
pub const cancelled_ends: []const uim.def.ErrorRoute = &.{
    .{ .name = .Cancelled, .do = .back, .quiet = true },
};

/// A call that stops at a conflict shows the conflicts in their dialog, in place of the top view.
pub const conflict_opens_dialog: []const uim.def.ErrorRoute = &.{
    .{ .name = .@"Git.MergeConflict", .do = .replace(.ConflictsDialog) },
};

/// A call of a form that merges: a form the core refuses stays open, and a merge that stops at a
/// conflict shows the conflicts in their dialog, in place of the top view.
pub const merge_form: []const uim.def.ErrorRoute = &[_]uim.def.ErrorRoute{
    .{ .name = .@"Form.Invalid", .do = .stay },
} ++ conflict_opens_dialog;

/// A call whose restore of the changes conflicts closes the dialogs and shows the changes, whose
/// banner opens the conflicts.
pub const conflict_shows_changes: []const uim.def.ErrorRoute = &.{
    .{ .name = .@"Git.MergeConflict", .do = .to(.ChangesView) },
};

/// A push the remote refuses, as it holds commits the branch lacks, opens the dialog that says so.
pub const push_rejected: []const uim.def.ErrorRoute = &.{
    .{ .name = .@"Git.PushRejected", .do = .to(.PushRejectedDialog) },
};

/// A call that stashed and stops at a conflict: `StashConflict.Route` chooses what shows the
/// conflicts once the top view closed.
pub const conflict_after_stash: []const uim.def.ErrorRoute = &.{
    .{ .name = .@"Git.MergeConflict", .do = .replace(.@"StashConflict.Route") },
};

/// A call of a form confirmed in a dialog over it: a form the core refuses closes the dialog, and
/// the form under it shows why on its field; a conflict shows in its dialog.
pub const form_confirmed: []const uim.def.ErrorRoute = &[_]uim.def.ErrorRoute{
    .{ .name = .@"Form.Invalid", .do = .back },
} ++ conflict_opens_dialog;

/// A call of a form confirmed in the question to stash, and in the one that overwrites the
/// branch's stash over it: a form the core refuses closes the questions, and the form under them
/// shows why on its field (`StashRefused.Route`); a conflict shows as `conflict_after_stash` says.
pub const form_after_stash: []const uim.def.ErrorRoute = &[_]uim.def.ErrorRoute{
    .{ .name = .@"Form.Invalid", .do = .replace(.@"StashRefused.Route") },
} ++ conflict_after_stash;
