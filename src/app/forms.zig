//! GitDesk's forms: the rules that make each valid (ADR 0005, ADR 0046). The
//! app core holds the values of each open form, and those of the commit
//! message always, in a `uim.FormStore`; what a form starts with is the
//! `initial` of its fields type (types.zig). The library holds the rest of a
//! form and sends it with the event.
//!
//! A validator reads the values and the `Facts` of the model and writes an
//! error or a hint per field. The runtime asks for it through the `validate`
//! hook when the form opens, after an edit and whenever the model may have
//! changed; the request builder asks again when the form is submitted.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const gitdesk = @import("gitdesk_machine");
const M = gitdesk.M;
const t = gitdesk.types;
const Rt = uim.Runtime(M);
const Touched = @import("../app.zig").Touched;
const texts = @import("texts.zig");
const must = uim.must;
const words = gitdesk.words;
const say = words.say;
const plain = words.plain;
const Language = t.Language;

/// What the validators read of the model.
pub const Facts = struct {
    /// The language the errors and the hints are worded in.
    language: Language,
    /// The current branch.
    branch: []const u8,
    branches: []const []const u8,
    /// The branch the history shows, where it is not the current one: a cherry-pick goes onto any
    /// other (docs/adr/index.md#0215).
    shown: ?[]const u8 = null,
    /// The history shows a remote's branch: a cherry-pick goes onto any local branch, the current
    /// one too.
    showsRemote: bool = false,
    /// The paths of the repositories GitDesk knows.
    repositories: []const []const u8,
    /// The person's home, from which a path typed from `~` is read; null where the shell names none.
    home: ?[]const u8 = null,
    /// Every local tag of the repository, as the status lists them, whatever commit each is on.
    tags: []const []const u8 = &.{},
    /// The worktrees of the current repository, for the branches they have checked out.
    worktrees: []const t.WorktreeInfo = &.{},
    /// The URL of `origin` as the repository settings read it; null where it has none.
    remoteUrl: ?[]const u8 = null,
    /// The remotes of the repository, as the status lists them.
    remotes: []const t.RemoteInfo = &.{},
    /// The submodules of the working tree, as the status lists them.
    submodules: []const t.SubmoduleInfo = &.{},
    /// The remote the dialog open renames or edits the URL of; null for none.
    editedRemote: ?[]const u8 = null,
    /// The branch the dialog open renames; null for none.
    renamedBranch: ?[]const u8 = null,
    /// The worktree the dialog open renames, by its folder; null for none.
    renamedWorktree: ?[]const u8 = null,
    /// git-flow's prefix of the kind the open Start makes, before the name it is given; null for
    /// none (docs/adr/0300-branches-follow-a-workflow.md).
    startPrefix: ?[]const u8 = null,
    /// The open Finish of git-flow tags its branch, a release or a hotfix.
    finishTags: bool = false,
    /// The editors, the terminals and the diff and merge tools found as the settings opened, and
    /// the settings the core keeps.
    found: Found = .{},
    settings: t.StateSettings = .{},
    /// The groups of the repositories as the settings apply them, and the place of the one the
    /// pane Repositories selects, whose name the form edits
    /// (docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md).
    groups: []const t.RepositoryGroup = &.{},
    group: ?u32 = null,
    /// The Message of the commit template the pane Templates selects, as it is applied, the
    /// placeholder of it selected and the value of its list selected, which the form renames; null
    /// while none is (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
    selectedValue: ?SelectedValue = null,
    /// The local branches the status counted against HEAD (`Status.branchCounts`).
    counts: []const t.BranchCount = &.{},
    /// The issues and milestones of the working tree open, as they were read last, with the
    /// branches and tags an issue can be about (`t.Issues.refs`); none before.
    issues: t.Issues = .{},
    /// The branch the dialog of a merge picked that git found no commit in common with HEAD, which
    /// it refuses to merge.
    unrelated: ?[]const u8 = null,
};

/// A value selected of a placeholder of a commit template's Message: the Message, the placeholder
/// and the value's place among its values.
pub const SelectedValue = struct {
    text: []const u8,
    placeholder: t.Placeholder,
    value: u32,
};

/// The commits HEAD and the local branch `branch` each have that the other hasn't, as the status
/// counted them in `counts`; null where it didn't.
pub fn countsOf(counts: []const t.BranchCount, branch: []const u8) ?t.AheadBehind {
    for (counts) |counted| if (std.mem.eql(u8, counted.branch, branch)) return counted.counts;
    return null;
}

/// The counts say the branch `picked` has no commit HEAD hasn't: a merge of it or a rebase onto it
/// has nothing to do, and the dialog's submit is off, as GitHub Desktop's `canStartOperation` has
/// it. A branch not counted brings what it may.
fn bringsNothing(facts: Facts, picked: ?[]const u8) bool {
    const counted = countsOf(facts.counts, picked orelse return false) orelse return false;
    return counted.behind == 0;
}

/// git found that the branch `picked` has no commit in common with HEAD: it refuses to merge it, and
/// the dialog's submit is off, as GitHub Desktop's `canStartOperation` has it for `Invalid`.
fn unrelated(facts: Facts, picked: ?[]const u8) bool {
    const branch = picked orelse return false;
    return std.mem.eql(u8, facts.unrelated orelse return false, branch);
}

/// The branch of a merge or a rebase that brings nothing says nothing of its error: the dialog's
/// status line says it already ("main is already up to date with feature-x"), and the form stays
/// not valid. So does one of a merge git refuses for unrelated histories. The error is kept for a
/// check of the request, which names it.
pub fn quietBringsNothing(comptime form: M.Form, facts: Facts, checked: *Rt.Checked(form)) void {
    if (form != .MergeDialog and form != .RebaseDialog) return;
    const branch = checked.fields.branch;
    if (bringsNothing(facts, branch) or (form == .MergeDialog and unrelated(facts, branch))) checked.quieten(.branch);
}

/// The choices of a program the settings have: the editor and the terminal
/// (docs/adr/index.md#0207), and the diff and the merge tool (docs/decisions.md), each a field of
/// `AppSettingsFields` and of `StateSettings` by its name.
pub const ProgramKind = enum {
    editor,
    terminal,
    diffTool,
    mergeTool,

    pub const all = std.enums.values(ProgramKind);
};

/// What was found installed as the settings opened: the editors and the terminals the shell found,
/// and the diff and merge tools the executor of the tools did; and the tools the person added
/// (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
pub const Found = struct {
    programs: t.Programs = .{},
    tools: t.CompareTools = .{},
    custom: []const t.CustomTool = &.{},
};

/// The command of `tool` that makes it a tool of `kind`, the diff or the merge tool; null of the
/// editor and the terminal, and where it has none.
pub fn commandOf(tool: t.CustomTool, kind: ProgramKind) ?[]const u8 {
    return switch (kind) {
        .editor, .terminal => null,
        .diffTool => tool.diff,
        .mergeTool => tool.merge,
    };
}

/// Whether `id` is one the core made for a tool the person added (`newToolId`): no tool GitDesk
/// knows has such an id.
pub fn isCustomId(id: []const u8) bool {
    return std.mem.startsWith(u8, id, custom_id);
}

const custom_id = "custom-";

/// The tool the person added whose id is `id`, where it is a tool of `kind`.
pub fn customOf(found: Found, kind: ProgramKind, id: []const u8) ?t.CustomTool {
    for (found.custom) |tool| {
        if (std.mem.eql(u8, tool.id, id)) return if (commandOf(tool, kind) != null) tool else null;
    }
    return null;
}

/// The programs of `kind` that were found.
pub fn listed(found: Found, kind: ProgramKind) []const t.Program {
    return switch (kind) {
        .editor => found.programs.editors,
        .terminal => found.programs.terminals,
        .diffTool => found.tools.diffTools,
        .mergeTool => found.tools.mergeTools,
    };
}

/// The program of `kind` the settings name; null for the default, or none of a tool.
pub fn named(settings: t.StateSettings, kind: ProgramKind) ?t.Program {
    return switch (kind) {
        inline else => |k| @field(settings, @tagName(k)),
    };
}

/// The choice the settings make with `chosen`, a `?t.Program` or the `?t.SigningKeyId` of the key to
/// sign with: its id, the default for none.
pub fn choiceOf(chosen: anytype) t.ProgramChoice {
    return if (chosen) |one| .{ .program = one.id } else .default;
}

/// The choice of the key to connect over SSH with that the repository settings open with, as
/// `read` has it: the `core.sshCommand` GitDesk didn't write, where one is in force, kept; the key
/// of GitDesk's; else ssh's own way.
pub fn sshKeyChoiceOf(read: t.RepositorySettings) t.SshKeyChoice {
    if (read.sshCommand != null) return .command;
    return if (read.sshKey) |file| .{ .key = file } else .ssh;
}

/// What saving `choice` writes of the key to connect over SSH with, against what the settings
/// opened with, `read`: the repository's own `core.sshCommand` unset, where ssh's own way is picked
/// over a command of the repository's own; GitDesk's command of a key picked that `read` found, or
/// the one its config names; null where nothing changes, a command GitDesk didn't write kept, or a
/// key that is neither.
pub fn sshKeyRequestOf(choice: t.SshKeyChoice, read: t.RepositorySettings) ?t.SshKeyRequest {
    switch (choice) {
        .command => return null,
        .ssh => {
            const local = if (read.sshCommand) |command| command.local else false;
            return if (read.sshKey != null or local) .{} else null;
        },
        .key => |file| {
            const kept = if (read.sshKey) |own| std.mem.eql(u8, own, file) else false;
            if (kept) return null;
            for (read.sshKeys) |key| if (std.mem.eql(u8, key.file, file)) return .{ .key = file };
            return null;
        },
    }
}

/// The key to sign with that `choice` names: one of `found` by its id, else the one `configured`,
/// the key the config names, where its id is that; one of neither is of GPG, as git takes an id without
/// `gpg.format`. None for the default.
pub fn keyOf(choice: t.ProgramChoice, found: []const t.SigningKey, configured: ?t.SigningKeyId) ?t.SigningKeyId {
    const id = switch (choice) {
        .default => return null,
        .program => |id| id,
    };
    for (found) |key| if (std.mem.eql(u8, key.key.id, id)) return key.key;
    if (configured) |key| if (std.mem.eql(u8, key.id, id)) return key;
    return .{ .format = .openpgp, .id = id };
}

/// The program of `kind` whose id is `id`: one that was found or the person added, else the one
/// the settings name; null where it is neither.
pub fn programOf(found: Found, settings: t.StateSettings, kind: ProgramKind, id: []const u8) ?t.Program {
    for (listed(found, kind)) |program| if (std.mem.eql(u8, program.id, id)) return program;
    if (customOf(found, kind, id)) |tool| return .{ .id = tool.id, .name = tool.name };
    const kept = named(settings, kind) orelse return null;
    return if (std.mem.eql(u8, kept.id, id)) kept else null;
}

/// The values of `form`, checked against `facts`: an error and a hint per
/// field, allocated in `a`.
pub fn validate(a: Allocator, comptime form: M.Form, facts: Facts, values: M.FieldsOf(form)) Rt.Checked(form) {
    var unchanged: M.FlagsOf(form) = .{};
    return checkedOf(a, form, facts, values, &unchanged);
}

/// The values of `form`, checked against `facts` as `validate` checks them, with each field that
/// is not `touched` quiet where it holds nothing or its error is that the name is unchanged: it
/// says nothing of its error yet, which keeps the form from being valid and shows nothing. A
/// field that holds something shows its error, set by the user or by the core
/// (docs/adr/index.md#0101), but that one, which says only that it still holds what the dialog
/// opened with: a rename that opens with the name it renames says so once it is edited.
pub fn validateTouched(
    a: Allocator,
    comptime form: M.Form,
    facts: Facts,
    values: M.FieldsOf(form),
    touched: Touched,
) Rt.Checked(form) {
    var unchanged: M.FlagsOf(form) = .{};
    var checked = checkedOf(a, form, facts, values, &unchanged);
    inline for (@typeInfo(M.FieldsOf(form)).@"struct".field_names, 0..) |name, i| {
        const quiet = holdsNothing(@field(checked.fields, name)) or @field(unchanged, name);
        if (!touched.isSet(i) and quiet) checked.quieten(@field(M.FieldOf(form), name));
    }
    return checked;
}

/// The values of `form` checked against `facts`, with each field whose error is that the name is
/// unchanged marked in `unchanged`.
fn checkedOf(
    a: Allocator,
    comptime form: M.Form,
    facts: Facts,
    values: M.FieldsOf(form),
    unchanged: *M.FlagsOf(form),
) Rt.Checked(form) {
    var out: Rt.Checked(form) = .{ .fields = values };
    check(a, form, facts, values, &out.errors, &out.hints, unchanged);
    return out;
}

/// A field holds nothing: it is null, a text of white space only, or an empty secret.
fn holdsNothing(value: anytype) bool {
    const held = value orelse return true;
    if (@TypeOf(held) == uim.Secret) return held.text.len == 0;
    return if (@TypeOf(held) == []const u8) blank(held) else false;
}

/// The errors of a form in one line, for the cause of `Form.Invalid`.
pub fn errorText(a: Allocator, errors: anytype) []const u8 {
    var out: std.ArrayList(u8) = .empty;
    inline for (@typeInfo(@TypeOf(errors)).@"struct".field_names) |field| if (@field(errors, field)) |text| {
        if (out.items.len != 0) must(out.appendSlice(a, "; "));
        must(out.print(a, "{s}: {s}", .{ field, text }));
    };
    return out.items;
}

/// A branch's or a tag's name as `git check-ref-format --branch` takes it, cleaned as GitHub
/// Desktop's `sanitizedRefName` does: a run of white space, control characters and `~^:?*[\`
/// becomes '-', and so do `@{` and a `.lock` at the end of a part between slashes; a run of
/// dots is one, the dots at a part's start go, and so does a part left empty. The `-`, `.` and
/// `/` at the ends of the whole go, and the rules are applied again until they change nothing.
pub fn sanitizeRef(a: Allocator, name: []const u8) []const u8 {
    var clean = sanitizedOnce(a, name);
    while (true) {
        const again = sanitizedOnce(a, clean);
        if (std.mem.eql(u8, again, clean)) return clean;
        clean = again;
    }
}

fn sanitizedOnce(a: Allocator, name: []const u8) []const u8 {
    var out: std.ArrayList(u8) = .empty;
    var in_run = false;
    for (std.mem.trim(u8, name, &std.ascii.whitespace)) |c| {
        const at_brace = c == '{' and std.mem.endsWith(u8, out.items, "@");
        if (at_brace) out.items.len -= 1;
        if (at_brace or std.ascii.isWhitespace(c) or std.ascii.isControl(c) or
            std.mem.findScalar(u8, "~^:?*[\\", c) != null)
        {
            if (!in_run) must(out.append(a, '-'));
            in_run = true;
            continue;
        }
        in_run = false;
        if (c == '.' and std.mem.endsWith(u8, out.items, ".")) continue;
        must(out.append(a, c));
    }
    var joined: std.ArrayList(u8) = .empty;
    var parts = std.mem.splitScalar(u8, out.items, '/');
    while (parts.next()) |whole| {
        const part = std.mem.trimStart(u8, whole, ".");
        if (part.len == 0) continue;
        if (joined.items.len != 0) must(joined.append(a, '/'));
        if (std.mem.endsWith(u8, part, ".lock")) {
            must(joined.appendSlice(a, part[0 .. part.len - ".lock".len]));
            must(joined.append(a, '-'));
        } else must(joined.appendSlice(a, part));
    }
    return std.mem.trim(u8, joined.items, "-./");
}

