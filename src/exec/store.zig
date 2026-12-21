//! The app state that survives a restart: whether the onboarding is done,
//! the repositories GitDesk knows, their aliases, the URL of each one's default remote, the
//! worktree each has open, the windows open at the last quit and how their Issues were laid out,
//! how a diff is shown, how the history lists its commits, the app's settings, the tags made in
//! GitDesk that wait for a push and the branches pinned to the top of the sidebar. It is one JSON
//! file, `state.json`, in the folder the core is given
//! (docs/adr/0235-what-gitdesk-saves-on-disk.md,
//! docs/adr/0253-a-tag-made-in-gitdesk-waits-for-the-next-push.md,
//! docs/adr/0293-a-branch-is-pinned-to-the-top-of-the-sidebar.md).
//!
//! The file is read once and written whole after every change, to a
//! temporary file that is synced to the disk and then takes its place. A file that is missing is a
//! fresh state; one that can't be read fails the start. The store holds no lock: every effect
//! that reads or writes it takes the machine's turn `SavedState`, so one runs at a time, in the
//! order the runtime gives them.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;
const gitdesk = @import("gitdesk_machine");
const t = gitdesk.types;
const disk = @import("disk.zig");

pub const file_name = "state.json";

/// How the file is read: a field GitDesk doesn't know is skipped, so the file of another version
/// reads.
const read_options: std.json.ParseOptions = .{ .ignore_unknown_fields = true, .allocate = .alloc_always };

/// What the file holds. A field it lacks has its default, and one it has
/// that GitDesk doesn't know is skipped, so the file of another version reads.
pub const Saved = struct {
    welcomeCompleted: bool = false,
    /// The paths of the working trees, in the order they were added.
    repositories: []const []const u8 = &.{},
    /// The repositories open in windows at the last quit, the one in front last; null in a file
    /// that has none, which a quit has not written yet.
    windows: ?[]const []const u8 = null,
    /// How the Issues of those windows were laid out, of those laid out as the board, with the
    /// detail hidden or with the list in another order than the newest first; a file without them
    /// lays out every window's as the list, an entry without `detailHidden` shows the detail, and
    /// one without `order` sorts the list the newest first.
    issuesLayouts: []const t.WindowIssuesLayout = &.{},
    /// The repository that is current in a file of the GitDesk of one window, which names no
    /// windows: its window opens. GitDesk reads it and never writes it (`Store.write`).
    current: ?[]const u8 = null,
    aliases: []const t.RepositoryAlias = &.{},
    /// The URL of the default remote of each repository whose status read one, without a password,
    /// which Clone Again clones from once its folder is gone; a file without them keeps none.
    remoteUrls: []const t.RepositoryUrl = &.{},
    diff: t.DiffSettings = .{ .layout = .unified, .hideWhitespace = false },
    /// How the history lists its commits: the graph on or off, and their order.
    history: t.HistoryOptions = .{},
    /// The repositories that have another of their worktrees open in place of their own folder.
    worktrees: []const t.RepositoryWorktree = &.{},
    /// The app's settings; a file without them has the defaults, and a setting it lacks has its own
    /// (docs/adr/index.md#0119).
    settings: t.StateSettings = .{},
    /// The tags made in GitDesk that wait for the next push, of each repository that has any
    /// (docs/adr/0253-a-tag-made-in-gitdesk-waits-for-the-next-push.md).
    tagsToPush: []const t.RepositoryTags = &.{},
    /// The branches pinned to the top of the sidebar, of each repository that has any
    /// (docs/adr/0293-a-branch-is-pinned-to-the-top-of-the-sidebar.md).
    pinnedBranches: []const t.RepositoryBranches = &.{},
    /// The groups the person made of the repositories, in the order of the settings' pane, an
    /// empty one too (docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md).
    repositoryGroups: []const t.RepositoryGroup = &.{},

    pub fn knows(saved: *const Saved, repository: []const u8) bool {
        for (saved.repositories) |known| if (std.mem.eql(u8, known, repository)) return true;
        return false;
    }

    /// The repositories whose windows the start opens: those a quit saved, or the one a file that
    /// names no windows names as current.
    pub fn windowsToOpen(saved: *const Saved) []const []const u8 {
        if (saved.windows) |windows| return windows;
        if (saved.current == null) return &.{};
        return @as(*const [1][]const u8, &saved.current.?);
    }
};

pub const Error = error{
    /// The file is there and is not what GitDesk wrote.
    StateUnreadable,
} || Allocator.Error || Io.Cancelable || Io.Dir.ReadFileAllocError || Io.Dir.WriteFileError ||
    Io.File.SyncError || Io.Dir.RenameError || Io.Dir.CreateDirPathError;

/// Why the file couldn't be written, `e` being what the write failed with, in words a person reads:
/// what a failure to write the state says after the path of the file. Null for an error that is no
/// failure of the disk, such as one of memory or a cancel. Its folder is GitDesk's own, which a
/// refusal names; the other reasons are those of any file (`disk.why`).
pub fn whyNotWritten(e: anyerror) ?[]const u8 {
    return switch (e) {
        error.AccessDenied, error.PermissionDenied => "GitDesk may not write in its folder",
        error.StateUnreadable => null,
        else => disk.why(e, .write),
    };
}

