//! The errors an edit of the mirrors and of the workflow states is refused with, before anything is
//! written: one per reason of its refusal (`t.MirrorRefusal`, `t.WorkflowRefusal`), whose cause is
//! the name it is refused for, not words. The executor fails with them, and the app core words the
//! refusal they carry in the session's language. `src/machine.zig` hands `Of` the compiled
//! machine, so this file imports no machine; the operation that edits the mirrors routes the
//! errors by their names, `mirrorErrorName`.

const std = @import("std");
const t = @import("../types.zig");

/// The name of the error an edit of the mirrors refused for `reason` fails with, which the
/// machine's declaration routes before the machine is compiled.
pub fn mirrorErrorName(comptime reason: t.MirrorRefusal.Reason) @EnumLiteral() {
    return switch (reason) {
        .unnamed => .@"Issue.MirrorUnnamed",
        .invalidName => .@"Issue.MirrorNameInvalid",
        .invalidAlias => .@"Issue.MirrorAliasInvalid",
        .repeated => .@"Issue.MirrorRepeated",
        .invalidAddress => .@"Issue.MirrorAddressInvalid",
        .unknownForge => .@"Issue.MirrorForgeUnknown",
        .sameRepository => .@"Issue.MirrorRepositoryRepeated",
        .defaults => .@"Issue.MirrorDefaults",
        .noWorkTree => .@"Issue.NoWorkTree",
    };
}

/// The errors of refusals, for the compiled machine `M`.
pub fn Of(comptime M: type) type {
    return struct {
        /// The error an edit of the mirrors refused for `reason` fails with.
        pub fn mirrorError(reason: t.MirrorRefusal.Reason) M.Error {
            return switch (reason) {
                inline else => |r| mirrorErrorName(r),
            };
        }

        /// The refusal of the mirrors an error `name` with `cause` is; null for an error that is
        /// none.
        pub fn mirrorRefusal(name: M.Error, cause: []const u8) ?t.MirrorRefusal {
            inline for (comptime std.enums.values(t.MirrorRefusal.Reason)) |reason| {
                if (name == mirrorError(reason)) return .{ .reason = reason, .name = cause };
            }
            return null;
        }

        /// The error an edit of the workflow states refused for `reason` fails with.
        pub fn workflowError(reason: t.WorkflowRefusal.Reason) M.Error {
            return switch (reason) {
                .none => .@"Issue.WorkflowStatesNone",
                .unnamed => .@"Issue.WorkflowStateUnnamed",
                .invalid => .@"Issue.WorkflowStateInvalid",
                .unlisted => .@"Issue.WorkflowStateUnlisted",
                .repeated => .@"Issue.WorkflowStateRepeated",
                .noWorkTree => .@"Issue.NoWorkTree",
                .overridden => .@"Issue.WorkflowStatesOverridden",
            };
        }

        /// The refusal of the workflow states an error `name` with `cause` is; null for an error
        /// that is none.
        pub fn workflowRefusal(name: M.Error, cause: []const u8) ?t.WorkflowRefusal {
            inline for (comptime std.enums.values(t.WorkflowRefusal.Reason)) |reason| {
                if (name == workflowError(reason)) return .{ .reason = reason, .name = cause };
            }
            return null;
        }
    };
}
