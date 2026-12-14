//! Journeys: the dialog Edit Mirrors, which edits the mirrors of `.gitissuez`, the forges the issues
//! are mirrored to: a row each, added with a name proposed from the host of its address, edited,
//! removed and one picked as the default, each refused on its row in the executor's words, as
//! git-native-issuez's terminal UI sets them up (docs/decisions.md); Save writes them, and the
//! status and the issues are read again. Not offered before the issues are read.

const std = @import("std");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const M = journey.M;
const t = journey.t;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;
const expectEqualDeep = std.testing.expectEqualDeep;
const gitdesk_texts = M.texts.en;
const gitdesk_app = @import("gitdesk_app");
const refusals = @import("gitdesk_machine").refusals;

const ada: t.Author = .{ .name = "Ada Lovelace", .email = "ada@example.com", .time = 1794839400, .offset = 60 };

/// Two mirrors, codeberg the default, and three issues: two with an id on codeberg, one of them with
/// one on github too, and one on neither.
const example: t.Issues = .{
    .issues = &.{
        issue("d1000000-0000-4000-8000-000000000001", &.{.{ .mirror = "codeberg", .label = "cb", .number = 4 }}),
        issue("d2000000-0000-4000-8000-000000000002", &.{
            .{ .mirror = "codeberg", .label = "cb", .number = 5 },
            .{ .mirror = "github", .label = "github", .number = 7 },
        }),
        issue("d3000000-0000-4000-8000-000000000003", &.{}),
    },
    .workflowStates = &.{ "backlog", "in-progress" },
    .configuredStates = 2,
    .workflowSource = .file,
    .mirrors = &.{
        .{ .name = "codeberg", .address = "forgejo:acme/app", .alias = "cb", .isDefault = true, .trusted = true },
        .{ .name = "github", .address = "github:acme/app", .trusted = true },
    },
};

/// An open issue of `id`, by Ada, with the ids `ids` on the forges.
fn issue(comptime id: []const u8, ids: []const t.ForgeId) t.Issue {
    return .{ .id = id, .shortId = id[0..7], .title = id[0..2], .state = .open, .forgeIds = ids, .author = ada };
}

/// A session whose window shows the issues of `read` laid out as `layout`, with Edit Mirrors
/// opened: the area's button and Issue › Edit Mirrors… send the same action.
fn openedAs(read: t.Issues, layout: t.IssuesLayout) !*Journey {
    const j = try Journey.start(.{ .issues = read });
    errdefer j.destroy();
    j.send(.@"area.select", .{ .area = .issues });
    try j.readHeadFiles(&.{});
    j.send(.@"issues.layout", .{ .issuesLayout = layout });
    try expect(try j.can(.@"issues.mirrors.open"));
    j.send(.@"issues.mirrors.open", {});
    try j.expectStack(&.{ .IssuesView, .EditMirrorsDialog });
    return j;
}

fn opened(read: t.Issues) !*Journey {
    return openedAs(read, .board);
}

fn dialog(j: *Journey) !t.EditMirrorsModel {
    return j.modelOf(.EditMirrorsDialog);
}

/// The rows of the form as they are.
fn rowsOf(j: *Journey) ![]t.MirrorRow {
    const rows = (try j.form(.EditMirrorsDialog)).fields.mirrors.?;
    return j.arena.allocator().dupe(t.MirrorRow, rows);
}

/// The names of the rows of the dialog, in their order.
fn names(j: *Journey) ![]const []const u8 {
    const rows = (try dialog(j)).mirrors;
    const out = try j.arena.allocator().alloc([]const u8, rows.len);
    for (out, rows) |*name, row| name.* = row.name;
    return out;
}

fn expectNames(j: *Journey, expected: []const []const u8) !void {
    try expectEqualDeep(expected, try names(j));
}

/// The list edited as a shell sends a row edited in place: every row as the form holds it, and the
/// row at `at` as `row`.
fn editRow(j: *Journey, at: usize, row: t.MirrorRow) !void {
    const rows = try rowsOf(j);
    rows[at] = row;
    j.edit(.{ .EditMirrorsDialog = .{ .mirrors = rows } });
}

/// The row at `at` of the form, its address `address`.
fn withAddress(j: *Journey, at: usize, address: []const u8) !t.MirrorRow {
    var row = (try rowsOf(j))[at];
    row.address = address;
    return row;
}