/// The branch of git-flow's sheet `typed` names, of the local `branches`: the one of them it names,
/// else the name Set Up makes it with.
pub fn flowBranch(a: Allocator, branches: []const []const u8, typed: ?[]const u8) []const u8 {
    const name = trimmed(typed);
    return if (contains(branches, name)) name else sanitizeRef(a, name);
}

/// `prefix`, the start of a branch's or a tag's name git-flow puts before what is typed, as git
/// takes it: `sanitizeRef`'s rules, but at its end, which the name goes on from, a `/` or a `-`
/// stays. Empty where nothing of it is left.
pub fn sanitizePrefix(a: Allocator, prefix: []const u8) []const u8 {
    // A name after it keeps its end from being trimmed: the `x` is the last of what is sanitized,
    // whatever went before.
    const started = sanitizeRef(a, must(std.mem.concat(a, u8, &.{ trimmed(prefix), "x" })));
    return started[0 .. started.len - 1];
}

/// The last part of a path: what a repository is called in the UI.
pub fn lastPart(path: []const u8) []const u8 {
    const whole = std.mem.trimEnd(u8, path, "/");
    const slash = std.mem.findScalarLast(u8, whole, '/') orelse return whole;
    return whole[slash + 1 ..];
}

/// The name of the folder a clone of `source` makes, as git and GitHub Desktop take it from a URL,
/// an scp-like address or a path: the last part after a `/` or a `:`, without a trailing `/`,
/// `/.git` or `.git`. Null where that leaves nothing, `.` or `..`, which name no folder of its own.
pub fn cloneName(source: []const u8) ?[]const u8 {
    var whole = std.mem.trimEnd(u8, trimmed(source), "/");
    if (std.mem.endsWith(u8, whole, "/.git")) whole = std.mem.trimEnd(u8, whole[0 .. whole.len - "/.git".len], "/");
    const cut = std.mem.findLastAny(u8, whole, "/:");
    var name = if (cut) |at| whole[at + 1 ..] else whole;
    if (std.mem.endsWith(u8, name, ".git")) name = name[0 .. name.len - ".git".len];
    if (name.len == 0 or std.mem.eql(u8, name, ".") or std.mem.eql(u8, name, "..")) return null;
    return name;
}

/// The URL of the default remote of the status `s`, the one `remoteName` names, as the saved state
/// keeps it for Clone Again (`savedUrl`); null where the status names none, or it has no URL.
pub fn defaultRemoteUrl(a: Allocator, s: t.Status) ?[]const u8 {
    const remote = remoteOf(s.remotes, s.remoteName orelse return null) orelse return null;
    return savedUrl(a, remote.url orelse return null);
}

/// The URL `url` as the saved state keeps it, without a password: a URL of the web without the
/// user and the password before its host, where a token stands in either; another URL with a scheme
/// without the password, its user kept, as ssh logs in as `git@`; an scp-like address or a path as
/// it is. Allocated in `a` where it is cut.
pub fn savedUrl(a: Allocator, url: []const u8) []const u8 {
    const scheme_end = std.mem.find(u8, url, "://") orelse return url;
    const host_start = scheme_end + 3;
    const rest = url[host_start..];
    const authority_end = std.mem.findAny(u8, rest, "/?#") orelse rest.len;
    const at = std.mem.findScalarLast(u8, rest[0..authority_end], '@') orelse return url;
    const scheme = url[0..scheme_end];
    const web = std.ascii.eqlIgnoreCase(scheme, "https") or std.ascii.eqlIgnoreCase(scheme, "http");
    const user_end = if (web) 0 else std.mem.findScalar(u8, rest[0..at], ':') orelse return url;
    const user = rest[0..user_end];
    return must(std.mem.concat(a, u8, &.{ url[0..host_start], user, if (user.len == 0) "" else "@", rest[at + 1 ..] }));
}

test "the saved state keeps a remote's URL without its password" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const expectEqualStrings = std.testing.expectEqualStrings;
    try expectEqualStrings("https://host/ada/x.git", savedUrl(a, "https://ada:s3cret@host/ada/x.git"));
    try expectEqualStrings("https://host/ada/x.git", savedUrl(a, "https://ghp_token@host/ada/x.git"));
    try expectEqualStrings("ssh://git@host/ada/x.git", savedUrl(a, "ssh://git:s3cret@host/ada/x.git"));
    try expectEqualStrings("ssh://git@host/ada/x.git", savedUrl(a, "ssh://git@host/ada/x.git"));
    try expectEqualStrings("git@host:ada/x.git", savedUrl(a, "git@host:ada/x.git"));
    try expectEqualStrings("/srv/git/x.git", savedUrl(a, "/srv/git/x.git"));
    try expectEqualStrings("https://host/a@b", savedUrl(a, "https://host/a@b"));
}

/// The folder a clone makes, as the clone dialog's fields `values` hold them: the name its source
/// gives it, in the Local Path, read from the person's home `home` where it is written from `~`.
/// Null while either field holds nothing, and where the source names no folder.
pub fn cloneFolder(a: Allocator, home: ?[]const u8, values: t.CloneFields) ?[]const u8 {
    if (trimmed(values.path).len == 0) return null;
    const name = cloneName(values.source orelse return null) orelse return null;
    return inFolder(a, home, values.path, name);
}

/// The folder `path` is in, as `lastPart` names what is in it: "/" for a path at the top, "" for a
/// path of one part.
pub fn folderOf(path: []const u8) []const u8 {
    const whole = std.mem.trimEnd(u8, path, "/");
    const slash = std.mem.findScalarLast(u8, whole, '/') orelse return "";
    return if (slash == 0) "/" else whole[0..slash];
}

/// Whether the folder the dialog that creates a repository names, its name in its path, is one of
/// `repositories`: where its field `name` says it already holds a repository.
pub fn createsKnown(home: ?[]const u8, repositories: []const []const u8, v: t.CreateRepositoryFields) bool {
    const name = trimmed(v.name);
    if (name.len == 0 or trimmed(v.path).len == 0) return false;
    const typed: Typed = .of(home, v.path);
    const parts = [_][]const u8{ typed.head, std.mem.trimEnd(u8, typed.tail, "/"), "/", name };
    for (repositories) |repository| if (isParts(repository, &parts)) return true;
    return false;
}

/// Whether the path the dialog that adds a repository holds is one of `repositories`, which Add only
/// opens.
pub fn addsKnown(home: ?[]const u8, repositories: []const []const u8, path: ?[]const u8) bool {
    const typed: Typed = .of(home, path);
    const parts = [_][]const u8{ typed.head, std.mem.trimEnd(u8, typed.tail, "/") };
    if (parts[0].len + parts[1].len == 0) return false;
    for (repositories) |repository| if (isParts(repository, &parts)) return true;
    return false;
}

/// Where `name` is in `folder`, a path as it was typed: what a form with a folder and a name
/// creates.
pub fn inFolder(a: Allocator, home: ?[]const u8, folder: ?[]const u8, name: []const u8) []const u8 {
    const typed: Typed = .of(home, folder);
    return must(a.print("{s}{s}/{s}", .{ typed.head, std.mem.trimEnd(u8, typed.tail, "/"), name }));
}

/// The path `text` as it was typed, whole: without the white space around it, and from the
/// person's home, `home`, where it is written from `~`.
pub fn wholePath(a: Allocator, home: ?[]const u8, text: ?[]const u8) []const u8 {
    const typed: Typed = .of(home, text);
    return must(a.print("{s}{s}", .{ typed.head, typed.tail }));
}

/// Whether the path `text` as it was typed is `path`, as `wholePath` makes it whole.
pub fn typedIs(home: ?[]const u8, text: ?[]const u8, path: []const u8) bool {
    const typed: Typed = .of(home, text);
    return isParts(path, &.{ typed.head, typed.tail });
}

/// A path as it was typed, in the two parts that make it up: `~` and what starts with `~/` are read
/// from the person's home, as GitHub Desktop's `untildify` reads them; any other path, and every
/// path where the shell names no home, is the path typed.
const Typed = struct {
    head: []const u8 = "",
    tail: []const u8,

    fn of(home: ?[]const u8, text: ?[]const u8) Typed {
        const path = trimmed(text);
        const from = home orelse return .{ .tail = path };
        if (!fromHome(path)) return .{ .tail = path };
        return .{ .head = std.mem.trimEnd(u8, from, "/"), .tail = path[1..] };
    }
};

/// Whether `path` is written from the home of the person: `~`, or what starts with `~/`.
fn fromHome(path: []const u8) bool {
    return path.len != 0 and path[0] == '~' and (path.len == 1 or path[1] == '/');
}

/// Whether `path` is `parts`, one after the other.
fn isParts(path: []const u8, parts: []const []const u8) bool {
    var rest = path;
    for (parts) |part| {
        if (!std.mem.startsWith(u8, rest, part)) return false;
        rest = rest[part.len..];
    }
    return rest.len == 0;
}

// ---- the rules ----

/// Writes what is wrong with the values `v` of `form` to `errors`, and what
/// the user should know about them to `hints`; and marks in `unchanged` a field whose error is that
/// the name is the one it renames.
fn check(
    a: Allocator,
    comptime form: M.Form,
    facts: Facts,
    v: M.FieldsOf(form),
    errors: anytype,
    hints: anytype,
    unchanged: *M.FlagsOf(form),
) void {
    const in = facts.language;
    switch (form) {
        .WelcomeConfigureGit, .AppSettingsDialog => {
            errors.name = required(in, v.name);
            errors.email = emailError(in, v.email);
            if (form == .AppSettingsDialog) checkSettings(a, facts, v, errors, hints);
        },
        .CreateRepositoryDialog => {
            errors.name = required(in, v.name);
            errors.path = folderError(in, facts.home, v.path);
            // A license with a line of copyright names its year, which the form opens with as
            // this year and the person may type over (ADR 0120, ADR 0272).
            const license: t.License = v.license orelse .none;
            if (license.namesHolder()) {
                if (blank(v.year)) {
                    errors.license = plain(in, .enter_license_year);
                } else if (!isYear(trimmed(v.year))) errors.year = plain(in, .not_a_year);
            }
            if (blank(v.name) or errors.path != null) return;
            const at = inFolder(a, facts.home, v.path, trimmed(v.name));
            errors.name = taken(a, facts, at);
            hints.path = say(a, in, .created_at, .{ .path = at });
        },
        .AddLocalRepositoryDialog => {
            errors.path = required(in, v.path);
            if (addsKnown(facts.home, facts.repositories, v.path)) hints.path = plain(in, .repository_known);
        },
        .CloneRepositoryDialog => {
            errors.source = required(in, v.source);
            errors.path = folderError(in, facts.home, v.path);
            if (errors.source != null) return;
            const name = cloneName(v.source.?) orelse {
                errors.source = plain(in, .names_no_folder);
                return;
            };
            if (errors.path != null) return;
            const at = inFolder(a, facts.home, v.path, name);
            errors.path = taken(a, facts, at);
        },
        .RepositorySettingsDialog => {
            // A URL that was there and is emptied removes the remote (ADR 0121).
            if (facts.remoteUrl != null and blank(v.remoteUrl)) hints.remoteUrl = plain(in, .saving_removes_remote);
            hints.allowedSigners = plain(in, .allowed_signers_hint);
            if (v.gitConfig != .local) return;
            errors.name = required(in, v.name);
            errors.email = emailError(in, v.email);
        },
        .CreateAliasDialog => errors.alias = required(in, v.alias),
        .NewIssueDialog => newIssue(a, in, facts.issues, v, errors),
        // The executor's refusal of the first row it refuses.
        .EditColumnsDialog => {
            const rows = v.columns orelse &.{};
            if (rows.len == 0) {
                errors.columns = texts.workflowRefusal(a, in, .{ .reason = .none });
            } else for (0..rows.len) |i| if (columnRefusal(a, in, rows, i)) |why| {
                errors.columns = why;
                break;
            };
        },
        // The executor's refusal of the first row it refuses; a list of none is one.
        .EditMirrorsDialog => {
            const rows = v.mirrors orelse &.{};
            for (0..rows.len) |i| if (mirrorRowRefusal(a, in, rows, i)) |why| {
                errors.mirrors = why;
                break;
            };
        },
        // A title is checked while it is edited, which its field holds.
        // A comment is needed of Comment, which the field is for alone.
        .IssueForm => {
            if (v.title != null) errors.title = titleError(in, v.title);
            errors.comment = requiredDocument(in, v.comment);
        },
        .AddWorktreeDialog => {
            errors.name = required(in, v.name);
            errors.path = folderError(in, facts.home, v.path);
            errors.branch = required(in, v.branch);
            // git checks a branch out in one worktree at a time.
            if (errors.branch == null) if (checkedOutIn(facts.worktrees, facts.branch, trimmed(v.branch))) |at| {
                errors.branch = if (at.len == 0)
                    plain(in, .checked_out_here)
                else
                    say(a, in, .checked_out_in, .{ .path = at });
            };
            // Where every branch is checked out, the list of the branches to choose from is empty.
            const none_free = facts.branches.len != 0 and for (facts.branches) |branch| {
                if (checkedOutIn(facts.worktrees, facts.branch, branch) == null) break false;
            } else true;
            if (none_free) hints.branch = plain(in, .every_branch_checked_out);
        },
        .CreateBranchDialog => refName(a, facts, v, errors, hints, &unchanged.name, .{
            .exists = .branch_exists,
            .hint = .will_be_created_as,
        }),
        .RenameBranchDialog => refName(a, facts, v, errors, hints, &unchanged.name, .{
            .exists = .branch_exists,
            .hint = .will_be_renamed_as,
            .rename = true,
        }),
        .CreateTagDialog => refName(a, facts, v, errors, hints, &unchanged.name, .{
            .exists = .tag_exists,
            .hint = .will_be_created_as,
            .tag = true,
        }),
        // The production branch is a local branch, and the development branch another, which Set
        // Up makes where it is missing; each kind has a prefix, and the tags may have none, as
        // `git flow init` asks (docs/adr/0300-branches-follow-a-workflow.md).
        .GitFlowSetupDialog => {
            errors.production = required(in, v.production);
            if (errors.production == null and !contains(facts.branches, trimmed(v.production))) {
                errors.production = say(a, in, .no_local_branch_named, .{ .name = trimmed(v.production) });
            }
            const development = flowBranch(a, facts.branches, v.development);
            if (development.len == 0) {
                errors.development = plain(in, .required);
            } else if (std.mem.eql(u8, development, trimmed(v.production))) {
                errors.development = plain(in, .other_than_production);
            } else if (!std.mem.eql(u8, development, trimmed(v.development))) {
                hints.development = say(a, in, .will_be_created_as, .{ .name = development });
            }
            // A prefix is saved as the start of a name git takes, which the hint says where it is
            // another than the one typed.
            inline for (.{ "feature", "bugfix", "release", "hotfix", "versionTag" }) |field| {
                const typed = trimmed(@field(v, field));
                const clean = sanitizePrefix(a, typed);
                if (clean.len == 0 and !comptime std.mem.eql(u8, field, "versionTag")) {
                    @field(errors, field) = plain(in, .required);
                } else if (!std.mem.eql(u8, clean, typed)) {
                    @field(hints, field) = say(a, in, .will_be_saved_as, .{ .name = clean });
                }
            }
        },
        // The branch is the kind's prefix and the name, which no branch has.
        .GitFlowStartDialog => {
            const raw = v.name orelse "";
            const clean = sanitizeRef(a, raw);
            const branch = must(std.mem.concat(a, u8, &.{ facts.startPrefix orelse "", clean }));
            if (clean.len == 0) {
                errors.name = plain(in, .required);
            } else if (contains(facts.branches, branch)) {
                errors.name = say(a, in, .branch_exists, .{ .name = branch });
            } else if (!std.mem.eql(u8, clean, raw)) {
                hints.name = say(a, in, .will_be_started_as, .{ .name = branch });
            }
        },
        .AddRemoteDialog => {
            remoteName(a, facts, v.name, &errors.name, &hints.name, &unchanged.name, .will_be_added_as);
            errors.url = required(in, v.url);
        },
        // git adds a submodule at a path within the working tree, where none is yet.
        .AddSubmoduleDialog => {
            errors.url = required(in, v.url);
            errors.path = required(in, v.path);
            const path = trimmed(v.path);
            if (errors.path == null) {
                if (path[0] == '/' or path[0] == '~') {
                    errors.path = plain(in, .path_within_repository);
                } else for (facts.submodules) |submodule| if (std.mem.eql(u8, submodule.path, path)) {
                    errors.path = plain(in, .submodule_there);
                };
            }
        },
        .RenameRemoteDialog => {
            remoteName(a, facts, v.name, &errors.name, &hints.name, &unchanged.name, .will_be_renamed_as);
        },
        .RenameWorktreeDialog => worktreeName(a, facts, v.name, &errors.name, &hints.name, &unchanged.name),
        // A remote of the repository, and the name of a branch on it, taken as git takes a
        // branch's name, which the remote may not have yet.
        .PushBranchDialog => {
            const remote = trimmed(v.remote);
            if (remote.len == 0) {
                errors.remote = plain(in, .choose_remote);
            } else if (remoteOf(facts.remotes, remote) == null) {
                errors.remote = say(a, in, .remote_gone, .{ .remote = remote });
            }
            const typed = trimmed(v.branch);
            cleanName(a, in, typed, sanitizeRef(a, typed), null, &errors.branch, &hints.branch, .will_be_pushed_as);
        },
        .EditRemoteUrlDialog => errors.url = required(in, v.url),
        // A tool is named, as the pop-ups list it by its name; its commands say what git hands them
        // (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
        .CustomToolsDialog => {
            errors.name = required(in, v.name);
            hints.diff = plain(in, .diff_tool_hint);
            hints.merge = plain(in, .merge_tool_hint);
        },
        .MergeDialog, .RebaseDialog => errors.branch = branchPick(a, facts, v.branch, facts.branch) orelse
            if (bringsNothing(facts, v.branch))
                texts.upToDate(a, in, facts.branch, v.branch.?)
            else if (form == .MergeDialog and unrelated(facts, v.branch))
                plain(in, .unrelated_histories)
            else
                null,
        // Onto any branch but the one the history shows, any at all of a remote's (ADR 0215).
        .CherryPickDialog => errors.branch = branchPick(
            a,
            facts,
            v.branch,
            if (facts.showsRemote) null else facts.shown orelse facts.branch,
        ),
        // Sign In and Unlock answer git only with what it asks for; any other question may be
        // answered with nothing (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md).
        .SignInDialog => {
            errors.username = required(in, v.username);
            errors.password = requiredSecret(in, v.password);
        },
        .PassphraseDialog => errors.passphrase = requiredSecret(in, v.passphrase),
        // A box, which either way is a Finish.
        .GitQuestionDialog => {},
        // A release and a hotfix are tagged: the tag's name is required, and a tag of that name is
        // kept, as a Finish stopped after its tag goes on past it
        // (docs/adr/0300-branches-follow-a-workflow.md).
        .GitFlowFinishDialog => if (facts.finishTags) {
            const raw = trimmed(v.tagName);
            const clean = sanitizeRef(a, raw);
            if (clean.len == 0) {
                errors.tagName = plain(in, .required);
            } else if (contains(facts.tags, clean)) {
                hints.tagName = say(a, in, .tag_exists_kept, .{ .name = clean });
            } else if (!std.mem.eql(u8, clean, raw)) {
                hints.tagName = say(a, in, .will_be_created_as, .{ .name = clean });
            }
        },
        // A squash's message and a message edited are a commit's. One with a placeholder left is
        // not committed: the field that holds the first says why (ADR 0307).
        .CommitMessageForm, .SquashDialog, .EditCommitMessageDialog => {
            const summary_left = placeholderLeft(a, in, v.summary);
            errors.summary = required(in, v.summary) orelse summary_left;
            if (summary_left == null) errors.description = placeholderLeft(a, in, v.description);
            if (drawnLength(v.summary orelse "") > 50) hints.summary = plain(in, .summary_too_long);
        },
    }
}