pub const Store = struct {
    gpa: Allocator,
    /// The folder of the file, absolute.
    dir: []const u8,
    /// The state as JSON text, as it is in the file; null until it is read.
    text: ?[]u8 = null,

    pub fn init(gpa: Allocator, dir: []const u8) Allocator.Error!Store {
        return .{ .gpa = gpa, .dir = try gpa.dupe(u8, dir) };
    }

    pub fn deinit(store: *Store) void {
        if (store.text) |text| store.gpa.free(text);
        store.gpa.free(store.dir);
        store.* = undefined;
    }

    /// The state as it is now, allocated in `arena`. The caller has the turn `SavedState`.
    pub fn read(store: *Store, arena: Allocator, io: Io) Error!Saved {
        return store.parsed(arena, io);
    }

    /// Lets `change` alter the state and writes it. `change` is called with
    /// the state, an arena that lives until the state is written, and `args`. The caller has the
    /// turn `SavedState`.
    pub fn update(store: *Store, io: Io, comptime change: anytype, args: anytype) Error!void {
        var scratch: std.heap.ArenaAllocator = .init(store.gpa);
        defer scratch.deinit();
        const arena = scratch.allocator();
        var saved = try store.parsed(arena, io);
        try @call(.auto, change, .{ &saved, arena } ++ args);
        try store.write(arena, io, saved);
    }

    fn parsed(store: *Store, arena: Allocator, io: Io) Error!Saved {
        if (store.text == null) {
            const path = try std.fs.path.join(arena, &.{ store.dir, file_name });
            const limit: Io.Limit = .limited(64 * 1024 * 1024);
            store.text = Io.Dir.cwd().readFileAlloc(io, path, store.gpa, limit) catch |e| switch (e) {
                error.FileNotFound => try store.gpa.dupe(u8, "{}"),
                else => |other| return other,
            };
        }
        var saved = std.json.parseFromSliceLeaky(Saved, arena, store.text.?, read_options) catch |e| switch (e) {
            error.OutOfMemory => return error.OutOfMemory,
            else => {
                // The next start reads the file again.
                store.gpa.free(store.text.?);
                store.text = null;
                return error.StateUnreadable;
            },
        };
        // GitDesk writes a repository once; a file edited by hand may name one twice, which is
        // the one it names first.
        saved.repositories = try withoutDoubles(arena, saved.repositories);
        saved.repositoryGroups = try groupsOfKnown(arena, &saved);
        saved.issuesLayouts = try sortedOnce(arena, saved.issuesLayouts);
        saved.diff = shown(saved.diff);
        if (saved.settings.commitTemplates) |list| saved.settings.commitTemplates = try withStarterOfNow(arena, list);
        return saved;
    }

    /// Writes `saved`, with no current repository: the file names the windows instead.
    fn write(store: *Store, arena: Allocator, io: Io, saved: Saved) Error!void {
        var written = saved;
        written.windows = saved.windowsToOpen();
        written.current = null;
        written.diff = onDisk(saved.diff);
        const options: std.json.Stringify.Options = .{ .whitespace = .indent_2, .emit_null_optional_fields = false };
        const text = try std.json.Stringify.valueAlloc(store.gpa, written, options);
        errdefer store.gpa.free(text);
        const cwd = Io.Dir.cwd();
        try cwd.createDirPath(io, store.dir);
        const path = try std.fs.path.join(arena, &.{ store.dir, file_name });
        const temporary = try std.fs.path.join(arena, &.{ store.dir, file_name ++ ".tmp" });
        {
            // The text is on the disk before the file takes the place of the old one: a crash
            // in between leaves the old state, not an empty file that fails the next start.
            var file = try cwd.createFile(io, temporary, .{});
            defer file.close(io);
            try file.writeStreamingAll(io, text);
            try file.sync(io);
        }
        try cwd.rename(temporary, cwd, path, io);
        if (store.text) |old| store.gpa.free(old);
        store.text = text;
    }
};

/// The layouts of `layouts`, each list and board sorted by its first criterion once: GitDesk writes
/// no second that is the first's, and one a file edited by hand names is none.
fn sortedOnce(arena: Allocator, layouts: []const t.WindowIssuesLayout) Allocator.Error![]const t.WindowIssuesLayout {
    const out = try arena.dupe(t.WindowIssuesLayout, layouts);
    for (out) |*kept| for ([_]*t.IssueOrder{ &kept.order, &kept.boardOrder }) |order| {
        if (order.then) |then| if (then.criterion == order.first.criterion) {
            order.then = null;
        };
    };
    return out;
}

/// The diff settings `settings` as the file holds them: the layout Words as `unified` with
/// `words`, which a GitDesk without Words reads as the unified layout
/// (docs/adr/0289-the-diff-compares-by-words.md).
fn onDisk(settings: t.DiffSettings) t.DiffSettings {
    var written = settings;
    written.words = settings.layout == .words;
    if (written.words) written.layout = .unified;
    return written;
}

/// The diff settings `settings` of the file as the app core has them: `words` is the layout.
fn shown(settings: t.DiffSettings) t.DiffSettings {
    var read = settings;
    if (settings.words) read.layout = .words;
    read.words = false;
    return read;
}

/// The starter's text with angle brackets for its placeholders, which a saved state may hold.
const angled_starter_text =
    \\<type>(<optional scope>): <description>
    \\
    \\<Optional body: explain what changed and why.>
    \\
    \\<Optional footer(s), e.g. Refs: #123>
    \\
    \\# Type: what kind of change it is. feat adds a
    \\# feature, fix mends a bug; or build, chore, ci,
    \\# docs, perf, refactor, style, test.
    \\# Scope: the part of the project it touches, such
    \\# as (parser). Without one, remove
    \\# "(<optional scope>)" and keep the colon.
    \\# A breaking change has "!" before the colon, as in
    \\# "feat(api)!: ...", or a footer that starts with
    \\# "BREAKING CHANGE: " and says what breaks.
    \\
;

/// The English starter's text of placeholders without values, which a saved state may hold.
const valueless_starter_text =
    \\<#type#>(<#optional scope#>): <#description#>
    \\
    \\<#optional body#>
    \\
    \\<#optional footers#>
    \\
    \\# Type: what kind of change it is. feat adds a
    \\# feature, fix mends a bug; or build, chore, ci,
    \\# docs, perf, refactor, style, test.
    \\# Scope: the part of the project it touches, such
    \\# as (parser). Without one, remove it with its
    \\# parentheses and keep the colon.
    \\# Body: what changed and why. Footers: such as
    \\# "Refs: #123", one a line.
    \\# A breaking change has "!" before the colon, as in
    \\# "feat(api)!: ...", or a footer that starts with
    \\# "BREAKING CHANGE: " and says what breaks.
    \\
;

/// The German starter's text of placeholders without values, which a saved state may hold.
const valueless_german_starter_text =
    \\<#Typ#>(<#optionaler Bereich#>): <#Beschreibung#>
    \\
    \\<#optionaler Text#>
    \\
    \\<#optionale Fußzeilen#>
    \\
    \\# Typ: welche Art Änderung es ist. feat fügt ein
    \\# Feature hinzu, fix behebt einen Fehler; oder
    \\# build, chore, ci, docs, perf, refactor, style,
    \\# test.
    \\# Bereich: der Teil des Projekts, den sie betrifft,
    \\# etwa (parser). Ohne einen entferne ihn mit seinen
    \\# Klammern und behalte den Doppelpunkt.
    \\# Text: was sich geändert hat und warum. Fußzeilen:
    \\# etwa „Refs: #123“, eine pro Zeile.
    \\# Eine inkompatible Änderung hat „!“ vor dem
    \\# Doppelpunkt, wie in „feat(api)!: …“, oder eine
    \\# Fußzeile, die mit „BREAKING CHANGE: “ beginnt
    \\# und sagt, was bricht.
    \\
;

/// The starter's former texts a saved state may hold, each with the language whose starter it is
/// read as: the one with angle brackets and the valueless one as English, the valueless German one
/// as German.
const former_starters = [_]struct { []const u8, t.Language }{
    .{ angled_starter_text, .english },
    .{ valueless_starter_text, .english },
    .{ valueless_german_starter_text, .german },
};