/// The refusal's words, as the app core says them in English.
fn words(j: *Journey, refusal: t.MirrorRefusal) ![]const u8 {
    return gitdesk_app.texts.mirrorRefusal(j.arena.allocator(), .english, refusal);
}

/// The failure the executor refuses an edit of the mirrors with, for `refusal`: the error of its
/// reason, and the name refused as its cause.
fn refusedWith(refusal: t.MirrorRefusal) journey.Rt.OpError {
    return .{ .name = refusals.mirrorError(refusal.reason), .cause = refusal.name };
}

test "Edit Mirrors opens from the area with the mirrors of .gitissuez, and how many issues show their ids" {
    const j = try opened(example);
    defer j.destroy();
    const model = try dialog(j);
    try expectEqualStrings(gitdesk_texts.edit_mirrors, model.title);
    try expectEqualStrings(gitdesk_texts.save_mirrors, model.primary);
    try expectNames(j, &.{ "codeberg", "github" });
    const codeberg = model.mirrors[0];
    try expect(!codeberg.added);
    try expectEqualStrings("forgejo:acme/app", codeberg.address);
    try expectEqualStrings("cb", codeberg.alias);
    try expect(codeberg.isDefault and !model.mirrors[1].isDefault);
    try expectEqual(2, codeberg.issues);
    try expectEqual(1, model.mirrors[1].issues);
    try expectEqual(null, codeberg.asksForge);
    try expectEqual(null, codeberg.refused);
    try expect(model.picksDefault);
    try expectEqual(null, model.note);
    // The forges a row is asked for, as the terminal UI offers them.
    try expectEqual(3, model.forges.len);
    try expectEqual(t.MirrorForge.forgejo, model.forges[0].forge);
    try expectEqualStrings("Forgejo (Codeberg's)", model.forges[0].title);
    try expectEqualStrings("GitHub Enterprise", model.forges[2].title);
    // As it opened, it saves nothing: quiet, with nothing to show.
    const form = try j.form(.EditMirrorsDialog);
    try expect(!form.valid());
    try expectEqual(null, form.errors.mirrors);
}

test "Issue › Edit Mirrors… opens it over the list as over the board" {
    const j = try openedAs(example, .list);
    defer j.destroy();
    try expectNames(j, &.{ "codeberg", "github" });
}

test "a mirror added is named after the host of its address, until a name is typed, and asks the forge of a host" {
    const j = try opened(example);
    defer j.destroy();
    // + adds a row, last, with no address and the name proposed for none.
    j.send(.@"issues.mirrors.add", {});
    try expectNames(j, &.{ "codeberg", "github", "forge" });
    var model = try dialog(j);
    try expect(model.mirrors[2].added);
    try expectEqual(0, model.mirrors[2].issues);
    try expectEqual(false, model.mirrors[2].isDefault);
    const no_address = try words(j, .{ .reason = .invalidAddress });
    try expectEqualStrings("a mirror has no address", no_address);
    try expectEqualStrings(no_address, model.mirrors[2].refused.?);
    try expectEqualStrings(no_address, (try j.form(.EditMirrorsDialog)).errors.mirrors.?);

    // Its address typed: the name follows the host, a name no row has.
    try editRow(j, 2, try withAddress(j, 2, "https://codeberg.org/acme/web"));
    try expectNames(j, &.{ "codeberg", "github", "codeberg-2" });
    try editRow(j, 2, try withAddress(j, 2, "https://git.example.com/acme/app"));
    try expectNames(j, &.{ "codeberg", "github", "example" });
    // A host no forge is known for asks which runs it, and is refused until one is picked.
    model = try dialog(j);
    try expectEqualStrings("git.example.com", model.mirrors[2].asksForge.?);
    const which = try words(j, .{ .reason = .unknownForge, .name = "git.example.com" });
    try expectEqualStrings(which, model.mirrors[2].refused.?);
    var row = (try rowsOf(j))[2];
    row.forge = .forgejo;
    row.alias = "ex";
    try editRow(j, 2, row);
    model = try dialog(j);
    try expectEqual(t.MirrorForge.forgejo, model.mirrors[2].forge.?);
    try expectEqualStrings("ex", model.mirrors[2].alias);
    try expectEqual(null, model.mirrors[2].refused);
    try expect((try j.form(.EditMirrorsDialog)).valid());

    // The default picked: that row, and no other.
    j.send(.@"issues.mirrors.default", .{ .mirror = 2 });
    model = try dialog(j);
    try expect(!model.mirrors[0].isDefault and !model.mirrors[1].isDefault and model.mirrors[2].isDefault);
    const rows = try rowsOf(j);
    try expect(!rows[0].isDefault and rows[2].isDefault);

    // A name typed stays as the address changes.
    row = (try rowsOf(j))[2];
    row.name = "mine";
    try editRow(j, 2, row);
    try editRow(j, 2, try withAddress(j, 2, "github:acme/tools"));
    try expectNames(j, &.{ "codeberg", "github", "mine" });
    // A mirror of the file keeps its name whatever its address.
    try editRow(j, 1, try withAddress(j, 1, "https://gitea.com/acme/app"));
    try expectNames(j, &.{ "codeberg", "github", "mine" });
}

