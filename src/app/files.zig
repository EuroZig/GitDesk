//! The area Files of a window: the tree of the files of the last commit, or of one a commit's menu
//! named, read of the working tree open, its rows as the list shows them, and the file selected
//! with its content and the commit that last changed each of its lines (docs/decisions.md). The
//! functions are the window's (`core.Window`), which names each.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../app.zig");
const texts = @import("texts.zig");
const words = @import("gitdesk_machine").words;
const outside = @import("outside.zig");
const references = @import("references.zig");
const Held = @import("held.zig").Held;
const M = core.M;
const t = core.t;
const Rt = core.Rt;
const must = uim.must;
const eql = core.eql;
const invalid = core.invalid;
/// The model of the window whose files they are.
const Window = core.Window;

/// What the area Files holds: the tree read last and its rows, and the file selected with what was
/// read of it.
pub const FilesArea = struct {
    /// The commit a commit's menu named, whose files the area shows, by its sha, and the words over
    /// them; none while it shows HEAD's.
    at: Held([]const u8) = .{},
    at_title: Held([]const u8) = .{},
    /// The tree of the commit shown, as `Op.ShowFiles` read it last; none until the area was shown.
    tree: Held(t.FileTree) = .{},
    /// The rows of the tree as the list shows them, made as it arrives, and what they are made of.
    rows: Held([]const t.FileTreeRow) = .{},
    rows_key: u64 = 0,
    /// The file selected, by its path, and its place among the rows; none while none is.
    selected: Held([]const u8) = .{},
    selected_row: ?u32 = null,
    /// What was read of the file selected: its content, and its blame; none until they arrive.
    content: Held(t.FileContent) = .{},
    blame: Held(t.Blame) = .{},
    /// The files of HEAD's tree as a read of it last brought them, the area's or the one of
    /// `Op.ReadHeadFiles`, whatever commit the area shows: what an issue's text completes after `\`
    /// and refers to as a path (`src/app/completion.zig`, `src/app/references.zig`). None until one
    /// was read in the working tree open.
    head: Held(t.FileTree) = .{},
    /// The blame of the file selected is shown, and read; while it is hidden none is. The window
    /// keeps the choice while it is open, whatever repository it opens, and saves it nowhere
    /// (docs/decisions.md): `clear` leaves it.
    blame_shown: bool = true,

    pub fn clear(area: *FilesArea) void {
        area.head.clear();
        area.at.clear();
        area.at_title.clear();
        area.selected.clear();
        area.forgetTree();
    }

    /// The tree read is shown no more, nor what was read of the file selected, which stays
    /// selected by its path, at no row.
    fn forgetTree(area: *FilesArea) void {
        area.tree.clear();
        area.rows.clear();
        area.rows_key = 0;
        area.selected_row = null;
        area.forgetFile();
    }

    /// What was read of the file selected is shown no more.
    fn forgetFile(area: *FilesArea) void {
        area.content.clear();
        area.blame.clear();
    }
};

/// The path of `path`, a path git names relative to the folder `folder`, as git writes paths: with
/// `/` between them.
pub fn pathIn(a: Allocator, folder: []const u8, path: []const u8) []const u8 {
    return must(a.print("{s}/{s}", .{ folder, path }));
}

/// The commit the area reads its files of: the one a commit's menu named, else HEAD.
pub fn filesRev(app: *const Window) []const u8 {
    return app.files.at.get() orelse head;
}

const head = "HEAD";

/// Whether what was read of `rev` is of the tree the area shows: of the name it asked for, or of
/// the commit the tree read named.
fn ofShown(app: *const Window, rev: []const u8) bool {
    if (eql(rev, app.filesRev())) return true;
    const read = app.files.tree.get() orelse return false;
    return eql(rev, read.commit orelse return false);
}