/// The commit templates `templates`, each whose text is one of the starter's former texts,
/// unchanged, with the text of the starter of now in its language; any other as it was written, its
/// angle brackets plain text and its placeholders without values
/// (docs/adr/0307-a-placeholder-in-a-template-is-written-as-xcode-writes-one.md,
/// docs/adr/0315-a-placeholder-names-the-values-it-takes.md).
fn withStarterOfNow(arena: Allocator, templates: []const t.CommitTemplate) Allocator.Error![]const t.CommitTemplate {
    const read = try arena.dupe(t.CommitTemplate, templates);
    for (read) |*template| for (former_starters) |former| {
        if (std.mem.eql(u8, template.text, former[0])) template.text = starterText(former[1]);
    };
    return read;
}

/// The text of the starter of now in `language`.
fn starterText(language: t.Language) []const u8 {
    return switch (language) {
        inline else => |lang| gitdesk.words.plain(lang, .starter_template_text),
    };
}

/// The groups of `saved`, each with the repositories of it the state knows and no group before it
/// names: a file edited by hand may name a repository twice, or one it doesn't list.
fn groupsOfKnown(arena: Allocator, saved: *const Saved) Allocator.Error![]const t.RepositoryGroup {
    var seen: std.StringHashMapUnmanaged(void) = .empty;
    const groups = try arena.alloc(t.RepositoryGroup, saved.repositoryGroups.len);
    for (groups, saved.repositoryGroups) |*out, group| {
        var kept: std.ArrayList([]const u8) = .empty;
        for (group.repositories) |path| {
            if (!saved.knows(path) or (try seen.getOrPut(arena, path)).found_existing) continue;
            try kept.append(arena, path);
        }
        out.* = .{ .name = group.name, .repositories = kept.items };
    }
    return groups;
}

/// `paths` in their order, each where it is named first.
fn withoutDoubles(arena: Allocator, paths: []const []const u8) Allocator.Error![]const []const u8 {
    var seen: std.StringHashMapUnmanaged(void) = .empty;
    var out: std.ArrayList([]const u8) = .empty;
    for (paths) |path| if (!(try seen.getOrPut(arena, path)).found_existing) try out.append(arena, path);
    return out.items;
}

// ---- the changes to the state ----

/// `opened.repository` is one GitDesk knows, with `opened.worktree` open in it, or its own folder,
/// and with `opened.url` as the URL of its default remote, or none.
pub fn open(saved: *Saved, arena: Allocator, opened: t.OpenRepository) Allocator.Error!void {
    const repository = opened.repository;
    if (!saved.knows(repository)) {
        saved.repositories = try std.mem.concat(arena, []const u8, &.{ saved.repositories, &.{repository} });
    }
    var worktrees = try withoutRepository(t.RepositoryWorktree, arena, saved.worktrees, repository);
    if (opened.worktree) |worktree| try worktrees.append(arena, .{ .repository = repository, .worktree = worktree });
    saved.worktrees = worktrees.items;
    try keepUrl(saved, arena, repository, opened.url);
}

/// `repository` has `url` as the URL of its default remote, or none of it is held for null.
fn keepUrl(saved: *Saved, arena: Allocator, repository: []const u8, url: ?[]const u8) Allocator.Error!void {
    var urls = try withoutRepository(t.RepositoryUrl, arena, saved.remoteUrls, repository);
    if (url) |kept| try urls.append(arena, .{ .repository = repository, .url = kept });
    saved.remoteUrls = urls.items;
}

/// The entries of `held` in their order, but those of `repository`: `T` is a repository's path, or
/// an entry with the path of its `repository`.
fn withoutRepository(
    comptime T: type,
    arena: Allocator,
    held: []const T,
    repository: []const u8,
) Allocator.Error!std.ArrayList(T) {
    var rest: std.ArrayList(T) = .empty;
    for (held) |entry| {
        const path = if (T == []const u8) entry else entry.repository;
        if (!std.mem.eql(u8, path, repository)) try rest.append(arena, entry);
    }
    return rest;
}

/// The entries of `held` with those of `from` of `to`: `T` is a repository's path, or an entry
/// with the path of its `repository`.
fn renamed(
    comptime T: type,
    arena: Allocator,
    held: []const T,
    from: []const u8,
    to: []const u8,
) Allocator.Error![]const T {
    const out = try arena.dupe(T, held);
    for (out) |*entry| {
        const path = if (T == []const u8) entry else &entry.repository;
        if (std.mem.eql(u8, path.*, from)) path.* = to;
    }
    return out;
}

/// `move.repository`, whose folder is gone, is at `move.to` from now on, with `move.url` as the
/// URL of its default remote: at its place in the list, with its alias, its group, its branches
/// pinned and its tags that wait for a push. The worktree it had open is of the folder it left:
/// none is open. A file that names `move.to` already keeps that one, and forgets `move.repository`.
pub fn relocate(saved: *Saved, arena: Allocator, move: t.RepositoryMove) Allocator.Error!void {
    const from = move.repository;
    const to = move.to;
    if (std.mem.eql(u8, from, to)) {
        // It stays where it is.
    } else if (saved.knows(to)) {
        try forget(saved, arena, .{ .repository = from });
    } else {
        saved.worktrees = (try withoutRepository(t.RepositoryWorktree, arena, saved.worktrees, from)).items;
        saved.repositories = try renamed([]const u8, arena, saved.repositories, from, to);
        saved.aliases = try renamed(t.RepositoryAlias, arena, saved.aliases, from, to);
        saved.tagsToPush = try renamed(t.RepositoryTags, arena, saved.tagsToPush, from, to);
        saved.pinnedBranches = try renamed(t.RepositoryBranches, arena, saved.pinnedBranches, from, to);
        const groups = try arena.dupe(t.RepositoryGroup, saved.repositoryGroups);
        for (groups) |*group| group.repositories = try renamed([]const u8, arena, group.repositories, from, to);
        saved.repositoryGroups = groups;
        try keepUrl(saved, arena, from, null);
    }
    try keepUrl(saved, arena, to, move.url);
}

/// GitDesk forgets `forgotten.repository`.
pub fn forget(saved: *Saved, arena: Allocator, forgotten: t.ForgetRepository) Allocator.Error!void {
    const repository = forgotten.repository;
    saved.repositories = (try withoutRepository([]const u8, arena, saved.repositories, repository)).items;
    saved.aliases = (try withoutRepository(t.RepositoryAlias, arena, saved.aliases, repository)).items;
    saved.worktrees = (try withoutRepository(t.RepositoryWorktree, arena, saved.worktrees, repository)).items;
    saved.tagsToPush = (try withoutRepository(t.RepositoryTags, arena, saved.tagsToPush, repository)).items;
    saved.pinnedBranches = (try withoutRepository(t.RepositoryBranches, arena, saved.pinnedBranches, repository)).items;
    try keepUrl(saved, arena, repository, null);
    // It leaves its group, which stays.
    const groups = try arena.dupe(t.RepositoryGroup, saved.repositoryGroups);
    for (groups) |*group| {
        group.repositories = (try withoutRepository([]const u8, arena, group.repositories, repository)).items;
    }
    saved.repositoryGroups = groups;
}