test "a mirror removed says how many issues show its ids no more, and the one left is the default" {
    const j = try opened(example);
    defer j.destroy();
    j.send(.@"issues.mirrors.remove", .{ .mirror = 0 });
    try expectNames(j, &.{"github"});
    const model = try dialog(j);
    try expectEqualStrings(
        "2 issues have ids on codeberg, which Save removes: the list shows them no more, and the issues " ++
            "stay, here and there.",
        model.note.?,
    );
    // The only mirror is the default, and none is picked.
    try expect(model.mirrors[0].isDefault);
    try expect(!model.picksDefault);
    try expect((try j.form(.EditMirrorsDialog)).valid());
    // Every mirror removed: a list of none is one Save writes.
    j.send(.@"issues.mirrors.remove", .{ .mirror = 0 });
    try expectNames(j, &.{});
    try expectEqualStrings(
        "2 issues have ids on codeberg and github, which Save removes: the list shows them no more, and the " ++
            "issues stay, here and there.",
        (try dialog(j)).note.?,
    );
    try expect((try j.form(.EditMirrorsDialog)).valid());
}

test "a name or an alias another row has is refused on its row in the executor's words" {
    const j = try opened(example);
    defer j.destroy();
    j.send(.@"issues.mirrors.add", {});
    var row = try withAddress(j, 2, "https://codeberg.org/acme/web");
    row.name = "github";
    try editRow(j, 2, row);
    var model = try dialog(j);
    const taken = try words(j, .{ .reason = .repeated, .name = "github" });
    try expectEqualStrings("github names two mirrors", taken);
    try expectEqualStrings(taken, model.mirrors[2].refused.?);
    try expectEqual(null, model.mirrors[0].refused);
    var form = try j.form(.EditMirrorsDialog);
    try expect(!form.valid());
    try expectEqualStrings(taken, form.errors.mirrors.?);

    // Its own name, and an alias another row has: the alias is refused.
    row.name = " web ";
    row.alias = "CB";
    try editRow(j, 2, row);
    model = try dialog(j);
    try expectEqualStrings(try words(j, .{ .reason = .repeated, .name = "CB" }), model.mirrors[2].refused.?);
    // A name that is none.
    row.alias = "";
    row.name = "2web";
    try editRow(j, 2, row);
    try expectEqualStrings(
        try words(j, .{ .reason = .invalidName, .name = "2web" }),
        (try dialog(j)).mirrors[2].refused.?,
    );
    row.name = "web";
    try editRow(j, 2, row);
    form = try j.form(.EditMirrorsDialog);
    try expect(form.valid());
    try expectEqual(null, form.errors.mirrors);
}

/// The request Save made.
fn written(j: *Journey) !t.MirrorsEdit {
    return (try j.request(.@"Op.EditMirrors")).request.@"Op.EditMirrors";
}

const third = "d3000000-0000-4000-8000-000000000003";

