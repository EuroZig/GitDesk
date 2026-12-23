//! The settings: those a shell creates the core with (`CoreSettings`), and the app's own, as the
//! saved state keeps them (`StateSettings`), the settings dialog edits them (`AppSettingsFields`)
//! and a change of them is saved (`AppSettingsRequest`).

const std = @import("std");
const uim = @import("uim");
const Always = uim.Always;
const words = @import("../words.zig");

/// What a shell creates the core with; not the app's settings, which are
/// `StateSettings` and the core's own. The core reads nothing of the process it runs in: what it uses
/// of the shell's environment is a field here (docs/architecture-core-abi.md).
pub const CoreSettings = struct {
    /// The folder of the app's state, absolute: where the shell's platform
    /// keeps the data of an app.
    stateDir: []const u8,
    /// The git program, by its absolute path. The core starts this file and
    /// searches no path for it.
    git: []const u8,
    /// What git and the programs it starts run with.
    gitEnvironment: GitEnvironment,
    /// When the shell made the core, in milliseconds since 1970-01-01 00:00 UTC: the core's time
    /// until a minute passes. The core reads no clock
    /// (docs/adr/0272-the-shell-passes-the-time-and-a-new-license-names-this-year.md).
    started: i64,
    /// How many seconds the shell's time zone was ahead of UTC at `started`, behind it negative:
    /// the zone the year of a new repository's license is the year of, and the date of an old fetch
    /// is worded in.
    utcOffset: i32,
    /// What the shell can do of what a shell may lack. A case it doesn't name is one it can't, and
    /// the core offers no action that needs it; a case named twice is named once
    /// (docs/adr/index.md#0175).
    can: []const ShellCan = &.{},
    /// The askpass helper GitDesk ships, by its absolute path; null where there is none. git and
    /// ssh start it to ask for a password, a passphrase or whether to trust a host, and the effect
    /// that runs the command ends with the question
    /// (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md). With null, git asks nothing and
    /// fails as it does in no terminal.
    askpass: ?[]const u8 = null,
    /// The command line tool GitDesk ships, by its absolute path, and the link to it that Install
    /// Command Line Tool… makes, absolute, such as `/usr/local/bin/gitdesk`; null where the shell
    /// ships none, and the item is not offered
    /// (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md).
    commandLineTool: ?CommandLineTool = null,
    /// The language the core words its views in: the platform's choice for the app, not a setting
    /// of GitDesk's. It doesn't change while the core lives; `english` where a log recorded before
    /// it has none (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).
    language: Language = .english,
};

pub const Language = @import("../words/language.zig").Language;

/// The machine's `core_failures`: why the core could not be made, and why its session stopped, a
/// sentence for a person in each language, which the header gives a shell with no core as
/// `gd_create_failure_text(language, kind)` and `gd_failed_text(language, reason)`
/// (docs/adr/0319-the-header-words-why-an-app-cant-start-and-a-quit-lists-its-work.md). The
/// sentence for the log is the library's, in the failure's `text` and `cause`. The kind is the
/// library's definition's, which its C ABI names `uim.abi.CreateFailureKind` and the machine may
/// not read there.
pub const CoreFailures = struct {
    pub fn created(kind: uim.def.CreateFailureKind, language: Language) []const u8 {
        return words.wordIn(uim.def.CreateFailureKind, .settings, .createFailureText, language, kind);
    }

    pub fn failed(reason: uim.runtime.Failed.Reason, language: Language) []const u8 {
        return words.wordIn(uim.runtime.Failed.Reason, .settings, .failedText, language, reason);
    }
};

/// The command line tool a shell ships, and where Install Command Line Tool… links it.
pub const CommandLineTool = struct {
    tool: []const u8,
    link: []const u8,
};