/// What `check` writes of the fields of the settings beside the name and the e-mail address.
fn checkSettings(
    a: Allocator,
    facts: Facts,
    v: M.FieldsOf(.AppSettingsDialog),
    errors: anytype,
    hints: anytype,
) void {
    const in = facts.language;
    // The branch a new repository starts on is saved as a name git takes, as GitHub Desktop's
    // `RefNameTextBox` of its Git preferences says.
    if (v.defaultBranch) |raw| {
        const clean = sanitizeRef(a, raw);
        cleanName(a, in, raw, clean, null, &errors.defaultBranch, &hints.defaultBranch, .will_be_saved_as);
    }
    // A commit template is named, as the menu of the commit form lists it by its name
    // (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md).
    if (v.templateName != null) errors.templateName = required(in, v.templateName);
    // A value of a placeholder keeps the placeholder whole, and is one of its values once
    // (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
    if (facts.selectedValue) |selected| {
        const values = valuesIn(a, selected.text, selected.placeholder);
        errors.templateValue = valueError(a, in, v.templateValue, values, selected.value);
    }
    // A group is named, and by a name no other group has, whatever the case, as the list of
    // repositories heads its section with it (ADR 0296).
    if (v.groupName) |raw| {
        errors.groupName = required(in, raw) orelse taken: {
            const name = trimmed(raw);
            for (facts.groups, 0..) |group, place| {
                if (facts.group) |selected| if (selected == place) continue;
                if (!std.ascii.eqlIgnoreCase(trimmed(group.name), name)) continue;
                break :taken say(a, in, .group_exists, .{ .name = trimmed(group.name) });
            }
            break :taken null;
        };
    }
    // The file of the allowed signers says what it is for: GitDesk writes none of its lines.
    hints.allowedSigners = plain(in, .allowed_signers_hint);
    // The message says how a pick reads it: its first line is the summary, a comment is taken
    // out, and a placeholder is the person's to fill (ADR 0307).
    hints.templateText = plain(in, .template_text_hint);
    // A program is one that was found, or the one the settings name (ADR 0207).
    inline for (ProgramKind.all) |kind| {
        if (@field(v, @tagName(kind))) |choice| switch (choice) {
            .default => {},
            .program => |id| if (programOf(facts.found, facts.settings, kind, id) == null) {
                @field(errors, @tagName(kind)) = plain(in, .program_not_found_error);
            },
        };
    }
}

/// What the squash dialog opens with, as GitHub Desktop fills its: the summary of the commit
/// squashed into, `onto`; then its description, and the summary and the description of each of
/// the `others`, in their order, each trimmed, the empty ones left out and a blank line between
/// them. The co-authors of the trailers of each (`coAuthored`) are taken out of it, and each
/// co-author once, by their e-mail address, ends the description in a trailer as a commit writes
/// it, where GitHub Desktop's dialog names them in its field of co-authors.
pub fn squashMessage(a: Allocator, onto: t.CommitInfo, others: []const t.CommitInfo) t.SquashFields {
    var coauthors: std.ArrayList(t.CoAuthor) = .empty;
    var parts: std.ArrayList([]const u8) = .empty;
    const own = withoutCoAuthors(a, onto.description orelse "", &coauthors);
    if (own.len != 0) must(parts.append(a, own));
    for (others) |commit| {
        const summary = trimmed(commit.summary);
        const description = withoutCoAuthors(a, commit.description orelse "", &coauthors);
        const message = if (summary.len == 0)
            description
        else if (description.len == 0)
            summary
        else
            must(a.print("{s}\n\n{s}", .{ summary, description }));
        if (message.len != 0) must(parts.append(a, message));
    }
    if (coauthors.items.len != 0) {
        var trailers: std.ArrayList(u8) = .empty;
        for (coauthors.items, 0..) |who, i| {
            if (i != 0) must(trailers.append(a, '\n'));
            must(trailers.print(a, co_authored_by_trailer ++ " {s} <{s}>", .{ who.name, who.email }));
        }
        must(parts.append(a, trailers.items));
    }
    return .{ .summary = trimmed(onto.summary), .description = must(std.mem.join(a, "\n\n", parts.items)) };
}

/// `description` without the co-authors of its trailers (`coAuthored`), each of whom is added to
/// `coauthors` unless it names them already.
fn withoutCoAuthors(a: Allocator, description: []const u8, coauthors: *std.ArrayList(t.CoAuthor)) []const u8 {
    const of = coAuthored(a, description);
    for (of.coAuthors) |who| if (!namesCoAuthor(coauthors.items, who)) must(coauthors.append(a, who));
    return of.description;
}

/// The co-author `text` names whole, a name and an e-mail address in angle brackets, as a trailer
/// writes them: `Ada Lovelace <ada@example.com>`, white space around it and its parts left out.
/// Null for another text: no name, no `@` in the address, or anything after it.
pub fn coAuthorOf(text: []const u8) ?t.CoAuthor {
    const whole = trimmed(text);
    if (whole.len == 0 or whole[whole.len - 1] != '>') return null;
    const open = std.mem.findScalar(u8, whole, '<') orelse return null;
    const name = trimmed(whole[0..open]);
    const email = trimmed(whole[open + 1 .. whole.len - 1]);
    if (name.len == 0 or std.mem.findAny(u8, name, "<>\n") != null) return null;
    if (std.mem.findAny(u8, email, "<> \t\n") != null) return null;
    const at = std.mem.findScalar(u8, email, '@') orelse return null;
    if (at == 0 or at == email.len - 1) return null;
    return .{ .name = name, .email = email };
}

/// A description without the co-authors its trailers name, and those co-authors.
pub const CoAuthored = struct {
    description: []const u8,
    coAuthors: []const t.CoAuthor,
};

/// The `Co-authored-by` trailers of `description`, whatever their case, each of which names a
/// co-author whole (`coAuthorOf`), taken out of it, as GitHub Desktop restores the co-authors of a
/// commit amended or undone: a trailer is of the last paragraph, each line of which is a trailer,
/// `Token: value`, or goes on with the one before it, after white space, as git reads them. A
/// co-author named twice is one, and a trailer folded over lines goes whole. A line of white space
/// alone, a `\r` ending it or not, is blank; the paragraph goes where none of it is left, the
/// lines that stay keep their ends, and the description is trimmed.
pub fn coAuthored(a: Allocator, description: []const u8) CoAuthored {
    const text = std.mem.trimEnd(u8, description, &std.ascii.whitespace);
    var start: usize = 0;
    var at: usize = 0;
    while (std.mem.findScalarPos(u8, text, at, '\n')) |end| : (at = end + 1) {
        if (std.mem.trim(u8, text[at..end], " \t\r").len == 0) start = end + 1;
    }
    const paragraph = text[start..];
    if (!isTrailerBlock(paragraph)) return .{ .description = trimmed(description), .coAuthors = &.{} };
    var lines: std.ArrayList([]const u8) = .empty;
    var split = std.mem.splitScalar(u8, paragraph, '\n');
    while (split.next()) |line| must(lines.append(a, line));
    var found: std.ArrayList(t.CoAuthor) = .empty;
    var kept: std.ArrayList([]const u8) = .empty;
    var i: usize = 0;
    while (i < lines.items.len) {
        var end = i + 1;
        while (end < lines.items.len and lines.items[end].len != 0 and
            (lines.items[end][0] == ' ' or lines.items[end][0] == '\t')) end += 1;
        const trailer = lines.items[i..end];
        i = end;
        var value: std.ArrayList(u8) = .empty;
        for (trailer, 0..) |line, n| {
            if (n != 0) must(value.append(a, ' '));
            must(value.appendSlice(a, trimmed(line)));
        }
        const who = coAuthorTrailer(value.items) orelse {
            must(kept.appendSlice(a, trailer));
            continue;
        };
        if (!namesCoAuthor(found.items, who)) must(found.append(a, who));
    }
    if (found.items.len == 0) return .{ .description = trimmed(description), .coAuthors = &.{} };
    const rest = trimmed(must(std.mem.join(a, "\n", kept.items)));
    const head = text[0..start];
    const ended = std.mem.trimEnd(u8, head, &std.ascii.whitespace);
    const before = std.mem.trimStart(u8, ended, &std.ascii.whitespace);
    const out = if (rest.len == 0)
        before
    else if (before.len == 0)
        rest
    else
        must(std.mem.concat(a, u8, &.{ before, head[ended.len..], rest }));
    return .{ .description = out, .coAuthors = found.items };
}

/// Whether `people` holds the co-author `who`, by their e-mail address whatever its case.
pub fn namesCoAuthor(people: []const t.CoAuthor, who: t.CoAuthor) bool {
    for (people) |person| if (std.ascii.eqlIgnoreCase(person.email, who.email)) return true;
    return false;
}

/// The co-author a `Co-authored-by: name <email>` trailer names, whatever the case of its token.
fn coAuthorTrailer(line: []const u8) ?t.CoAuthor {
    return coAuthorOf(afterCoAuthoredBy(line) orelse return null);
}

/// The token of a trailer that names a co-author, as git reads it whatever its case.
const co_authored_by = "co-authored-by:";

/// The token of a trailer that names a co-author as a commit writes it (`exec/changes.zig`).
const co_authored_by_trailer = "Co-Authored-By:";

/// What `line` holds after `Co-authored-by:` where it starts with it, whatever the case of its
/// token; null where it starts otherwise.
fn afterCoAuthoredBy(line: []const u8) ?[]const u8 {
    return if (std.ascii.startsWithIgnoreCase(line, co_authored_by)) line[co_authored_by.len..] else null;
}

/// Whether each line of `paragraph` is a trailer, `Token: value`, its token letters, digits and
/// `-`, or goes on with the one before after white space; not empty.
fn isTrailerBlock(paragraph: []const u8) bool {
    if (trimmed(paragraph).len == 0) return false;
    var lines = std.mem.splitScalar(u8, paragraph, '\n');
    var first = true;
    while (lines.next()) |line| {
        defer first = false;
        if (line.len != 0 and (line[0] == ' ' or line[0] == '\t')) {
            if (first) return false;
            continue;
        }
        const colon = std.mem.findScalar(u8, line, ':') orelse return false;
        if (colon == 0) return false;
        for (line[0..colon]) |c| if (!std.ascii.isAlphanumeric(c) and c != '-') return false;
    }
    return true;
}