test "Save writes a mirror added, and the status and the issues read again show its alias" {
    const j = try openedAs(example, .list);
    defer j.destroy();
    try expect(!try j.can(.@"dialog.submit"));
    j.send(.@"issues.mirrors.add", {});
    var row = try withAddress(j, 2, " https://codeberg.org/acme/web ");
    row.alias = " web ";
    try editRow(j, 2, row);
    try expectNames(j, &.{ "codeberg", "github", "codeberg-2" });

    j.send(.@"dialog.submit", {});
    // The rows as the list holds them, each without the white space around it.
    const request = try written(j);
    try expectEqual(3, request.mirrors.len);
    try expectEqualDeep(t.MirrorRow{
        .name = "codeberg",
        .address = "forgejo:acme/app",
        .alias = "cb",
        .isDefault = true,
    }, request.mirrors[0]);
    try expectEqualDeep(t.MirrorRow{ .name = "github", .address = "github:acme/app" }, request.mirrors[1]);
    try expectEqualDeep(t.MirrorRow{
        .name = "codeberg-2",
        .address = "https://codeberg.org/acme/web",
        .alias = "web",
    }, request.mirrors[2]);
    try expectEqualStrings("Saving the mirrors\u{2026}", (try j.busy()).?);
    try j.answer(.@"Op.EditMirrors", .{ .@"Git.EditMirrors" = {} });
    // `.gitissuez` is a file of the working tree: the status that lists it is read, and the window
    // takes it.
    const after = j.status(.{ .changes = &.{.{ .path = ".gitissuez", .kind = .modified }} });
    try j.answer(.@"Op.EditMirrors", .{ .@"Git.Status" = after });
    try expectEqual(after.version, j.app.status.get().?.version);
    // The issues are read again, whose ids on the forges follow the file, and the dialog closes.
    try expectEqualStrings("Reading the issues\u{2026}", (try j.busy()).?);
    var read = example;
    read.mirrors = &.{
        example.mirrors[0],
        example.mirrors[1],
        .{ .name = "codeberg-2", .address = "https://codeberg.org/acme/web", .alias = "web", .trusted = true },
    };
    read.issues = &.{
        example.issues[0],
        example.issues[1],
        issue(third, &.{.{ .mirror = "codeberg-2", .label = "web", .number = 9 }}),
    };
    try j.answer(.@"Op.EditMirrors", .{ .@"Git.Issues" = read });
    try expectEqual(0, j.unresolved());
    try j.expectStack(&.{.IssuesView});
    const rows = (try j.modelOf(.IssuesView)).rows.?;
    const shown = for (rows) |shown_row| {
        if (std.mem.eql(u8, shown_row.id, third)) break shown_row;
    } else return error.TestIssueNotListed;
    try expectEqualStrings("web#9", shown.forgeIds.?);
    // It opens again with the mirrors as the file has them now.
    j.send(.@"issues.mirrors.open", {});
    try expectNames(j, &.{ "codeberg", "github", "codeberg-2" });
    try expect(!(try dialog(j)).mirrors[2].added);
    try expect(!(try j.form(.EditMirrorsDialog)).valid());
}

test "Save writes a mirror removed, and the issues read again show its ids no more" {
    const j = try opened(example);
    defer j.destroy();
    j.send(.@"issues.mirrors.remove", .{ .mirror = 0 });
    j.send(.@"dialog.submit", {});
    const request = try written(j);
    try expectEqual(1, request.mirrors.len);
    try expectEqualStrings("github", request.mirrors[0].name);
    // The write's report comes again once the call reads the status, and is refused as stale.
    try j.answerTwice(.@"Op.EditMirrors", .{ .@"Git.EditMirrors" = {} });
    try j.answer(.@"Op.EditMirrors", .{ .@"Git.Status" = j.status(.{}) });
    var read = example;
    read.mirrors = &.{.{ .name = "github", .address = "github:acme/app", .isDefault = true, .trusted = true }};
    read.issues = &.{
        issue("d1000000-0000-4000-8000-000000000001", &.{}),
        issue("d2000000-0000-4000-8000-000000000002", &.{.{ .mirror = "github", .label = "github", .number = 7 }}),
        issue(third, &.{}),
    };
    try j.answer(.@"Op.EditMirrors", .{ .@"Git.Issues" = read });
    try expectEqual(0, j.unresolved());
    try j.expectStack(&.{.IssuesView});
    j.send(.@"issues.mirrors.open", {});
    try expectNames(j, &.{"github"});
    try expectEqual(1, (try dialog(j)).mirrors[0].issues);
}