/// The groups of the repositories are `saved_groups.groups` from now on
/// (docs/adr/0296-repositories-are-kept-in-groups-the-person-names.md).
pub fn saveRepositoryGroups(saved: *Saved, _: Allocator, saved_groups: t.RepositoryGroups) Allocator.Error!void {
    saved.repositoryGroups = saved_groups.groups;
}

/// The branches of `pinned.repository` pinned to the top of the sidebar are `pinned.branches`:
/// none of it is held where they are none.
pub fn savePinnedBranches(saved: *Saved, arena: Allocator, pinned: t.RepositoryBranches) Allocator.Error!void {
    var rest = try withoutRepository(t.RepositoryBranches, arena, saved.pinnedBranches, pinned.repository);
    if (pinned.branches.len != 0) try rest.append(arena, pinned);
    saved.pinnedBranches = rest.items;
}

/// The tags of `waiting.repository` that wait for its next push are `waiting.tags`: none of it is
/// held where they are none.
pub fn saveTagsToPush(saved: *Saved, arena: Allocator, waiting: t.RepositoryTags) Allocator.Error!void {
    var rest = try withoutRepository(t.RepositoryTags, arena, saved.tagsToPush, waiting.repository);
    if (waiting.tags.len != 0) try rest.append(arena, waiting);
    saved.tagsToPush = rest.items;
}

/// The windows open now are those of `open_now.windows`, their Issues laid out as
/// `open_now.issuesLayouts` say: what a quit saves.
pub fn saveWindows(saved: *Saved, _: Allocator, open_now: t.OpenWindows) Allocator.Error!void {
    saved.windows = open_now.windows;
    saved.issuesLayouts = open_now.issuesLayouts;
    saved.current = null;
}

/// `named.repository` is shown as `named.alias`, or by the last part of its path where that is
/// null: the state holds no alias of it.
pub fn rename(saved: *Saved, arena: Allocator, named: t.RepositoryRename) Allocator.Error!void {
    var aliases = try withoutRepository(t.RepositoryAlias, arena, saved.aliases, named.repository);
    if (named.alias) |alias| try aliases.append(arena, .{ .repository = named.repository, .alias = alias });
    saved.aliases = aliases.items;
}

pub fn welcomed(saved: *Saved, _: Allocator) Allocator.Error!void {
    saved.welcomeCompleted = true;
}

pub fn showDiffs(saved: *Saved, _: Allocator, settings: t.DiffSettings) Allocator.Error!void {
    saved.diff = settings;
}

/// The history lists its commits with the graph on or off, in the order `options` name.
pub fn listHistory(saved: *Saved, _: Allocator, options: t.HistoryOptions) Allocator.Error!void {
    saved.history = options;
}

/// The app's settings are `settings` from now on.
pub fn saveSettings(saved: *Saved, _: Allocator, settings: t.StateSettings) Allocator.Error!void {
    saved.settings = settings;
}

/// The confirmation of `off.prompt` is not shown.
pub fn promptOff(saved: *Saved, _: Allocator, off: t.PromptOff) Allocator.Error!void {
    switch (off.prompt) {
        inline else => |prompt| @field(saved.settings.prompts, @tagName(prompt)) = false,
    }
}

// ---- tests ----

const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

test "the state keeps a repository's URL as it opens, and a repository relocated with what it had" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const arena = scratch.allocator();
    // A file of a GitDesk that kept no URL reads, with none.
    const older = try std.json.parseFromSliceLeaky(Saved, arena,
        \\{"welcomeCompleted":true,"repositories":["/r/one"]}
    , read_options);
    try expectEqual(0, older.remoteUrls.len);
    var saved = older;
    try open(&saved, arena, .{ .repository = "/r/one", .url = "https://example.com/one.git" });
    try open(&saved, arena, .{ .repository = "/r/two" });
    try open(&saved, arena, .{ .repository = "/r/one", .url = "https://example.com/moved.git" });
    try expectEqual(1, saved.remoteUrls.len);
    try expectEqualStrings("https://example.com/moved.git", saved.remoteUrls[0].url);
    // Written, it reads back; one GitDesk that doesn't know it skips it.
    const written = try std.json.Stringify.valueAlloc(arena, saved, .{});
    const back = try std.json.parseFromSliceLeaky(Saved, arena, written, read_options);
    try expectEqualStrings("/r/one", back.remoteUrls[0].repository);
    const Older = struct { repositories: []const []const u8 = &.{} };
    _ = try std.json.parseFromSliceLeaky(Older, arena, written, read_options);

    // Relocated, it keeps its place, its alias, its group, its pins and its tags, and its worktree
    // is of the folder it left.
    try rename(&saved, arena, .{ .repository = "/r/one", .alias = "first" });
    const url = "https://example.com/one.git";
    try open(&saved, arena, .{ .repository = "/r/one", .worktree = "/r/one-fix", .url = url });
    try saveTagsToPush(&saved, arena, .{ .repository = "/r/one", .tags = &.{"v1"} });
    try savePinnedBranches(&saved, arena, .{ .repository = "/r/one", .branches = &.{"main"} });
    saved.repositoryGroups = &.{.{ .name = "Work", .repositories = &.{"/r/one"} }};
    try relocate(&saved, arena, .{ .repository = "/r/one", .to = "/m/one", .url = "https://example.com/one.git" });
    try expectEqualStrings("/m/one", saved.repositories[0]);
    try expectEqual(2, saved.repositories.len);
    try expectEqualStrings("/m/one", saved.aliases[0].repository);
    try expectEqualStrings("/m/one", saved.repositoryGroups[0].repositories[0]);
    try expectEqualStrings("/m/one", saved.pinnedBranches[0].repository);
    try expectEqualStrings("/m/one", saved.tagsToPush[0].repository);
    try expectEqual(0, saved.worktrees.len);
    try expectEqual(1, saved.remoteUrls.len);
    try expectEqualStrings("/m/one", saved.remoteUrls[0].repository);
    // Forgotten, it keeps no URL.
    try forget(&saved, arena, .{ .repository = "/m/one" });
    try expectEqual(0, saved.remoteUrls.len);
}

