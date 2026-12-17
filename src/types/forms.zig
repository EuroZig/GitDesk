//! The fields of the forms, and the choices a field of one picks from. The fields of the app's
//! settings are the settings' (settings.zig).

const std = @import("std");
const uim = @import("uim");
const settings = @import("settings.zig");
const ProgramChoice = settings.ProgramChoice;
const SshKeyChoice = settings.SshKeyChoice;
const Language = settings.Language;
const Document = @import("documents.zig").Document;
const WorkflowColumn = @import("issues.zig").WorkflowColumn;
const MirrorRow = @import("issues.zig").MirrorRow;
const words = @import("../words.zig");

// The fields of the forms. A form opens with the `initial` of its type, or with every field
// null (`uim.FormStore`). The fields type of a dialog's form labels each field (ADR 0076), and
// forms of one fields type have the same labels; the header has `gd_<Form>_label(field)`. The
// title and the buttons of a dialog are its model's.

/// Where a form that makes a repository or a worktree proposes to put it, in the person's home
/// (`GitEnvironment.home`), as GitHub Desktop's `getDefaultDir` proposes `Documents/GitHub`: the
/// app core sets the field to the whole path as the dialog opens, and leaves it empty where the
/// shell names no home.
pub const default_folder = "Documents/GitDesk";

pub const IdentityFields = struct {
    name: ?[]const u8 = null,
    email: ?[]const u8 = null,

    pub const initial: IdentityFields = .{ .name = "", .email = "" };

    pub fn label(field: std.meta.FieldEnum(IdentityFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(IdentityFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.identityLabel(Field), field),
        };
    }
};

pub const NameFields = struct {
    name: ?[]const u8 = null,

    pub const initial: NameFields = .{ .name = "" };

    pub fn label(field: std.meta.FieldEnum(NameFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(NameFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.nameLabel(Field), field),
        };
    }
};

pub const PathFields = struct {
    path: ?[]const u8 = null,

    pub const initial: PathFields = .{ .path = "" };

    pub fn label(field: std.meta.FieldEnum(PathFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(PathFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.pathLabel(Field), field),
        };
    }
};

pub const CloneFields = struct {
    source: ?[]const u8 = null,
    path: ?[]const u8 = null,

    pub const initial: CloneFields = .{ .source = "", .path = "" };

    pub fn label(field: std.meta.FieldEnum(CloneFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(CloneFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.cloneLabel(Field), field),
        };
    }
};

/// The fields of the repository settings, which open with what the repository has
/// (docs/adr/index.md#0121).
pub const RemoteFields = struct {
    /// The URL of `origin`; blank removes it.
    remoteUrl: ?[]const u8 = null,
    /// What `.gitignore` at the top of the working tree holds.
    ignored: ?[]const u8 = null,
    /// Whose name and email the commits of the repository have.
    gitConfig: ?GitConfigScope = null,
    /// The name and email of the repository's own config, while `gitConfig` is `local`.
    name: ?[]const u8 = null,
    email: ?[]const u8 = null,
    /// How the repository's own config signs, while `gitConfig` is `local`: commits, tags, and the
    /// key of the choices `FormDialogModel.signingKeys` lists, by its id; `default` names none; and
    /// the file of the allowed signers an SSH signature is checked with, empty for none
    /// (docs/decisions.md).
    signCommits: ?bool = null,
    signTags: ?bool = null,
    signingKey: ?ProgramChoice = null,
    allowedSigners: ?[]const u8 = null,
    /// The key the repository connects to origin over SSH with, of the choices
    /// `FormDialogModel.sshKeys` lists (docs/decisions.md).
    sshKey: ?SshKeyChoice = null,

    pub const initial: RemoteFields = .{
        .remoteUrl = "",
        .ignored = "",
        .gitConfig = .global,
        .name = "",
        .email = "",
        .signCommits = false,
        .signTags = false,
        .signingKey = .default,
        .allowedSigners = "",
        .sshKey = .ssh,
    };

    pub fn label(field: std.meta.FieldEnum(RemoteFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(RemoteFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.remoteLabel(Field), field),
        };
    }
};