/// Something a shell may lack, which an effect of the shell's needs: a case of `CoreSettings.can`.
/// Opening a web page or a file, git's config among them, is no case: every shell can.
pub const ShellCan = enum {
    /// The `chooser` of `External.Open`: a chooser of the program a folder opens with.
    chooseProgram,
};

/// Whether the shell can, for each case of `ShellCan`: what the live state says of them.
pub const ShellCans = std.enums.EnumFieldStruct(ShellCan, bool, false);

/// The variables git and the programs it starts get, each from a variable of
/// the shell's environment. A field that is null leaves its variable out. A
/// field of one platform only is ignored on the others; the comment of each
/// says which variable of which platform it is, and the core sets the same.
pub const GitEnvironment = struct {
    /// `PATH`, on every platform: where git finds the programs it starts,
    /// such as ssh, a credential helper, gpg and hooks.
    searchPath: ?[]const u8 = null,
    /// `HOME`, on every platform: where git finds the global config.
    home: ?[]const u8 = null,
    /// The user's login name: `USER` on macOS and Linux, `USERNAME` on Windows.
    user: ?[]const u8 = null,
    /// The folder for temporary files: `TMPDIR` on macOS and Linux, `TEMP`
    /// and `TMP` on Windows.
    tempDir: ?[]const u8 = null,
    /// `SSH_AUTH_SOCK`, on every platform: the socket of the SSH agent.
    sshAgentSocket: ?[]const u8 = null,
    /// `GIT_SSH_COMMAND`, on every platform: the command git runs ssh with, through the shell.
    /// Set, it is taken over `ssh` and git's global `core.sshCommand` (ADR 0310), and not over
    /// a repository's own `core.sshCommand`, the key picked in its settings (docs/decisions.md).
    sshCommand: ?[]const u8 = null,
    /// `GIT_SSH`, on every platform: the program git runs as ssh, where neither
    /// `GIT_SSH_COMMAND` nor `core.sshCommand` names a command.
    ssh: ?[]const u8 = null,
    /// `GIT_SSH_VARIANT`, on every platform: which ssh the program of `ssh` or `sshCommand` is,
    /// for the options git passes it.
    sshVariant: ?[]const u8 = null,
    /// `XDG_CONFIG_HOME`, on every platform: the other place of the global config.
    xdgConfigHome: ?[]const u8 = null,
    /// `GIT_CONFIG_NOSYSTEM`, on every platform: set, git reads no system config, such as
    /// the one beside Apple's git (ADR 0250).
    noSystemConfig: ?[]const u8 = null,
    /// `USERPROFILE`, on Windows only: the user's folder.
    userProfile: ?[]const u8 = null,
    /// `APPDATA`, on Windows only.
    appData: ?[]const u8 = null,
    /// `LOCALAPPDATA`, on Windows only.
    localAppData: ?[]const u8 = null,
    /// `SYSTEMROOT`, on Windows only: the folder of Windows.
    systemRoot: ?[]const u8 = null,
    /// `PROGRAMDATA`, on Windows only: where Git for Windows keeps a config.
    programData: ?[]const u8 = null,
};

/// A confirmation that Settings › Prompts can turn off, by its key: a field of `StatePrompts`
/// (docs/adr/index.md#0119).
pub const Prompt = enum {
    removingRepositories,
    discardingChanges,
    discardingStash,
    checkingOutCommit,
    forcePushing,
    undoCommit,
    removingWorktrees,
    committingHiddenChanges,
};

/// What happens to the changes when the branch is switched.
pub const BranchSwitchBehavior = enum {
    ask,
    bring,
    stash,

    /// The choice as the settings offer it.
    pub fn text(behavior: BranchSwitchBehavior, language: Language) []const u8 {
        return words.wordIn(BranchSwitchBehavior, .settings, .branchSwitchBehaviorText, language, behavior);
    }
};