/// What the commit form starts from with the commit template `text`, as git cleans up a message
/// written in its editor: without the lines of comments, which start with `#`, each line without
/// the white space it ends with, a blank line for each run of them, and none first or last. Its
/// first line is the summary, the rest the description. Its placeholders are kept as they are
/// written, `placeholders` finding them in each field.
pub fn templateMessage(a: Allocator, text: []const u8) t.CommitMessageFields {
    var kept: std.ArrayList([]const u8) = .empty;
    var lines = std.mem.splitScalar(u8, text, '\n');
    while (lines.next()) |raw| {
        if (std.mem.startsWith(u8, raw, "#")) continue;
        const line = std.mem.trimEnd(u8, raw, &std.ascii.whitespace);
        const after_blank = kept.items.len == 0 or kept.items[kept.items.len - 1].len == 0;
        if (line.len == 0 and after_blank) continue;
        must(kept.append(a, line));
    }
    if (kept.items.len != 0 and kept.items[kept.items.len - 1].len == 0) _ = kept.pop();
    if (kept.items.len == 0) return .initial;
    const rest = kept.items[1..];
    const body = if (rest.len != 0 and rest[0].len == 0) rest[1..] else rest;
    return .{ .summary = kept.items[0], .description = must(std.mem.join(a, "\n", body)) };
}

/// The placeholders of `text`, in their order: each `<#name#>`, whose `<#` and `#>` are on one
/// line, with a name between them that is not empty and holds neither. What is not closed on its
/// line, and angle brackets alone, are plain text
/// (docs/adr/0307-a-placeholder-in-a-template-is-written-as-xcode-writes-one.md). The name is what
/// is before the first `|`, and each `|` after it starts a value, the name and each value without
/// the white space either side, an empty value and one there twice left out; a placeholder whose
/// name so read is empty is plain text (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
pub fn placeholders(a: Allocator, text: []const u8) []const t.Placeholder {
    var found: std.ArrayList(t.Placeholder) = .empty;
    var from: usize = 0;
    while (placeholderFrom(text, from)) |one| {
        var placeholder = one;
        placeholder.values = valuesIn(a, text, one);
        must(found.append(a, placeholder));
        from = one.span.end;
    }
    return found.items;
}

/// The first placeholder of `text`, or null for none, without its values.
pub fn firstPlaceholder(text: []const u8) ?t.Placeholder {
    return placeholderFrom(text, 0);
}

/// The placeholder of `text` at `place` among them, without its values; null where it has fewer.
pub fn placeholderAt(text: []const u8, place: u32) ?t.Placeholder {
    var from: usize = 0;
    var at: u32 = 0;
    while (placeholderFrom(text, from)) |one| : (at += 1) {
        if (at == place) return one;
        from = one.span.end;
    }
    return null;
}

/// The values of `placeholder`, one of `text`'s, as `placeholders` reads them.
pub fn valuesIn(a: Allocator, text: []const u8, placeholder: t.Placeholder) []const []const u8 {
    return valuesOf(a, inner(text, placeholder));
}

/// The value of `placeholder`, one of `text`'s, at `place` among its values, as `placeholders`
/// reads them; null where it has fewer.
pub fn valueAt(text: []const u8, placeholder: t.Placeholder, place: u32) ?[]const u8 {
    var values: Values = .of(inner(text, placeholder));
    var at: u32 = 0;
    while (values.next()) |value| : (at += 1) if (at == place) return value;
    return null;
}

/// What is between the marks `<#` and `#>` of `placeholder`, one of `text`'s.
fn inner(text: []const u8, placeholder: t.Placeholder) []const u8 {
    return text[placeholder.span.start + 2 .. placeholder.span.end - 2];
}

/// The values of what is between the marks of a placeholder, names after its name, in their order,
/// each once: without the white space either side, and with none empty.
const Values = struct {
    /// What is after the first `|`.
    all: []const u8,
    each: std.mem.SplitIterator(u8, .scalar),

    fn of(between: []const u8) Values {
        const all = if (std.mem.findScalar(u8, between, '|')) |bar| between[bar + 1 ..] else "";
        return .{ .all = all, .each = std.mem.splitScalar(u8, all, '|') };
    }

    fn next(values: *Values) ?[]const u8 {
        while (values.each.next()) |raw| {
            const value = std.mem.trim(u8, raw, &std.ascii.whitespace);
            if (value.len == 0) continue;
            // One there before is left out.
            const start = @intFromPtr(raw.ptr) - @intFromPtr(values.all.ptr);
            var earlier = std.mem.splitScalar(u8, values.all[0..start], '|');
            const again = while (earlier.next()) |before| {
                if (std.mem.eql(u8, std.mem.trim(u8, before, &std.ascii.whitespace), value)) break true;
            } else false;
            if (!again) return value;
        }
        return null;
    }
};

/// `text` with `placeholder`, one of its, written again with its name and `values`, each behind a
/// `|` (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
pub fn withValues(a: Allocator, text: []const u8, placeholder: t.Placeholder, values: []const []const u8) []const u8 {
    var written: std.ArrayList(u8) = .empty;
    must(written.appendSlice(a, text[0..placeholder.span.start]));
    must(written.appendSlice(a, "<#"));
    must(written.appendSlice(a, placeholder.name));
    for (values) |value| {
        must(written.append(a, '|'));
        must(written.appendSlice(a, value));
    }
    must(written.appendSlice(a, "#>"));
    must(written.appendSlice(a, text[placeholder.span.end..]));
    return written.items;
}

/// What is wrong with `raw`, typed as a value of a placeholder in place of the one at `place`
/// among its `values`: one that is empty, holds what ends it or starts another, a `|`, `<#` or
/// `#>`, or a line, which ends a placeholder, or is another of them
/// (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
fn valueError(
    a: Allocator,
    language: Language,
    raw: ?[]const u8,
    values: []const []const u8,
    place: u32,
) ?[]const u8 {
    if (required(language, raw)) |err| return err;
    const value = trimmed(raw);
    if (std.mem.findScalar(u8, value, '|') != null) return plain(language, .value_no_bar);
    if (std.mem.find(u8, value, "<#") != null or std.mem.find(u8, value, "#>") != null) {
        return plain(language, .value_no_marks);
    }
    if (std.mem.findAny(u8, value, "\r\n") != null) return plain(language, .value_one_line);
    for (values, 0..) |other, at| {
        if (at != place and std.mem.eql(u8, other, value)) return say(a, language, .value_exists, .{ .name = value });
    }
    return null;
}

/// The values `between`, what is between the marks of a placeholder, as `Values` reads them.
fn valuesOf(a: Allocator, between: []const u8) []const []const u8 {
    var each: Values = .of(between);
    var values: std.ArrayList([]const u8) = .empty;
    while (each.next()) |value| must(values.append(a, value));
    return values.items;
}

/// The name of a placeholder of what is between its marks, `between`: what is before the first
/// `|`, without the white space either side, where it has one.
fn nameOf(between: []const u8) []const u8 {
    const bar = std.mem.findScalar(u8, between, '|') orelse return between;
    return std.mem.trim(u8, between[0..bar], &std.ascii.whitespace);
}

/// The first placeholder of `text` that starts at `from` or after it.
fn placeholderFrom(text: []const u8, from: usize) ?t.Placeholder {
    var at = from;
    while (std.mem.findPos(u8, text, at, "<#")) |open| {
        const line_end = std.mem.findScalarPos(u8, text, open, '\n') orelse text.len;
        const line = text[0..line_end];
        const close = std.mem.findPos(u8, line, open + 2, "#>") orelse {
            at = line_end;
            continue;
        };
        // A `<#` before the `#>` starts the placeholder in its place: a name holds no `<#`.
        if (std.mem.findPos(u8, line[0..close], open + 2, "<#")) |later| {
            at = later;
            continue;
        }
        const name = nameOf(text[open + 2 .. close]);
        if (name.len == 0) {
            at = open + 1;
            continue;
        }
        return .{ .span = .{ .start = @intCast(open), .end = @intCast(close + 2) }, .name = name };
    }
    return null;
}

/// The characters of `text` as a shell draws it: a placeholder as its pill, its name alone, without
/// its marks and its values (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
fn drawnLength(text: []const u8) usize {
    var length: usize = 0;
    var from: usize = 0;
    while (placeholderFrom(text, from)) |one| {
        length += characters(text[from..one.span.start]) + characters(one.name);
        from = one.span.end;
    }
    return length + characters(text[from..]);
}

/// The characters of `text`, its bytes where it is no UTF-8.
fn characters(text: []const u8) usize {
    return std.unicode.utf8CountCodepoints(text) catch text.len;
}

/// Why a commit's message that holds a placeholder is not committed: it names the first one
/// (docs/adr/0307-a-placeholder-in-a-template-is-written-as-xcode-writes-one.md).
fn placeholderLeft(a: Allocator, language: Language, text: ?[]const u8) ?[]const u8 {
    const left = firstPlaceholder(text orelse return null) orelse return null;
    return say(a, language, .fill_in_placeholder, .{ .name = left.name });
}

/// The name of what the settings add to `list`, a commit template, a group of repositories, a tool
/// or a value of a placeholder: `base`, else the first of "`base` 2", "`base` 3"… that none of them
/// has, whatever the case.
pub fn newName(a: Allocator, base: []const u8, list: anytype) []const u8 {
    var number: usize = 1;
    while (true) : (number += 1) {
        const name = if (number == 1) base else must(a.print("{s} {d}", .{ base, number }));
        for (list) |one| {
            const its = if (@TypeOf(one) == []const u8) one else one.name;
            if (std.ascii.eqlIgnoreCase(its, name)) break;
        } else return name;
    }
}

/// The id of a tool the person adds to `tools`: the first of "custom-1", "custom-2"… that none of
/// them has, nor any of `chosen`, the ids the settings name as the diff and the merge tool
/// (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
pub fn newToolId(a: Allocator, tools: []const t.CustomTool, chosen: []const []const u8) []const u8 {
    var number: usize = 1;
    while (true) : (number += 1) {
        const id = must(a.print(custom_id ++ "{d}", .{number}));
        if (contains(chosen, id)) continue;
        for (tools) |tool| {
            if (std.mem.eql(u8, tool.id, id)) break;
        } else return id;
    }
}

/// How the name of a branch or a tag is checked: the error of a name another has, `exists`, the
/// hint of a name cleaned, `hint`, whether it is a tag's, and whether it renames the current branch.
const RefRule = struct { exists: words.Id, hint: words.Id, tag: bool = false, rename: bool = false };

/// The errors or the hints of a form whose fields are `t.NameFields`.
const NameNotes = uim.compile.Notes(t.NameFields);

/// The error and the hint of the name of a branch or a tag, as `rule` says; a rename to the name of
/// the branch renamed sets `unchanged`.
fn refName(
    a: Allocator,
    facts: Facts,
    v: t.NameFields,
    errors: *NameNotes,
    hints: *NameNotes,
    unchanged: *bool,
    comptime rule: RefRule,
) void {
    const in = facts.language;
    const raw = v.name orelse "";
    const clean = sanitizeRef(a, raw);
    const renamed = if (rule.rename) facts.renamedBranch else null;
    unchanged.* = clean.len != 0 and if (renamed) |was| std.mem.eql(u8, clean, was) else false;
    const conflict = if (unchanged.*)
        plain(in, .enter_new_name)
    else if (contains(if (rule.tag) facts.tags else facts.branches, clean))
        say(a, in, rule.exists, .{ .name = clean })
    else
        null;
    cleanName(a, in, raw, clean, conflict, &errors.name, &hints.name, rule.hint);
}

/// The error or the hint of a name `typed`, which is saved as `clean`, git's name of it: it is
/// required where `clean` is empty, else its error is `conflict` where there is one, else the hint
/// `cleaned` names `clean` where it is another than the one typed.
fn cleanName(
    a: Allocator,
    in: Language,
    typed: []const u8,
    clean: []const u8,
    conflict: ?[]const u8,
    error_: *?[]const u8,
    hint: *?[]const u8,
    comptime cleaned: words.Id,
) void {
    if (clean.len == 0) {
        error_.* = plain(in, .required);
    } else if (conflict) |why| {
        error_.* = why;
    } else if (!std.mem.eql(u8, clean, typed)) {
        hint.* = say(a, in, cleaned, .{ .name = clean });
    }
}

/// The error and the hint of the name of a remote that is added or renamed, as `hint` says: it is
/// required, it is taken as git takes a branch's name, and it names no other remote; renamed, it is
/// new, else `unchanged` is set.
fn remoteName(
    a: Allocator,
    facts: Facts,
    raw: ?[]const u8,
    error_: *?[]const u8,
    hint: *?[]const u8,
    unchanged: *bool,
    comptime cleaned: words.Id,
) void {
    const in = facts.language;
    const typed = trimmed(raw);
    const clean = sanitizeRef(a, typed);
    unchanged.* = clean.len != 0 and if (facts.editedRemote) |was| std.mem.eql(u8, clean, was) else false;
    const conflict = if (unchanged.*)
        plain(in, .enter_new_name)
    else if (remoteOf(facts.remotes, clean) != null)
        say(a, in, .remote_exists, .{ .name = clean })
    else
        null;
    cleanName(a, in, typed, clean, conflict, error_, hint, cleaned);
}

/// The new name of the worktree a rename moves: it is required, the name of one folder, and
/// another than the one it has; and no worktree of the repository and no repository the list holds
/// is at the folder of that name beside it, which git would move the worktree into. The hint says
/// where it moves. A name the worktree has already sets `unchanged`.
fn worktreeName(
    a: Allocator,
    facts: Facts,
    raw: ?[]const u8,
    error_: *?[]const u8,
    hint: *?[]const u8,
    unchanged: *bool,
) void {
    const in = facts.language;
    const name = trimmed(raw);
    const was = facts.renamedWorktree orelse "";
    const no_folder = std.mem.eql(u8, name, ".") or std.mem.eql(u8, name, "..");
    if (name.len == 0) {
        error_.* = plain(in, .required);
    } else if (std.mem.findScalar(u8, name, '/') != null or no_folder) {
        error_.* = plain(in, .one_folder_name);
    } else if (std.mem.eql(u8, name, lastPart(was))) {
        error_.* = plain(in, .enter_new_name);
        unchanged.* = true;
    } else {
        const at = renamedTo(a, was, name);
        for (facts.worktrees) |worktree| if (std.mem.eql(u8, worktree.path, at)) {
            error_.* = say(a, in, .holds_worktree, .{ .path = at });
            return;
        };
        error_.* = taken(a, facts, at);
        if (error_.* == null) hint.* = say(a, in, .moved_to, .{ .path = at });
    }
}

/// The folder the worktree at `worktree` moves to, renamed `name`: the folder of that name beside
/// it.
pub fn renamedTo(a: Allocator, worktree: []const u8, name: []const u8) []const u8 {
    return inFolder(a, null, folderOf(worktree), trimmed(name));
}

