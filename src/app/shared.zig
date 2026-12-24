//! What the app core holds that is no window's (`Shared`), with the drafts every window shares: the
//! commit form of each working tree (`Draft`), which a window's commit form shows (app/drafts.zig).

const std = @import("std");
const uim = @import("uim");
const Always = uim.Always;
const must = uim.must;
const Allocator = std.mem.Allocator;
const core = @import("../app.zig");
const forms = @import("forms.zig");
const plain = @import("gitdesk_machine").words.plain;
const texts = @import("texts.zig");
const Held = @import("held.zig").Held;
const edited = @import("edited.zig");
const Edited = edited.Edited;
const ListChange = edited.ListChange;
const outside = @import("outside.zig");
const Log = @import("log.zig").Log;
const t = core.t;
const eql = core.eql;
const optionalEql = core.optionalEql;

/// What the app core holds that is no window's: what every window reads of the app, and what the
/// saved state keeps of it. One for the app core, which each window's model points to.
pub const Shared = struct {
    gpa: Allocator,
    /// What the shell can do, as the settings the app core was created with say. It doesn't change
    /// while the app core lives
    /// (docs/adr/index.md#0175).
    can: std.EnumSet(t.ShellCan),

    welcome_completed: bool = false,
    /// The app's saved state couldn't be loaded at start: the window of no repository says why.
    start_failed: bool = false,
    /// The start has read the saved state: before, a quit saves no windows over those saved.
    loaded: bool = false,
    /// The paths of the repositories GitDesk knows.
    repositories: Held([]const []const u8) = .{},
    aliases: Held([]const t.RepositoryAlias) = .{},
    /// The URL of the default remote of each repository of the list whose status read one, as the
    /// saved state keeps it: Clone Again clones from it once the repository's folder is gone.
    remote_urls: Held([]const t.RepositoryUrl) = .{},
    /// The repositories of the list that have another of their worktrees open, as the saved state
    /// keeps them: a switch to one opens it there.
    open_worktrees: Held([]const t.RepositoryWorktree) = .{},
    identity: Held(t.Identity) = .{},
    /// The branch a new repository starts on, as git's global config names it; null where it names
    /// none, when it is `t.new_repository_branch`.
    default_branch: Held([]const u8) = .{},
    /// How git's global config signs, as it was read at start and the settings wrote it; null
    /// before it was read, when it signs nothing (docs/decisions.md).
    signing: Held(t.Signing) = .{},
    /// The keys that can sign, as the settings or the repository settings read them as they
    /// opened; null where the read failed or none ran.
    signing_keys: Held(t.SigningKeys) = .{},
    /// The app's settings, as the saved state holds them: the defaults until it is read
    /// (docs/adr/index.md#0119).
    settings: t.StateSettings = .{},
    /// What the texts of `settings` point into: the settings as `keepSettings` was last handed them.
    settings_held: Held(t.StateSettings) = .{},
    /// The fields of the settings applied and not saved yet, each null that doesn't wait: what the
    /// next call of `Op.SaveSettings` writes. Null while nothing waits
    /// (docs/adr/0260-the-settings-apply-a-change-at-once-in-a-pane-per-region.md).
    pending: Held(t.AppSettingsFields) = .{},
    /// The pane of the settings shown, which the window opens at: the saved state's at the start.
    pane: t.SettingsPane = .integrations,
    /// The pane shown waits to be saved.
    pane_waits: bool = false,
    /// The parts of the sidebar View shows, which every window shows at once: the saved state's at
    /// the start, and those saved after a save that failed (docs/decisions.md).
    sections: std.EnumArray(t.SidebarSection, bool) = shownAtFirst(),
    /// What `sections` holds waits to be saved.
    sections_wait: bool = false,
    /// GitDesk's commit templates as the pane Templates changed them and they wait to be saved,
    /// and the one it selects
    /// (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md).
    commit_templates: Edited(t.CommitTemplate) = .{},
    /// The place of the placeholder selected in the Message of that template, and of the value the
    /// list of its values selects; null while none is
    /// (docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
    placeholder: ?u32 = null,
    value: ?u32 = null,
    /// The groups of the repositories, as the saved state holds them
    /// (docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md).
    groups: Held([]const t.RepositoryGroup) = .{},
    /// The groups as the pane Repositories changed them and they wait to be saved, and the one it
    /// selects.
    repository_groups: Edited(t.RepositoryGroup) = .{},
    /// The tools the person added as the sheet Custom Tools changed them and they wait to be saved,
    /// and the one it selects
    /// (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
    custom_tools: Edited(t.CustomTool) = .{},
    /// The editors and the terminals the shell found, as `Op.ListPrograms` read them before the
    /// settings opened
    /// (docs/adr/index.md#0207).
    programs: Held(t.Programs) = .{},
    /// The diff and merge tools installed, as `Op.ListPrograms` read them before the settings
    /// opened (docs/decisions.md).
    compare_tools: Held(t.CompareTools) = .{},
    /// How diffs are shown, as the saved state keeps it.
    layout: t.Layout = .unified,
    hide_whitespace: bool = false,
    /// How the history lists its commits, as the saved state keeps it: the graph beside them on
    /// or off, and their order.
    history_options: t.HistoryOptions = .{},
    /// How the diff of an image that changed compares its two versions: side by side at the start,
    /// as GitHub Desktop's default (`imageDiffTypeDefault`), until the saved state says otherwise,
    /// which keeps it with how diffs are shown
    /// (docs/adr/0302-how-images-are-compared-is-kept-between-launches.md).
    image_compare: t.ImageCompare = .twoUp,
    /// The time, in milliseconds since 1970-01-01 00:00 UTC, the newest the core was told: when
    /// the shell started it, and from the first `minute` the time it carried. The times of the
    /// view models are worded against it (docs/adr/index.md#0158,
    /// docs/adr/0272-the-shell-passes-the-time-and-a-new-license-names-this-year.md).
    now: i64,
    /// How many seconds the shell's time zone was ahead of UTC when it started the core: the year
    /// a new repository's license names is that of `now` there, and the date of a fetch seven days
    /// old or more is worded there.
    utc_offset: i32 = 0,
    /// The language the view models are worded in, as the settings the app core was created with
    /// say. It doesn't change while the app core lives
    /// (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).
    language: t.Language = .english,
    /// The repositories the start's `.openEach` opens windows of: those a quit saved.
    opens: Held([]const []const u8) = .{},
    /// How the Issues of those windows were laid out at the quit, and of the windows closed since,
    /// of those not laid out as by default (`WindowIssuesLayout.isDefault`), by repository, until
    /// the next window of each opens and takes its own (`App.onOpenWindow`).
    issues_layouts: Held([]const t.WindowIssuesLayout) = .{},
    /// The working tree a call read for a window to open, with its status, which the next window
    /// that opens takes: a switch, a clone, a create and an add reopen their window with it.
    handoff: Held(Handoff) = .{},
    /// The person's folder, as the settings name it for git (`GitEnvironment.home`): a path in it is
    /// shown from `~`. Null where they name none.
    home: Held([]const u8) = .{},
    /// The other place of git's global config, as the settings name it for git
    /// (`GitEnvironment.xdgConfigHome`). Null where they name none, or an empty one.
    config_home: Held([]const u8) = .{},
    /// The tags made in GitDesk that wait for the next push, of each repository of the list that
    /// has any, as the saved state keeps them; a tag the status of its repository says is gone
    /// leaves them, and the file with the next change of them
    /// (docs/adr/0253-a-tag-made-in-gitdesk-waits-for-the-next-push.md).
    tags_to_push: Held([]const t.RepositoryTags) = .{},
    /// The branches pinned to the top of the sidebar, of each repository of the list that has any,
    /// as the saved state keeps them; a branch the status of its repository says is gone leaves
    /// them, and the file with the next change of them
    /// (docs/adr/0293-a-branch-is-pinned-to-the-top-of-the-sidebar.md).
    pinned_branches: Held([]const t.RepositoryBranches) = .{},
    /// The commit form of each working tree that has one that is not empty, by its path: what a
    /// window that shows the working tree shows of it. Not saved
    /// (docs/adr/0235-what-gitdesk-saves-on-disk.md).
    drafts: Held([]const KeptDraft) = .{},
    /// The command line tool the shell ships, and where its link goes, as the settings name them;
    /// null where it ships none
    /// (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md).
    command_line_tool: Held(t.CommandLineTool) = .{},
    /// What the window a request from outside GitDesk found is to show, until it shows it or
    /// another request comes (app/outside.zig).
    arrival: Held(outside.Found) = .{},
    /// What the person did and what happened in the app, the newest entries, which the window Log
    /// lists (app/log.zig).
    log: Log = .{},

    /// Adds an entry of `kind` that says `text` to the log, at the time the app core was told last.
    pub fn logged(shared: *Shared, kind: t.LogKind, text: []const u8) void {
        shared.log.add(shared.gpa, shared.now, kind, text);
    }

    /// The tags of the repository `repository` of the list that wait for its next push.
    pub fn tagsWaiting(shared: *const Shared, repository: []const u8) []const []const u8 {
        return if (ofRepository(t.RepositoryTags, &shared.tags_to_push, repository)) |held| held.tags else &.{};
    }

    /// The tags of `repository` that wait for its next push are `tags` from now on, a copy of them.
    pub fn setTagsWaiting(shared: *Shared, repository: []const u8, tags: []const []const u8) void {
        const added: ?t.RepositoryTags = if (tags.len != 0) .{ .repository = repository, .tags = tags } else null;
        shared.tags_to_push.setAllBut(shared.gpa, &.{.repository}, repository, added);
        Always.at(.repository_has_one_list_of_tags_waiting, shared.tagsWaiting(repository).len == tags.len);
    }

    /// The branches of the repository `repository` of the list pinned to the top of the sidebar.
    pub fn pinnedOf(shared: *const Shared, repository: []const u8) []const []const u8 {
        return if (ofRepository(t.RepositoryBranches, &shared.pinned_branches, repository)) |held|
            held.branches
        else
            &.{};
    }

    /// The branches of `repository` pinned are `branches` from now on, a copy of them.
    pub fn setPinned(shared: *Shared, repository: []const u8, branches: []const []const u8) void {
        const added: ?t.RepositoryBranches = if (branches.len != 0)
            .{ .repository = repository, .branches = branches }
        else
            null;
        shared.pinned_branches.setAllBut(shared.gpa, &.{.repository}, repository, added);
        Always.at(.repository_has_one_list_of_branches_pinned, shared.pinnedOf(repository).len == branches.len);
    }

    /// The URL of the default remote of the repository `repository` of the list, as the saved
    /// state keeps it; null where it keeps none.
    pub fn remoteUrlOf(shared: *const Shared, repository: []const u8) ?[]const u8 {
        return if (ofRepository(t.RepositoryUrl, &shared.remote_urls, repository)) |held| held.url else null;
    }

    /// The URL of the default remote of `repository` is `url` from now on, a copy of it; none of
    /// it is held for null.
    pub fn setRemoteUrl(shared: *Shared, repository: []const u8, url: ?[]const u8) void {
        const added: ?t.RepositoryUrl = if (url) |u| .{ .repository = repository, .url = u } else null;
        shared.remote_urls.setAllBut(shared.gpa, &.{.repository}, repository, added);
        Always.at(.repository_has_one_url_saved, optionalEql(shared.remoteUrlOf(repository), url));
    }

    /// The branch a new repository starts on: the one git's global config names, else
    /// `t.new_repository_branch`, as GitHub Desktop's `getDefaultBranch`.
    pub fn defaultBranch(shared: *const Shared) []const u8 {
        return shared.default_branch.get() orelse t.new_repository_branch;
    }

    /// The app's settings are `settings` from now on, a copy of them. The pane Templates selects
    /// the first template where it selects none and there is one, as a list beside the details of
    /// its row does.
    pub fn keepSettings(shared: *Shared, settings: t.StateSettings) void {
        shared.settings_held.set(shared.gpa, settings);
        shared.settings = shared.settings_held.get().?;
        shared.commit_templates.selectFirst(shared.savedTemplates());
        shared.custom_tools.selectFirst(shared.settings.customTools);
    }

    /// The confirmation of `prompt` is shown, or not, from now on.
    pub fn setPrompt(shared: *Shared, prompt: t.Prompt, on: bool) void {
        switch (prompt) {
            inline else => |p| @field(shared.settings.prompts, @tagName(p)) = on,
        }
    }

    /// How many columns a tab of a diff and of a file's lines is wide: as the pane Appearance applied
    /// it, at once, before it is saved (docs/decisions.md).
    pub fn tabSize(shared: *const Shared) u8 {
        const waiting = shared.waitingFields();
        return (waiting.tabSize orelse shared.settings.tabSize).columns();
    }

    /// What the times of the view models are worded against: the language, the time now, the
    /// person's time zone, and whether a time is said by its date and time, as the pane Appearance
    /// applied it, at once (docs/decisions.md).
    pub fn clock(shared: *const Shared) texts.Clock {
        return .{
            .language = shared.language,
            .now = shared.now,
            .utc_offset = shared.utc_offset,
            .absolute = shared.waitingFields().absoluteDates orelse shared.settings.absoluteDates,
        };
    }

    /// The fields of the settings that wait to be saved, each null that doesn't wait.
    fn waitingFields(shared: *const Shared) t.AppSettingsFields {
        return shared.pending.get() orelse .{};
    }

    /// The name and the e-mail address of git's global config, as it was read at start and the
    /// settings wrote it; empty before.
    fn heldIdentity(shared: *const Shared) t.Identity {
        return shared.identity.get() orelse .{ .name = "", .email = "" };
    }

    /// What was found installed as the settings opened, none where a read failed or none ran, and
    /// the tools the person added.
    pub fn found(shared: *const Shared) forms.Found {
        return .{
            .programs = shared.programs.get() orelse .{},
            .tools = shared.compare_tools.get() orelse .{},
            .custom = shared.customTools(),
        };
    }

    /// The fields of the settings as they were saved: the settings the core keeps, the identity and
    /// the signing of git's global config, and the branch a new repository starts on (ADR 0119).
    pub fn savedFields(shared: *const Shared) t.AppSettingsFields {
        const identity = shared.heldIdentity();
        const signing = shared.globalSigning();
        var fields: t.AppSettingsFields = .{
            .editor = forms.choiceOf(shared.settings.editor),
            .terminal = forms.choiceOf(shared.settings.terminal),
            .diffTool = forms.choiceOf(shared.settings.diffTool),
            .mergeTool = forms.choiceOf(shared.settings.mergeTool),
            .name = identity.name,
            .email = identity.email,
            .defaultBranch = shared.defaultBranch(),
            .signCommits = signing.commits,
            .signTags = signing.tags,
            .signingKey = forms.choiceOf(signing.key),
            .allowedSigners = signing.allowedSigners orelse "",
            .tabSize = shared.settings.tabSize,
            .absoluteDates = shared.settings.absoluteDates,
            .branchSwitchBehavior = shared.settings.branchSwitchBehavior,
        };
        inline for (@typeInfo(t.StatePrompts).@"struct".field_names) |name| {
            @field(fields, name) = @field(shared.settings.prompts, name);
        }
        shared.selectedFields(&fields, shared.savedTemplates(), shared.savedGroups());
        return fields;
    }

    /// What the settings show: the fields as they were saved, with what waits to be saved over them.
    pub fn appliedFields(shared: *const Shared) t.AppSettingsFields {
        var fields = shared.savedFields();
        shared.selectedFields(&fields, shared.templates(), shared.repositoryGroups());
        const waiting = shared.pending.get() orelse return fields;
        inline for (@typeInfo(t.AppSettingsFields).@"struct".field_names) |name| {
            if (@field(waiting, name)) |value| @field(fields, name) = value;
        }
        return fields;
    }

    /// `fields` show the name and the text of the template of `templates` selected and the value
    /// selected of its placeholder, and the name of the group of `groups` selected: each empty
    /// where none is.
    fn selectedFields(
        shared: *const Shared,
        fields: *t.AppSettingsFields,
        templates_shown: []const t.CommitTemplate,
        groups: []const t.RepositoryGroup,
    ) void {
        const template = shared.commit_templates.itemIn(templates_shown);
        fields.templateName = if (template) |selected| selected.name else "";
        fields.templateText = if (template) |selected| selected.text else "";
        fields.templateValue = shared.valueIn(template);
        fields.groupName = if (shared.repository_groups.itemIn(groups)) |group| group.name else "";
    }

    // ---- the commit templates (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md) ----

    /// GitDesk's commit templates as they are applied: those saved, with a change that waits to be
    /// saved over them.
    pub fn templates(shared: *const Shared) []const t.CommitTemplate {
        return shared.commit_templates.applied(shared.savedTemplates());
    }

    /// GitDesk's commit templates as they were saved: the starter of the session's language where
    /// the settings saved none.
    fn savedTemplates(shared: *const Shared) []const t.CommitTemplate {
        return templatesOf(shared.language, shared.settings);
    }

    /// The template the pane Templates selects, as it is applied; null where none is.
    pub fn templateSelected(shared: *const Shared) ?t.CommitTemplate {
        return shared.commit_templates.itemIn(shared.templates());
    }

    /// The template selected takes `value` as its name or its text, `field`.
    pub fn applyTemplate(shared: *Shared, field: t.SettingsField, value: []const u8) void {
        var template = shared.templateSelected() orelse return;
        switch (field) {
            .templateName => template.name = value,
            .templateText => template.text = value,
            else => unreachable,
        }
        shared.commit_templates.replace(shared.gpa, shared.savedTemplates(), template);
    }

    /// The pane Templates changes the templates or the one selected: a new one, with a name no
    /// other has and no text, ends the list and is selected. Of another template selected than
    /// before, no placeholder of its Message is.
    pub fn changeTemplates(shared: *Shared, change: ListChange) void {
        if (!shared.commit_templates.change(newTemplate, shared.gpa, shared, shared.savedTemplates(), change)) return;
        shared.placeholder = null;
        shared.value = null;
    }

    fn newTemplate(shared: *const Shared, a: Allocator, list: []const t.CommitTemplate) t.CommitTemplate {
        return .{ .name = forms.newName(a, plain(shared.language, .new_template), list), .text = "" };
    }

    // ---- the values of a placeholder (docs/adr/0315-a-placeholder-names-the-values-it-takes.md) ----

    /// The placeholder selected of the Message of `template`, without its values; null where none
    /// is, or its Message has no such place.
    fn placeholderIn(shared: *const Shared, template: ?t.CommitTemplate) ?t.Placeholder {
        const text = (template orelse return null).text;
        return forms.placeholderAt(text, shared.placeholder orelse return null);
    }

    /// The value of the placeholder selected of `template` that its list selects; empty where none
    /// is.
    fn valueIn(shared: *const Shared, template: ?t.CommitTemplate) []const u8 {
        const placeholder = shared.placeholderIn(template) orelse return "";
        return forms.valueAt(template.?.text, placeholder, shared.value orelse return "") orelse "";
    }

    /// The place of the placeholder selected in the Message of the template selected, as it is
    /// applied; null where none is.
    pub fn placeholderSelected(shared: *const Shared) ?u32 {
        _ = shared.placeholderIn(shared.templateSelected()) orelse return null;
        return shared.placeholder;
    }

    /// The place of the value the list of the values of the placeholder selected selects; null
    /// where none is.
    pub fn valueSelected(shared: *const Shared) ?u32 {
        return (shared.selectedValue() orelse return null).value;
    }

    /// The value selected, with the Message as it is applied and its placeholder; null where none
    /// is.
    pub fn selectedValue(shared: *const Shared) ?forms.SelectedValue {
        const template = shared.templateSelected() orelse return null;
        const placeholder = shared.placeholderIn(template) orelse return null;
        const place = shared.value orelse return null;
        _ = forms.valueAt(template.text, placeholder, place) orelse return null;
        return .{ .text = template.text, .placeholder = placeholder, .value = place };
    }

    /// The Message selects the placeholder at `place`, or none: of another than the one selected
    /// before, no value.
    pub fn selectPlaceholder(shared: *Shared, place: ?u32) void {
        if (shared.placeholder != place) shared.value = null;
        shared.placeholder = place;
    }

    /// The list of the values selects the one at `place`, where the placeholder selected has one.
    pub fn selectValue(shared: *Shared, place: u32) void {
        const template = shared.templateSelected() orelse return;
        const placeholder = shared.placeholderIn(template) orelse return;
        if (forms.valueAt(template.text, placeholder, place) != null) shared.value = place;
    }

    /// What the list of the values of the placeholder selected does to them: adds one, removes the
    /// one selected, moves one before another or last, or names the one selected `rename`.
    pub const ValueChange = union(enum) { add, remove, move: t.ValueMove, rename: []const u8 };

    /// The values of the placeholder selected change, and the Message of the template selected is
    /// written again with them: a value added ends the list, named as none of them is, and is
    /// selected, as a value moved is; a value removed leaves the one after it selected, else the
    /// one before it, else none.
    pub fn changeValues(shared: *Shared, change: ValueChange) void {
        const template = shared.templateSelected() orelse return;
        const placeholder = shared.placeholderIn(template) orelse return;
        var arena: std.heap.ArenaAllocator = .init(shared.gpa);
        defer arena.deinit();
        const a = arena.allocator();
        var values: std.ArrayList([]const u8) = .empty;
        must(values.appendSlice(a, forms.valuesIn(a, template.text, placeholder)));
        const count: u32 = @intCast(values.items.len);
        switch (change) {
            .add => {
                must(values.append(a, forms.newName(a, plain(shared.language, .new_value), values.items)));
                shared.value = count;
            },
            .remove => {
                const place = shared.value orelse return;
                if (place >= count) return;
                _ = values.orderedRemove(place);
                shared.value = if (count == 1) null else @min(place, count - 2);
            },
            .move => |move| {
                const before = move.beforeValue orelse count;
                if (move.value >= count or before > count) return;
                const value = values.orderedRemove(move.value);
                const to = if (before > move.value) before - 1 else before;
                must(values.insert(a, to, value));
                shared.value = to;
            },
            .rename => |name| {
                const place = shared.value orelse return;
                if (place >= count) return;
                values.items[place] = name;
            },
        }
        shared.applyTemplate(.templateText, forms.withValues(a, template.text, placeholder, values.items));
    }

    // ---- the groups of the repositories ----
    // (docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md)

    /// The groups of the repositories are `list` as saved from now on, a copy of it. The pane
    /// Repositories selects the first group where it selects none and there is one.
    pub fn keepGroups(shared: *Shared, list: []const t.RepositoryGroup) void {
        shared.groups.set(shared.gpa, list);
        shared.repository_groups.selectFirst(list);
    }

    /// The groups of the repositories as they were saved.
    fn savedGroups(shared: *const Shared) []const t.RepositoryGroup {
        return shared.groups.get() orelse &.{};
    }

    /// The groups of the repositories as they are applied: those saved, with a change that waits
    /// to be saved over them.
    pub fn repositoryGroups(shared: *const Shared) []const t.RepositoryGroup {
        return shared.repository_groups.applied(shared.savedGroups());
    }

    /// The group selected is named `name` from now on.
    pub fn renameGroup(shared: *Shared, name: []const u8) void {
        var group = shared.repository_groups.itemIn(shared.repositoryGroups()) orelse return;
        group.name = name;
        shared.repository_groups.replace(shared.gpa, shared.savedGroups(), group);
    }

    /// The pane Repositories changes the groups or the one selected: a new group, empty, with a
    /// name no other has, ends the list and is selected; a group removed leaves its repositories
    /// in none.
    pub fn changeGroups(shared: *Shared, change: ListChange) void {
        _ = shared.repository_groups.change(newGroup, shared.gpa, shared, shared.savedGroups(), change);
    }

    fn newGroup(shared: *const Shared, a: Allocator, list: []const t.RepositoryGroup) t.RepositoryGroup {
        return .{ .name = forms.newName(a, plain(shared.language, .new_group), list) };
    }

    /// The repository `repository` is in the group at `place` from now on, at its end, or in none
    /// for null.
    pub fn moveToGroup(shared: *Shared, repository: []const u8, place: ?u32) void {
        const applied = shared.repositoryGroups();
        if (place) |p| if (p >= applied.len) return;
        var arena: std.heap.ArenaAllocator = .init(shared.gpa);
        defer arena.deinit();
        const moved = regrouped(arena.allocator(), applied, repository, place);
        shared.repository_groups.apply(shared.gpa, shared.savedGroups(), moved);
    }

    /// The repository `repository`, which GitDesk forgot, is in no group, saved or applied: the
    /// saved state took it out of its group as it forgot it.
    pub fn ungroup(shared: *Shared, repository: []const u8) void {
        shared.rewriteGroups(regrouped, .{ repository, null });
    }

    /// The repository `from`, which the saved state keeps at `to` from now on, is at `to` in its
    /// group, saved or applied.
    pub fn regroupAt(shared: *Shared, from: []const u8, to: []const u8) void {
        shared.rewriteGroups(renamedIn, .{ from, to });
    }

    /// The groups saved and those waiting to be applied, each as `rewrite` writes them again with
    /// `args` after them.
    fn rewriteGroups(shared: *Shared, comptime rewrite: anytype, args: anytype) void {
        var arena: std.heap.ArenaAllocator = .init(shared.gpa);
        defer arena.deinit();
        const a = arena.allocator();
        if (shared.groups.get()) |saved| shared.groups.set(shared.gpa, @call(.auto, rewrite, .{ a, saved } ++ args));
        const pending = &shared.repository_groups.pending;
        if (pending.get()) |waiting| pending.set(shared.gpa, @call(.auto, rewrite, .{ a, waiting } ++ args));
    }

    /// The group the repository `repository` is in, by its place among the groups applied; null
    /// for none.
    pub fn groupOf(shared: *const Shared, repository: []const u8) ?u32 {
        for (shared.repositoryGroups(), 0..) |group, place| {
            for (group.repositories) |path| if (eql(path, repository)) return @intCast(place);
        }
        return null;
    }

    // ---- the tools the person added (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md) ----

    /// The tools the person added as they are applied: those saved, with a change that waits to be
    /// saved over them.
    pub fn customTools(shared: *const Shared) []const t.CustomTool {
        return shared.custom_tools.applied(shared.settings.customTools);
    }

    /// The place of the tool the sheet Custom Tools has selected, where the list applied has it.
    pub fn customToolSelected(shared: *const Shared) ?u32 {
        return shared.custom_tools.placeIn(shared.customTools());
    }

    /// The fields of the sheet Custom Tools: those of the tool selected as it is applied, a command
    /// it has none of empty; all empty while none is selected.
    pub fn customToolFields(shared: *const Shared) t.CustomToolFields {
        const tool = shared.custom_tools.itemIn(shared.customTools()) orelse return .initial;
        return .{
            .name = tool.name,
            .diff = tool.diff orelse "",
            .merge = tool.merge orelse "",
            .trustsExitCode = tool.trustsExitCode,
        };
    }

    /// The tool selected takes `fields`, those of the sheet that are not null: a command that is
    /// empty is none.
    pub fn applyCustomTool(shared: *Shared, fields: t.CustomToolFields) void {
        var tool = shared.custom_tools.itemIn(shared.customTools()) orelse return;
        if (fields.name) |name| tool.name = name;
        if (fields.diff) |cmd| tool.diff = if (cmd.len == 0) null else cmd;
        if (fields.merge) |cmd| tool.merge = if (cmd.len == 0) null else cmd;
        if (fields.trustsExitCode) |trusts| tool.trustsExitCode = trusts;
        shared.custom_tools.replace(shared.gpa, shared.settings.customTools, tool);
    }

    /// The sheet Custom Tools changes the tools or the one selected: a new tool, with a name and
    /// an id no other has and no command, ends the list and is selected.
    pub fn changeCustomTools(shared: *Shared, change: ListChange) void {
        _ = shared.custom_tools.change(newCustomTool, shared.gpa, shared, shared.settings.customTools, change);
    }

    /// A new tool of `list`. Its id is none the settings name either, so that a diff or merge tool
    /// removed while chosen stays one that isn't found.
    fn newCustomTool(shared: *const Shared, a: Allocator, list: []const t.CustomTool) t.CustomTool {
        // The ids the settings name, saved and applied.
        var named: std.ArrayList([]const u8) = .empty;
        const waiting = shared.waitingFields();
        inline for ([_]forms.ProgramKind{ .diffTool, .mergeTool }) |kind| {
            if (@field(shared.settings, @tagName(kind))) |program| must(named.append(a, program.id));
            if (@field(waiting, @tagName(kind))) |choice| switch (choice) {
                .default => {},
                .program => |id| must(named.append(a, id)),
            };
        }
        return .{
            .id = forms.newToolId(a, list, named.items),
            .name = forms.newName(a, plain(shared.language, .new_tool), list),
        };
    }

    /// `value`, of the field `field` of the settings, waits to be saved, unless it is what was saved
    /// and nothing else of it waits: a field left as it was writes nothing.
    pub fn apply(shared: *Shared, comptime field: t.SettingsField, value: anytype) void {
        const name = @tagName(field);
        var waiting = shared.waitingFields();
        const saved = @field(shared.savedFields(), name).?;
        if (@field(waiting, name) == null and uim.typed.eql(value, saved)) return;
        @field(waiting, name) = value;
        shared.pending.set(shared.gpa, waiting);
    }

    /// The pane of the settings shown is `pane` from now on, and waits to be saved where it is not
    /// the one saved, or where another waits.
    pub fn showPane(shared: *Shared, pane: t.SettingsPane) void {
        shared.pane = pane;
        if (pane != shared.settings.pane) shared.pane_waits = true;
    }

    /// Whether the sidebar lists `section`, as View last showed or hid it.
    pub fn shows(shared: *const Shared, section: t.SidebarSection) bool {
        return shared.sections.get(section);
    }

    /// View shows `section` where it was hidden, and hides it where it was shown; it waits to be
    /// saved.
    pub fn toggleSection(shared: *Shared, section: t.SidebarSection) void {
        shared.sections.set(section, !shared.sections.get(section));
        shared.sections_wait = true;
    }

    /// The parts of the sidebar shown before any settings were read: those settings show that
    /// saved none.
    fn shownAtFirst() std.EnumArray(t.SidebarSection, bool) {
        var shown: std.EnumArray(t.SidebarSection, bool) = undefined;
        const first: t.StateSettings = .{};
        for (std.enums.values(t.SidebarSection)) |section| shown.set(section, first.shows(section));
        return shown;
    }

    /// The parts of the sidebar shown are those `settings` saved.
    pub fn showSections(shared: *Shared, settings: t.StateSettings) void {
        for (std.enums.values(t.SidebarSection)) |section| shared.sections.set(section, settings.shows(section));
    }

    /// The settings the conditions read: those saved, with the parts of the sidebar shown now.
    pub fn liveSettings(shared: *const Shared) t.StateSettings {
        var settings = shared.settings;
        for (std.enums.values(t.SidebarSection)) |section| settings.setShows(section, shared.shows(section));
        return settings;
    }

    /// git's global config holds what `written` set, as a call of the settings wrote it. The key to
    /// sign with is written as `user.signingKey` and then `gpg.format`: its kind is taken as the
    /// second is written.
    pub fn configWritten(shared: *Shared, written: t.ConfigValue) void {
        const was = shared.heldIdentity();
        var signing: t.Signing = shared.globalSigning();
        switch (written.key) {
            .userName => return shared.identity.set(shared.gpa, .{ .name = written.value, .email = was.email }),
            .userEmail => return shared.identity.set(shared.gpa, .{ .name = was.name, .email = written.value }),
            .initDefaultBranch => return shared.default_branch.set(shared.gpa, written.value),
            .commitGpgSign => signing.commits = eql(written.value, "true"),
            .tagGpgSign => signing.tags = eql(written.value, "true"),
            // The kind is read before the key is set: a literal assigned to an optional marks it
            // set before its fields are made, so a key that was none, read within the literal,
            // would lend the undefined kind of no key.
            .userSigningKey => {
                const format: t.SigningFormat = if (signing.key) |key| key.format else .openpgp;
                signing.key = if (written.value.len == 0) null else .{ .format = format, .id = written.value };
            },
            .gpgFormat => if (signing.key) |*key| {
                key.format = std.meta.stringToEnum(t.SigningFormat, written.value) orelse .openpgp;
            },
            .gpgSshAllowedSignersFile => signing.allowedSigners = if (written.value.len == 0) null else written.value,
        }
        shared.signing.set(shared.gpa, signing);
    }

    /// How git's global config signs: nothing until it was read.
    pub fn globalSigning(shared: *const Shared) t.Signing {
        return shared.signing.get() orelse .{};
    }

    /// A call of the settings that wrote `request` is done: what waits and is now saved waits no
    /// more. What was applied since, and differs, waits for the call that follows it.
    pub fn settingsSaved(shared: *Shared, request: t.AppSettingsRequest) void {
        if (request.repositoryGroups) |written| shared.repository_groups.wasSaved(written.groups);
        if (request.settings) |written| {
            if (written.pane == shared.pane) shared.pane_waits = false;
            const same = for (std.enums.values(t.SidebarSection)) |section| {
                if (written.shows(section) != shared.shows(section)) break false;
            } else true;
            if (same) shared.sections_wait = false;
            shared.commit_templates.wasSaved(templatesOf(shared.language, written));
            shared.custom_tools.wasSaved(written.customTools);
        }
        var waiting = shared.pending.get() orelse return;
        const saved = shared.savedFields();
        var left = false;
        inline for (@typeInfo(t.AppSettingsFields).@"struct".field_names) |name| {
            if (@field(waiting, name)) |value| {
                if (uim.typed.eql(value, @field(saved, name).?)) @field(waiting, name) = null else left = true;
            }
        }
        if (left) shared.pending.set(shared.gpa, waiting) else shared.pending.clear();
    }

    /// A change of the settings failed to save: nothing waits any more, and the settings and the
    /// sidebar show what was saved.
    pub fn settingsNotSaved(shared: *Shared) void {
        shared.pending.clear();
        shared.pane_waits = false;
        shared.sections_wait = false;
        shared.showSections(shared.settings);
        shared.commit_templates.notSaved(shared.savedTemplates());
        shared.repository_groups.notSaved(shared.savedGroups());
        shared.custom_tools.notSaved(shared.settings.customTools);
    }

    // ---- the drafts ----

    /// The draft of the working tree `work_tree`; null where it has none, an empty form.
    pub fn draftOf(shared: *const Shared, work_tree: []const u8) ?Draft {
        for (shared.drafts.get() orelse &.{}) |kept| if (eql(kept.work_tree, work_tree)) return kept.draft;
        return null;
    }

    /// The draft of `work_tree`, of the repository `repository`, is `d` from now on, a copy of it; an
    /// empty one is no draft.
    pub fn setDraft(shared: *Shared, work_tree: []const u8, repository: []const u8, d: Draft) void {
        const kept: KeptDraft = .{ .work_tree = work_tree, .repository = repository, .draft = d };
        shared.drafts.setAllBut(shared.gpa, &.{.work_tree}, work_tree, if (d.isEmpty()) null else kept);
        Always.at(.draft_kept_as_set, Draft.same(shared.draftOf(work_tree) orelse .{}, d));
    }

    /// The working tree `work_tree` has no draft from now on: it is gone.
    pub fn dropDraft(shared: *Shared, work_tree: []const u8) void {
        shared.setDraft(work_tree, work_tree, .{});
    }

    /// The worktree whose folder was `from` is at `to`: a repository that keeps it open keeps it
    /// there, and its draft is there.
    pub fn worktreeMoved(shared: *Shared, from: []const u8, to: []const u8) void {
        movedIn(t.RepositoryWorktree, shared.gpa, &shared.open_worktrees, .worktree, from, to);
        movedIn(KeptDraft, shared.gpa, &shared.drafts, .work_tree, from, to);
        // The draft went along.
        Always.at(.draft_moved_with_its_worktree, shared.draftOf(from) == null);
    }

    /// The items of the list `held` whose field `field` is `from` have it `to`.
    fn movedIn(
        comptime Item: type,
        gpa: Allocator,
        held: *Held([]const Item),
        comptime field: std.meta.FieldEnum(Item),
        from: []const u8,
        to: []const u8,
    ) void {
        const name = @tagName(field);
        var moved: std.ArrayList(Item) = .empty;
        defer moved.deinit(gpa);
        for (held.get() orelse return) |item| {
            var kept = item;
            if (eql(@field(item, name), from)) @field(kept, name) = to;
            must(moved.append(gpa, kept));
        }
        held.set(gpa, moved.items);
    }

    /// The working trees of `repository`, its own folder among them, have no draft from now on:
    /// it left the list.
    pub fn dropDraftsOf(shared: *Shared, repository: []const u8) void {
        shared.drafts.setAllBut(shared.gpa, &.{ .repository, .work_tree }, repository, null);
        Always.at(.drafts_of_a_repository_gone_with_it, shared.draftOf(repository) == null);
    }

    pub fn deinit(shared: *Shared) void {
        shared.repositories.clear();
        shared.aliases.clear();
        shared.remote_urls.clear();
        shared.open_worktrees.clear();
        shared.identity.clear();
        shared.default_branch.clear();
        shared.signing.clear();
        shared.signing_keys.clear();
        shared.programs.clear();
        shared.compare_tools.clear();
        shared.settings_held.clear();
        shared.pending.clear();
        shared.commit_templates.deinit();
        shared.groups.clear();
        shared.repository_groups.deinit();
        shared.custom_tools.deinit();
        shared.opens.clear();
        shared.issues_layouts.clear();
        shared.handoff.clear();
        shared.home.clear();
        shared.config_home.clear();
        shared.tags_to_push.clear();
        shared.pinned_branches.clear();
        shared.drafts.clear();
        shared.command_line_tool.clear();
        shared.arrival.clear();
        shared.log.deinit(shared.gpa);
    }
};