/// The fields of the app's settings: the editor, the terminal and the diff and merge tools, the
/// identity and the signing of git's global config, a checkbox per prompt, what a branch switch does with the
/// changes, and the name and the message of the commit template selected. The form opens with what
/// the core keeps.
pub const AppSettingsFields = struct {
    /// What things open in, of the choices `FormDialogModel.editors`, `.terminals`, `.diffTools`
    /// and `.mergeTools` list; `default` of a tool is none.
    editor: ?ProgramChoice = null,
    terminal: ?ProgramChoice = null,
    diffTool: ?ProgramChoice = null,
    mergeTool: ?ProgramChoice = null,
    name: ?[]const u8 = null,
    email: ?[]const u8 = null,
    /// The branch a new repository starts on, `init.defaultBranch` of git's global config.
    defaultBranch: ?[]const u8 = null,
    /// git's global config signs commits and tags, with the key of the choices
    /// `FormDialogModel.signingKeys` lists, by its id; `default` names none; and checks an SSH
    /// signature with the file of the allowed signers, by its path, empty for none
    /// (docs/decisions.md).
    signCommits: ?bool = null,
    signTags: ?bool = null,
    signingKey: ?ProgramChoice = null,
    allowedSigners: ?[]const u8 = null,
    /// The pane Appearance: how many columns a tab of a diff and of a file's lines is wide, and
    /// whether a time is said by its date and time rather than by how long ago it was
    /// (docs/decisions.md).
    tabSize: ?TabSize = null,
    absoluteDates: ?bool = null,
    removingRepositories: ?bool = null,
    discardingChanges: ?bool = null,
    discardingStash: ?bool = null,
    checkingOutCommit: ?bool = null,
    forcePushing: ?bool = null,
    undoCommit: ?bool = null,
    removingWorktrees: ?bool = null,
    committingHiddenChanges: ?bool = null,
    branchSwitchBehavior: ?BranchSwitchBehavior = null,
    /// The commit template selected in the pane Templates, its name and its text, whose first line
    /// is the summary; empty while none is selected
    /// (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md).
    templateName: ?[]const u8 = null,
    templateText: ?[]const u8 = null,
    /// The value of the placeholder selected in the Message that the list of its values selects,
    /// which the row renames in place; empty while none is selected. It holds no `|`, `<#`, `#>` or
    /// line break, and none of the placeholder's other values
    /// (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
    templateValue: ?[]const u8 = null,
    /// The name of the group of repositories selected in the pane Repositories; empty while none
    /// is selected (docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md).
    groupName: ?[]const u8 = null,

    pub const initial: AppSettingsFields = .{
        .name = "",
        .email = "",
        .defaultBranch = new_repository_branch,
        .signCommits = false,
        .signTags = false,
        .signingKey = .default,
        .allowedSigners = "",
        .templateName = "",
        .templateText = "",
        .templateValue = "",
        .groupName = "",
    };

    /// A prompt's label is its checkbox's (`promptText` of src/words/), and a behavior's text its own
    /// (`BranchSwitchBehavior.text`).
    pub fn label(field: std.meta.FieldEnum(AppSettingsFields), language: Language) []const u8 {
        return words.wordIn(.{ @TypeOf(field), Prompt }, .settings, .appSettingsLabel, language, field);
    }
};

/// Which confirmations are shown, a field per `Prompt`: each is, until it is turned off.
pub const StatePrompts = struct {
    removingRepositories: bool = true,
    discardingChanges: bool = true,
    discardingStash: bool = true,
    checkingOutCommit: bool = true,
    forcePushing: bool = true,
    undoCommit: bool = true,
    removingWorktrees: bool = true,
    committingHiddenChanges: bool = true,
};