test "a repository relocated to a folder the state knows already leaves one entry of it in each list" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const arena = scratch.allocator();
    var saved: Saved = .{};
    for ([_][]const u8{ "/r/one", "/m/one" }) |repository| {
        try open(&saved, arena, .{ .repository = repository, .url = "https://example.com/one.git" });
        try rename(&saved, arena, .{ .repository = repository, .alias = repository });
        try saveTagsToPush(&saved, arena, .{ .repository = repository, .tags = &.{"v1"} });
        try savePinnedBranches(&saved, arena, .{ .repository = repository, .branches = &.{"main"} });
    }
    saved.repositoryGroups = &.{.{ .name = "Work", .repositories = &.{ "/r/one", "/m/one" } }};
    try relocate(&saved, arena, .{ .repository = "/r/one", .to = "/m/one", .url = "https://example.com/moved.git" });
    // The one it knows keeps what it had, and the one whose folder is gone leaves.
    try expectEqual(1, saved.repositories.len);
    try expectEqualStrings("/m/one", saved.repositories[0]);
    try expectEqual(1, saved.aliases.len);
    try expectEqualStrings("/m/one", saved.aliases[0].alias);
    try expectEqual(1, saved.tagsToPush.len);
    try expectEqualStrings("/m/one", saved.tagsToPush[0].repository);
    try expectEqual(1, saved.pinnedBranches.len);
    try expectEqualStrings("/m/one", saved.pinnedBranches[0].repository);
    try expectEqual(1, saved.repositoryGroups[0].repositories.len);
    try expectEqualStrings("/m/one", saved.repositoryGroups[0].repositories[0]);
    try expectEqual(1, saved.remoteUrls.len);
    try expectEqualStrings("https://example.com/moved.git", saved.remoteUrls[0].url);
}

test "the changes to the state keep the list of repositories and their aliases" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const arena = scratch.allocator();
    var saved: Saved = .{};
    try open(&saved, arena, .{ .repository = "/r/one" });
    try open(&saved, arena, .{ .repository = "/r/two", .worktree = "/r/two-review" });
    try open(&saved, arena, .{ .repository = "/r/one", .worktree = "/r/one-fix" });
    try expectEqual(2, saved.repositories.len);
    try expectEqual(null, saved.current);
    // Each repository keeps the worktree it has open, and its own folder takes its place.
    try expectEqual(2, saved.worktrees.len);
    try open(&saved, arena, .{ .repository = "/r/one" });
    try expectEqual(1, saved.worktrees.len);
    try expectEqualStrings("/r/two-review", saved.worktrees[0].worktree);

    try rename(&saved, arena, .{ .repository = "/r/two", .alias = "second" });
    try rename(&saved, arena, .{ .repository = "/r/two", .alias = "other" });
    try expectEqual(1, saved.aliases.len);
    try expectEqualStrings("other", saved.aliases[0].alias);
    // Without an alias, the state holds none of it.
    try rename(&saved, arena, .{ .repository = "/r/two" });
    try expectEqual(0, saved.aliases.len);
    try rename(&saved, arena, .{ .repository = "/r/two", .alias = "third" });

    try forget(&saved, arena, .{ .repository = "/r/two" });
    try expectEqual(1, saved.repositories.len);
    try expectEqual(0, saved.aliases.len);
    try expectEqual(0, saved.worktrees.len);
    // Another repository forgotten leaves the worktree one keeps open.
    try open(&saved, arena, .{ .repository = "/r/one", .worktree = "/r/one-fix" });
    try open(&saved, arena, .{ .repository = "/r/two" });
    try forget(&saved, arena, .{ .repository = "/r/two" });
    try expectEqualStrings("/r/one-fix", saved.worktrees[0].worktree);
    try forget(&saved, arena, .{ .repository = "/r/one" });
    try expect(!saved.knows("/r/one"));
}

test "the tags that wait for a push are kept per repository, and go with it" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const arena = scratch.allocator();
    var saved: Saved = .{};
    try open(&saved, arena, .{ .repository = "/r/one" });
    try open(&saved, arena, .{ .repository = "/r/two" });
    try saveTagsToPush(&saved, arena, .{ .repository = "/r/one", .tags = &.{"v1"} });
    try saveTagsToPush(&saved, arena, .{ .repository = "/r/two", .tags = &.{"v2"} });
    try saveTagsToPush(&saved, arena, .{ .repository = "/r/one", .tags = &.{ "v1", "v1.1" } });
    try expectEqual(2, saved.tagsToPush.len);
    try expectEqualStrings("v1.1", saved.tagsToPush[1].tags[1]);
    // Written and read back; a file without them has none.
    const options: std.json.ParseOptions = .{ .ignore_unknown_fields = true, .allocate = .alloc_always };
    const written = try std.json.Stringify.valueAlloc(arena, saved, .{});
    const back = try std.json.parseFromSliceLeaky(Saved, arena, written, options);
    try expectEqualStrings("/r/one", back.tagsToPush[1].repository);
    try expectEqual(0, (try std.json.parseFromSliceLeaky(Saved, arena, "{}", options)).tagsToPush.len);
    // None left of a repository pushed, and none of one forgotten.
    try saveTagsToPush(&saved, arena, .{ .repository = "/r/one" });
    try expectEqual(1, saved.tagsToPush.len);
    try forget(&saved, arena, .{ .repository = "/r/two" });
    try expectEqual(0, saved.tagsToPush.len);
}

test "the branches pinned are kept per repository, and go with it" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const arena = scratch.allocator();
    var saved: Saved = .{};
    try open(&saved, arena, .{ .repository = "/r/one" });
    try open(&saved, arena, .{ .repository = "/r/two" });
    try savePinnedBranches(&saved, arena, .{ .repository = "/r/one", .branches = &.{"main"} });
    try savePinnedBranches(&saved, arena, .{ .repository = "/r/two", .branches = &.{"release/2026-12"} });
    try savePinnedBranches(&saved, arena, .{ .repository = "/r/one", .branches = &.{ "main", "team/review" } });
    try expectEqual(2, saved.pinnedBranches.len);
    try expectEqualStrings("team/review", saved.pinnedBranches[1].branches[1]);
    // Written and read back under `pinnedBranches`; a file without them has none.
    const options: std.json.ParseOptions = .{ .ignore_unknown_fields = true, .allocate = .alloc_always };
    const written = try std.json.Stringify.valueAlloc(arena, saved, .{});
    try expect(std.mem.find(u8, written, "\"pinnedBranches\":[") != null);
    const back = try std.json.parseFromSliceLeaky(Saved, arena, written, options);
    try expectEqualStrings("/r/one", back.pinnedBranches[1].repository);
    try expectEqual(0, (try std.json.parseFromSliceLeaky(Saved, arena, "{}", options)).pinnedBranches.len);
    // None left of a repository whose last pin went, and none of one forgotten.
    try savePinnedBranches(&saved, arena, .{ .repository = "/r/one" });
    try expectEqual(1, saved.pinnedBranches.len);
    try forget(&saved, arena, .{ .repository = "/r/two" });
    try expectEqual(0, saved.pinnedBranches.len);
}

test "a quit saves the windows open, and a file of one window opens the window of its current one" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const arena = scratch.allocator();
    const options: std.json.ParseOptions = .{ .ignore_unknown_fields = true, .allocate = .alloc_always };
    const older = try std.json.parseFromSliceLeaky(Saved, arena, "{\"current\":\"/r/one\"}", options);
    try expectEqualStrings("/r/one", older.windowsToOpen()[0]);
    const fresh = try std.json.parseFromSliceLeaky(Saved, arena, "{}", options);
    try expectEqual(0, fresh.windowsToOpen().len);
    var saved = older;
    try saveWindows(&saved, arena, .{ .windows = &.{ "/r/two", "/r/one" } });
    try expectEqual(2, saved.windowsToOpen().len);
    try expectEqualStrings("/r/one", saved.windowsToOpen()[1]);
    // None open at the quit: none opens again, whatever the file named as current.
    try saveWindows(&saved, arena, .{ .windows = &.{} });
    try expectEqual(0, saved.windowsToOpen().len);
}