/// The remote named `name` among `remotes`; null where none is.
pub fn remoteOf(remotes: []const t.RemoteInfo, name: []const u8) ?t.RemoteInfo {
    for (remotes) |remote| if (std.mem.eql(u8, remote.name, name)) return remote;
    return null;
}

/// The default remote among `remotes`, as GitHub Desktop's `findDefaultRemote` names it: `origin`,
/// else the first there is; null where there is none.
pub fn defaultRemoteOf(remotes: []const t.RemoteInfo) ?t.RemoteInfo {
    return remoteOf(remotes, "origin") orelse if (remotes.len != 0) remotes[0] else null;
}

/// The remote Push Branch proposes for the local branch `branch`: the remote of its upstream, the
/// one its config names; else the one a publish of it uses, as the status names the current
/// branch's (`Status.remoteName`): `origin`, else the first there is. Null without a remote.
pub fn pushRemoteOf(s: t.Status, branch: []const u8) ?[]const u8 {
    for (s.remotes) |remote| if (contains(remote.trackedBy, branch)) return remote.name;
    if (std.mem.eql(u8, branch, s.branch)) if (s.remoteName) |name| if (remoteOf(s.remotes, name) != null) return name;
    return if (defaultRemoteOf(s.remotes)) |remote| remote.name else null;
}

/// The branch on `remote` Push Branch proposes to push the local branch `branch` to: the branch of
/// its upstream where that is on `remote`, whatever its name, else the branch's own name.
pub fn pushedToOf(s: t.Status, branch: []const u8, remote: []const u8) []const u8 {
    for (s.remoteBranches) |known| {
        const tracked = known.trackedBy orelse continue;
        if (std.mem.eql(u8, tracked, branch) and std.mem.eql(u8, known.remote, remote)) return known.branch;
    }
    return branch;
}

/// The error of the branch `picked` of a dialog that lists every branch but `on`, the one whose
/// commits it brings elsewhere or onto which it brings others; every branch where `on` is null.
fn branchPick(a: Allocator, facts: Facts, picked: ?[]const u8, on: ?[]const u8) ?[]const u8 {
    const in = facts.language;
    const branch = picked orelse return plain(in, .choose_branch);
    if (branch.len == 0) return plain(in, .choose_branch);
    if (!contains(facts.branches, branch)) return say(a, in, .branch_gone, .{ .branch = branch });
    if (on) |onto| if (std.mem.eql(u8, branch, onto)) return say(a, in, .already_on, .{ .branch = branch });
    return null;
}

/// The worktree that has `branch` checked out, by its path: one of `worktrees`, or the empty path
/// for the one that is open, whose branch is `current`, where `worktrees` names none. Null where no
/// worktree has.
fn checkedOutIn(worktrees: []const t.WorktreeInfo, current: []const u8, branch: []const u8) ?[]const u8 {
    for (worktrees) |worktree| if (worktree.branch) |checked_out| {
        if (std.mem.eql(u8, checked_out, branch)) return worktree.path;
    };
    return if (std.mem.eql(u8, current, branch)) "" else null;
}

fn taken(a: Allocator, facts: Facts, path: []const u8) ?[]const u8 {
    if (!contains(facts.repositories, path)) return null;
    return say(a, facts.language, .holds_repository, .{ .path = path });
}

/// `text` without the white space around it; "" for none.
pub fn trimmed(text: ?[]const u8) []const u8 {
    return std.mem.trim(u8, text orelse "", &std.ascii.whitespace);
}

/// `text` is a year as a license names it: four digits.
fn isYear(text: []const u8) bool {
    if (text.len != 4) return false;
    for (text) |c| if (!std.ascii.isDigit(c)) return false;
    return true;
}

fn blank(text: ?[]const u8) bool {
    return trimmed(text).len == 0;
}

fn required(language: Language, text: ?[]const u8) ?[]const u8 {
    return if (blank(text)) plain(language, .required) else null;
}

/// The error of the folder a clone, a new repository or a new worktree is made in: it is required,
/// and where it starts with `~` it is one `Typed` reads from the person's home, `home`: git expands
/// none, and would make a folder of that name. One that names another person's home, as `~ada`
/// does, and one written from `~` where the shell names no home, say so.
fn folderError(language: Language, home: ?[]const u8, text: ?[]const u8) ?[]const u8 {
    if (required(language, text)) |why| return why;
    const path = trimmed(text);
    if (path[0] != '~') return null;
    if (!fromHome(path)) return plain(language, .other_home);
    return if (home == null) plain(language, .no_home) else null;
}

/// The error of a field that holds an email address: it is required, and has an `@`.
fn emailError(language: Language, text: ?[]const u8) ?[]const u8 {
    if (required(language, text)) |why| return why;
    return if (std.mem.findScalar(u8, text.?, '@') == null) plain(language, .not_an_email) else null;
}

/// A document is blank as a text is: it writes as nothing but white space. Its blocks are each a
/// paragraph or an opaque block of white space, or it has none: a heading, an item of a list, a
/// code block and a rule write their marks.
fn blankDocument(document: ?t.Document) bool {
    for ((document orelse return true).blocks) |block| {
        if (block.kind != .paragraph and block.kind != .@"opaque") return false;
        for (block.runs) |run| if (trimmed(run.text).len != 0) return false;
    }
    return true;
}

fn requiredDocument(language: Language, document: ?t.Document) ?[]const u8 {
    return if (blankDocument(document)) plain(language, .required) else null;
}

/// A secret is required: one of white space is one, as a password may be. A replay hands the
/// core `"•"` for a secret, so nothing but whether it is empty is read of it (ADR 0249).
fn requiredSecret(language: Language, secret: ?uim.Secret) ?[]const u8 {
    const typed = secret orelse return plain(language, .required);
    return if (typed.text.len == 0) plain(language, .required) else null;
}

/// Why the row at `at` of the list of the dialog Edit Columns is refused, by the names of the rows
/// up to it without the white space around them, as the executor refuses the edit
/// (`t.stateRefusal`), in `language`; null where it is not.
pub fn columnRefusal(a: Allocator, language: Language, rows: []const t.WorkflowColumn, at: usize) ?[]const u8 {
    const names = must(a.alloc([]const u8, at + 1));
    for (names, rows[0 .. at + 1]) |*name, row| name.* = trimmed(row.name);
    const refusal = t.stateRefusal(names, at) orelse return null;
    return texts.workflowRefusal(a, language, refusal);
}

/// The rows of the dialog Edit Mirrors as Save takes them: each name, address and alias without the
/// white space around it. All in `a`.
pub fn trimmedMirrors(a: Allocator, rows: []const t.MirrorRow) []const t.MirrorRow {
    const out = must(a.dupe(t.MirrorRow, rows));
    for (out) |*row| {
        row.name = trimmed(row.name);
        row.address = trimmed(row.address);
        row.alias = trimmed(row.alias);
    }
    return out;
}

/// Why the row at `at` of the list of the dialog Edit Mirrors is refused, by the rows up to it as
/// Save takes them, as the executor refuses the edit, in `language`: a name or an alias as
/// `t.mirrorRefusal` refuses it, no address, or a URL on a host no forge is known for and none
/// picked. Null where it is not; an address that names no repository the executor reads.
pub fn mirrorRowRefusal(a: Allocator, language: Language, rows: []const t.MirrorRow, at: usize) ?[]const u8 {
    const up_to = trimmedMirrors(a, rows[0 .. at + 1]);
    const row = up_to[at];
    const refusal: t.MirrorRefusal = t.mirrorRefusal(up_to, at) orelse address: {
        if (row.address.len == 0) break :address .{ .reason = .invalidAddress };
        const host = unknownHost(row.address) orelse return null;
        if (row.forge != null) return null;
        break :address .{ .reason = .unknownForge, .name = host };
    };
    return texts.mirrorRefusal(a, language, refusal);
}

/// The host of a web or git URL, `https://codeberg.org/acme/app` or `git@github.com:acme/app.git`,
/// without who signs in and the port; null for `forge:owner/repo` and what is no URL.
pub fn urlHost(address: []const u8) ?[]const u8 {
    const text = trimmed(address);
    var host = if (std.mem.find(u8, text, "://")) |p| rest: {
        const rest = text[p + 3 ..];
        break :rest rest[0 .. std.mem.findScalar(u8, rest, '/') orelse rest.len];
    } else scp: {
        // `git@host:owner/repo`, scp's form, as git takes it.
        const at = std.mem.findScalar(u8, text, '@') orelse return null;
        if (std.mem.findScalar(u8, text[0..at], '/') != null) return null;
        const colon = std.mem.findScalarPos(u8, text, at, ':') orelse return null;
        break :scp text[at + 1 .. colon];
    };
    if (std.mem.findScalarLast(u8, host, '@')) |at| host = host[at + 1 ..];
    if (std.mem.findScalar(u8, host, ':')) |colon| host = host[0..colon];
    return if (host.len == 0) null else host;
}

/// The host of a URL no forge is known for, which the row is asked the forge of, as
/// git-native-issuez's `parseAddress` asks; null for one on GitHub, Gitea's or Codeberg, and for
/// `forge:owner/repo`.
pub fn unknownHost(address: []const u8) ?[]const u8 {
    const host = urlHost(address) orelse return null;
    return if (knownForge(host) == null) host else null;
}

/// The host of each forge, as git-native-issuez knows them (`Forge.ofHost`): a forge's name, in
/// `forge:owner/repo`, is its tag.
const forge_hosts = [_]struct { t.MirrorForge, []const u8 }{
    .{ .github, "github.com" },
    .{ .gitea, "gitea.com" },
    .{ .forgejo, "codeberg.org" },
};

/// The forge `host` is, as git-native-issuez knows it (`Forge.ofHost`); null for another.
fn knownForge(host: []const u8) ?t.MirrorForge {
    for (forge_hosts) |known| if (std.ascii.eqlIgnoreCase(host, known[1])) return known[0];
    return null;
}

/// The host a mirror's address names: its URL's, else of `forge:host/owner/repo`, else the forge's
/// own of `forge:owner/repo`; empty for none.
pub fn mirrorHost(address: []const u8) []const u8 {
    if (urlHost(address)) |host| return host;
    const text = trimmed(address);
    const colon = std.mem.findScalar(u8, text, ':') orelse return "";
    const path = text[colon + 1 ..];
    for (forge_hosts) |forge| if (std.mem.eql(u8, text[0..colon], @tagName(forge[0]))) {
        if (std.mem.count(u8, path, "/") < 2) return forge[1];
        return path[0..std.mem.findScalar(u8, path, '/').?];
    };
    return "";
}

pub const contains = t.contains;

/// `item` appended to `list` where it holds it not: a text by its bytes, another item by its value.
pub fn appendOnce(comptime T: type, a: Allocator, list: *std.ArrayList(T), item: T) void {
    const held = if (T == []const u8) contains(list.items, item) else std.mem.findScalar(T, list.items, item) != null;
    if (!held) must(list.append(a, item));
}

// ---- the rules of an issue (docs/adr/0286-issues-are-an-area-of-the-window.md) ----
// What git-native-issuez refuses to write, as the issues read say it would: a title of more than
// one line, a label with a comma or a line break, a milestone that is not open, a parent that
// would make a loop or put an open issue under one that is done, a blocker that would block
// itself, or one that blocks it, and a branch or a tag with a comma, refused among several and
// read back alone as the names between its commas. A branch or a
// tag the repository has none of is not offered, nor taken where an issue is not about it already.

/// What the fields of the sheet New Issue say of `v`, of the issues `read` and the branches and tags
/// of the repository they were read with.
fn newIssue(a: Allocator, language: Language, read: t.Issues, v: t.NewIssueFields, errors: anytype) void {
    errors.title = titleError(language, v.title);
    for (v.labels orelse &.{}) |place| if (place >= read.labels.len) {
        errors.labels = plain(language, .no_such_label);
        break;
    };
    for (v.newLabels orelse &.{}) |name| if (labelError(language, name)) |why| {
        errors.newLabels = why;
        break;
    };
    if (idOf(v.milestone)) |id| if (openMilestone(read, id) == null) {
        errors.milestone = plain(language, .not_open_milestone);
    };
    if (idOf(v.parent)) |id| errors.parent = parentError(language, read, null, id);
    for (v.blockedBy orelse &.{}) |id| if (blockerError(a, language, read, null, id)) |why| {
        errors.blockedBy = why;
        break;
    };
    errors.refs = refsError(language, read.refs, v.refs orelse &.{}, &.{});
}

/// The place in `known` of the branch or the tag `name` names, as an issue gives it: one of that
/// name, else one whose whole ref it is (`refs/heads/main`, `refs/remotes/origin/main`,
/// `refs/tags/v1`); null for none.
pub fn refNamed(known: []const t.KnownRef, name: []const u8) ?usize {
    for (known, 0..) |ref, i| if (std.mem.eql(u8, ref.name, name)) return i;
    for (known, 0..) |ref, i| {
        const prefix = t.refPrefix(ref.kind);
        if (std.mem.startsWith(u8, name, prefix) and std.mem.eql(u8, name[prefix.len..], ref.name)) return i;
    }
    return null;
}

/// Whether an issue can be about the branch or the tag `name`: git-native-issuez refuses a name with
/// a comma among several, and reads one written alone back as the names between its commas.
pub fn refWritable(name: []const u8) bool {
    return std.mem.findScalar(u8, name, ',') == null;
}

/// Why an issue can't be about `names`, of the branches and tags `known` of the repository and
/// those it is about already, `kept`: of the others, a name with a comma, or one `known` has none
/// of.
pub fn refsError(
    language: Language,
    known: []const t.KnownRef,
    names: []const []const u8,
    kept: []const []const u8,
) ?[]const u8 {
    for (names) |name| if (!contains(kept, name)) {
        if (!refWritable(name)) return plain(language, .ref_no_comma);
        if (refNamed(known, name) == null) return plain(language, .no_such_ref);
    };
    return null;
}

/// The error of the title of an issue: it is required, and one line.
pub fn titleError(language: Language, text: ?[]const u8) ?[]const u8 {
    if (required(language, text)) |why| return why;
    return if (std.mem.findAny(u8, trimmed(text), "\r\n") != null) plain(language, .title_one_line) else null;
}

/// The error of the name of a new label, which the library refuses with a comma or a line break in
/// it. One of white space alone is none, and left out.
fn labelError(language: Language, name: []const u8) ?[]const u8 {
    return if (std.mem.findAny(u8, name, ",\r\n") != null) plain(language, .label_no_comma) else null;
}

/// The names a field of tokens holds, as typed: each without the white space around it, once, in
/// their order, and none blank. In `a`.
pub fn tokens(a: Allocator, typed: []const []const u8) []const []const u8 {
    var names: std.ArrayList([]const u8) = .empty;
    for (typed) |name| {
        const token = trimmed(name);
        if (token.len != 0 and !contains(names.items, token)) must(names.append(a, token));
    }
    return names.items;
}

/// The id a field of a milestone or of a parent holds, without the white space around it; null for
/// none.
pub fn idOf(text: ?[]const u8) ?[]const u8 {
    const id = trimmed(text);
    return if (id.len == 0) null else id;
}

/// The milestone `id` of `read`.
pub fn milestoneIn(read: t.Issues, id: []const u8) ?t.Milestone {
    for (read.milestones) |m| if (std.mem.eql(u8, m.id, id)) return m;
    return null;
}

