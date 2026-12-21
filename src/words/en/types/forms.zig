//! The words in English of the fields of the forms of `types/forms.zig` and of the cases of their
//! choices, each table taking the enum it words.

const Cases = @import("../../cases.zig").Cases;
const settings = @import("settings.zig");
const params = @import("params.zig");
const machine = @import("../machine.zig").en;

pub fn identityLabel(comptime Field: type) Cases(Field) {
    return .{
        .name = "Name",
        .email = "Email",
    };
}

pub fn nameLabel(comptime Field: type) Cases(Field) {
    return .{ .name = "Name" };
}

pub fn pathLabel(comptime Field: type) Cases(Field) {
    return .{ .path = "Local Path" };
}

pub fn cloneLabel(comptime Field: type) Cases(Field) {
    return .{
        .source = "URL",
        .path = "Local Path",
    };
}

/// The labels of the fields of the repository settings: those of signing are the settings'.
pub fn remoteLabel(comptime Field: type) Cases(Field) {
    return .{
        .remoteUrl = "Primary Remote Repository (origin)",
        .ignored = "Ignored Files",
        .gitConfig = "Git Config",
        .name = "Name",
        .email = "Email",
        .signCommits = settings.sign_commits,
        .signTags = settings.sign_tags,
        .signingKey = settings.signing_key,
        .allowedSigners = settings.allowed_signers,
        .sshKey = "SSH Key",
    };
}

pub fn newRemoteLabel(comptime Field: type) Cases(Field) {
    return .{
        .name = "Name",
        .url = "URL",
    };
}

pub fn gitFlowLabel(comptime Field: type) Cases(Field) {
    return .{
        .production = "Production Branch",
        .development = "Development Branch",
        .feature = "Feature Prefix",
        .bugfix = "Bugfix Prefix",
        .release = "Release Prefix",
        .hotfix = "Hotfix Prefix",
        .versionTag = "Version Tag Prefix",
    };
}

pub fn gitFlowFinishLabel(comptime Field: type) Cases(Field) {
    return .{
        .tagName = "Tag Name",
        .tagMessage = "Tag Message",
        .deleteBranch = "Delete the branch",
    };
}

pub fn submoduleLabel(comptime Field: type) Cases(Field) {
    return .{
        .url = "URL",
        .path = "Path",
    };
}

pub fn urlLabel(comptime Field: type) Cases(Field) {
    return .{ .url = "URL" };
}

/// Which git config names the author of a repository's commits, as the repository settings offer
/// it.
pub fn gitConfigScopeText(comptime Scope: type) Cases(Scope) {
    return .{
        .global = "Use my global Git config",
        .local = "Use a local Git config",
    };
}

pub fn aliasLabel(comptime Field: type) Cases(Field) {
    return .{ .alias = "Alias" };
}

pub fn newIssueLabel(comptime Field: type) Cases(Field) {
    return .{
        .title = "Title",
        .description = "Description",
        .labels = "Labels",
        .newLabels = "New Labels",
        .refs = machine.issue_refs,
        .milestone = "Milestone",
        .parent = "Parent",
        .blockedBy = "Blocked by",
        .refsSearch = machine.issue_refs,
        .parentSearch = "Parent",
        .blockedBySearch = "Blocked by",
    };
}

/// What a field of the sheet New Issue shows while it is empty.
pub fn newIssuePlaceholder(comptime Field: type) Cases(Field) {
    return .{
        .title = "",
        .description = "",
        .labels = "",
        .newLabels = "",
        .refs = "",
        .milestone = "",
        .parent = "",
        .blockedBy = "",
        .refsSearch = search_ref_placeholder,
        .parentSearch = search_issue_placeholder,
        .blockedBySearch = search_issue_placeholder,
    };
}

pub fn issueLabel(comptime Field: type) Cases(Field) {
    return .{
        .title = "Title",
        .description = "Description",
        .comment = "Comment",
        .refsSearch = machine.issue_refs,
        .parentSearch = "Parent",
        .blockedBySearch = "Blocked by",
    };
}