/// `prepare` of `Op.ShowFiles`: the tree of the commit a commit's menu names, of HEAD again for
/// `files.end` and a request from outside GitDesk, else of the commit the area shows; with the
/// file the request names, else the file selected where the tree read holds it. A path an issue's
/// text or a commit's message refers to shows HEAD's tree with that file selected, one the window
/// doesn't know as a file of HEAD the tree alone (`references.knowsPath`). The blame is read
/// where the area shows it, and a request from outside GitDesk, which asks for it, shows it again.
pub fn showRequest(a: Allocator, app: *const Window, call: Rt.Call(.@"Op.ShowFiles")) t.FilesShown {
    const blame = app.files.blame_shown;
    if (arriving(app)) |found| return uim.typed.clone(a, t.FilesShown{ .rev = head, .path = found.file });
    switch (call.action) {
        inline .@"issue.path.show", .@"commit.link.path" => |chosen| {
            const known = references.knowsPath(.{ .tree = headTree(app), .changes = app.st().changes }, chosen.path);
            const path = if (known) chosen.path else null;
            return uim.typed.clone(a, t.FilesShown{ .rev = head, .path = path, .blame = blame });
        },
        .@"window.back", .@"window.forward" => return trailRequest(a, app, Window.trailWay(call.action).?),
        else => {},
    }
    const rev = switch (call.action) {
        .@"commit.viewFiles" => call.params.sha orelse app.filesRev(),
        .@"files.end" => head,
        else => app.filesRev(),
    };
    const selected = app.files.selected.get();
    const path = if (selected != null and treeHolds(app, selected.?)) selected else null;
    return uim.typed.clone(a, t.FilesShown{ .rev = rev, .path = path, .blame = blame });
}

/// The tree and the file of the place Back or Forward goes to: of its commit, where the history
/// lists or loaded it or the area shows it, else of HEAD; with its file, which a commit's tree
/// always holds, and HEAD's where the tree the window read of it last holds it. A commit or a file
/// no longer there shows the area alone.
fn trailRequest(a: Allocator, app: *const Window, way: Window.TrailWay) t.FilesShown {
    const place = app.trailPlace(way);
    const blame = app.files.blame_shown;
    if (place.commit) |sha| if (commitKnown(app, sha))
        return uim.typed.clone(a, t.FilesShown{ .rev = sha, .path = place.path, .blame = blame });
    const path = if (place.path) |file| if (inHeadTree(app, file)) file else null else null;
    return uim.typed.clone(a, t.FilesShown{ .rev = head, .path = path, .blame = blame });
}

/// Whether the window knows the commit `sha`: the history lists or loaded it, or the area shows it.
fn commitKnown(app: *const Window, sha: []const u8) bool {
    if (app.files.at.get()) |shown| if (eql(shown, sha)) return true;
    return summaryOf(app, sha) != null;
}

/// Whether HEAD's tree, as the window read it last, holds a file at `path`.
fn inHeadTree(app: *const Window, path: []const u8) bool {
    if (app.files.at.get() == null) if (app.files.tree.get()) |read| return entryOf(read, path) != null;
    return entryOf(app.files.head.get() orelse return false, path) != null;
}

/// What a request from outside GitDesk asks the area Files of this window to show, until it shows
/// it (docs/adr/0294-a-command-line-tool-opens-a-repository-in-gitdesk.md).
fn arriving(app: *const Window) ?outside.Found {
    const found = app.shared.arrival.get() orelse return null;
    return if (outside.shownIn(found, app.current.get(), app.workTree()) == .files) found else null;
}

/// A call of `Op.ShowFiles` starts: the area shows the commit it reads, the tree, the content and
/// the blame of another shown no more, the file it reads is selected, and what a request from
/// outside GitDesk asked is shown, its blame with it.
pub fn showStarts(app: *Window, request: t.FilesShown) void {
    if (arriving(app) != null) app.shared.arrival.clear();
    const area = &app.files;
    if (request.blame) area.blame_shown = true;
    if (!eql(request.rev, app.filesRev())) {
        if (eql(request.rev, head)) {
            area.at.clear();
            area.at_title.clear();
        } else {
            var arena: std.heap.ArenaAllocator = .init(app.gpa);
            defer arena.deinit();
            area.at.set(app.gpa, request.rev);
            const summary = summaryOf(app, request.rev);
            area.at_title.set(app.gpa, texts.filesAt(arena.allocator(), app.shared.language, request.rev, summary));
        }
        area.forgetTree();
    }
    if (request.path) |path| selectTreeFile(app, path);
}