/// The fields of the dialog that adds a remote: its name and its URL.
pub const NewRemoteFields = struct {
    name: ?[]const u8 = null,
    url: ?[]const u8 = null,

    pub const initial: NewRemoteFields = .{ .name = "", .url = "" };

    pub fn label(field: std.meta.FieldEnum(NewRemoteFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(NewRemoteFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.newRemoteLabel(Field), field),
        };
    }
};

/// The fields of Set Up Git-Flow and Edit Git-Flow: the two branches of git-flow and the prefixes
/// of its kinds of branches and of the tags of its releases, as `git flow init` asks for them
/// (docs/adr/0300-branches-follow-a-workflow.md).
pub const GitFlowFields = struct {
    production: ?[]const u8 = null,
    development: ?[]const u8 = null,
    feature: ?[]const u8 = null,
    bugfix: ?[]const u8 = null,
    release: ?[]const u8 = null,
    hotfix: ?[]const u8 = null,
    versionTag: ?[]const u8 = null,

    pub const initial: GitFlowFields = .{
        .production = "",
        .development = "",
        .feature = "",
        .bugfix = "",
        .release = "",
        .hotfix = "",
        .versionTag = "",
    };

    pub fn label(field: std.meta.FieldEnum(GitFlowFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(GitFlowFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.gitFlowLabel(Field), field),
        };
    }
};

/// The fields of a Finish of git-flow: the name and the message of the tag a release or a hotfix
/// is given, which a feature and a bugfix leave out, and whether the branch is deleted once merged
/// (docs/adr/0300-branches-follow-a-workflow.md).
pub const GitFlowFinishFields = struct {
    tagName: ?[]const u8 = null,
    tagMessage: ?[]const u8 = null,
    deleteBranch: ?bool = null,

    pub const initial: GitFlowFinishFields = .{ .deleteBranch = true };

    pub fn label(field: std.meta.FieldEnum(GitFlowFinishFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(GitFlowFinishFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.gitFlowFinishLabel(Field), field),
        };
    }
};

/// The fields of Add Submodule: the URL of the repository it clones, and where it goes, relative
/// to the top of the working tree.
pub const SubmoduleFields = struct {
    url: ?[]const u8 = null,
    path: ?[]const u8 = null,

    pub const initial: SubmoduleFields = .{ .url = "", .path = "" };

    pub fn label(field: std.meta.FieldEnum(SubmoduleFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(SubmoduleFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.submoduleLabel(Field), field),
        };
    }
};

/// The field of the dialog that edits the URL of a remote, which opens with the one it has.
pub const UrlFields = struct {
    url: ?[]const u8 = null,

    pub const initial: UrlFields = .{ .url = "" };

    pub fn label(field: std.meta.FieldEnum(UrlFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(UrlFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.urlLabel(Field), field),
        };
    }
};

/// Which git config names the author of a repository's commits.
pub const GitConfigScope = enum {
    global,
    local,

    /// The choice as the repository settings offer it.
    pub fn text(scope: GitConfigScope, language: Language) []const u8 {
        const Scope = GitConfigScope;
        return switch (language) {
            inline else => |in| words.word(Scope, words.in(in).types.forms.gitConfigScopeText(Scope), scope),
        };
    }
};

pub const AliasFields = struct {
    alias: ?[]const u8 = null,

    pub const initial: AliasFields = .{ .alias = "" };

    pub fn label(field: std.meta.FieldEnum(AliasFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(AliasFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.aliasLabel(Field), field),
        };
    }
};