/// The open milestone `id` of `read`.
pub fn openMilestone(read: t.Issues, id: []const u8) ?t.Milestone {
    const milestone = milestoneIn(read, id) orelse return null;
    return if (milestone.status == .open) milestone else null;
}

/// The place of the issue `id` in `read`.
pub fn issueIndex(read: t.Issues, id: []const u8) ?usize {
    for (read.issues, 0..) |issue, i| if (std.mem.eql(u8, issue.id, id)) return i;
    return null;
}

/// The issue `id` of `read`.
pub fn issueIn(read: t.Issues, id: []const u8) ?t.Issue {
    return read.issues[issueIndex(read, id) orelse return null];
}

/// The places of the issues read by their ids.
pub const Index = std.StringHashMapUnmanaged(u32);

/// The places of the issues of `read` by their ids, in `a`.
pub fn indexOf(a: Allocator, read: t.Issues) Index {
    var index: Index = .empty;
    must(index.ensureTotalCapacity(a, @intCast(read.issues.len)));
    for (read.issues, 0..) |issue, place| index.putAssumeCapacity(issue.id, @intCast(place));
    return index;
}

/// Of each issue of `read` by its place, whether `parentError` and `blockerError` refuse it as the
/// parent and as a blocker of the issue `of`, a new one for null: of one walk up the parents and
/// one back along the blockers, in `a`.
pub const Refused = struct {
    parents: []const bool,
    blockers: []const bool,

    pub fn of(a: Allocator, read: t.Issues, index: *const Index, own: ?[]const u8) Refused {
        const own_place: ?u32 = if (own) |id| index.get(id) else null;
        return .{
            .parents = refusedParents(a, read, index, own_place),
            .blockers = if (own) |id| refusedBlockers(a, read, index, id) else noneRefused(a, read.issues.len),
        };
    }
};

fn noneRefused(a: Allocator, len: usize) []bool {
    const out = must(a.alloc(bool, len));
    @memset(out, false);
    return out;
}

/// An issue is refused as the parent of the one at `own` where it or one above it is that one, or
/// is done while that one is open: each issue's answer is its own or the one above it's, which a
/// walk up takes once, and a loop someone else made gives each issue in it the answer of all.
fn refusedParents(a: Allocator, read: t.Issues, index: *const Index, own: ?u32) []const bool {
    const open = if (own) |i| read.issues[i].state == .open else true;
    const Answer = enum { unknown, walking, fine, refused };
    const answers = must(a.alloc(Answer, read.issues.len));
    @memset(answers, .unknown);
    const Walk = struct {
        read: t.Issues,
        own: ?u32,
        open: bool,
        fn itself(w: @This(), i: u32) bool {
            return w.own == i or (w.open and w.read.issues[i].state == .closed);
        }
    };
    const walk: Walk = .{ .read = read, .own = own, .open = open };
    var path: std.ArrayList(u32) = .empty;
    for (0..read.issues.len) |start| {
        if (answers[start] != .unknown) continue;
        path.clearRetainingCapacity();
        var above = false;
        var at: ?u32 = @intCast(start);
        while (at) |i| switch (answers[i]) {
            .unknown => {
                answers[i] = .walking;
                must(path.append(a, i));
                at = if (read.issues[i].parent) |p| index.get(p) else null;
            },
            .fine, .refused => {
                above = answers[i] == .refused;
                break;
            },
            .walking => {
                // A loop: from `i` on, the path goes round it.
                const from = std.mem.findScalar(u32, path.items, i).?;
                for (path.items[from..]) |j| above = above or walk.itself(j);
                for (path.items[from..]) |j| answers[j] = if (above) .refused else .fine;
                path.shrinkRetainingCapacity(from);
                break;
            },
        };
        var k = path.items.len;
        while (k > 0) {
            k -= 1;
            const j = path.items[k];
            above = above or walk.itself(j);
            answers[j] = if (above) .refused else .fine;
        }
    }
    const out = must(a.alloc(bool, read.issues.len));
    for (out, answers) |*refused, answer| refused.* = answer == .refused;
    return out;
}

/// An issue is refused as a blocker of `own` where it is `own`, or `own` blocks it, itself or
/// through others: the issues found back along the blockers from those `own` blocks.
fn refusedBlockers(a: Allocator, read: t.Issues, index: *const Index, own: []const u8) []const bool {
    const n = read.issues.len;
    // Of each issue, the places of the issues it blocks, from `starts[i]` to `starts[i + 1]`.
    const starts = must(a.alloc(u32, n + 1));
    @memset(starts, 0);
    for (read.issues) |issue| for (issue.blockedBy) |b| if (index.get(b)) |at| {
        starts[at + 1] += 1;
    };
    for (1..n + 1) |i| starts[i] += starts[i - 1];
    const blocks = must(a.alloc(u32, starts[n]));
    const filled = must(a.dupe(u32, starts[0..n]));
    for (read.issues, 0..) |issue, place| for (issue.blockedBy) |b| if (index.get(b)) |at| {
        blocks[filled[at]] = @intCast(place);
        filled[at] += 1;
    };
    const refused = noneRefused(a, n);
    var stack: std.ArrayList(u32) = .empty;
    for (read.issues, 0..) |issue, place| if (contains(issue.blockedBy, own)) must(stack.append(a, @intCast(place)));
    while (stack.pop()) |i| {
        if (refused[i]) continue;
        refused[i] = true;
        for (blocks[starts[i]..starts[i + 1]]) |next| if (!refused[next]) must(stack.append(a, next));
    }
    for (read.issues, refused) |issue, *it| if (std.mem.eql(u8, issue.id, own)) {
        it.* = true;
    };
    return refused;
}

/// Why the issue `id` of `read` can't be the parent of the issue `of`, a new one for null, which is
/// open: it is not there, it is `of` or under it, or `of` is open and it is done or under an issue
/// that is.
pub fn parentError(language: Language, read: t.Issues, of: ?[]const u8, id: []const u8) ?[]const u8 {
    const place = issueIndex(read, id) orelse return plain(language, .no_such_issue);
    const open = if (of) |own| if (issueIndex(read, own)) |i| read.issues[i].state == .open else true else true;
    // Up from it: not `of`, and none done where `of` is open. A loop someone else made ends.
    var up: ?usize = place;
    var steps: usize = 0;
    while (up) |i| : (steps += 1) {
        if (steps > read.issues.len) break;
        const issue = read.issues[i];
        if (of) |own| if (std.mem.eql(u8, issue.id, own)) return plain(language, .under_itself);
        if (open and issue.state == .closed) return plain(language, .open_under_closed);
        up = if (issue.parent) |p| issueIndex(read, p) else null;
    }
    return null;
}

/// Why the issue `id` of `read` can't block the issue `of`, a new one for null: it is not there, it
/// is `of`, or `of` blocks it, itself or through others.
pub fn blockerError(a: Allocator, language: Language, read: t.Issues, of: ?[]const u8, id: []const u8) ?[]const u8 {
    const place = issueIndex(read, id) orelse return plain(language, .no_such_issue);
    const own = of orelse return null;
    if (std.mem.eql(u8, id, own)) return plain(language, .blocks_itself);
    // What blocks it, and what blocks those, each once.
    const seen = must(a.alloc(bool, read.issues.len));
    @memset(seen, false);
    var stack: std.ArrayList(usize) = .empty;
    must(stack.append(a, place));
    while (stack.pop()) |i| {
        if (seen[i]) continue;
        seen[i] = true;
        for (read.issues[i].blockedBy) |b| {
            if (std.mem.eql(u8, b, own)) return plain(language, .waits_for_this);
            if (issueIndex(read, b)) |next| if (!seen[next]) must(stack.append(a, next));
        }
    }
    return null;
}

test "the parents and blockers refused of one walk are those each check refuses, loops among them" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // a ← b ← c, c done; d ↔ e a loop of parents; f under the loop; g blocked by itself; b blocked
    // by c, c by d, d by b: a loop of blockers; h blocked by one the issues read have none of.
    const issue = struct {
        fn of(id: []const u8, state: t.IssueState, parent: ?[]const u8, blocked_by: []const []const u8) t.Issue {
            return .{
                .id = id,
                .shortId = id,
                .title = id,
                .state = state,
                .description = "",
                .author = .{ .name = "", .email = "", .time = 0 },
                .parent = parent,
                .blockedBy = blocked_by,
            };
        }
    }.of;
    const read: t.Issues = .{ .issues = &.{
        issue("a", .open, null, &.{}),
        issue("b", .open, "a", &.{"c"}),
        issue("c", .closed, "b", &.{"d"}),
        issue("d", .open, "e", &.{"b"}),
        issue("e", .closed, "d", &.{}),
        issue("f", .open, "d", &.{"a"}),
        issue("g", .open, null, &.{"g"}),
        issue("h", .closed, "c", &.{"x"}),
    } };
    const index = indexOf(a, read);
    const owns: []const ?[]const u8 = &.{ "a", "b", "c", "d", "e", "f", "g", "h", "x", null };
    for (owns) |own| {
        const refused: Refused = .of(a, read, &index, own);
        for (read.issues, refused.parents, refused.blockers) |other, parent, blocker| {
            try std.testing.expectEqual(parentError(.english, read, own, other.id) != null, parent);
            try std.testing.expectEqual(blockerError(a, .english, read, own, other.id) != null, blocker);
        }
    }
}

const no_facts: Facts = .{
    .language = .english,
    .branch = "main",
    .branches = &.{ "main", "feature-x" },
    .repositories = &.{"/r/demo"},
};

test "an issue can be about the branches and tags of the repository, by name or whole ref, none with a comma" {
    const known: []const t.KnownRef = &.{
        .{ .name = "main", .kind = .branch },
        .{ .name = "feature-x", .kind = .branch },
        .{ .name = "origin/main", .kind = .remoteBranch },
        .{ .name = "v2", .kind = .tag },
        .{ .name = "v1", .kind = .tag },
    };
    // By its name, else by its whole ref.
    try std.testing.expectEqual(2, refNamed(known, "origin/main").?);
    try std.testing.expectEqual(2, refNamed(known, "refs/remotes/origin/main").?);
    try std.testing.expectEqual(4, refNamed(known, "refs/tags/v1").?);
    try std.testing.expectEqual(0, refNamed(known, "refs/heads/main").?);
    try std.testing.expectEqual(null, refNamed(known, "refs/tags/main"));
    try std.testing.expectEqual(null, refNamed(known, "v3"));
    // A name it is about already stays; another is one of the repository's, with no comma.
    try std.testing.expectEqual(null, refsError(.english, known, &.{ "main", "refs/tags/v1", "gone" }, &.{"gone"}));
    try std.testing.expectEqualStrings("No such branch or tag", refsError(.english, known, &.{"v3"}, &.{}).?);
    try std.testing.expectEqualStrings(
        "A name with a comma can't be written",
        refsError(.english, known, &.{"a,b"}, &.{}).?,
    );
    try std.testing.expect(!refWritable("a,b"));
    try std.testing.expect(refWritable("feature/rows"));
}

test "a ref name is cleaned the way GitHub Desktop does" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings("my-new-branch", sanitizeRef(a, "  my new  branch "));
    try std.testing.expectEqualStrings("a.b", sanitizeRef(a, "a...b/"));
    try std.testing.expectEqualStrings("", sanitizeRef(a, " ~^ "));
    // Each a name `git check-ref-format --branch` refuses, and the one it takes that it becomes.
    const refused: []const [2][]const u8 = &.{
        .{ "topic.lock", "topic" },
        .{ "topic.lock.lock", "topic" },
        .{ "a.lock/b", "a-/b" },
        .{ "a@{b", "a-b" },
        .{ "a//b", "a/b" },
        .{ "a/.b", "a/b" },
        .{ "a/./.lock", "a/lock" },
        .{ "a\x01b", "a-b" },
        .{ "a\x7fb", "a-b" },
        .{ "-a.", "a" },
    };
    for (refused) |pair| try std.testing.expectEqualStrings(pair[1], sanitizeRef(a, pair[0]));
    // A name git takes stays as typed, but for a `-` at its end, which git-flow's setup is sent as
    // the branch it found has (`flowBranch`).
    try std.testing.expectEqualStrings("release", sanitizeRef(a, "release-"));
    for ([_][]const u8{ "a/-b", "a./b", "feature/rows", "v1.2" }) |name| {
        try std.testing.expectEqualStrings(name, sanitizeRef(a, name));
    }
    try std.testing.expectEqualStrings("demo", lastPart("/r/demo/"));
    try std.testing.expectEqualStrings("demo", lastPart("demo"));
    try std.testing.expectEqualStrings("/r/demo", inFolder(a, null, " /r/ ", "demo"));
    try std.testing.expectEqualStrings("/demo", inFolder(a, null, "/", "demo"));
    // A path splits into the folder and the last part, which `inFolder` joins again.
    try std.testing.expectEqualStrings("/r", folderOf("/r/demo/"));
    try std.testing.expectEqualStrings("/", folderOf("/demo"));
    try std.testing.expectEqualStrings("~", folderOf("~/demo"));
    try std.testing.expectEqualStrings("", folderOf("demo"));
    try std.testing.expectEqualStrings("/r/demo", inFolder(a, null, folderOf("/r/demo"), lastPart("/r/demo")));
}

test "a squash's message is GitHub Desktop's: the summary of the commit squashed into, then the others' messages" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // As `getSquashedCommitDescription` of GitHub Desktop's tests, whitespace trimmed.
    const onto = commitWith("ontoSummary", "ontoDesc  \n");
    const others: []const t.CommitInfo = &.{
        commitWith("summary1    ", "desc1   "),
        commitWith("summary2\n", "desc2\n"),
    };
    const message = squashMessage(a, onto, others);
    try std.testing.expectEqualStrings("ontoSummary", message.summary.?);
    try std.testing.expectEqualStrings("ontoDesc\n\nsummary1\n\ndesc1\n\nsummary2\n\ndesc2", message.description.?);

    // A commit without a description is its summary; one into which commits without any are
    // squashed starts with theirs.
    const bare = commitWith("Base", null);
    const undescribed: []const t.CommitInfo = &.{ commitWith("One", null), commitWith("Two", "Why") };
    try std.testing.expectEqualStrings("One\n\nTwo\n\nWhy", squashMessage(a, bare, undescribed).description.?);
    try std.testing.expectEqualStrings("", squashMessage(a, bare, &.{}).description.?);

    // Each co-author of the trailers once by e-mail, at the end, whatever the case of the line that
    // names them; a line that names one outside the trailers, and one that names no one whole, stay.
    const paired = commitWith("Base", "Why\n\nCo-authored-by: Ada <ada@example.com>");
    const also: []const t.CommitInfo = &.{
        commitWith("One", "co-authored-by: ada <ADA@example.com>\n"),
        commitWith("Two", "Co-authored-by: Cy <cy@example.com>\nwrote it\n\nco-authored-by: Bo <bo@example.com>"),
        commitWith("Three", "Co-authored-by: Di"),
    };
    try std.testing.expectEqualStrings(
        "Why\n\nOne\n\nTwo\n\nCo-authored-by: Cy <cy@example.com>\nwrote it\n\nThree\n\nCo-authored-by: Di\n\n" ++
            "Co-Authored-By: Ada <ada@example.com>\nCo-Authored-By: Bo <bo@example.com>",
        squashMessage(a, paired, also).description.?,
    );
}

