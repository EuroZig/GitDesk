//! The dialog Edit Mirrors: the mirrors of the work tree's `.gitissuez`, the forges the issues are
//! mirrored to, which the person adds, edits, removes and picks the default of, as
//! git-native-issuez's terminal UI sets them up (docs/decisions.md). Its form holds the list
//! (`EditMirrorsFields`); a row whose name a mirror of the file has is that mirror, any other one
//! added. The functions are the window's (`core.Window`), which names each.

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const core = @import("../app.zig");
const texts = @import("texts.zig");
const forms = @import("forms.zig");
const M = core.M;
const t = core.t;
const Rt = core.Rt;
const must = uim.must;
const eql = core.eql;
const invalid = core.invalid;
const op: M.Operation = .@"Op.EditMirrorRows";
/// The model of the window whose dialog it is.
const Window = core.Window;

/// The rows of the dialog's list, as its form holds them; none while it is not open.
fn rowsOf(app: *const Window) []const t.MirrorRow {
    const values = app.forms.get(.EditMirrorsDialog) orelse return &.{};
    return values.mirrors orelse &.{};
}

/// The mirrors of the issues read.
fn mirrorsRead(app: *const Window) []const t.IssueMirror {
    return (app.issues.get() orelse return &.{}).mirrors;
}

/// A row named `name` is one added: no mirror of the file has its name.
fn isAdded(mirrors: []const t.IssueMirror, name: []const u8) bool {
    for (mirrors) |mirror| if (eql(mirror.name, name)) return false;
    return true;
}

/// The dialog opens with the mirrors of the file, in its order, each as it is.
pub fn presetMirrors(app: *Window) void {
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const mirrors = mirrorsRead(app);
    const rows = must(arena.allocator().alloc(t.MirrorRow, mirrors.len));
    for (rows, mirrors) |*row, mirror| row.* = .{
        .name = mirror.name,
        .address = mirror.address,
        .alias = mirror.alias,
        .isDefault = mirror.isDefault,
    };
    app.forms.edit(.EditMirrorsDialog, .{ .mirrors = rows });
}

/// `prepare` of `Op.EditMirrorRows`: a row removed or picked is one of the list, and a row picked
/// is not the default already.
pub fn mirrorRowsEditable(app: *const Window, call: Rt.Call(op)) Rt.Prepared(op) {
    const rows = rowsOf(app);
    switch (call.action) {
        .@"issues.mirrors.add" => {},
        .@"issues.mirrors.remove", .@"issues.mirrors.default" => |choice| {
            if (choice.mirror >= rows.len) return invalid(op, "the list has no such row");
            if (call.action == .@"issues.mirrors.default" and rows[choice.mirror].isDefault)
                return invalid(op, "the row is the default already");
        },
    }
    return .{ .request = {} };
}

/// The list as `action` changes it, which `prepare` checked: a mirror added last, with no address
/// yet and the name proposed for none, a row removed, or a row made the default and no other.
pub fn editMirrorRows(app: *Window, action: M.CallAction(op)) void {
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const a = arena.allocator();
    // A copy: the store frees what it held as it takes the list.
    const rows = uim.typed.clone(a, rowsOf(app));
    var list: std.ArrayList(t.MirrorRow) = .empty;
    must(list.appendSlice(a, rows));
    switch (action) {
        .@"issues.mirrors.add" => must(list.append(a, .{ .name = proposedName(a, "", rows, null), .address = "" })),
        .@"issues.mirrors.remove" => |choice| _ = list.orderedRemove(choice.mirror),
        .@"issues.mirrors.default" => |choice| for (list.items, 0..) |*row, i| {
            row.isDefault = i == choice.mirror;
        },
    }
    app.forms.edit(.EditMirrorsDialog, .{ .mirrors = list.items });
}

/// An edit of the list from a shell, which the form takes with the name of each row added that
/// held the name proposed for its address following the address edited, as the terminal UI
/// proposes a name for the address pasted (`proposeMirror`). A name typed stays as it is.
pub fn mirrorsEdited(app: *Window, fields: t.EditMirrorsFields) void {
    var arena: std.heap.ArenaAllocator = .init(app.gpa);
    defer arena.deinit();
    const a = arena.allocator();
    const edited = fields.mirrors orelse return app.forms.edit(.EditMirrorsDialog, fields);
    const before = rowsOf(app);
    const rows = must(a.dupe(t.MirrorRow, edited));
    if (rows.len == before.len) for (rows, before, 0..) |*row, was, i| {
        if (!isAdded(mirrorsRead(app), was.name) or !eql(row.name, was.name)) continue;
        if (eql(row.address, was.address) or !eql(was.name, proposedName(a, was.address, before, i))) continue;
        row.name = proposedName(a, row.address, rows, i);
    };
    app.forms.edit(.EditMirrorsDialog, .{ .mirrors = rows });
}

