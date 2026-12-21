//! The words in English of the cases and the fields of `types/settings.zig`, each table taking the
//! enum it words.

const Cases = @import("../../cases.zig").Cases;

/// Why GitDesk can't start, the message of the alert titled "GitDesk can't start", by the kind of
/// the library's failure to make the core.
pub fn createFailureText(comptime Kind: type) Cases(Kind) {
    return .{
        .settings = "GitDesk's settings could not be read.",
        .memory = "There is not enough memory to start GitDesk.",
        .threads = "GitDesk could not start the work it does in the background.",
        .project = "GitDesk could not be set up with its settings.",
        .routes = "GitDesk is put together wrongly.",
    };
}

/// Why GitDesk stopped working, the message of the alert titled "GitDesk stopped working", by the
/// reason the library's session failed.
pub fn failedText(comptime Reason: type) Cases(Reason) {
    return .{
        .internal = "What GitDesk shows and what it knows no longer agree.",
        .no_view = "GitDesk had to show something where no window was open.",
        .loop = "GitDesk went round in circles without showing anything.",
        .no_error_route = "GitDesk met an error it doesn't know how to handle.",
    };
}

/// The checkbox of a prompt in the settings, under "Show a confirmation dialog before".
pub fn promptText(comptime Prompt: type) Cases(Prompt) {
    return .{
        .removingRepositories = "Removing repositories",
        .discardingChanges = "Discarding changes",
        .discardingStash = "Discarding the stash",
        .checkingOutCommit = "Checking out a commit",
        .forcePushing = "Force pushing",
        .undoCommit = "Undoing a commit",
        .removingWorktrees = "Removing worktrees",
        .committingHiddenChanges = "Committing changes the filter hides",
    };
}

/// What a branch switch does with the changes, as the settings offer it.
pub fn branchSwitchBehaviorText(comptime Behavior: type) Cases(Behavior) {
    return .{
        .ask = "Ask me where I want the changes to go",
        .bring = "Always bring my changes to my new branch",
        .stash = "Always stash and leave my changes on the current branch",
    };
}

/// A tab size as the pop-up of the settings offers it, the default marked, as GitHub Desktop's
/// Diff Tab Size marks it.
pub fn tabSizeText(comptime Size: type) Cases(Size) {
    return .{
        .one = "1",
        .two = "2",
        .three = "3",
        .four = "4 (default)",
        .five = "5",
        .six = "6",
        .eight = "8",
        .ten = "10",
        .twelve = "12",
    };
}

/// The labels of the fields of the app's settings: a prompt's is its checkbox's (`promptText`).
pub fn appSettingsLabel(comptime Field: type, comptime Prompt: type) Cases(Field) {
    const prompt = promptText(Prompt);
    return .{
        .editor = "External editor",
        .terminal = "Terminal",
        .diffTool = "Diff tool",
        .mergeTool = "Merge tool",
        .name = "Name",
        .email = "Email",
        .defaultBranch = "Default branch name for new repositories",
        .signCommits = sign_commits,
        .signTags = sign_tags,
        .signingKey = signing_key,
        .allowedSigners = allowed_signers,
        .tabSize = "Diff tab size",
        .absoluteDates = "Prefer absolute dates over relative",
        .removingRepositories = prompt.removingRepositories,
        .discardingChanges = prompt.discardingChanges,
        .discardingStash = prompt.discardingStash,
        .checkingOutCommit = prompt.checkingOutCommit,
        .forcePushing = prompt.forcePushing,
        .undoCommit = prompt.undoCommit,
        .removingWorktrees = prompt.removingWorktrees,
        .committingHiddenChanges = prompt.committingHiddenChanges,
        .branchSwitchBehavior = "If I have changes and I switch branches\u{2026}",
        .templateName = "Name",
        .templateText = "Message",
        .templateValue = "Values",
        .groupName = "Name",
    };
}

/// The labels of the fields of signing, the same in the settings and the repository settings.
pub const sign_commits = "Sign commits";
pub const sign_tags = "Sign tags";
pub const signing_key = "Signing key";
pub const allowed_signers = "Allowed signers file";

/// The title of the item of View that shows or hides a part of the sidebar, the same whether it is
/// checked or not.
pub fn sidebarSectionText(comptime Section: type) Cases(Section) {
    return .{
        .issues = "Show Issues in Sidebar",
        .milestones = "Show Milestones in Sidebar",
        .reflog = "Show Reflog in Sidebar",
        .refs = "Show Refs in Sidebar",
    };
}

/// The labels of the fields of the sheet Custom Tools.
pub fn customToolLabel(comptime Field: type) Cases(Field) {
    return .{
        .name = "Name",
        .diff = "Diff command",
        .merge = "Merge command",
        .trustsExitCode = "The exit code says whether the merge succeeded",
    };
}

/// The title of a pane of the settings.
pub fn settingsPaneText(comptime Pane: type) Cases(Pane) {
    return .{
        .integrations = "Integrations",
        .git = "Git",
        .appearance = "Appearance",
        .prompts = "Prompts",
        .templates = "Templates",
        .repositories = "Repositories",
    };
}

/// A kind of key git signs with, as the settings and the history name it.
pub fn signingFormatText(comptime Format: type) Cases(Format) {
    return .{
        .openpgp = "GPG",
        .ssh = "SSH",
    };
}