/// The summary of the commit `sha`, as the history lists or loaded it.
fn summaryOf(app: *const Window, sha: []const u8) ?[]const u8 {
    for (app.listedCommits()) |commit| if (eql(commit.sha, sha)) return commit.summary;
    for (app.loadedCommits()) |commit| if (eql(commit.sha, sha)) return commit.summary;
    return null;
}

/// `prepare` of `Op.ShowFile`: a file the tree read holds, of the commit it named, with its blame
/// where the area shows it. A folder, a submodule and a path it lacks select nothing.
pub fn fileRequest(a: Allocator, app: *const Window, call: Rt.Call(file_op)) Rt.Prepared(file_op) {
    const op = file_op;
    const path = call.action.@"files.file.select".path;
    const read = app.files.tree.get() orelse return invalid(op, "no tree is read");
    const commit = read.commit orelse return invalid(op, "the tree is of no commit");
    const entry = entryOf(read, path) orelse return invalid(op, "the tree has no such file");
    if (entry.kind == .submodule) return invalid(op, "a submodule has no content here");
    const file: t.FileAt = .{ .rev = commit, .path = path };
    return .{ .request = uim.typed.clone(a, t.FileShown{ .file = file, .blame = app.files.blame_shown }) };
}

const file_op: M.Operation = .@"Op.ShowFile";

/// `prepare` of `Op.ShowBlame`: the blame hidden where it is shown; else shown, read of the file
/// selected where the tree read holds it.
pub fn blameRequest(a: Allocator, app: *const Window) t.BlameShown {
    if (app.files.blame_shown) return .{ .shown = false };
    return .{ .shown = true, .file = fileAgain(a, app) };
}

/// A call of `Op.ShowBlame` starts: the blame is shown, or hidden with what was read of it.
pub fn showBlame(app: *Window, request: t.BlameShown) void {
    app.files.blame_shown = request.shown;
    if (!request.shown) app.files.blame.clear();
}

/// The file at `path` is selected, as its read starts: what was read of another is shown no more.
pub fn selectTreeFile(app: *Window, path: []const u8) void {
    const area = &app.files;
    if (area.selected.get()) |was| if (eql(was, path)) return;
    area.selected.set(app.gpa, path);
    area.selected_row = rowOf(app, path);
    area.forgetFile();
}

/// The tree read of the commit the area shows takes the place of the one read before, its rows
/// made; the file selected stays where it holds it, and is selected no more where it doesn't.
pub fn takeTree(app: *Window, read: t.FileTree) void {
    if (!eql(read.rev, app.filesRev())) return;
    const area = &app.files;
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const rows = rowsOf(arena.allocator(), read.entries);
    area.tree.set(app.gpa, read);
    area.rows.set(app.gpa, rows);
    var h: std.hash.Wyhash = .init(0);
    uim.typed.hash(&h, read.commit);
    uim.typed.hash(&h, rows.len);
    for (read.entries) |entry| uim.typed.hash(&h, entry);
    area.rows_key = h.final();
    const selected = area.selected.get() orelse return;
    if (entryOf(read, selected) == null) {
        area.selected.clear();
        area.selected_row = null;
        area.forgetFile();
    } else area.selected_row = rowOf(app, selected);
}

/// The content read of the file selected, of the tree the area shows; one of another file, or of
/// another commit, is not shown.
pub fn takeFileContent(app: *Window, read: t.FileContent) void {
    if (!readOfSelected(app, read.path, read.rev)) return;
    app.files.content.set(app.gpa, read);
}

/// The blame read of the file selected, as its content is taken; one that arrives while the blame
/// is hidden is not shown.
pub fn takeBlame(app: *Window, read: t.Blame) void {
    if (!app.files.blame_shown or !readOfSelected(app, read.path, read.rev)) return;
    app.files.blame.set(app.gpa, read);
}

fn readOfSelected(app: *const Window, path: []const u8, rev: []const u8) bool {
    const selected = app.files.selected.get() orelse return false;
    return eql(selected, path) and ofShown(app, rev);
}