/// The fields of the sheet that writes a new issue
/// (docs/adr/0286-issues-are-an-area-of-the-window.md). A label the issues read have is its place
/// in `NewIssueModel.labels`, which a read of the issues while the sheet is open keeps on its
/// label; a new one is its name. The branches and tags it is about are their names, in their order,
/// as `NewIssueModel.refPicker` offers them. The milestone, the parent and the issues that block it
/// are their ids; an empty milestone or parent is none. `refsSearch`, `parentSearch` and
/// `blockedBySearch` are what is typed in the search fields that find a branch or a tag, a parent
/// and a blocker (`NewIssueModel.refPicker`, `parentPicker`, `blockerPicker`). The description is a
/// document, which Create Issue writes as Markdown
/// (docs/adr/0303-an-issues-text-is-a-document-read-from-markdown.md).
pub const NewIssueFields = struct {
    title: ?[]const u8 = null,
    description: ?Document = null,
    labels: ?[]const u32 = null,
    newLabels: ?[]const []const u8 = null,
    refs: ?[]const []const u8 = null,
    milestone: ?[]const u8 = null,
    parent: ?[]const u8 = null,
    blockedBy: ?[]const []const u8 = null,
    refsSearch: ?[]const u8 = null,
    parentSearch: ?[]const u8 = null,
    blockedBySearch: ?[]const u8 = null,

    pub const initial: NewIssueFields = .{
        .title = "",
        .description = .{},
        .labels = &.{},
        .newLabels = &.{},
        .refs = &.{},
        .milestone = "",
        .parent = "",
        .blockedBy = &.{},
        .refsSearch = "",
        .parentSearch = "",
        .blockedBySearch = "",
    };

    pub fn label(field: std.meta.FieldEnum(NewIssueFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(NewIssueFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.newIssueLabel(Field), field),
        };
    }

    /// What a field shows while it is empty: "Search by title or ID" in the search fields.
    pub fn placeholder(field: std.meta.FieldEnum(NewIssueFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(NewIssueFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.newIssuePlaceholder(Field), field),
        };
    }
};

/// The fields of the detail of the issue selected, in the area Issues: its title and its
/// description while each is edited, null while it is not (`issue.text.edit`), and the comment
/// "Add a comment", which `issue.comment` writes and which is needed for it
/// (docs/adr/0286-issues-are-an-area-of-the-window.md). `refsSearch`, `parentSearch` and
/// `blockedBySearch` are what is typed in the search fields that find the branches and tags it is
/// about, its parent and its blockers (`IssueDetails.refPicker`, `parentPicker`, `blockerPicker`);
/// another issue selected empties them.
///
/// The description and the comment are documents
/// (docs/adr/0303-an-issues-text-is-a-document-read-from-markdown.md): the description as it is
/// read when its edit begins, each block naming the block it was read from (`Block.readFrom`),
/// which a shell gives back with the block it reports; Save and Comment write what the form holds
/// as Markdown, a block as read as its source. A shell that edits Markdown as plain text reports a
/// document of one opaque block, written as its text.
pub const IssueFields = struct {
    title: ?[]const u8 = null,
    description: ?Document = null,
    comment: ?Document = null,
    refsSearch: ?[]const u8 = null,
    parentSearch: ?[]const u8 = null,
    blockedBySearch: ?[]const u8 = null,

    pub fn label(field: std.meta.FieldEnum(IssueFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(IssueFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.issueLabel(Field), field),
        };
    }

    /// What a field shows while it is empty: "Add a comment", and "Search by title or ID" in the
    /// search fields.
    pub fn placeholder(field: std.meta.FieldEnum(IssueFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(IssueFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.issuePlaceholder(Field), field),
        };
    }
};

/// The fields of the dialog Edit Columns: the workflow states the settings name, a column each of
/// the board, in their order, each with the name it had as it opened, null for one added. A shell
/// edits a name in place with an edit of the whole list, each row as it holds it but that one;
/// `issues.columns.add`, `issues.columns.remove` and `issues.columns.move` add, remove and move a
/// row. The field's error is the first row's that is refused, and `EditColumnsModel.columns` says
/// each row's; it is quiet while the list is as it opened.
pub const EditColumnsFields = struct {
    columns: ?[]const WorkflowColumn = null,

    pub fn label(field: std.meta.FieldEnum(EditColumnsFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(EditColumnsFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.editColumnsLabel(Field), field),
        };
    }
};