/// The name proposed for a mirror of `address`, as git-native-issuez's `proposeMirror` proposes
/// one: of its host, "github", "codeberg", the host's own, "forge" for none, lower case, and with
/// "-2", "-3", … where a row of `rows` but the one at `skip` has it as its name or alias.
fn proposedName(a: Allocator, address: []const u8, rows: []const t.MirrorRow, skip: ?usize) []const u8 {
    var base: std.ArrayList(u8) = .empty;
    for (hostName(forms.mirrorHost(address))) |c| {
        const lower = std.ascii.toLower(c);
        if (std.ascii.isAlphanumeric(lower) or lower == '-') must(base.append(a, lower));
    }
    while (base.items.len > 0 and !std.ascii.isAlphabetic(base.items[0])) _ = base.orderedRemove(0);
    if (base.items.len == 0) must(base.appendSlice(a, "forge"));
    if (base.items.len > 60) base.shrinkRetainingCapacity(60);
    var name: []const u8 = base.items;
    var n: u32 = 2;
    while (named(rows, skip, name)) : (n += 1) name = must(std.fmt.allocPrint(a, "{s}-{d}", .{ base.items, n }));
    return name;
}

/// A row of `rows` but the one at `skip` has `name` as its name or its alias, whatever its case.
fn named(rows: []const t.MirrorRow, skip: ?usize, name: []const u8) bool {
    for (rows, 0..) |row, i| {
        if (skip == i) continue;
        if (std.ascii.eqlIgnoreCase(forms.trimmed(row.name), name) or
            std.ascii.eqlIgnoreCase(forms.trimmed(row.alias), name)) return true;
    }
    return false;
}

/// The part of `host` a mirror is named after, as git-native-issuez's `hostName` takes it: its
/// first label, or the second where the first is "git", "www" or "code".
fn hostName(host: []const u8) []const u8 {
    var it = std.mem.splitScalar(u8, host, '.');
    const first = it.first();
    if (!eql(first, "git") and !eql(first, "www") and !eql(first, "code")) return first;
    return it.next() orelse first;
}

/// The request of `Op.EditMirrors`: the rows of the list as Save takes them
/// (`forms.trimmedMirrors`). All in `a`.
pub fn mirrorsEdit(a: Allocator, app: *const Window) t.MirrorsEdit {
    return uim.typed.clone(a, t.MirrorsEdit{ .mirrors = forms.trimmedMirrors(a, rowsOf(app)) });
}

/// A Save the executor refused, which the dialog says while its list is the one refused: the rows
/// as Save took them, the row the refusal is of, and the refusal.
pub const Refused = struct {
    rows: []const t.MirrorRow,
    /// Null where the refusal is of no row: two rows the default.
    at: ?u32,
    refusal: t.MirrorRefusal,
};

/// The executor refused a call of `Op.EditMirrors` of `request` with `refusal`: the dialog holds
/// why, on the row it refused.
pub fn mirrorsRefused(app: *Window, request: t.MirrorsEdit, refusal: t.MirrorRefusal) void {
    app.mirrors_refused.set(app.gpa, .{
        .rows = request.mirrors,
        .at = refusedRow(request.mirrors, refusal),
        .refusal = refusal,
    });
}

/// The first row of `rows` `refusal` is of: for its name or its alias, its address, the host of
/// its address, or its repository, which a row before it has. Null where it is of none.
fn refusedRow(rows: []const t.MirrorRow, refusal: t.MirrorRefusal) ?u32 {
    for (rows, 0..) |row, i| {
        const of_row = [_]?t.MirrorRefusal{
            t.mirrorRefusal(rows, i),
            .{ .reason = .invalidAddress, .name = row.address },
            if (forms.urlHost(row.address)) |host| .{ .reason = .unknownForge, .name = host } else null,
            .{ .reason = .sameRepository, .name = row.name },
        };
        for (of_row) |candidate| if (candidate) |r| {
            if (r.reason == refusal.reason and eql(r.name, refusal.name)) return @intCast(i);
        };
    }
    return null;
}