/// The app's settings, which the core keeps in its saved state; a first start has these defaults
/// (docs/adr/index.md#0119).
pub const StateSettings = struct {
    prompts: StatePrompts = .{},
    branchSwitchBehavior: BranchSwitchBehavior = .ask,
    /// The editor and the terminal things open in, each with the name it had when it was chosen;
    /// null for the system's default
    /// (docs/adr/index.md#0207).
    editor: ?Program = null,
    terminal: ?Program = null,
    /// The diff tool a file opens in and the merge tool a conflicted file opens in, each with the
    /// name it had when it was chosen; null for none, which saved state without the key, an older
    /// GitDesk's, has (docs/decisions.md).
    diffTool: ?Program = null,
    mergeTool: ?Program = null,
    /// The pane the settings showed last, which they open at
    /// (docs/adr/0260-the-settings-apply-a-change-at-once-in-a-pane-per-region.md).
    pane: SettingsPane = .integrations,
    /// GitDesk's commit templates, in the order the pane Templates lists them, the same in every
    /// repository (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md). Null where saved
    /// state has no list of them, as at a first start: the app core gives the starter of the
    /// session's language then, and the list is saved once the templates are edited.
    /// A list saved, empty too, is kept as it is, so templates deleted stay deleted.
    commitTemplates: ?[]const CommitTemplate = null,
    /// The sidebar lists the Issues, the group Milestones, the Reflog and the Refs, each while View
    /// shows it (`SidebarSection`); saved state without the key shows it, but the Refs, which are
    /// hidden at first (docs/decisions.md).
    showIssues: bool = true,
    showMilestones: bool = true,
    showReflog: bool = true,
    showRefs: bool = false,
    /// The diff and merge tools the person added, in the order the sheet Custom Tools lists them;
    /// saved state without the key has none
    /// (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
    customTools: []const CustomTool = &.{},
    /// How many columns a tab of a diff and of a file's lines is wide, and whether a time is said
    /// by its date and time; saved state without the key has these defaults,
    /// GitHub Desktop's (docs/decisions.md).
    tabSize: TabSize = .default,
    absoluteDates: bool = false,

    /// Whether the sidebar lists `section`.
    pub fn shows(settings: StateSettings, section: SidebarSection) bool {
        return showsField(&settings, section).*;
    }

    pub fn setShows(settings: *StateSettings, section: SidebarSection, shown: bool) void {
        showsField(settings, section).* = shown;
    }

    /// The field of `section`, of `settings`, a pointer to the settings, const or not.
    fn showsField(settings: anytype, section: SidebarSection) @TypeOf(&settings.showIssues) {
        return switch (section) {
            .issues => &settings.showIssues,
            .milestones => &settings.showMilestones,
            .reflog => &settings.showReflog,
            .refs => &settings.showRefs,
        };
    }
};

/// A part of the sidebar that View shows or hides, each by an item checked while it is shown:
/// the area Issues with its count, the group Milestones, which lists none while the Issues are
/// hidden, the area Reflog and the area Refs (docs/decisions.md).
pub const SidebarSection = enum {
    issues,
    milestones,
    reflog,
    refs,

    /// The title of its item of View, the same whether it is checked or not.
    pub fn text(section: SidebarSection, language: Language) []const u8 {
        return words.wordIn(SidebarSection, .settings, .sidebarSectionText, language, section);
    }
};