/// What `held` keeps of the repository `repository` of the list; null where it keeps nothing.
fn ofRepository(comptime Item: type, held: *const Held([]const Item), repository: []const u8) ?Item {
    for (held.get() orelse &.{}) |item| if (eql(item.repository, repository)) return item;
    return null;
}

/// The commit templates `settings` save, in `language`: the starter where they save none.
fn templatesOf(language: t.Language, settings: t.StateSettings) []const t.CommitTemplate {
    return settings.commitTemplates orelse texts.starterTemplates(language);
}

/// `groups` with `repository` at the end of the group at `place` and in no other, or in none for
/// null, allocated in `a`.
fn regrouped(
    a: Allocator,
    groups: []const t.RepositoryGroup,
    repository: []const u8,
    place: ?u32,
) []const t.RepositoryGroup {
    const list = must(a.dupe(t.RepositoryGroup, groups));
    for (list, 0..) |*group, i| {
        var kept: std.ArrayList([]const u8) = .empty;
        for (group.repositories) |path| if (!eql(path, repository)) must(kept.append(a, path));
        if (place) |p| if (p == i) must(kept.append(a, repository));
        group.repositories = kept.items;
    }
    return list;
}

/// `groups` with `from` named `to` where a group holds it, allocated in `a`.
fn renamedIn(
    a: Allocator,
    groups: []const t.RepositoryGroup,
    from: []const u8,
    to: []const u8,
) []const t.RepositoryGroup {
    const list = must(a.dupe(t.RepositoryGroup, groups));
    for (list) |*group| {
        const paths = must(a.dupe([]const u8, group.repositories));
        for (paths) |*path| if (eql(path.*, from)) {
            path.* = to;
        };
        group.repositories = paths;
    }
    return list;
}