/// The tree of HEAD to read again after the status of a call that can have moved HEAD: where the
/// area read HEAD's, or the window holds HEAD's files (`FilesArea.head`), and the commit read is
/// HEAD no more. Null where neither was read, or each is of HEAD as it is; the area showing a
/// commit a commit's menu named, which no call moves, reads none of its own.
pub fn treeAgain(app: *const Window) ?t.FilesRequest {
    const area = &app.files;
    const shown = area.at.get() == null and moved(app, area.tree.get());
    return if (shown or moved(app, area.head.get())) .{ .rev = head } else null;
}

/// Whether `read`, a tree of HEAD, is of another commit than HEAD is now; false where none was read.
fn moved(app: *const Window, read: ?t.FileTree) bool {
    const commits = app.st().commits;
    const now: ?[]const u8 = if (commits.len != 0) commits[0].sha else null;
    return !core.optionalEql((read orelse return false).commit, now);
}

/// Whether the window wants HEAD's files, which the task `ReadHeadFiles` reads: it holds none, or
/// those of another commit than HEAD is now.
pub fn headTreeWanted(app: *const Window) bool {
    const read = app.files.head.get() orelse return true;
    return moved(app, read);
}

/// A tree of HEAD read, by whichever call: the window's files of HEAD.
pub fn takeHeadTree(app: *Window, read: t.FileTree) void {
    if (eql(read.rev, head)) app.files.head.set(app.gpa, read);
}

/// The file selected, of the commit of the tree read, to read again once that tree was read again;
/// null where none is selected, or the tree is of no commit.
pub fn fileAgain(a: Allocator, app: *const Window) ?t.FileAt {
    const path = app.files.selected.get() orelse return null;
    const commit = (app.files.tree.get() orelse return null).commit orelse return null;
    if (!treeHolds(app, path)) return null;
    return .{ .rev = must(a.dupe(u8, commit)), .path = must(a.dupe(u8, path)) };
}

/// The files of HEAD's tree as the window read them last; none where it read none.
pub fn headTree(app: *const Window) []const t.TreeEntry {
    return (app.files.head.get() orelse return &.{}).entries;
}

/// Whether the tree read holds a file at `path`.
pub fn treeHolds(app: *const Window, path: []const u8) bool {
    return entryOf(app.files.tree.get() orelse return false, path) != null;
}

/// The file selected in the area Files, which the menu bar's items of a file are given.
pub fn selectedTreeFile(app: *const Window) ?[]const u8 {
    return app.files.selected.get();
}

/// Whether the blame of the file shown names the commit `sha`.
pub fn blameNames(app: *const Window, sha: []const u8) bool {
    const read = app.files.blame.get() orelse return false;
    for (read.commits) |commit| if (eql(commit.sha, sha)) return true;
    return false;
}

/// The model of the area Files, with `chrome`: the count of the tree's files, how many rows it
/// has, and the file selected; "Loading…" while the first read of the tree runs.
pub fn filesModel(
    a: Allocator,
    app: *const Window,
    chrome: t.Chrome,
    running: []const core.Running,
) t.FilesModel {
    const area = &app.files;
    var out: t.FilesModel = .{
        .chrome = chrome,
        .count = app.words().no_files,
        .atCommit = area.at_title.get(),
        .blame = area.blame_shown,
        .blameItem = if (area.blame_shown) app.words().hide_blame else app.words().show_blame,
    };
    const reading = runs(running, .@"Op.ShowFiles");
    const read = area.tree.get() orelse {
        if (reading) out.count = words.plain(app.shared.language, .loading);
        return out;
    };
    const rows = area.rows.get() orelse &.{};
    out.count = texts.fileCount(a, app.shared.language, read.entries.len);
    out.rows = @intCast(rows.len);
    out.rowsKey = area.rows_key;
    out.selectedRow = area.selected_row;
    const showing = reading or runs(running, .@"Op.ShowFile");
    out.file = fileArea(app, showing, showing or runs(running, .@"Op.ShowBlame"));
    return out;
}

/// Whether a call of `op` runs.
fn runs(running: []const core.Running, comptime op: M.Operation) bool {
    for (running) |*r| if (r.call(op) != null) return true;
    return false;
}