/// How many columns a tab of a diff and of a file's lines is wide, of the sizes GitHub Desktop's
/// Diff Tab Size offers (`availableTabSizes`, docs/decisions.md). Saved state keeps it as its number
/// of columns; a number that is none of these reads as the default.
pub const TabSize = enum {
    one,
    two,
    three,
    four,
    five,
    six,
    eight,
    ten,
    twelve,

    /// GitHub Desktop's `tabSizeDefault`.
    pub const default: TabSize = .four;

    /// How many columns a tab is wide.
    pub fn columns(size: TabSize) u8 {
        return switch (size) {
            .one => 1,
            .two => 2,
            .three => 3,
            .four => 4,
            .five => 5,
            .six => 6,
            .eight => 8,
            .ten => 10,
            .twelve => 12,
        };
    }

    /// The size of `n` columns; null for a number no size has.
    pub fn of(n: i64) ?TabSize {
        for (std.enums.values(TabSize)) |size| if (size.columns() == n) return size;
        return null;
    }

    /// The size as the pop-up of the settings offers it, the default marked: "4 (default)".
    pub fn text(size: TabSize, language: Language) []const u8 {
        return words.wordIn(TabSize, .settings, .tabSizeText, language, size);
    }

    pub fn jsonStringify(size: TabSize, jw: anytype) !void {
        try jw.write(size.columns());
    }

    pub fn jsonParse(
        a: std.mem.Allocator,
        source: anytype,
        options: std.json.ParseOptions,
    ) std.json.ParseError(@TypeOf(source.*))!TabSize {
        return of(try std.json.innerParse(i64, a, source, options)) orelse .default;
    }

    pub fn jsonParseFromValue(
        a: std.mem.Allocator,
        source: std.json.Value,
        options: std.json.ParseOptions,
    ) std.json.ParseFromValueError!TabSize {
        return of(try std.json.innerParseFromValue(i64, a, source, options)) orelse .default;
    }
};

/// A diff or merge tool the person added: its name, which the pop-ups of the diff and the merge
/// tool list it by, and the lines of `sh` git runs it with, in which `$LOCAL`, `$REMOTE`, `$BASE`
/// and `$MERGED` are the files, as git's `difftool.<tool>.cmd` and `mergetool.<tool>.cmd` have
/// them. One with no diff command is no diff tool, and one with no merge command no merge tool
/// (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
pub const CustomTool = struct {
    /// Made by the core as the tool is added, and what `StateSettings.diffTool` and `.mergeTool`
    /// name it by.
    id: []const u8,
    name: []const u8,
    diff: ?[]const u8 = null,
    merge: ?[]const u8 = null,
    /// The merge command's exit code says whether the merge succeeded: where it doesn't, git
    /// compares the file with what it was before.
    trustsExitCode: bool = false,
};

/// The fields of the sheet Custom Tools: those of the tool its list has selected, empty while none
/// is. Each applies as it is left, a checkbox as it changes
/// (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
pub const CustomToolFields = struct {
    name: ?[]const u8 = null,
    diff: ?[]const u8 = null,
    merge: ?[]const u8 = null,
    trustsExitCode: ?bool = null,

    pub const initial: CustomToolFields = .{ .name = "", .diff = "", .merge = "", .trustsExitCode = false };

    pub fn label(field: std.meta.FieldEnum(CustomToolFields), language: Language) []const u8 {
        return words.wordIn(@TypeOf(field), .settings, .customToolLabel, language, field);
    }
};

/// A field of the sheet Custom Tools, one per field of `CustomToolFields`, in their order.
pub const CustomToolField = enum {
    name,
    diff,
    merge,
    trustsExitCode,

    comptime {
        const fields = @typeInfo(CustomToolFields).@"struct".field_names;
        const cases = @typeInfo(CustomToolField).@"enum".field_names;
        Always.at(.a_custom_tool_field_for_each_field, fields.len == cases.len);
        for (fields, cases) |field, case| Always.at(.a_custom_tool_field_for_each_field, std.mem.eql(u8, field, case));
    }
};

/// The field of the sheet Custom Tools a control applies, the payload of `customTool.apply`; named
/// apart from `SettingsApply.field`, as a payload's field has one type in the whole machine.
pub const CustomToolApply = struct {
    toolField: CustomToolField,
};

/// A tool of the sheet Custom Tools, by its place in the list: the payload of `customTool.select`.
pub const CustomToolChoice = struct {
    place: u32,
};

/// The diff or merge tool a file opens in: one GitDesk knows, by its id (`CompareTools`), or one the
/// person added, by its command (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
pub const CompareTool = union(enum) {
    known: []const u8,
    custom: CustomCommand,
};