/// The refusal of the last Save, while the list is the one it refused, as Save takes it; null
/// once it changed, which Save checks again.
pub fn mirrorsRefusal(a: Allocator, app: *const Window) ?Refused {
    const refused = app.mirrors_refused.get() orelse return null;
    const rows = forms.trimmedMirrors(a, rowsOf(app));
    return if (uim.typed.eql(rows, refused.rows)) refused else null;
}

/// The list holds the mirrors of the file, each as it is: Save would change nothing.
pub fn mirrorsUnchanged(app: *const Window) bool {
    const rows = rowsOf(app);
    const mirrors = mirrorsRead(app);
    if (rows.len != mirrors.len) return false;
    for (rows, mirrors) |row, mirror| {
        if (!eql(row.name, mirror.name) or !eql(forms.trimmed(row.address), mirror.address) or
            !eql(forms.trimmed(row.alias), mirror.alias) or row.isDefault != mirror.isDefault) return false;
    }
    return true;
}

/// The view model of the dialog: a row per mirror of the list, with why it is refused, the forge
/// it is asked for and how many issues show an id of its forge, and what becomes of the ids of a
/// mirror it removes.
pub fn editMirrorsModel(a: Allocator, app: *const Window) t.EditMirrorsModel {
    const read = app.issues.get() orelse t.Issues{};
    const rows = rowsOf(app);
    const refused = mirrorsRefusal(a, app);
    const language = app.shared.language;
    const items = must(a.alloc(t.MirrorItem, rows.len));
    for (items, rows, 0..) |*item, row, i| {
        const added = isAdded(read.mirrors, row.name);
        const refused_here = if (refused) |r| r.at != null and r.at.? == i else false;
        item.* = .{
            .name = row.name,
            .added = added,
            .address = row.address,
            .alias = row.alias,
            .isDefault = row.isDefault or rows.len == 1,
            .asksForge = forms.unknownHost(row.address),
            .forge = row.forge,
            .issues = if (added) 0 else idsOn(read.issues, row.name),
            .refused = forms.mirrorRowRefusal(a, language, rows, i) orelse
                if (refused_here) texts.mirrorRefusal(a, language, refused.?.refusal) else null,
        };
    }
    const words = app.words();
    const forges = must(a.dupe(t.ForgeOption, &.{
        .{ .forge = .forgejo, .title = words.forge_forgejo },
        .{ .forge = .gitea, .title = words.forge_gitea },
        .{ .forge = .github, .title = words.forge_github },
    }));
    return .{
        .title = words.edit_mirrors,
        .primary = words.save,
        .mirrors = items,
        .forges = forges,
        .picksDefault = rows.len > 1,
        .note = removedNote(a, language, read, rows),
    };
}

/// How many of `issues` have an id on the forge of the mirror `name`.
fn idsOn(issues: []const t.Issue, name: []const u8) u32 {
    return withIds(issues, name, eql);
}

/// How many of `issues` have an id on the forge of a mirror whose name `on(of, name)` holds for.
fn withIds(issues: []const t.Issue, of: anytype, comptime on: fn (@TypeOf(of), []const u8) bool) u32 {
    var count: u32 = 0;
    for (issues) |issue| {
        for (issue.forgeIds) |id| if (on(of, id.mirror)) {
            count += 1;
            break;
        };
    }
    return count;
}

/// What the dialog says of the mirrors of the file no row names, where issues have ids on their
/// forges: how many, and that the list shows those ids no more once it is saved. Null where none
/// have.
fn removedNote(a: Allocator, language: t.Language, read: t.Issues, rows: []const t.MirrorRow) ?[]const u8 {
    var removed: std.ArrayList([]const u8) = .empty;
    const count = withIds(read.issues, rows, isNoRow);
    if (count == 0) return null;
    for (read.mirrors) |mirror| {
        if (!isRow(rows, mirror.name) and idsOn(read.issues, mirror.name) != 0) must(removed.append(a, mirror.name));
    }
    return texts.removedMirrors(a, language, count, removed.items);
}

/// A row of `rows` is named `name`.
fn isRow(rows: []const t.MirrorRow, name: []const u8) bool {
    for (rows) |row| if (eql(row.name, name)) return true;
    return false;
}

/// No row of `rows` is named `name`.
fn isNoRow(rows: []const t.MirrorRow, name: []const u8) bool {
    return !isRow(rows, name);
}