/// The detail: the file selected with its lines, or why none show; `reading` while a call reads
/// the file, and `blaming` while one reads it or its blame.
fn fileArea(app: *const Window, reading: bool, blaming: bool) t.FileArea {
    const area = &app.files;
    const path = area.selected.get() orelse return .nothingSelected;
    const read = area.content.get() orelse return if (reading) .loading else .nothingSelected;
    switch (read.content) {
        .binary => return .binary,
        .tooLarge => return .tooLarge,
        .missing => return .missing,
        .text => {},
    }
    if (read.lines.len == 0) return .empty;
    const blamed = blameOfLines(app);
    var h: std.hash.Wyhash = .init(0);
    uim.typed.hash(&h, read.rev);
    uim.typed.hash(&h, path);
    uim.typed.hash(&h, read.lines.len);
    uim.typed.hash(&h, area.content.changes);
    uim.typed.hash(&h, if (blamed != null) area.blame.changes else 0);
    // The gutter's bylines are worded against the time, and by their dates where dates are absolute.
    if (blamed != null) uim.typed.hash(&h, app.shared.clock());
    const slash = std.mem.findScalarLast(u8, path, '/');
    return .{ .lines = .{
        .path = path,
        .folder = if (slash) |at| path[0..at] else null,
        .name = if (slash) |at| path[at + 1 ..] else path,
        .folderShown = if (slash) |at| path[0 .. at + 1] else null,
        .lines = @intCast(read.lines.len),
        .tabSize = app.shared.tabSize(),
        .rowsKey = h.final(),
        .blameNote = if (blamed == null and blaming and area.blame_shown) app.words().loading_blame else null,
    } };
}

/// The blame of the file shown, where it has a commit for each of its lines; none while it is
/// hidden.
fn blameOfLines(app: *const Window) ?t.Blame {
    if (!app.files.blame_shown) return null;
    const read = app.files.content.get() orelse return null;
    const blamed = app.files.blame.get() orelse return null;
    return if (blamed.lines.len == read.lines.len) blamed else null;
}

/// The rows `offset` to `end` of the list `fileTree`.
pub fn treeRows(app: *const Window, offset: usize, end: usize) []const t.FileTreeRow {
    const rows = app.files.rows.get() orelse return &.{};
    return rows[@min(offset, rows.len)..@min(end, rows.len)];
}

/// The rows `offset` to `end` of the list `fileLines`: the lines of the file shown, each with the
/// commit that last changed it once the blame was read.
pub fn lineRows(a: Allocator, app: *const Window, offset: usize, end: usize) []const t.FileLineRow {
    const read = app.files.content.get() orelse return &.{};
    if (read.content != .text) return &.{};
    const from = @min(offset, read.lines.len);
    const to = @min(end, read.lines.len);
    const blamed = blameOfLines(app);
    const out = must(a.alloc(t.FileLineRow, to - from));
    for (out, read.lines[from..to], from..) |*row, line, i| {
        row.* = .{ .line = @intCast(i + 1), .text = line.text, .syntax = line.syntax };
        const blame = blamed orelse continue;
        row.blame = blameCell(a, app, blame, i);
    }
    return out;
}

/// The gutter of line `i` of a file whose blame is `blame`: who wrote its commit and when on the
/// first line of a run of one commit, its short sha and summary on the second.
fn blameCell(a: Allocator, app: *const Window, blame: t.Blame, i: usize) t.BlameCell {
    const place = blame.lines[i];
    const commit = blame.commits[place];
    const starts = i == 0 or blame.lines[i - 1] != place;
    const second = !starts and (i == 1 or blame.lines[i - 2] != place);
    return .{
        .sha = commit.sha,
        .starts = starts,
        .text = if (starts)
            if (commit.author) |author|
                texts.byline(a, app.shared.clock(), author)
            else
                texts.blameCommit(a, commit)
        else if (second and commit.author != null)
            texts.blameCommit(a, commit)
        else
            null,
        .help = texts.blameHelp(a, commit),
    };
}

/// The entry of `read` at `path`.
fn entryOf(read: t.FileTree, path: []const u8) ?t.TreeEntry {
    for (read.entries) |entry| if (eql(entry.path, path)) return entry;
    return null;
}

/// The place among the rows of the file at `path`.
fn rowOf(app: *const Window, path: []const u8) ?u32 {
    const rows = app.files.rows.get() orelse return null;
    for (rows, 0..) |row, place| if (!row.folder and eql(row.path, path)) return @intCast(place);
    return null;
}