/// The command of a tool the person added, as git is handed it, with the tool's name, which a
/// failure names.
pub const CustomCommand = struct {
    name: []const u8,
    cmd: []const u8,
    /// Of a merge command: its exit code says whether the merge succeeded.
    trustsExitCode: bool = false,
};

/// A commit template of GitDesk's: its name, which the menu of the commit form lists, and its text,
/// whose first line is the summary, as git's template file is. Lines that start with `#` are
/// comments, which a pick takes out.
pub const CommitTemplate = struct {
    name: []const u8,
    text: []const u8,
};

/// A commit template of the pane Templates, by its place in the list: the payload of
/// `settings.template.select`.
pub const TemplateChoice = struct {
    place: u32,
};

/// The placeholder selected alone in the Message of the pane Templates, a pill clicked, by its
/// place among `FormDialogModel.templatePlaceholders`; null where the selection is anything else:
/// the payload of `settings.placeholder.select`
/// (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
pub const PlaceholderChoice = struct {
    placeholder: ?u32 = null,
};

/// A value of the placeholder selected, by its place among its values: the payload of
/// `settings.value.select`.
pub const ValueChoice = struct {
    value: u32,
};

/// A value of the placeholder selected moved by a drag (`settings.value.move`): the value, by its
/// place, and the value it lands right before, by its place among the values as they are; none for
/// after every other value.
pub const ValueMove = struct {
    value: u32,
    beforeValue: ?u32 = null,
};

/// A program of the platform that a folder opens with, as the shell lists it, or a diff or merge
/// tool, as the executor of the tools lists it.
pub const Program = struct {
    /// The platform's own identifier of it, such as a bundle identifier on macOS, or the name the
    /// executor of the tools knows a tool by. The core keeps it, hands it back in a request and
    /// compares it with those listed, and never reads into it.
    id: []const u8,
    /// What the system calls it.
    name: []const u8,
};

/// The editors and the terminals the shell found installed, which it can open a folder with; a
/// shell that lists none answers two empty lists.
pub const Programs = struct {
    editors: []const Program = &.{},
    terminals: []const Program = &.{},
};

/// The diff tools and the merge tools of those GitDesk knows that are installed, which git can
/// start (`src/exec/tools.zig`, docs/decisions.md).
pub const CompareTools = struct {
    diffTools: []const Program = &.{},
    mergeTools: []const Program = &.{},
};

/// What the settings open something with: the system's default, or a program by its id.
pub const ProgramChoice = union(enum) {
    default,
    program: []const u8,
};

/// What a repository connects to its remote over SSH with, as its settings pick it: ssh's own way,
/// the agent's keys and those ssh's config names, with no `core.sshCommand` of the repository's
/// own; a private key GitDesk found, by its id, the path of its file, which the repository's own
/// `core.sshCommand` then holds ssh to; or the `core.sshCommand` GitDesk didn't write, kept as it
/// is (docs/decisions.md).
pub const SshKeyChoice = union(enum) {
    ssh,
    key: []const u8,
    command,
};

/// A prompt a confirmation turned off, with its box "Do not show this message again".
pub const PromptOff = struct {
    prompt: Prompt,
};

/// What a change of the app's settings saves: what of git's global config waits to be written, the
/// name, the email and the branch a new repository starts on, each null where it doesn't, and the
/// settings the core keeps, null where none waits
/// (docs/adr/0260-the-settings-apply-a-change-at-once-in-a-pane-per-region.md).
pub const AppSettingsRequest = struct {
    name: ?[]const u8 = null,
    email: ?[]const u8 = null,
    /// `init.defaultBranch` of git's global config, written where the settings changed it, as
    /// GitHub Desktop writes it only then.
    defaultBranch: ?[]const u8 = null,
    /// `commit.gpgSign` and `tag.gpgSign` of git's global config, written where the settings
    /// changed them, and the key, `user.signingKey` and `gpg.format` (docs/decisions.md).
    signCommits: ?bool = null,
    signTags: ?bool = null,
    signingKey: ?SigningPick = null,
    /// `gpg.ssh.allowedSignersFile` of git's global config, the path of the file of the allowed
    /// signers, where the settings changed it; empty unsets it.
    allowedSigners: ?[]const u8 = null,
    /// Every group of the repositories, where a change of them waits
    /// (docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md).
    repositoryGroups: ?RepositoryGroups = null,
    settings: ?StateSettings = null,
};