test "a quit saves how the Issues of its windows are laid out, and a file without it shows the list" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const arena = scratch.allocator();
    const options: std.json.ParseOptions = .{ .ignore_unknown_fields = true, .allocate = .alloc_always };
    var saved = try std.json.parseFromSliceLeaky(Saved, arena, "{\"windows\":[\"/r/one\"]}", options);
    try expectEqual(0, saved.issuesLayouts.len);
    try saveWindows(&saved, arena, .{
        .windows = &.{ "/r/two", "/r/one" },
        .issuesLayouts = &.{.{ .repository = "/r/one", .layout = .board }},
    });
    // Written and read back under `issuesLayouts`, the layout by its name.
    const written = try std.json.Stringify.valueAlloc(arena, saved, .{});
    const kept = "\"issuesLayouts\":[{\"repository\":\"/r/one\",\"layout\":\"board\",\"detailHidden\":false,";
    try expect(std.mem.find(u8, written, kept) != null);
    const back = try std.json.parseFromSliceLeaky(Saved, arena, written, options);
    try expectEqual(1, back.issuesLayouts.len);
    try expectEqualStrings("/r/one", back.issuesLayouts[0].repository);
    try expectEqual(t.IssuesLayout.board, back.issuesLayouts[0].layout);
    try expect(!back.issuesLayouts[0].detailHidden);
    // The next quit says how the windows open then are laid out.
    try saveWindows(&saved, arena, .{ .windows = &.{"/r/one"} });
    try expectEqual(0, saved.issuesLayouts.len);
}

test "a quit saves the detail beside the board hidden, and a file without it shows the detail" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const arena = scratch.allocator();
    var saved: Saved = .{};
    try saveWindows(&saved, arena, .{
        .windows = &.{"/r/one"},
        .issuesLayouts = &.{.{ .repository = "/r/one", .layout = .board, .detailHidden = true }},
    });
    const written = try std.json.Stringify.valueAlloc(arena, saved, .{});
    const kept = "\"issuesLayouts\":[{\"repository\":\"/r/one\",\"layout\":\"board\",\"detailHidden\":true,";
    try expect(std.mem.find(u8, written, kept) != null);
    const back = try std.json.parseFromSliceLeaky(Saved, arena, written, read_options);
    try expect(back.issuesLayouts[0].detailHidden);
    // A file of a GitDesk that saved no such field: the entry reads, and shows the detail.
    const older = "{\"windows\":[\"/r/one\"],\"issuesLayouts\":[{\"repository\":\"/r/one\",\"layout\":\"board\"}]}";
    const read = try std.json.parseFromSliceLeaky(Saved, arena, older, read_options);
    try expectEqual(1, read.issuesLayouts.len);
    try expectEqual(t.IssuesLayout.board, read.issuesLayouts[0].layout);
    try expect(!read.issuesLayouts[0].detailHidden);
}

test "a quit saves the order of the list of issues, and a file without it sorts the newest first" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const arena = scratch.allocator();
    const order: t.IssueOrder = .{
        .first = .{ .criterion = .priority },
        .then = .{ .criterion = .updated, .reversed = true },
    };
    var saved: Saved = .{};
    try saveWindows(&saved, arena, .{
        .windows = &.{"/r/one"},
        .issuesLayouts = &.{.{ .repository = "/r/one", .layout = .list, .order = order }},
    });
    // Written and read back under `order`, each criterion by its name.
    const options: std.json.Stringify.Options = .{ .emit_null_optional_fields = false };
    const written = try std.json.Stringify.valueAlloc(arena, saved, options);
    const kept = "\"order\":{\"first\":{\"criterion\":\"priority\",\"reversed\":false}," ++
        "\"then\":{\"criterion\":\"updated\",\"reversed\":true}}";
    try expect(std.mem.find(u8, written, kept) != null);
    const back = try std.json.parseFromSliceLeaky(Saved, arena, written, read_options);
    try expectEqual(order, back.issuesLayouts[0].order);
    // A file of a GitDesk that saved no order: the newest first.
    const older = "{\"windows\":[\"/r/one\"],\"issuesLayouts\":[{\"repository\":\"/r/one\",\"layout\":\"board\"}]}";
    const read = try std.json.parseFromSliceLeaky(Saved, arena, older, read_options);
    try expectEqual(t.IssueOrder{}, read.issuesLayouts[0].order);
    // The board's too, and one that saved none sorts the board by Manual.
    const board: t.IssueOrder = .{ .first = .{ .criterion = .priority }, .then = .{ .criterion = .rank } };
    try saveWindows(&saved, arena, .{
        .windows = &.{"/r/one"},
        .issuesLayouts = &.{.{ .repository = "/r/one", .layout = .board, .boardOrder = board }},
    });
    const with_board = try std.json.Stringify.valueAlloc(arena, saved, options);
    const back_board = try std.json.parseFromSliceLeaky(Saved, arena, with_board, read_options);
    try expectEqual(board, back_board.issuesLayouts[0].boardOrder);
    try expectEqual(t.IssueOrder.manual, read.issuesLayouts[0].boardOrder);
    // One edited by hand whose second criterion is its first's sorts by the first alone.
    const twice: t.IssueOrder = .{ .first = .{ .criterion = .state }, .then = .{ .criterion = .state } };
    const once = try sortedOnce(arena, &.{
        .{ .repository = "/r/one", .layout = .list, .order = twice, .boardOrder = twice },
    });
    try expectEqual(t.IssueOrder{ .first = .{ .criterion = .state } }, once[0].order);
    try expectEqual(t.IssueOrder{ .first = .{ .criterion = .state } }, once[0].boardOrder);
}