/// A working tree a call read for a window that opens, and its status; of a clone, the step of Git
/// LFS that failed after it, which the window's notice says.
pub const Handoff = struct {
    open: t.OpenRepository,
    status: t.Status,
    lfsFailed: ?t.LfsFailure = null,
};

/// The commit form of a working tree: its message, the options of its next commit, and amend mode.
/// Each working tree has its own while the app runs, which a window that shows it shows, and none is
/// saved (docs/adr/0235-what-gitdesk-saves-on-disk.md).
pub const Draft = struct {
    summary: []const u8 = "",
    description: []const u8 = "",
    /// The fields of the message the user edited since the core last set them, so a field's error
    /// shows as it did.
    touched: core.Touched = .empty,
    options: std.EnumSet(t.CommitOption) = .empty,
    /// Amend mode: the sha of the commit it amends; null while it is off.
    amends: ?[]const u8 = null,
    /// The co-authors of the field Co-Authors, in the order added; null while the field is hidden.
    coAuthors: ?[]const t.CoAuthor = null,

    /// It holds nothing a person would miss: no message, no option on, no amend mode, and the
    /// field Co-Authors hidden.
    pub fn isEmpty(d: Draft) bool {
        return d.summary.len == 0 and d.description.len == 0 and d.options.count() == 0 and d.amends == null and
            d.coAuthors == null;
    }

    /// The two show the same form. Two empty ones do, whatever is touched of them.
    pub fn same(x: Draft, y: Draft) bool {
        if (x.isEmpty() and y.isEmpty()) return true;
        return uim.typed.eql(x, y);
    }
};

/// The draft of the working tree `work_tree`, of the repository `repository` of the list.
const KeptDraft = struct {
    work_tree: []const u8,
    repository: []const u8,
    draft: Draft,
};