/// The key the settings picked to sign with; null for none, which unsets `user.signingKey` and
/// `gpg.format`.
pub const SigningPick = struct {
    key: ?SigningKeyId = null,
};

/// A group of repositories the person named in the settings: its name, and the paths of its
/// repositories as the list names them, in the order they were put in it; an empty group holds
/// none. A repository is in one group at most
/// (docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md).
pub const RepositoryGroup = struct {
    name: []const u8,
    repositories: []const []const u8 = &.{},
};

/// What `State.RepositoryGroups` saves: every group, in their order.
pub const RepositoryGroups = struct {
    groups: []const RepositoryGroup = &.{},
};

/// A group of the pane Repositories, by its place in the list: the payload of
/// `settings.group.select`.
pub const GroupChoice = struct {
    place: u32,
};

/// A repository of the pane Repositories and the group its pop-up button chose, by its place;
/// null for none: the payload of `settings.repository.group`.
pub const GroupMove = struct {
    repository: []const u8,
    group: ?u32 = null,
};

/// A pane of the app's settings, with its name, which titles the window while it shows
/// (docs/adr/0260-the-settings-apply-a-change-at-once-in-a-pane-per-region.md).
pub const SettingsPane = enum {
    /// The editor and the terminal things open in, and the diff and merge tools.
    integrations,
    /// The identity of git's global config, the branch a new repository starts on, how commits
    /// and tags are signed, and the button that opens the file.
    git,
    /// The diff's tab size, and whether dates are absolute, as GitHub Desktop's Appearance has
    /// them; the theme and the formats of dates and numbers are the system's (docs/decisions.md).
    appearance,
    /// The confirmations, and what a branch switch does with the changes.
    prompts,
    /// GitDesk's commit templates, a list of them beside the name and the message of the one
    /// selected (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md).
    templates,
    /// The groups of the repositories, a list of them beside the name of the one selected and the
    /// repositories, each with its group
    /// (docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md).
    repositories,

    pub fn text(pane: SettingsPane, language: Language) []const u8 {
        return words.wordIn(SettingsPane, .settings, .settingsPaneText, language, pane);
    }

    /// The pane the saved state names: one this GitDesk doesn't know, which a newer one wrote, is
    /// the first, so the file still reads (docs/adr/0235-what-gitdesk-saves-on-disk.md).
    pub fn jsonParse(
        a: std.mem.Allocator,
        source: anytype,
        options: std.json.ParseOptions,
    ) std.json.ParseError(@TypeOf(source.*))!SettingsPane {
        const name = try std.json.innerParse([]const u8, a, source, options);
        return std.meta.stringToEnum(SettingsPane, name) orelse .integrations;
    }

    pub fn jsonParseFromValue(
        a: std.mem.Allocator,
        source: std.json.Value,
        options: std.json.ParseOptions,
    ) std.json.ParseFromValueError!SettingsPane {
        const name = try std.json.innerParseFromValue([]const u8, a, source, options);
        return std.meta.stringToEnum(SettingsPane, name) orelse .integrations;
    }
};

/// The pane of the settings to show, the payload of `settings.pane.select`.
pub const SettingsPanePick = struct {
    pane: SettingsPane,
};