test "a file without settings has the defaults, and one with some has the rest by default" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const arena = scratch.allocator();
    const options: std.json.ParseOptions = .{ .ignore_unknown_fields = true, .allocate = .alloc_always };
    const older = try std.json.parseFromSliceLeaky(Saved, arena, "{\"welcomeCompleted\":true}", options);
    try expectEqual(t.StateSettings{}, older.settings);
    try expect(older.settings.prompts.forcePushing);
    try expectEqual(.ask, older.settings.branchSwitchBehavior);
    const some = try std.json.parseFromSliceLeaky(Saved, arena,
        \\{"settings":{"prompts":{"undoCommit":false,"gone":true},"branchSwitchBehavior":"stash"}}
    , options);
    try expect(!some.settings.prompts.undoCommit and some.settings.prompts.discardingStash);
    try expectEqual(.stash, some.settings.branchSwitchBehavior);
    // A field GitDesk doesn't keep, such as one of notifications, is skipped as the store reads the
    // file, and the rest read (docs/adr/0257-gitdesk-asks-for-no-permission-to-notify.md).
    const notified = try std.json.parseFromSliceLeaky(Saved, arena,
        \\{"welcomeCompleted":true,"notifications":{"enabled":true},
        \\"settings":{"notifications":true,"branchSwitchBehavior":"bring"}}
    , read_options);
    try expect(notified.welcomeCompleted);
    try expectEqual(.bring, notified.settings.branchSwitchBehavior);
    // So is a prompt GitDesk has no confirmation of, such as discarding changes permanently.
    const permanently = try std.json.parseFromSliceLeaky(Saved, arena,
        \\{"settings":{"prompts":{"discardingChangesPermanently":false,"undoCommit":false}}}
    , read_options);
    try expect(!permanently.settings.prompts.undoCommit and permanently.settings.prompts.discardingChanges);
    // Without the editor and the terminal, each is the default
    // (docs/adr/index.md#0207).
    try expectEqual(null, some.settings.editor);
    try expectEqual(null, some.settings.terminal);

    // The editor and the terminal written, read back, and skipped by a GitDesk that doesn't know them.
    const chosen: Saved = .{ .settings = .{ .editor = .{ .id = "dev.zed.Zed", .name = "Zed" } } };
    const written = try std.json.Stringify.valueAlloc(arena, chosen, .{});
    const back = try std.json.parseFromSliceLeaky(Saved, arena, written, options);
    try expectEqualStrings("Zed", back.settings.editor.?.name);
    try expectEqual(null, back.settings.terminal);
    const Older = struct {
        settings: struct { prompts: t.StatePrompts = .{}, branchSwitchBehavior: t.BranchSwitchBehavior = .ask } = .{},
    };
    const older_reads = try std.json.parseFromSliceLeaky(Older, arena, written, options);
    try expectEqual(.ask, older_reads.settings.branchSwitchBehavior);

    // The pane the settings showed last: a file without it opens at the first, it is written and
    // read back, an older GitDesk skips it, and one this GitDesk doesn't know reads as the first,
    // so a file of a newer GitDesk still starts
    // (docs/adr/0260-the-settings-apply-a-change-at-once-in-a-pane-per-region.md).
    try expectEqual(.integrations, older.settings.pane);
    const paned = try std.json.Stringify.valueAlloc(arena, Saved{ .settings = .{ .pane = .prompts } }, .{});
    try expectEqual(.prompts, (try std.json.parseFromSliceLeaky(Saved, arena, paned, read_options)).settings.pane);
    _ = try std.json.parseFromSliceLeaky(Older, arena, paned, options);
    const newer = try std.json.parseFromSliceLeaky(Saved, arena,
        \\{"welcomeCompleted":true,"settings":{"pane":"accounts","branchSwitchBehavior":"stash"}}
    , read_options);
    try expectEqual(.integrations, newer.settings.pane);
    try expectEqual(.stash, newer.settings.branchSwitchBehavior);
    const value = try std.json.parseFromSliceLeaky(std.json.Value, arena, "\"accounts\"", .{});
    try expectEqual(.integrations, try std.json.parseFromValueLeaky(t.SettingsPane, arena, value, .{}));

    // The pane Appearance: a file without its fields has the diff's tab size of 4 and relative
    // dates; the tab size is written as its number of columns and read back, and a number no size
    // has reads as the default (docs/decisions.md).
    try expectEqual(.four, older.settings.tabSize);
    try expect(!older.settings.absoluteDates);
    const appearance: Saved = .{ .settings = .{ .tabSize = .eight, .absoluteDates = true } };
    const appeared = try std.json.Stringify.valueAlloc(arena, appearance, .{});
    try expect(std.mem.find(u8, appeared, "\"tabSize\":8") != null);
    const looks = (try std.json.parseFromSliceLeaky(Saved, arena, appeared, read_options)).settings;
    try expectEqual(.eight, looks.tabSize);
    try expect(looks.absoluteDates);
    _ = try std.json.parseFromSliceLeaky(Older, arena, appeared, options);
    const odd = try std.json.parseFromSliceLeaky(Saved, arena, "{\"settings\":{\"tabSize\":7}}", read_options);
    try expectEqual(.four, odd.settings.tabSize);
    const twelve = try std.json.parseFromSliceLeaky(std.json.Value, arena, "12", .{});
    try expectEqual(.twelve, try std.json.parseFromValueLeaky(t.TabSize, arena, twelve, .{}));

    // GitDesk's commit templates: a file without the list has none, which the app core gives the
    // starter, a list saved empty stays empty, they are written and read back in their order, and
    // an older GitDesk skips them (docs/adr/0292-gitdesk-keeps-commit-templates-of-its-own.md).
    try expectEqual(null, older.settings.commitTemplates);
    const emptied = try std.json.Stringify.valueAlloc(arena, Saved{ .settings = .{ .commitTemplates = &.{} } }, .{});
    const none = (try std.json.parseFromSliceLeaky(Saved, arena, emptied, read_options)).settings;
    try expectEqual(0, none.commitTemplates.?.len);
    const templates: []const t.CommitTemplate = &.{
        .{ .name = "Fix", .text = "fix: \n\n# What broke\n" },
        .{ .name = "Docs", .text = "docs: " },
    };
    const with_templates: Saved = .{ .settings = .{ .commitTemplates = templates } };
    const templated = try std.json.Stringify.valueAlloc(arena, with_templates, .{});
    const read_back = (try std.json.parseFromSliceLeaky(Saved, arena, templated, read_options)).settings;
    const listed = read_back.commitTemplates.?;
    try expectEqual(2, listed.len);
    try expectEqualStrings("Fix", listed[0].name);
    try expectEqualStrings("fix: \n\n# What broke\n", listed[0].text);
    try expectEqualStrings("Docs", listed[1].name);
    _ = try std.json.parseFromSliceLeaky(Older, arena, templated, options);

    // Whether the sidebar lists the Issues, the milestones, the Reflog and the Refs: a file without
    // them, an older GitDesk's, shows them but the Refs; shown or hidden against that, they are
    // written and read back, and an older GitDesk skips them (docs/decisions.md).
    const first: t.StateSettings = .{};
    for (std.enums.values(t.SidebarSection)) |section| {
        const at_first = section != .refs;
        try expectEqual(at_first, first.shows(section));
        try expectEqual(at_first, older.settings.shows(section));
        try expectEqual(at_first, some.settings.shows(section));
        var settings: t.StateSettings = .{};
        settings.setShows(section, !at_first);
        const toggled = try std.json.Stringify.valueAlloc(arena, Saved{ .settings = settings }, .{});
        const parsed = (try std.json.parseFromSliceLeaky(Saved, arena, toggled, read_options)).settings;
        for (std.enums.values(t.SidebarSection)) |other|
            try expectEqual(first.shows(other) != (other == section), parsed.shows(other));
        _ = try std.json.parseFromSliceLeaky(Older, arena, toggled, options);
    }

    // The tools the person added: a file without the list has none, they are written and read back
    // in their order, a command not written is none, and an older GitDesk skips them
    // (docs/adr/0297-a-person-adds-a-diff-or-merge-tool-of-their-own.md).
    try expectEqual(0, older.settings.customTools.len);
    const tools: []const t.CustomTool = &.{
        .{ .id = "custom-1", .name = "Beyond Compare", .diff = "bcomp \"$LOCAL\" \"$REMOTE\"" },
        .{ .id = "custom-2", .name = "P4Merge", .merge = "p4merge \"$BASE\"", .trustsExitCode = true },
    };
    const tooled = try std.json.Stringify.valueAlloc(arena, Saved{ .settings = .{ .customTools = tools } }, .{});
    const tools_back = (try std.json.parseFromSliceLeaky(Saved, arena, tooled, read_options)).settings.customTools;
    try expectEqual(2, tools_back.len);
    try expectEqualStrings("custom-1", tools_back[0].id);
    try expectEqualStrings("bcomp \"$LOCAL\" \"$REMOTE\"", tools_back[0].diff.?);
    try expectEqual(null, tools_back[0].merge);
    try expect(!tools_back[0].trustsExitCode);
    try expectEqualStrings("P4Merge", tools_back[1].name);
    try expect(tools_back[1].trustsExitCode);
    const sparse = try std.json.parseFromSliceLeaky(Saved, arena,
        \\{"settings":{"customTools":[{"id":"custom-1","name":"Mine"}]}}
    , read_options);
    try expectEqual(null, sparse.settings.customTools[0].diff);
    _ = try std.json.parseFromSliceLeaky(Older, arena, tooled, options);

    var saved: Saved = .{};
    try promptOff(&saved, arena, .{ .prompt = .removingWorktrees });
    try expect(!saved.settings.prompts.removingWorktrees and saved.settings.prompts.undoCommit);
    try saveSettings(&saved, arena, .{ .branchSwitchBehavior = .bring });
    try expect(saved.settings.prompts.removingWorktrees);
}