/// The fields of the dialog Edit Mirrors: the mirrors of the work tree's `.gitissuez`, in the
/// file's order, then those added. A row whose name a mirror of the file has is that mirror; a
/// shell edits a row's address, alias and forge, and the name of a row added, with an edit of the
/// whole list, each row as it holds it but that one, and the name of a row added follows its
/// address while it is the one proposed for it. `issues.mirrors.add`, `issues.mirrors.remove` and
/// `issues.mirrors.default` add a row, remove one and pick the default. The field's error is the
/// first row's that is refused, and `EditMirrorsModel.mirrors` says each row's; it is quiet while
/// the list is as it opened.
pub const EditMirrorsFields = struct {
    mirrors: ?[]const MirrorRow = null,

    pub fn label(field: std.meta.FieldEnum(EditMirrorsFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(EditMirrorsFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.editMirrorsLabel(Field), field),
        };
    }
};

/// The fields of the dialog that signs in to a remote over HTTPS for git: the username, filled in
/// where the URL names it, and the password, a secret
/// (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md).
pub const SignInFields = struct {
    username: ?[]const u8 = null,
    password: ?uim.Secret = null,

    pub fn label(field: std.meta.FieldEnum(SignInFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(SignInFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.signInLabel(Field), field),
        };
    }
};

/// The field of the dialog that asks for the passphrase of an SSH key, a secret.
pub const PassphraseFields = struct {
    passphrase: ?uim.Secret = null,

    pub fn label(field: std.meta.FieldEnum(PassphraseFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(PassphraseFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.passphraseLabel(Field), field),
        };
    }
};

/// The field of the dialog that shows any other question of git or ssh: a secret, since it may ask
/// for one.
pub const AnswerFields = struct {
    answer: ?uim.Secret = null,

    pub fn label(field: std.meta.FieldEnum(AnswerFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(AnswerFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.answerLabel(Field), field),
        };
    }
};

pub const WorktreeFields = struct {
    name: ?[]const u8 = null,
    path: ?[]const u8 = null,
    branch: ?[]const u8 = null,

    pub const initial: WorktreeFields = .{ .name = "", .path = "", .branch = "" };

    pub fn label(field: std.meta.FieldEnum(WorktreeFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(WorktreeFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.worktreeLabel(Field), field),
        };
    }
};

pub const CommitMessageFields = struct {
    summary: ?[]const u8 = null,
    description: ?[]const u8 = null,

    pub const initial: CommitMessageFields = .{ .summary = "", .description = "" };
};

/// A co-author of the next commit, a token of the commit form's field Co-Authors, whom the commit
/// names in a `Co-Authored-By: name <email>` trailer, as GitHub Desktop writes one.
pub const CoAuthor = struct {
    name: []const u8,
    email: []const u8,
};

/// The message of a squash: what the dialog that asks for it opens with is GitHub Desktop's, from
/// the commits squashed (`forms.squashMessage`).
pub const SquashFields = struct {
    summary: ?[]const u8 = null,
    description: ?[]const u8 = null,

    pub const initial: SquashFields = .{ .summary = "", .description = "" };

    pub fn label(field: std.meta.FieldEnum(SquashFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(SquashFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.squashLabel(Field), field),
        };
    }
};

/// The message of a commit edited: what the dialog that asks for it opens with is the commit's own.
pub const EditMessageFields = struct {
    summary: ?[]const u8 = null,
    description: ?[]const u8 = null,

    pub const initial: EditMessageFields = .{ .summary = "", .description = "" };

    pub fn label(field: std.meta.FieldEnum(EditMessageFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(EditMessageFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.editMessageLabel(Field), field),
        };
    }
};

pub const CreateRepositoryFields = struct {
    name: ?[]const u8 = null,
    path: ?[]const u8 = null,
    description: ?[]const u8 = null,
    readme: ?bool = null,
    /// The `.gitignore` the first commit has, by a template compiled into the core
    /// (docs/adr/index.md#0120).
    gitIgnore: ?GitIgnore = null,
    /// The license the first commit has, as `LICENSE`.
    license: ?License = null,
    /// The year the license names: the dialog opens with this year, of the shell's time zone
    /// (docs/adr/0272-the-shell-passes-the-time-and-a-new-license-names-this-year.md).
    year: ?[]const u8 = null,

    pub const initial: CreateRepositoryFields = .{
        .name = "",
        .path = "",
        .description = "",
        .readme = false,
        .gitIgnore = .none,
        .license = .none,
        .year = "",
    };

    pub fn label(field: std.meta.FieldEnum(CreateRepositoryFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(CreateRepositoryFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.createRepositoryLabel(Field), field),
        };
    }
};