test "a row the executor refuses keeps the dialog open with its words on the row, until the list changes" {
    const j = try opened(example);
    defer j.destroy();
    j.send(.@"issues.mirrors.add", {});
    // A host a forge is known for, and no repository on it: the executor reads the address.
    try editRow(j, 2, try withAddress(j, 2, "https://codeberg.org/acme"));
    try expect((try j.form(.EditMirrorsDialog)).valid());
    j.send(.@"dialog.submit", {});
    const no_repository_refusal: t.MirrorRefusal = .{ .reason = .invalidAddress, .name = "https://codeberg.org/acme" };
    const no_repository = try words(j, no_repository_refusal);
    try j.failWith(.@"Op.EditMirrors", refusedWith(no_repository_refusal), j.status(.{}));
    // The issues are read again, the write written or not.
    try j.answer(.@"Op.EditMirrors", .{ .@"Git.Issues" = example });
    try expectEqual(0, j.unresolved());
    // The dialog stays, with what it holds, and no error shows but its row's.
    try j.expectStack(&.{ .IssuesView, .EditMirrorsDialog });
    try expectEqual(null, (try j.shown()).@"error");
    var model = try dialog(j);
    try expectEqualStrings(no_repository, model.mirrors[2].refused.?);
    try expectEqual(null, model.mirrors[0].refused);
    try expectEqual(null, model.mirrors[1].refused);
    var form = try j.form(.EditMirrorsDialog);
    try expect(!form.valid());
    try expectEqualStrings(no_repository, form.errors.mirrors.?);

    // Its address edited, Save is offered again: the executor reads it again.
    try editRow(j, 2, try withAddress(j, 2, "https://codeberg.org/acme/app"));
    model = try dialog(j);
    try expectEqual(null, model.mirrors[2].refused);
    try expect((try j.form(.EditMirrorsDialog)).valid());
    // The repository of a mirror of the file: refused on the second, the row added.
    j.send(.@"dialog.submit", {});
    const same_refusal: t.MirrorRefusal = .{ .reason = .sameRepository, .name = "codeberg-2" };
    const same = try words(j, same_refusal);
    try j.failWith(.@"Op.EditMirrors", refusedWith(same_refusal), j.status(.{}));
    try j.answer(.@"Op.EditMirrors", .{ .@"Git.Issues" = example });
    try j.expectStack(&.{ .IssuesView, .EditMirrorsDialog });
    model = try dialog(j);
    try expectEqualStrings(same, model.mirrors[2].refused.?);
    try expectEqual(null, model.mirrors[0].refused);
    form = try j.form(.EditMirrorsDialog);
    try expectEqualStrings(same, form.errors.mirrors.?);

    // Closed and opened again, the dialog holds the mirrors of the file, and no refusal.
    j.send(.@"dialog.cancel", {});
    j.send(.@"issues.mirrors.open", {});
    try expectNames(j, &.{ "codeberg", "github" });
    try expectEqual(null, (try j.form(.EditMirrorsDialog)).errors.mirrors);
}

test "a refusal of the executor of no row keeps the dialog open, and says why under the list" {
    // The form refuses these before Save; the executor refuses them so too, each with its error.
    const of_no_row = [_]t.MirrorRefusal{
        .{ .reason = .unnamed },
        .{ .reason = .invalidName, .name = "2web" },
        .{ .reason = .invalidAlias, .name = "g h" },
        .{ .reason = .repeated, .name = "cb" },
        .{ .reason = .unknownForge, .name = "git.example.com" },
        .{ .reason = .defaults },
    };
    for (of_no_row) |refusal| {
        const j = try opened(example);
        defer j.destroy();
        j.send(.@"issues.mirrors.remove", .{ .mirror = 1 });
        j.send(.@"dialog.submit", {});
        try j.failWith(.@"Op.EditMirrors", refusedWith(refusal), j.status(.{}));
        try j.answer(.@"Op.EditMirrors", .{ .@"Git.Issues" = example });
        try expectEqual(0, j.unresolved());
        try j.expectStack(&.{ .IssuesView, .EditMirrorsDialog });
        try expectEqual(null, (try j.shown()).@"error");
        for ((try dialog(j)).mirrors) |row| try expectEqual(null, row.refused);
        const form = try j.form(.EditMirrorsDialog);
        try expect(!form.valid());
        try expectEqualStrings(try words(j, refusal), form.errors.mirrors.?);
    }
}