/// What a field of the detail of an issue shows while it is empty.
pub fn issuePlaceholder(comptime Field: type) Cases(Field) {
    return .{
        .title = "",
        .description = "",
        .comment = "Add a comment",
        .refsSearch = search_ref_placeholder,
        .parentSearch = search_issue_placeholder,
        .blockedBySearch = search_issue_placeholder,
    };
}

/// The placeholder of a search field that finds an issue by some characters of its title or of its
/// short id.
const search_issue_placeholder = "Search by title or ID";

/// The placeholder of a search field that finds a branch or a tag by some characters of its name.
const search_ref_placeholder = "Search by name";

pub fn editColumnsLabel(comptime Field: type) Cases(Field) {
    return .{ .columns = "Columns" };
}

pub fn editMirrorsLabel(comptime Field: type) Cases(Field) {
    return .{ .mirrors = "Mirrors" };
}

pub fn signInLabel(comptime Field: type) Cases(Field) {
    return .{
        .username = "Username",
        .password = "Password",
    };
}

pub fn passphraseLabel(comptime Field: type) Cases(Field) {
    return .{ .passphrase = "Passphrase" };
}

pub fn answerLabel(comptime Field: type) Cases(Field) {
    return .{ .answer = "Answer" };
}

pub fn worktreeLabel(comptime Field: type) Cases(Field) {
    return .{
        .name = "Worktree Name",
        .path = "Local Path",
        .branch = "Branch Name",
    };
}

pub fn squashLabel(comptime Field: type) Cases(Field) {
    return .{
        .summary = "Summary",
        .description = "Description",
    };
}

pub fn editMessageLabel(comptime Field: type) Cases(Field) {
    return .{
        .summary = "Summary",
        .description = "Description",
    };
}

pub fn createRepositoryLabel(comptime Field: type) Cases(Field) {
    return .{
        .name = "Name",
        .path = "Local Path",
        .description = "Description",
        .readme = "Initialize this repository with a README",
        .gitIgnore = "Git Ignore",
        .license = "License",
        .year = "Year of the License",
    };
}

/// A `.gitignore` a new repository can start with, as the popup offers it.
pub fn gitIgnoreText(comptime GitIgnore: type) Cases(GitIgnore) {
    return .{
        .none = "None",
        .macOS = "macOS",
        .node = "Node",
        .python = "Python",
        .rust = "Rust",
        .zig = "Zig",
    };
}

/// A license a new repository can start with, as the popup offers it.
pub fn licenseText(comptime License: type) Cases(License) {
    return .{
        .none = "None",
        .mit = "MIT License",
        .isc = "ISC License",
        .bsd2Clause = "BSD 2-Clause License",
        .apache2 = "Apache License 2.0",
        .gpl3 = "GNU General Public License v3.0",
        .mpl2 = "Mozilla Public License 2.0",
    };
}

pub fn rebaseLabel(comptime Field: type) Cases(Field) {
    return .{ .branch = "Base branch" };
}

pub fn cherryPickLabel(comptime Field: type) Cases(Field) {
    return .{ .branch = "Target branch" };
}

/// How the merge dialog brings the branch in: the choice of the split button, and the primary
/// button while it is chosen.
pub fn mergeOrSquashText(comptime Choice: type) Cases(Choice) {
    return .{
        .merge = params.create_merge_commit,
        .squash = params.squash_and_merge,
    };
}

pub fn mergeLabel(comptime Field: type) Cases(Field) {
    return .{
        .branch = "Branch to merge",
        .mergeOrSquash = "Merge strategy",
    };
}

/// The fields of Push Branch, as Tower's dialog has them: the remote, the branch on it that
/// receives the local one, and Force Push.
pub fn pushBranchLabel(comptime Field: type) Cases(Field) {
    return .{
        .remote = "Remote",
        .branch = "Branch on the remote",
        .force = "Force push",
    };
}