/// A `.gitignore` a new repository can start with: a template the core holds
/// (docs/adr/index.md#0120).
pub const GitIgnore = enum {
    none,
    macOS,
    node,
    python,
    rust,
    zig,

    /// The template as the popup offers it.
    pub fn text(template: GitIgnore, language: Language) []const u8 {
        return switch (language) {
            inline else => |in| words.word(GitIgnore, words.in(in).types.forms.gitIgnoreText(GitIgnore), template),
        };
    }
};

/// A license a new repository can start with, as `LICENSE`: a text the core holds, the official
/// one. MIT, ISC and BSD 2-Clause name the year of the form and the author of git's config;
/// Apache-2.0, GPL-3.0 and MPL-2.0 name no one.
pub const License = enum {
    none,
    mit,
    isc,
    bsd2Clause,
    apache2,
    gpl3,
    mpl2,

    /// The license as the popup offers it.
    pub fn text(license: License, language: Language) []const u8 {
        return switch (language) {
            inline else => |in| words.word(License, words.in(in).types.forms.licenseText(License), license),
        };
    }

    /// Its text has a line of copyright, with the year and the holder in it.
    pub fn namesHolder(license: License) bool {
        return switch (license) {
            .mit, .isc, .bsd2Clause => true,
            .none, .apache2, .gpl3, .mpl2 => false,
        };
    }
};

/// The branch a rebase puts the current one on top of.
pub const RebaseFields = struct {
    branch: ?[]const u8 = null,

    pub fn label(field: std.meta.FieldEnum(RebaseFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(RebaseFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.rebaseLabel(Field), field),
        };
    }
};

/// The branch a cherry-pick puts the commits on.
pub const CherryPickFields = struct {
    branch: ?[]const u8 = null,

    pub fn label(field: std.meta.FieldEnum(CherryPickFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(CherryPickFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.cherryPickLabel(Field), field),
        };
    }
};

/// How the merge dialog brings the branch in.
pub const MergeOrSquash = enum {
    merge,
    squash,

    /// The choice of the split button, and the primary button while it is chosen.
    pub fn text(choice: MergeOrSquash, language: Language) []const u8 {
        const Choice = MergeOrSquash;
        return switch (language) {
            inline else => |in| words.word(Choice, words.in(in).types.forms.mergeOrSquashText(Choice), choice),
        };
    }
};

/// Where Push Branch sends a local branch: a remote of the repository, picked from a pop-up of
/// them, the name of the branch on it, typed, and whether it goes by force with lease. The dialog
/// opens with the upstream's remote, else the one Push uses, and the upstream's branch where it is
/// on that remote, else the branch's own name, as Tower's dialog proposes them.
pub const PushBranchFields = struct {
    remote: ?[]const u8 = null,
    branch: ?[]const u8 = null,
    force: ?bool = null,

    pub const initial: PushBranchFields = .{ .remote = "", .branch = "", .force = false };

    pub fn label(field: std.meta.FieldEnum(PushBranchFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(PushBranchFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.pushBranchLabel(Field), field),
        };
    }
};

pub const MergeFields = struct {
    branch: ?[]const u8 = null,
    mergeOrSquash: ?MergeOrSquash = null,

    pub const initial: MergeFields = .{ .mergeOrSquash = .merge };

    /// A strategy's text is its case's (`MergeOrSquash.text`).
    pub fn label(field: std.meta.FieldEnum(MergeFields), language: Language) []const u8 {
        const Field = std.meta.FieldEnum(MergeFields);
        return switch (language) {
            inline else => |in| words.word(Field, words.in(in).types.forms.mergeLabel(Field), field),
        };
    }
};