/// A field of the app's settings, one per field of `AppSettingsFields`, in their order.
pub const SettingsField = enum {
    editor,
    terminal,
    diffTool,
    mergeTool,
    name,
    email,
    defaultBranch,
    signCommits,
    signTags,
    signingKey,
    allowedSigners,
    tabSize,
    absoluteDates,
    removingRepositories,
    discardingChanges,
    discardingStash,
    checkingOutCommit,
    forcePushing,
    undoCommit,
    removingWorktrees,
    committingHiddenChanges,
    branchSwitchBehavior,
    templateName,
    templateText,
    templateValue,
    groupName,

    comptime {
        const fields = @typeInfo(AppSettingsFields).@"struct".field_names;
        const cases = @typeInfo(SettingsField).@"enum".field_names;
        Always.at(.a_settings_field_for_each_setting, fields.len == cases.len);
        for (fields, cases) |field, case| Always.at(.a_settings_field_for_each_setting, std.mem.eql(u8, field, case));
    }
};

/// The field of the settings a control applies, the payload of `settings.apply`: a checkbox, a
/// pop-up button or a radio button as it changes, a text field as it is left or Return is pressed
/// (docs/adr/0260-the-settings-apply-a-change-at-once-in-a-pane-per-region.md).
pub const SettingsApply = struct {
    field: SettingsField,
};

/// The kind of key git signs with, `gpg.format`: GPG's, `openpgp`, which git takes where the
/// config names none, or an SSH key's, `ssh`.
pub const SigningFormat = enum {
    openpgp,
    ssh,

    /// The kind as the settings and the history name it.
    pub fn text(format: SigningFormat, language: Language) []const u8 {
        return words.wordIn(SigningFormat, .settings, .signingFormatText, language, format);
    }
};

/// What a git config says of signing: whether commits are signed, `commit.gpgSign`, and tags,
/// `tag.gpgSign`, and the key they are signed with, `user.signingKey` with `gpg.format`; none where
/// it names no key, and git's own way finds one, as GPG's key of the committer's email. And the
/// file of the allowed signers an SSH signature is checked with, `gpg.ssh.allowedSignersFile`, as
/// it is written; none where it names none, and git checks no SSH signature. GitDesk writes no
/// line of that file (docs/decisions.md).
pub const Signing = struct {
    commits: bool = false,
    tags: bool = false,
    key: ?SigningKeyId = null,
    allowedSigners: ?[]const u8 = null,
};

/// A key git signs with, as git's config names it: its kind, and `user.signingKey`, the
/// fingerprint of a GPG key, the path of an SSH public key's file, or `key::` and an SSH public key
/// the agent holds.
pub const SigningKeyId = struct {
    format: SigningFormat = .openpgp,
    id: []const u8,

    /// What git's `user.signingKey` starts with where it holds an SSH public key itself.
    pub const literal_prefix = "key::";

    /// Whether the id is an SSH public key itself, not a file's path or a GPG key's fingerprint.
    pub fn literal(key: SigningKeyId) bool {
        return std.mem.startsWith(u8, key.id, literal_prefix);
    }
};

/// A key that can sign, which the settings offer: those of GPG with a secret key that signs, and
/// the SSH public keys of `~/.ssh` and of the agent.
pub const SigningKey = struct {
    key: SigningKeyId,
    /// Whose it is: the first user id of a GPG key, "Ada Lovelace <ada@example.com>", or the
    /// comment of an SSH key; the name of its file where it has none.
    name: []const u8,
    /// Where it is told from the others: the last 16 digits of a GPG key's fingerprint, the file of
    /// an SSH key under the home, `~/.ssh/id_ed25519.pub`, or empty for one of the agent alone.
    detail: []const u8 = "",
};

/// The keys that can sign, in the order the settings list them: those of GPG first.
pub const SigningKeys = struct {
    keys: []const SigningKey = &.{},
};

/// The branch a repository GitDesk makes starts on where git's global config names none, as
/// GitHub Desktop's `DefaultBranchInDesktop`.
pub const new_repository_branch = "main";