test "a co-author typed whole is a name and an e-mail address in angle brackets" {
    const expectEqualStrings = std.testing.expectEqualStrings;
    const ada = coAuthorOf("  Ada Lovelace  < ada@example.com > ").?;
    try expectEqualStrings("Ada Lovelace", ada.name);
    try expectEqualStrings("ada@example.com", ada.email);
    for ([_][]const u8{
        "Ada Lovelace",
        "<ada@example.com>",
        "Ada <ada.example.com>",
        "Ada <ada@example.com> and Bo",
        "Ada <ada @example.com>",
        "Ada <@example.com>",
        "",
    }) |text| try std.testing.expectEqual(null, coAuthorOf(text));
}

test "the co-authors of a description's trailers are taken out of it, each once, others left" {
    const expectEqualStrings = std.testing.expectEqualStrings;
    const expectEqual = std.testing.expectEqual;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // Of the trailers, whatever the case of their token, each once by e-mail; another trailer stays.
    const both = coAuthored(a, "Why\n\nSigned-off-by: Me <me@example.com>\nCo-Authored-By: Ada <ada@example.com>\n" ++
        "co-authored-by: Bo <bo@example.com>\nCo-authored-by: Ada L. <ADA@example.com>\n");
    try expectEqualStrings("Why\n\nSigned-off-by: Me <me@example.com>", both.description);
    try expectEqual(2, both.coAuthors.len);
    try expectEqualStrings("Ada", both.coAuthors[0].name);
    try expectEqualStrings("bo@example.com", both.coAuthors[1].email);
    // The paragraph of co-authors alone goes, and a description of them alone is empty.
    try expectEqualStrings("Why", coAuthored(a, "Why\n\nCo-Authored-By: Ada <ada@example.com>").description);
    try expectEqualStrings("", coAuthored(a, "Co-Authored-By: Ada <ada@example.com>").description);
    // A paragraph with a line that is no trailer holds none, nor one before the last.
    const prose = "Co-Authored-By: Ada <ada@example.com>\nand more";
    try expectEqualStrings(prose, coAuthored(a, prose).description);
    try expectEqual(0, coAuthored(a, prose).coAuthors.len);
    const before = "Co-Authored-By: Ada <ada@example.com>\n\nWhy";
    try expectEqual(0, coAuthored(a, before).coAuthors.len);
    // A trailer that names no one whole stays.
    const odd = "Why\n\nCo-Authored-By: Ada";
    try expectEqualStrings(odd, coAuthored(a, odd).description);
}

test "a description with CRLF line ends loses its co-authors' trailers and keeps its line ends" {
    const expectEqualStrings = std.testing.expectEqualStrings;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const crlf = coAuthored(a, "Why\r\nand how\r\n\r\nSigned-off-by: Me <me@example.com>\r\n" ++
        "Co-Authored-By: Ada <ada@example.com>\r\nCo-Authored-By: Bo <bo@example.com>\r\n");
    try expectEqualStrings("Why\r\nand how\r\n\r\nSigned-off-by: Me <me@example.com>", crlf.description);
    try std.testing.expectEqual(2, crlf.coAuthors.len);
    try expectEqualStrings("bo@example.com", crlf.coAuthors[1].email);
    // A line of white space alone parts the paragraphs as an empty one does.
    try expectEqualStrings("Why", coAuthored(a, "Why\r\n \r\nCo-Authored-By: Ada <ada@example.com>").description);
}

test "a co-author's trailer folded over lines goes whole, and another's folded lines stay" {
    const expectEqualStrings = std.testing.expectEqualStrings;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const folded = coAuthored(a, "Why\n\nCo-Authored-By: Ada Lovelace\n  <ada@example.com>\nSee-also: one\n two\n" ++
        "Co-Authored-By: Bo <bo@example.com>");
    try expectEqualStrings("Why\n\nSee-also: one\n two", folded.description);
    try std.testing.expectEqual(2, folded.coAuthors.len);
    try expectEqualStrings("Ada Lovelace", folded.coAuthors[0].name);
    try expectEqualStrings("ada@example.com", folded.coAuthors[0].email);
    // A folded trailer that names no one whole stays, each of its lines.
    const odd = "Why\n\nCo-Authored-By: Ada\n Lovelace\nCo-Authored-By: Bo <bo@example.com>";
    try expectEqualStrings("Why\n\nCo-Authored-By: Ada\n Lovelace", coAuthored(a, odd).description);
}

test "a commit template is cleaned up as git cleans up a message: its first line is the summary" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const message = templateMessage(a, "\n# Why:\nfeat: \t\n\n\n# What:\nWhy:  \n\n\n  - item\n\n# end\n\n");
    try std.testing.expectEqualStrings("feat:", message.summary.?);
    try std.testing.expectEqualStrings("Why:\n\n  - item", message.description.?);
    const summary_alone = templateMessage(a, "Fix: \r\n# Say what broke\n");
    try std.testing.expectEqualStrings("Fix:", summary_alone.summary.?);
    try std.testing.expectEqualStrings("", summary_alone.description.?);
    // A body right under the summary is the description.
    try std.testing.expectEqualStrings("Body", templateMessage(a, "Subject\nBody\n").description.?);
    // Comments alone are no message.
    try std.testing.expectEqualStrings("", templateMessage(a, "# Write a summary\n\n#\n").summary.?);
}

/// The names of the placeholders of `text`, each with its first byte and the byte after it.
fn expectPlaceholders(text: []const u8, expected: []const struct { u32, u32, []const u8 }) !void {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const found = placeholders(arena.allocator(), text);
    try std.testing.expectEqual(expected.len, found.len);
    for (expected, found) |want, got| {
        try std.testing.expectEqual(t.TextSpan{ .start = want[0], .end = want[1] }, got.span);
        try std.testing.expectEqualStrings(want[2], got.name);
    }
}

test "a placeholder is <#name#> on one line, at either edge of a text or within it" {
    try expectPlaceholders("<#type#>", &.{.{ 0, 8, "type" }});
    try expectPlaceholders("<#type#>(<#optional scope#>): <#description#>", &.{
        .{ 0, 8, "type" },
        .{ 9, 27, "optional scope" },
        .{ 30, 45, "description" },
    });
    try expectPlaceholders("fix: <#what#>", &.{.{ 5, 13, "what" }});
    try expectPlaceholders("<#what#> broke", &.{.{ 0, 8, "what" }});
    try expectPlaceholders("Body\n<#why#>\n", &.{.{ 5, 12, "why" }});
    // Its bytes are UTF-8's, a name of any characters.
    try expectPlaceholders("Ä <#Größe#>", &.{.{ 3, 14, "Größe" }});
    try std.testing.expectEqualStrings("type", firstPlaceholder("x <#type#> <#scope#>").?.name);
}

test "what is not closed on its line, an empty name and angle brackets alone are plain text" {
    try expectPlaceholders("<#type", &.{});
    try expectPlaceholders("fix: <#what", &.{});
    try expectPlaceholders("<#what\nbroke#>", &.{});
    try expectPlaceholders("<#what\n<#why#>", &.{.{ 7, 14, "why" }});
    try expectPlaceholders("<##>", &.{});
    try expectPlaceholders("<#>", &.{});
    try expectPlaceholders("<##> <#a#>", &.{.{ 5, 10, "a" }});
    try expectPlaceholders("<type>(<optional scope>): <description>", &.{});
    try expectPlaceholders("Co-authored-by: Ada <ada@example.org>\n#include <stdio.h>", &.{});
    // A name holds no `<#`: the later one starts the placeholder.
    try expectPlaceholders("<#a <#b#>", &.{.{ 4, 9, "b" }});
    try expectPlaceholders("#> <#a#>#>", &.{.{ 3, 8, "a" }});
    try std.testing.expectEqual(null, firstPlaceholder("<type>"));
}

test "a placeholder names its values after its name, each behind a `|`, trimmed and once" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const found = placeholders(a, "<#type|feat|fix|docs#>(<#scope#>): <# kind | a || b |a | #>");
    try std.testing.expectEqual(3, found.len);
    try std.testing.expectEqual(t.TextSpan{ .start = 0, .end = 22 }, found[0].span);
    try std.testing.expectEqualStrings("type", found[0].name);
    try std.testing.expectEqual(3, found[0].values.len);
    for ([_][]const u8{ "feat", "fix", "docs" }, found[0].values) |want, got|
        try std.testing.expectEqualStrings(want, got);
    // One without a `|` has none.
    try std.testing.expectEqualStrings("scope", found[1].name);
    try std.testing.expectEqual(0, found[1].values.len);
    // The name and each value without white space either side, an empty value and one there twice
    // left out.
    try std.testing.expectEqualStrings("kind", found[2].name);
    try std.testing.expectEqual(2, found[2].values.len);
    try std.testing.expectEqualStrings("a", found[2].values[0]);
    try std.testing.expectEqualStrings("b", found[2].values[1]);
    // A `|` with none after it names none; a name that is empty is plain text.
    try std.testing.expectEqual(0, placeholders(a, "<#type|#>")[0].values.len);
    try expectPlaceholders("<#|feat#> <# |fix#> <#a#>", &.{.{ 20, 25, "a" }});
    try std.testing.expectEqualStrings("type", firstPlaceholder("x <#type|feat#>").?.name);
}

test "the values of a placeholder are read by place and written again after its name" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = "x <#a#> <# kind | b || c |b | d#>\n";
    try std.testing.expectEqual(null, placeholderAt(text, 2));
    const kind = placeholderAt(text, 1).?;
    try std.testing.expectEqualStrings("kind", kind.name);
    // As `placeholders` reads them: trimmed, an empty one and one there twice left out.
    for ([_][]const u8{ "b", "c", "d" }, 0..) |want, place| {
        try std.testing.expectEqualStrings(want, valueAt(text, kind, @intCast(place)).?);
    }
    try std.testing.expectEqual(null, valueAt(text, kind, 3));
    try std.testing.expectEqual(null, valueAt(text, placeholderAt(text, 0).?, 0));
    try std.testing.expectEqualStrings(
        "x <#a#> <#kind|d|b#>\n",
        withValues(a, text, kind, &.{ "d", "b" }),
    );
    try std.testing.expectEqualStrings("x <#a#> <#kind#>\n", withValues(a, text, kind, &.{}));
    // A value keeps the placeholder whole, and is one of its values once.
    const values: []const []const u8 = &.{ "b", "c" };
    try std.testing.expectEqual(null, valueError(a, .english, " c ", values, 1));
    try std.testing.expectEqualStrings("Required", valueError(a, .english, "", values, 1).?);
    try std.testing.expectEqualStrings("A value can't hold |", valueError(a, .english, "e|f", values, 1).?);
    try std.testing.expectEqualStrings("A value can't hold <# or #>", valueError(a, .english, "e#>", values, 1).?);
    try std.testing.expectEqualStrings("A value can't hold a line break", valueError(a, .english, "e\rf", values, 1).?);
    try std.testing.expectEqualStrings(
        "The placeholder has the value b already",
        valueError(a, .english, "b", values, 1).?,
    );
}

test "a commit's message with a placeholder left says to fill in or remove the first" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const both = validate(a, .CommitMessageForm, no_facts, .{
        .summary = "<#type#>: <#description#>",
        .description = "<#body#>",
    });
    try std.testing.expect(!both.valid());
    try std.testing.expectEqualStrings("Fill in or remove type", both.errors.summary.?);
    try std.testing.expectEqual(null, both.errors.description);
    const body = validate(a, .CommitMessageForm, no_facts, .{ .summary = "fix: it", .description = "<#body#>" });
    try std.testing.expectEqual(null, body.errors.summary);
    try std.testing.expectEqualStrings("Fill in or remove body", body.errors.description.?);
    // An empty summary is required first; angle brackets alone are a message as any other.
    const empty = validate(a, .SquashDialog, no_facts, .{ .summary = "", .description = "<#body#>" });
    try std.testing.expectEqualStrings("Required", empty.errors.summary.?);
    try std.testing.expectEqualStrings("Fill in or remove body", empty.errors.description.?);
    const unmarked = validate(a, .EditCommitMessageDialog, no_facts, .{
        .summary = "fix(<scope>): it",
        .description = "Co-authored-by: Ada <ada@example.org>",
    });
    try std.testing.expect(unmarked.valid());
}

test "a template the settings add is named New Template, numbered after the names taken" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const none: []const t.CommitTemplate = &.{};
    try std.testing.expectEqualStrings("New Template", newName(a, "New Template", none));
    const existing: []const t.CommitTemplate = &.{
        .{ .name = "New Template", .text = "" },
        .{ .name = "new template 2", .text = "" },
        .{ .name = "Fix", .text = "" },
    };
    try std.testing.expectEqualStrings("New Template 3", newName(a, "New Template", existing));
    try std.testing.expectEqualStrings("New Template", newName(a, "New Template", existing[1..]));
}

test "a tool the person adds has an id no tool has and the settings don't name" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    try std.testing.expectEqualStrings("custom-1", newToolId(a, &.{}, &.{}));
    const tools: []const t.CustomTool = &.{
        .{ .id = "custom-1", .name = "One" },
        .{ .id = "custom-3", .name = "Three" },
    };
    try std.testing.expectEqualStrings("custom-2", newToolId(a, tools, &.{}));
    // One removed while chosen keeps its id.
    try std.testing.expectEqualStrings("custom-4", newToolId(a, tools, &.{ "vscode", "custom-2" }));
}

test "a squash's summary is required, and one longer than 50 characters says so" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const blank_summary = validate(a, .SquashDialog, no_facts, .{ .summary = " ", .description = "Why" });
    try std.testing.expectEqualStrings("Required", blank_summary.errors.summary.?);
    const fifty_one: [51]u8 = @splat('x');
    const long = validate(a, .SquashDialog, no_facts, .{ .summary = &fifty_one, .description = "" });
    try std.testing.expect(long.valid());
    try std.testing.expectEqualStrings("Summary is longer than 50 characters", long.hints.summary.?);
}

test "a summary's length counts a placeholder by its name, as its pill is drawn" {
    try std.testing.expectEqual(0, drawnLength(""));
    try std.testing.expectEqual(4, drawnLength("<#type|feat|fix|docs#>"));
    try std.testing.expectEqual(13, drawnLength("<# kind | a #>: Größe <#x#>"));
    // What is no placeholder is counted as it stands.
    try std.testing.expectEqual(10, drawnLength("<#|a#> <##"));
}

test "a Finish of a release names its tag, and keeps a tag of that name; a feature's has none" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const unnamed: t.GitFlowFinishFields = .{ .tagName = " ", .deleteBranch = true };
    try std.testing.expect(validate(a, .GitFlowFinishDialog, no_facts, unnamed).valid());
    var release = no_facts;
    release.finishTags = true;
    const required_ = validate(a, .GitFlowFinishDialog, release, unnamed);
    try std.testing.expectEqualStrings("Required", required_.errors.tagName.?);
    const spaced = validate(a, .GitFlowFinishDialog, release, .{ .tagName = "v1 4", .deleteBranch = true });
    try std.testing.expectEqualStrings("Will be created as v1-4", spaced.hints.tagName.?);
    release.tags = &.{"v1.4"};
    const kept = validate(a, .GitFlowFinishDialog, release, .{ .tagName = "v1.4", .deleteBranch = true });
    try std.testing.expect(kept.valid());
    try std.testing.expectEqualStrings("A tag named v1.4 already exists and is kept", kept.hints.tagName.?);
}