/// A folder or a file of the tree as its rows are made.
const Node = struct {
    name: []const u8,
    path: []const u8,
    folder: bool,
    kind: t.TreeEntryKind = .file,
    children: std.ArrayList(u32) = .empty,
    by_name: std.StringHashMapUnmanaged(u32) = .empty,
};

/// The rows of the tree of `entries`, in `a`: each folder before what it holds, its folders first,
/// then its files, each by name whatever the case of its letters.
pub fn rowsOf(a: Allocator, entries: []const t.TreeEntry) []const t.FileTreeRow {
    var nodes: std.ArrayList(Node) = .empty;
    must(nodes.append(a, .{ .name = "", .path = "", .folder = true }));
    for (entries) |entry| {
        var at: u32 = 0;
        var parts = std.mem.splitScalar(u8, entry.path, '/');
        var end: usize = 0;
        while (parts.next()) |part| {
            end += part.len;
            const last = parts.index == null;
            const found = must(nodes.items[at].by_name.getOrPut(a, part));
            if (!found.found_existing) {
                const made: u32 = @intCast(nodes.items.len);
                found.value_ptr.* = made;
                must(nodes.items[at].children.append(a, made));
                must(nodes.append(a, .{
                    .name = part,
                    .path = entry.path[0..end],
                    .folder = !last,
                    .kind = if (last) entry.kind else .file,
                }));
            }
            at = found.value_ptr.*;
            end += 1;
        }
    }
    var rows: std.ArrayList(t.FileTreeRow) = .empty;
    flatten(a, nodes.items, 0, null, 0, &rows);
    return rows.items;
}

/// The rows of the children of the node `at`, each followed by its own, under the row `parent`.
fn flatten(
    a: Allocator,
    nodes: []Node,
    at: u32,
    parent: ?u32,
    depth: u32,
    rows: *std.ArrayList(t.FileTreeRow),
) void {
    const children = nodes[at].children.items;
    std.mem.sort(u32, children, nodes, before);
    for (children) |child| {
        const node = nodes[child];
        const place: u32 = @intCast(rows.items.len);
        must(rows.append(a, .{
            .path = node.path,
            .name = node.name,
            .parent = parent,
            .depth = depth,
            .folder = node.folder,
            .kind = node.kind,
        }));
        if (node.folder) flatten(a, nodes, child, place, depth + 1, rows);
    }
}

/// Whether the node `x` comes before `y`: a folder before a file, then by name whatever the case
/// of its letters, then by its bytes.
fn before(nodes: []Node, x: u32, y: u32) bool {
    const one = nodes[x];
    const other = nodes[y];
    if (one.folder != other.folder) return one.folder;
    return switch (std.ascii.orderIgnoreCase(one.name, other.name)) {
        .lt => true,
        .gt => false,
        .eq => std.mem.lessThan(u8, one.name, other.name),
    };
}

test "the rows of a tree hold each folder before what it holds, folders first, by name" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const rows = rowsOf(a, &.{
        .{ .path = "b.txt" },
        .{ .path = "src/main.zig" },
        .{ .path = "src/app/a.zig" },
        .{ .path = "A.md" },
        .{ .path = "docs/x.md" },
    });
    const expected = [_]struct { []const u8, u32, bool, ?u32 }{
        .{ "docs", 0, true, null },
        .{ "docs/x.md", 1, false, 0 },
        .{ "src", 0, true, null },
        .{ "src/app", 1, true, 2 },
        .{ "src/app/a.zig", 2, false, 3 },
        .{ "src/main.zig", 1, false, 2 },
        .{ "A.md", 0, false, null },
        .{ "b.txt", 0, false, null },
    };
    try std.testing.expectEqual(expected.len, rows.len);
    for (expected, rows) |want, row| {
        try std.testing.expectEqualStrings(want[0], row.path);
        try std.testing.expectEqual(want[1], row.depth);
        try std.testing.expectEqual(want[2], row.folder);
        try std.testing.expectEqual(want[3], row.parent);
    }
    try std.testing.expectEqualStrings("a.zig", rows[4].name);
}