test "the layout Words is saved as the unified layout with a field of its own, and read back" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const arena = scratch.allocator();
    const words: t.DiffSettings = .{ .layout = .words, .hideWhitespace = true };
    const written = try std.json.Stringify.valueAlloc(arena, Saved{ .diff = onDisk(words) }, .{});
    try expect(std.mem.find(u8, written, "\"layout\":\"unified\"") != null);
    try expect(std.mem.find(u8, written, "\"words\":true") != null);
    // This GitDesk reads it back as Words.
    const back = shown((try std.json.parseFromSliceLeaky(Saved, arena, written, read_options)).diff);
    try expectEqual(t.DiffSettings{ .layout = .words, .hideWhitespace = true }, back);
    // A GitDesk without Words reads the unified layout, and skips the field.
    const Older = struct {
        diff: struct { layout: enum { unified, split }, hideWhitespace: bool },
    };
    const older = try std.json.parseFromSliceLeaky(Older, arena, written, read_options);
    try expectEqual(.unified, older.diff.layout);
    try expect(older.diff.hideWhitespace);
    // A file without the field, as such a GitDesk writes it, reads as it says, and is written so.
    const before = try std.json.parseFromSliceLeaky(Saved, arena,
        \\{"diff":{"layout":"split","hideWhitespace":false}}
    , read_options);
    const split = shown(before.diff);
    try expectEqual(t.DiffSettings{ .layout = .split, .hideWhitespace = false }, split);
    try expectEqual(split, onDisk(split));
}

test "a saved template with a former text of the starter, unchanged, is read as the starter of now" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const arena = scratch.allocator();
    const templates: []const t.CommitTemplate = &.{
        .{ .name = "Conventional", .text = angled_starter_text },
        .{ .name = "Edited", .text = angled_starter_text ++ "# Mine\n" },
        .{ .name = "Fix", .text = "fix(<scope>): \n" },
        .{ .name = "Valueless", .text = valueless_starter_text },
        .{ .name = "Ohne Werte", .text = valueless_german_starter_text },
        .{ .name = "Typed", .text = "<#type#>: <#description#>\n" },
    };
    const saved: Saved = .{ .settings = .{ .commitTemplates = templates } };
    const written = try std.json.Stringify.valueAlloc(arena, saved, .{});
    const parsed = try std.json.parseFromSliceLeaky(Saved, arena, written, read_options);
    const read = try withStarterOfNow(arena, parsed.settings.commitTemplates.?);
    try expectEqual(6, read.len);
    // Its name is the person's, kept.
    try expectEqualStrings("Conventional", read[0].name);
    try expectEqualStrings(starterText(.english), read[0].text);
    // Another, the starter's edited too, keeps its angle brackets as plain text.
    try expectEqualStrings(angled_starter_text ++ "# Mine\n", read[1].text);
    try expectEqualStrings("fix(<scope>): \n", read[2].text);
    // The starter without values, in each language, gets the types as the values of its type.
    try expectEqualStrings("Valueless", read[3].name);
    try expectEqualStrings(starterText(.english), read[3].text);
    try expect(std.mem.startsWith(u8, read[3].text, "<#type|feat|fix|build|"));
    try expectEqualStrings(starterText(.german), read[4].text);
    try expect(std.mem.startsWith(u8, read[4].text, "<#Typ|feat|fix|build|"));
    // Any other placeholder stays without values.
    try expectEqualStrings("<#type#>: <#description#>\n", read[5].text);
}

test "how images are compared is saved in the diff settings, read back, and side by side without it" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const arena = scratch.allocator();
    var saved: Saved = .{};
    try showDiffs(&saved, arena, .{ .layout = .split, .hideWhitespace = false, .imageCompare = .onionSkin });
    const written = try std.json.Stringify.valueAlloc(arena, Saved{ .diff = onDisk(saved.diff) }, .{});
    try expect(std.mem.find(u8, written, "\"imageCompare\":\"onionSkin\"") != null);
    const back = shown((try std.json.parseFromSliceLeaky(Saved, arena, written, read_options)).diff);
    try expectEqual(t.DiffSettings{ .layout = .split, .hideWhitespace = false, .imageCompare = .onionSkin }, back);
    // A GitDesk that doesn't know the field skips it.
    const Older = struct {
        diff: struct { layout: enum { unified, split }, hideWhitespace: bool, words: bool = false },
    };
    const older = try std.json.parseFromSliceLeaky(Older, arena, written, read_options);
    try expectEqual(.split, older.diff.layout);
    // A file without it, as such a GitDesk writes it, compares the images side by side.
    const before = try std.json.parseFromSliceLeaky(Saved, arena,
        \\{"diff":{"layout":"unified","hideWhitespace":true}}
    , read_options);
    try expectEqual(.twoUp, shown(before.diff).imageCompare);
}