test "a write that fails otherwise says why over the dialog" {
    const j = try opened(example);
    defer j.destroy();
    j.send(.@"issues.mirrors.remove", .{ .mirror = 1 });
    j.send(.@"dialog.submit", {});
    const refusal = try words(j, .{ .reason = .noWorkTree });
    try j.failWith(.@"Op.EditMirrors", refusedWith(.{ .reason = .noWorkTree }), j.status(.{}));
    try j.answer(.@"Op.EditMirrors", .{ .@"Git.Issues" = example });
    try expectEqual(0, j.unresolved());
    // The dialog stays under the error, with what it holds, as Edit Columns does.
    try j.expectStack(&.{ .IssuesView, .EditMirrorsDialog, .ErrorDialog });
    const shown = try j.modelOf(.ErrorDialog);
    try expectEqualStrings("Couldn't Save the Mirrors", shown.title);
    try expectEqualStrings(refusal, shown.message);
}

test "Cancel writes nothing, and the dialog opens again with the mirrors as they are" {
    const j = try opened(example);
    defer j.destroy();
    j.send(.@"issues.mirrors.add", {});
    j.send(.@"issues.mirrors.remove", .{ .mirror = 0 });
    j.send(.@"dialog.cancel", {});
    try expectEqual(0, j.unresolved());
    try j.expectStack(&.{.IssuesView});
    j.send(.@"issues.mirrors.open", {});
    try expectNames(j, &.{ "codeberg", "github" });
    try expect(!(try j.form(.EditMirrorsDialog)).valid());
}

test "a row the list has not, or the default picked again, does nothing and says nothing" {
    const j = try opened(example);
    defer j.destroy();
    j.send(.@"issues.mirrors.remove", .{ .mirror = 2 });
    j.send(.@"issues.mirrors.default", .{ .mirror = 0 });
    j.send(.@"issues.mirrors.default", .{ .mirror = 5 });
    try expectEqual(0, j.unresolved());
    try j.expectStack(&.{ .IssuesView, .EditMirrorsDialog });
    try expectEqual(null, (try j.shown()).@"error");
    try expectNames(j, &.{ "codeberg", "github" });
    try expect(!(try j.form(.EditMirrorsDialog)).valid());
}

test "Edit Mirrors is not offered before the issues are read" {
    const j = try Journey.begin();
    defer j.destroy();
    const options: journey.Options = .{};
    try j.gitFound(options.git);
    try j.answer(.@"Op.LoadAppState", .{ .@"State.Read" = j.saved(options) });
    const identity: t.Identity = .{ .name = "Ada", .email = "ada@example.com" };
    try j.answer(.@"Op.LoadAppState", .{ .@"Git.Identity" = .{ .identity = identity } });
    try j.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = j.status(.{}) });
    try j.fail(.@"Op.ReadIssues", .{ .name = .@"Git.Failed", .cause = "git issue said no" });
    // The area reads them as it shows; until they are read, the mirrors are not known.
    j.send(.@"area.select", .{ .area = .issues });
    try j.readHeadFiles(&.{});
    try expect(!try j.can(.@"issues.mirrors.open"));
    try expectEqualStrings("The issues are not read yet", (try j.withheld(.@"issues.mirrors.open")).?.why);
    try j.answer(.@"Op.ShowIssues", .{ .@"Git.Issues" = example });
    try expect(try j.can(.@"issues.mirrors.open"));
}

/// The app's actions, which the dialog takes as every view does, and the app become active again,
/// which reads the status under it.
const of_the_app = [_]M.Action{
    .@"window.close",
    .@"app.quit",
    .@"app.settings.open",
    .@"app.about.open",
    .@"window.new",
    .@"help.open",
    .@"app.error.dismiss",
    .@"app.keyboardShortcuts.open",
    .@"app.log.open",
    .@"app.openRequest",
    .@"app.openFolder",
    .@"app.activated",
};

test "the dialog Edit Mirrors takes the app's actions" {
    inline for (of_the_app) |action| {
        const j = try opened(example);
        defer j.destroy();
        try expect(try j.can(action));
        j.send(action, switch (action) {
            .@"help.open" => .{ .topic = .userGuides },
            .@"app.openRequest" => .{ .url = "x-gitdesk://open?path=" ++ journey.demo },
            .@"app.openFolder" => .{ .path = journey.demo },
            else => {},
        });
    }
}