/// A commit of the history with a summary and a description, for the tests.
fn commitWith(summary: []const u8, description: ?[]const u8) t.CommitInfo {
    return .{ .sha = "a1", .summary = summary, .description = description, .pushed = false, .tags = &.{} };
}

test "a new worktree's branch says so where every branch is checked out" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const values: t.WorktreeFields = .{ .name = "fix", .path = "/r", .branch = "" };
    // One branch is free: nothing to say.
    try std.testing.expectEqual(null, validate(a, .AddWorktreeDialog, no_facts, values).hints.branch);
    // Each is checked out, here or in a linked worktree.
    var all_out = no_facts;
    all_out.worktrees = &.{
        .{ .path = "/r/demo", .branch = "main", .main = true },
        .{ .path = "/r/demo-review", .branch = "feature-x" },
    };
    try std.testing.expectEqualStrings(
        "Every branch is checked out in a worktree. Create a branch first.",
        validate(a, .AddWorktreeDialog, all_out, values).hints.branch.?,
    );
    // A repository of one branch, checked out here.
    var one_out = no_facts;
    one_out.branches = &.{"main"};
    try std.testing.expectEqualStrings(
        "Every branch is checked out in a worktree. Create a branch first.",
        validate(a, .AddWorktreeDialog, one_out, values).hints.branch.?,
    );
    // A repository without a branch has none to be checked out.
    var unborn = no_facts;
    unborn.branches = &.{};
    try std.testing.expectEqual(null, validate(a, .AddWorktreeDialog, unborn, values).hints.branch);
}

test "an empty field that is not touched is quiet: it says nothing, and keeps the form invalid" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var touched: Touched = .empty;
    touched.set(1); // the path
    const values: M.FieldsOf(.AddWorktreeDialog) = .{ .name = "", .path = "", .branch = "main" };
    const fresh = validateTouched(a, .AddWorktreeDialog, no_facts, values, touched);
    try std.testing.expectEqual(null, fresh.errors.name);
    try std.testing.expectEqual(.quiet, fresh.state(.name));
    try std.testing.expectEqualStrings("Required", fresh.errors.path.?);
    try std.testing.expect(!fresh.valid());
    // A field that holds something shows its error, touched or not, but that it is unchanged.
    const preset = validateTouched(a, .AppSettingsDialog, no_facts, .{ .name = "Ada", .email = "ada" }, .empty);
    try std.testing.expectEqualStrings("Not an email address", preset.errors.email.?);
    try std.testing.expectEqual(.valid, preset.state(.name));
}

test "no form says a name is not changed before it is edited, and every one says so after" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // Each text holds the name of the branch checked out and renamed, and of the remote renamed.
    var facts = no_facts;
    facts.editedRemote = facts.branch;
    facts.renamedBranch = facts.branch;
    var said: std.EnumSet(M.Form) = .empty;
    inline for (@typeInfo(M.Form).@"enum".field_names) |name| {
        const form = @field(M.Form, name);
        var values = uim.typed.blank(M.FieldsOf(form));
        inline for (@typeInfo(M.FieldsOf(form)).@"struct".field_names) |field| {
            if (@TypeOf(@field(values, field)) == ?[]const u8) @field(values, field) = facts.branch;
        }
        const opened = validateTouched(a, form, facts, values, .empty);
        var unchanged: M.FlagsOf(form) = .{};
        const edited = checkedOf(a, form, facts, values, &unchanged);
        inline for (@typeInfo(M.FieldOf(form)).@"enum".field_names) |field| {
            // The error of each field marked unchanged is that one, which the field opens without.
            const marked = @field(unchanged, field);
            const says = if (@field(edited.errors, field)) |text|
                std.mem.eql(u8, text, plain(.english, .enter_new_name))
            else
                false;
            try std.testing.expectEqual(says, marked);
            if (marked) {
                try std.testing.expectEqual(.quiet, opened.state(@field(M.FieldOf(form), field)));
                said.insert(form);
            }
        }
    }
    try std.testing.expect(said.contains(.RenameBranchDialog));
    try std.testing.expect(said.contains(.RenameRemoteDialog));
}

test "a rename of a branch other than the current one checks the new name against the branch renamed" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var facts = no_facts;
    facts.renamedBranch = "feature-x";
    const same = validate(a, .RenameBranchDialog, facts, .{ .name = "feature-x" });
    try std.testing.expectEqualStrings("Enter a new name", same.errors.name.?);
    const current = validate(a, .RenameBranchDialog, facts, .{ .name = "main" });
    try std.testing.expectEqualStrings("A branch named main already exists", current.errors.name.?);
}

test "a form is valid when no field has an error" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const empty = validate(a, .CreateBranchDialog, no_facts, .{ .name = "" });
    try std.testing.expect(!empty.valid());
    try std.testing.expectEqualStrings("Required", empty.errors.name.?);
    const exists = validate(a, .CreateBranchDialog, no_facts, .{ .name = "feature x" });
    try std.testing.expectEqualStrings("A branch named feature-x already exists", exists.errors.name.?);
    const cleaned = validate(a, .CreateBranchDialog, no_facts, .{ .name = "hot fix" });
    try std.testing.expect(cleaned.valid());
    try std.testing.expectEqualStrings("Will be created as hot-fix", cleaned.hints.name.?);
    var renames_main = no_facts;
    renames_main.renamedBranch = "main";
    const same = validate(a, .RenameBranchDialog, renames_main, .{ .name = "main" });
    try std.testing.expectEqualStrings("Enter a new name", same.errors.name.?);
    const here = validate(a, .CreateRepositoryDialog, no_facts, .{ .name = "demo", .path = "/r" });
    try std.testing.expectEqualStrings("/r/demo already holds a repository", here.errors.name.?);
    // Where the name says so, and nowhere else, the dialog offers to open the repository instead.
    const cases = [_]t.CreateRepositoryFields{
        .{ .name = "demo", .path = "/r" },      .{ .name = " demo ", .path = " /r/ " },
        .{ .name = "demo", .path = "/r/demo" }, .{ .name = "demo", .path = "" },
        .{ .name = "", .path = "/r" },          .{ .name = "emo", .path = "/r/d" },
        .{ .name = "demo", .path = "/" },       .{ .name = "r/demo", .path = "/" },
    };
    for (cases) |fields| {
        const checked = validate(a, .CreateRepositoryDialog, no_facts, fields);
        const said = checked.errors.name orelse "";
        const taken_here = std.mem.endsWith(u8, said, "already holds a repository");
        try std.testing.expectEqual(taken_here, createsKnown(null, no_facts.repositories, fields));
    }
    // A path typed from `~` is read from the person's home, in what is said and in what is known.
    var at_home = no_facts;
    at_home.home = "/r/";
    for ([_][]const u8{ "~", "~/", " ~ " }) |path| {
        const fields: t.CreateRepositoryFields = .{ .name = "demo", .path = path };
        const checked = validate(a, .CreateRepositoryDialog, at_home, fields);
        try std.testing.expectEqualStrings("/r/demo already holds a repository", checked.errors.name.?);
        try std.testing.expect(createsKnown(at_home.home, at_home.repositories, fields));
        try std.testing.expect(!createsKnown(null, at_home.repositories, fields));
    }
    try std.testing.expect(addsKnown("/r", at_home.repositories, "~/demo/"));
    try std.testing.expect(!addsKnown("/r", at_home.repositories, "~"));
    try std.testing.expect(!addsKnown(null, at_home.repositories, "~/demo"));
    try std.testing.expectEqualStrings("/r/demo", wholePath(a, "/r", " ~/demo "));
    try std.testing.expectEqualStrings("~ada/demo", wholePath(a, "/r", "~ada/demo"));
    try std.testing.expectEqualStrings("/demo", inFolder(a, "/", "~", "demo"));
    const email = validate(a, .AppSettingsDialog, no_facts, .{ .name = "Ada", .email = "ada" });
    try std.testing.expectEqualStrings("email: Not an email address", errorText(a, email.errors));
    const on_it = validate(a, .RebaseDialog, no_facts, .{ .branch = "main" });
    try std.testing.expectEqualStrings("Already on main", on_it.errors.branch.?);
    // A value of one character is a value: a branch `x`, an alias `A`.
    var short = no_facts;
    short.branches = &.{ "main", "x" };
    try std.testing.expect(validate(a, .MergeDialog, short, .{ .branch = "x" }).valid());
    try std.testing.expect(validate(a, .CreateAliasDialog, no_facts, .{ .alias = "A" }).valid());
    try std.testing.expect(!validate(a, .CreateAliasDialog, no_facts, .{ .alias = " " }).valid());
}

test "a name is required of an identity, and of a repository's only where it has its own" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const welcome = validate(a, .WelcomeConfigureGit, no_facts, .{ .name = "", .email = "ada@example.com" });
    try std.testing.expectEqualStrings("Required", welcome.errors.name.?);
    const settings = validate(a, .AppSettingsDialog, no_facts, .{ .name = " ", .email = "ada@example.com" });
    try std.testing.expectEqualStrings("Required", settings.errors.name.?);
    // The global config's identity is the welcome's and the settings' to check.
    var repository: t.RemoteFields = .initial;
    try std.testing.expect(validate(a, .RepositorySettingsDialog, no_facts, repository).valid());
    repository.gitConfig = .local;
    const own = validate(a, .RepositorySettingsDialog, no_facts, repository);
    try std.testing.expectEqualStrings("Required", own.errors.name.?);
    try std.testing.expectEqualStrings("Required", own.errors.email.?);
}

test "a branch to merge or rebase onto is chosen before it is looked for" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const none = validate(a, .MergeDialog, no_facts, .{ .branch = null });
    try std.testing.expectEqualStrings("Choose a branch", none.errors.branch.?);
    const empty = validate(a, .RebaseDialog, no_facts, .{ .branch = "" });
    try std.testing.expectEqualStrings("Choose a branch", empty.errors.branch.?);
}

test "a merge or a rebase of a branch that brings nothing is not valid, and says so only in its status line" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var facts = no_facts;
    facts.branches = &.{ "main", "behind", "ahead", "uncounted" };
    facts.counts = &.{
        .{ .branch = "behind", .tip = "b1", .counts = .{ .ahead = 2, .behind = 0 } },
        .{ .branch = "ahead", .tip = "a1", .counts = .{ .ahead = 0, .behind = 1 } },
        .{ .branch = "uncounted", .tip = "u1" },
    };
    inline for (.{ .MergeDialog, .RebaseDialog }) |form| {
        var nothing = validate(a, form, facts, .{ .branch = "behind" });
        try std.testing.expectEqualStrings("main is already up to date with behind", nothing.errors.branch.?);
        quietBringsNothing(form, facts, &nothing);
        try std.testing.expect(!nothing.valid());
        try std.testing.expectEqual(.quiet, nothing.state(.branch));
        try std.testing.expect(validate(a, form, facts, .{ .branch = "ahead" }).valid());
        try std.testing.expect(validate(a, form, facts, .{ .branch = "uncounted" }).valid());
        // The current branch is never counted: its error is its own.
        var on_it = validate(a, form, facts, .{ .branch = "main" });
        quietBringsNothing(form, facts, &on_it);
        try std.testing.expectEqualStrings("Already on main", on_it.errors.branch.?);
    }
}

test "a clone needs its source and its folder, each saying so, before the folder it makes is checked" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = "https://example.com/ada/demo";
    const no_path = validate(a, .CloneRepositoryDialog, no_facts, .{ .source = source, .path = "" });
    try std.testing.expect(!no_path.valid());
    try std.testing.expectEqualStrings("Required", no_path.errors.path.?);
    const no_source = validate(a, .CloneRepositoryDialog, no_facts, .{ .source = "", .path = "/r" });
    try std.testing.expect(!no_source.valid());
    try std.testing.expectEqualStrings("Required", no_source.errors.source.?);
    try std.testing.expectEqual(null, no_source.errors.path);
    // The folder a clone makes is named by the last part of its source.
    const here = validate(a, .CloneRepositoryDialog, no_facts, .{ .source = source, .path = "/r" });
    try std.testing.expectEqualStrings("/r/demo already holds a repository", here.errors.path.?);
    const scp = validate(a, .CloneRepositoryDialog, no_facts, .{ .source = "git@example.com:demo.git", .path = "/r" });
    try std.testing.expectEqualStrings("/r/demo already holds a repository", scp.errors.path.?);
    // A source that leaves no name of a folder of its own is refused: git would be handed the
    // folder the person picked, or the one above it.
    const above = validate(a, .CloneRepositoryDialog, no_facts, .{ .source = "https://example.com/..", .path = "/r" });
    try std.testing.expectEqualStrings(plain(.english, .names_no_folder), above.errors.source.?);
}

test "the folder a clone makes is its source's name in the Local Path, and none while a field is empty" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const source = "https://example.com/ada/engine.git";
    try std.testing.expectEqualStrings("/r/engine", cloneFolder(a, null, .{ .source = source, .path = "/r/" }).?);
    try std.testing.expectEqualStrings("/engine", cloneFolder(a, null, .{ .source = source, .path = "/" }).?);
    const home = cloneFolder(a, "/Users/ada", .{ .source = source, .path = " ~/code " }).?;
    try std.testing.expectEqualStrings("/Users/ada/code/engine", home);
    try std.testing.expectEqual(null, cloneFolder(a, null, .{ .source = source, .path = " " }));
    try std.testing.expectEqual(null, cloneFolder(a, null, .{ .source = "", .path = "/r" }));
    try std.testing.expectEqual(null, cloneFolder(a, null, .{ .source = null, .path = "/r" }));
    try std.testing.expectEqual(null, cloneFolder(a, null, .{ .source = "https://example.com/..", .path = "/r" }));
}

test "a clone's folder is named as GitHub Desktop's sanitizeCloneName names it" {
    try std.testing.expectEqualStrings("Hello-World", cloneName("https://github.com/octocat/Hello-World.git").?);
    try std.testing.expectEqualStrings("Hello-World", cloneName("https://github.com/octocat/Hello-World.git/").?);
    try std.testing.expectEqualStrings("Hello-World", cloneName("git@github.com:octocat/Hello-World.git").?);
    try std.testing.expectEqualStrings("demo", cloneName("git@example.com:demo.git").?);
    try std.testing.expectEqualStrings("demo", cloneName("ssh://git@example.com/ada/demo").?);
    try std.testing.expectEqualStrings("demo", cloneName(" /r/demo/.git/ ").?);
    try std.testing.expectEqualStrings("demo", cloneName("/r/demo.git").?);
    try std.testing.expectEqualStrings("otherdir", cloneName("desktop.git/../../otherdir").?);
    try std.testing.expectEqual(null, cloneName("https://example.com/.."));
    try std.testing.expectEqual(null, cloneName("example.com:"));
    try std.testing.expectEqual(null, cloneName(".git"));
}
