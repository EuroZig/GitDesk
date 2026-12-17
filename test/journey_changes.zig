//! Journeys: the changes of a repository. Selecting a file loads its diff,
//! files are included in or left out of the next commit, and the commit
//! form makes the commit.

const std = @import("std");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const t = journey.t;
const M = journey.M;
const linesOf = journey.linesOf;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;
const expectEqualSlices = std.testing.expectEqualSlices;

/// A diff of `path` without lines.
fn diffOf(path: ?[]const u8) t.LoadedDiff {
    return .{ .path = path };
}

/// The newest Op.LoadDiff reads `diff`, then the status of `demo`, unchanged.
fn showDiff(j: *Journey, diff: t.LoadedDiff) !void {
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Diff" = diff });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Status" = j.status(.{}) });
}

/// The newest Op.RefreshStatus reads `status`, then `diff` if it asks for the diff that is shown,
/// then the issues, of which `demo` keeps none.
fn refreshWith(j: *Journey, status: t.Status, diff: ?t.LoadedDiff) !void {
    const id = try j.idOf(.@"Op.RefreshStatus");
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = status });
    const asks = if (j.rt.request(id)) |r| r.waitsFor() == .@"Git.Diff" else false;
    if (asks) try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Diff" = diff orelse return error.TestDiffAskedFor });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = .{} });
}

/// The newest Op.TrackWithLfs writes `.gitattributes`, reads `status`, then `diff` if it asks for
/// the diff that is shown.
fn trackedWith(j: *Journey, status: t.Status, diff: t.LoadedDiff) !void {
    const id = try j.idOf(.@"Op.TrackWithLfs");
    try j.answer(.@"Op.TrackWithLfs", .{ .@"Git.LfsTrack" = {} });
    try j.answer(.@"Op.TrackWithLfs", .{ .@"Git.Status" = status });
    const asks = if (j.rt.request(id)) |r| r.waitsFor() == .@"Git.Diff" else false;
    if (asks) try j.answer(.@"Op.TrackWithLfs", .{ .@"Git.Diff" = diff });
}

test "selecting a file highlights it at once and asks for its diff" {
    const j = try Journey.start(.{});
    defer j.destroy();
    try expect(!try j.can(.@"diff.expand"));
    j.send(.@"changes.file.select", .{ .path = "app.js" });

    const request = try j.request(.@"Op.LoadDiff");
    try expectEqualStrings("app.js", request.request.@"Op.LoadDiff".extent.plain.working.path);
    try expectEqualStrings(journey.demo, request.subject.?.repository.?);
    // The diff the call asks for is the one its request names.
    try expectEqualStrings("app.js", (try j.step(.@"Op.LoadDiff", .@"Git.Diff")).of().path().?);
    var model = (try j.shown()).top().view_model.ChangesView;
    try expect(model.files.?[0].selected and !model.files.?[1].selected); // before the diff arrives
    try expectEqual(.loading, model.diff);
    try j.expectRunning(&.{.@"Op.LoadDiff"});
    try expectEqualStrings("app.js", j.app.selection.file.get().?);

    // Loading a diff asks for `Git.Diff`, then `Git.Status`. A second report of the diff comes
    // late, and changes nothing.
    try j.answerTwice(.@"Op.LoadDiff", .{ .@"Git.Diff" = two_hunks });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Status" = j.status(.{}) });
    try j.expectSteps(&.{ .@"Git.Diff", .@"Git.Status" });
    model = (try j.shown()).top().view_model.ChangesView;
    try expectEqualStrings("app.js", (try linesOf(model)).path);
    try expectEqualStrings("app.js", (try linesOf(model)).name);
    // The header of each hunk has the controls of the lines hidden above it: of the first hunk one
    // that grows it up, of the second, 36 lines under the first, one that grows the first down and
    // one that grows it up. The row after the last hunk grows it down.
    const rows = (try linesOf(model)).lines.items;
    try expectEqual(.up, rows[0].expansion);
    try expectEqual(.{ .both, 1, 0 }, .{ rows[9].expansion, rows[9].hunk, rows[9].above });
    const end = (try linesOf(model)).end.?;
    try expectEqual(.{ .down, 1 }, .{ end.expansion, end.above });
    try j.expectRunning(&.{});
    try expect(try j.can(.@"diff.expand"));
}

/// A diff of `app.js` with two hunks: the lines 7 to 13 and 50 to 57 of the new file, each of
/// which grows both ways.
const two_hunks: t.LoadedDiff = .{
    .path = "app.js",
    .hunks = &.{
        .{
            .header = "@@ -7,7 +7,7 @@ function main() {",
            .oldStart = 7,
            .oldLines = 7,
            .newStart = 7,
            .newLines = 7,
            .growsUp = true,
            .growsDown = true,
            .lines = &.{
                .{ .kind = .context, .oldLine = 7, .newLine = 7, .text = "  const a = 1;" },
                .{ .kind = .context, .oldLine = 8, .newLine = 8, .text = "  const b = 2;" },
                .{ .kind = .context, .oldLine = 9, .newLine = 9, .text = "" },
                .{ .kind = .removed, .oldLine = 10, .text = "  return a;" },
                .{ .kind = .added, .newLine = 10, .text = "  return a + b;" },
                .{ .kind = .context, .oldLine = 11, .newLine = 11, .text = "}" },
                .{ .kind = .context, .oldLine = 12, .newLine = 12, .text = "" },
                .{ .kind = .context, .oldLine = 13, .newLine = 13, .text = "main();" },
            },
        },
        .{
            .header = "@@ -50,7 +50,8 @@",
            .oldStart = 50,
            .oldLines = 7,
            .newStart = 50,
            .newLines = 8,
            .growsUp = true,
            .growsDown = true,
            .lines = &.{
                .{ .kind = .context, .oldLine = 50, .newLine = 50, .text = "// end" },
                .{ .kind = .added, .newLine = 51, .text = "// really", .noNewline = true },
            },
        },
    },
};

/// The first hunk of `two_hunks`, the file's only one, shown with every line of its file around it.
const whole_hunk: [1]t.DiffHunk = whole: {
    var hunk = two_hunks.hunks[0];
    hunk.growsUp = false;
    hunk.growsDown = false;
    break :whole .{hunk};
};

test "the lines of a diff are kept, and the view lists them as rows" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, two_hunks);
    const diff = try linesOf((try j.shown()).top().view_model.ChangesView);
    try expectEqual(12, diff.lines.total); // two headers and ten lines
    try expectEqual(12, diff.lines.items.len);
    const rows = diff.lines.items;
    try expectEqual(.hunk, rows[0].kind);
    try expectEqualStrings("@@ -7,7 +7,7 @@ function main() {", rows[0].text);
    try expectEqual(.{ .removed, 10, null }, .{ rows[4].kind, rows[4].oldLine, rows[4].newLine });
    try expectEqual(.{ .added, null, 10 }, .{ rows[5].kind, rows[5].oldLine, rows[5].newLine });
    try expectEqualStrings("  return a + b;", rows[5].text);
    try expectEqual(.{ .hunk, 1 }, .{ rows[9].kind, rows[9].hunk });
    try expect(rows[11].noNewline);

    // Any range of them, through `slice`.
    const a = j.arena.allocator();
    const range = j.slice(a, .diffLines, 8, 3, null).?;
    try expectEqual(3, range.len);
    try expectEqualStrings("main();", range[0].diffLines.text);
    try expectEqual(.hunk, range[1].diffLines.kind);
    try expectEqual(0, j.slice(a, .diffLines, 12, 5, null).?.len);

    // Another file is selected: its lines are gone until its diff arrives.
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    try expectEqual(.loading, (try j.shown()).top().view_model.ChangesView.diff);
    try expectEqual(null, j.slice(a, .diffLines, 0, 5, null));
    try showDiff(j, .{ .path = "notes.txt", .content = .binary });
    try expectEqual(.binary, (try j.shown()).top().view_model.ChangesView.diff);

    // A file stored with Git LFS shows no lines of its pointer: its sizes are said in their place.
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, .{ .path = "app.js", .content = .lfs, .lfsSizes = .{ .before = 1024, .after = 1536 } });
    const lfs = (try j.shown()).top().view_model.ChangesView.diff.lfs;
    try expectEqualStrings("This file is stored with Git LFS\nSize: 1 KiB \u{2192} 1.5 KiB", lfs.text);
}

test "the view model says what the diff area shows" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const area = struct {
        fn of(at: *const Journey) !std.meta.Tag(t.DiffArea) {
            return std.meta.activeTag((try at.shown()).top().view_model.ChangesView.diff);
        }
    }.of;
    try expectEqual(.nothingSelected, try area(j));
    // What a shell shows in place of the rows is the text of the case.
    try expectEqualStrings("Select a file to see its changes", t.DiffArea.text(try area(j), .english));
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try expectEqual(.loading, try area(j)); // until the diff arrives
    try expectEqualStrings("Loading the changes\u{2026}", t.DiffArea.text(try area(j), .english));
    try showDiff(j, two_hunks);
    try expectEqual(.lines, try area(j));
    try expectEqualStrings("", t.DiffArea.text(try area(j), .english)); // the rows say it

    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    try showDiff(j, diffOf("notes.txt"));
    try expectEqual(.noLinesChanged, try area(j));
    try expectEqualStrings("No lines changed", t.DiffArea.text(try area(j), .english));

    const kinds = [_]struct { t.DiffContent, std.meta.Tag(t.DiffArea), []const u8 }{
        .{ .binary, .binary, "This is a binary file" },
        .{ .tooLong, .tooLong, "This diff is too long to show" },
    };
    for (kinds) |kind| {
        j.send(.@"changes.file.select", .{ .path = "notes.txt" });
        try showDiff(j, .{ .path = "notes.txt", .content = kind[0] });
        try expectEqual(kind[1], try area(j));
        try expectEqualStrings(kind[2], t.DiffArea.text(try area(j), .english));
    }

    // The file is no change any more, and neither is any other.
    j.notify(.{ .status = j.status(.{ .changes = &.{} }) });
    try expectEqual(.noChanges, try area(j));
    try expectEqualStrings("No local changes", t.DiffArea.text(try area(j), .english));
}

test "a diff warns over its rows of a bidirectional control and of the line endings git converts" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const bidi = "This diff contains bidirectional Unicode text that may be interpreted or compiled " ++
        "differently than what appears below. To review, open the file in an editor that reveals hidden " ++
        "Unicode characters.";
    const endings = "This file uses 'LF' line endings, but Git is configured to convert them to 'CRLF' the " ++
        "next time the file is checked out.";
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, two_hunks);
    try expectEqual(0, (try linesOf((try j.shown()).top().view_model.ChangesView)).warnings.len);

    // Both, the bidirectional control first, as GitHub Desktop orders them.
    var warned = two_hunks;
    warned.hiddenBidi = true;
    warned.lineEndings = .{ .has = .lf, .becomes = .crlf };
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, warned);
    var warnings = (try linesOf((try j.shown()).top().view_model.ChangesView)).warnings;
    try expectEqual(2, warnings.len);
    try expectEqualStrings(bidi, warnings[0]);
    try expectEqualStrings(endings, warnings[1]);

    // The diff of a commit's file and of the stash's warn as a change's does.
    var commit = two_hunks;
    commit.hiddenBidi = true;
    const app_js: []const t.ChangedFile = &.{.{ .path = "app.js", .kind = .modified }};
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.select", .{ .shas = &.{"b2"} });
    try j.finishRead(.@"Op.LoadDiff", .{ .@"Git.Diff" = .{ .files = app_js } }, j.status(.{}));
    j.send(.@"commitFile.select", .{ .path = "app.js" });
    try j.finishRead(.@"Op.LoadDiff", .{ .@"Git.Diff" = commit }, j.status(.{}));
    warnings = (try j.modelOf(.HistoryView)).diff.lines.warnings;
    try expectEqual(1, warnings.len);
    try expectEqualStrings(bidi, warnings[0]);

    const status = j.status(.{ .stashes = journey.main_stash });
    j.notify(.{ .status = status });
    try j.showStash(app_js);
    j.send(.@"stashFile.select", .{ .path = "app.js" });
    try j.finishRead(.@"Op.LoadDiff", .{ .@"Git.Diff" = commit }, status);
    warnings = (try j.modelOf(.StashView)).diff.lines.warnings;
    try expectEqual(1, warnings.len);
    try expectEqualStrings(bidi, warnings[0]);
}

test "the diff of an image shows its versions, compared as the tabs over them choose" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const image = struct {
        fn of(bytes: u64) t.Image {
            return .{ .format = .png, .base64 = "iVBORw0KGgo=", .bytes = bytes, .key = bytes };
        }
    }.of;
    const diffOfImage = struct {
        fn of(at: *const Journey) !t.ImageDiffView {
            return (try at.shown()).top().view_model.ChangesView.diff.image;
        }
    }.of;
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    try showDiff(j, .{ .path = "notes.txt", .content = .image, .oldImage = image(2048), .newImage = image(1024) });
    // Side by side at first, each with its size, and the change of the size under both.
    var shown = try diffOfImage(j);
    try expectEqualStrings("notes.txt", shown.name);
    try expectEqualStrings("iVBORw0KGgo=", shown.previous.?.image.base64);
    try expectEqualStrings("Deleted", shown.previous.?.title);
    try expectEqualStrings("Added", shown.current.?.title);
    try expectEqualStrings("Size: 1 KiB", shown.current.?.caption.?);
    try expectEqual(.twoUp, shown.compare);
    try expectEqualStrings("Diff: -1 KiB (50%)", shown.sizeChange.?);
    try expectEqual(.shrank, shown.sizeChanged);

    // A swipe shows no sizes. The tab chosen is saved, beside how diffs are shown, as the layout
    // is (ADR 0302).
    try expect(try j.can(.@"diff.image.compare"));
    j.send(.@"diff.image.compare", .{ .compare = .swipe });
    const saving = try j.step(.@"Op.CompareImages", .@"State.ShowDiffs");
    try expectEqual(t.DiffSettings{ .layout = .unified, .hideWhitespace = false, .imageCompare = .swipe }, saving);
    try j.answer(.@"Op.CompareImages", .{ .@"State.ShowDiffs" = {} });
    try expectEqual(0, j.unresolved());
    shown = try diffOfImage(j);
    try expectEqual(.swipe, shown.compare);
    try expectEqual(null, shown.previous.?.caption);
    try expectEqual(null, shown.sizeChange);

    // An image added is compared with nothing: the tabs are gone, and its size shows.
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    try showDiff(j, .{ .path = "notes.txt", .content = .image, .newImage = image(10) });
    shown = try diffOfImage(j);
    try expectEqual(null, shown.previous);
    try expectEqual(null, shown.compare);
    try expectEqualStrings("Size: 10 B", shown.current.?.caption.?);
    try expect(!try j.can(.@"diff.image.compare"));

    // The next image that changed is compared as the last was, as GitHub Desktop keeps the tab.
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    try showDiff(j, .{ .path = "notes.txt", .content = .image, .oldImage = image(1), .newImage = image(1) });
    try expectEqual(.swipe, (try diffOfImage(j)).compare);

    // A text file has no images to compare.
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, two_hunks);
    try expect(!try j.can(.@"diff.image.compare"));

    // A change of the layout keeps the tab in the saved state.
    j.send(.@"diffSettings.open", {});
    j.send(.@"diffSettings.layout.set", .{ .layout = .split });
    try expectEqual(.swipe, (try j.step(.@"Op.SaveDiffSettings", .@"State.ShowDiffs")).imageCompare);
    try j.answer(.@"Op.SaveDiffSettings", .{ .@"State.ShowDiffs" = {} });
    try expectEqual(0, j.unresolved());
}

test "the image of a commit's file and of the stash's are compared as a change's is" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const image: t.Image = .{ .format = .png, .base64 = "iVBORw0KGgo=", .bytes = 8, .key = 8 };
    const shown: t.LoadedDiff = .{ .path = "logo.png", .content = .image, .oldImage = image, .newImage = image };
    const logo: []const t.ChangedFile = &.{.{ .path = "logo.png", .kind = .modified }};
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.select", .{ .shas = &.{"b2"} });
    try j.finishRead(.@"Op.LoadDiff", .{ .@"Git.Diff" = .{ .files = logo } }, j.status(.{}));
    j.send(.@"commitFile.select", .{ .path = "logo.png" });
    try j.finishRead(.@"Op.LoadDiff", .{ .@"Git.Diff" = shown }, j.status(.{}));
    try expectEqual(.twoUp, (try j.modelOf(.HistoryView)).diff.image.compare);
    j.send(.@"diff.image.compare", .{ .compare = .swipe });
    try j.finishWith(.@"Op.CompareImages", j.status(.{}));
    try expectEqual(.swipe, (try j.modelOf(.HistoryView)).diff.image.compare);

    const status = j.status(.{ .stashes = journey.main_stash });
    j.notify(.{ .status = status });
    try j.showStash(logo);
    j.send(.@"stashFile.select", .{ .path = "logo.png" });
    try j.finishRead(.@"Op.LoadDiff", .{ .@"Git.Diff" = shown }, status);
    try j.expectStack(&.{.StashView});
    j.send(.@"diff.image.compare", .{ .compare = .onionSkin });
    try j.finishWith(.@"Op.CompareImages", status);
    try expectEqual(.onionSkin, (try j.modelOf(.StashView)).diff.image.compare);
}

test "the images are compared as the saved state says at the start, and as before where saving fails" {
    const j = try Journey.start(.{
        .diff = .{ .layout = .unified, .hideWhitespace = false, .imageCompare = .difference },
    });
    defer j.destroy();
    const image: t.Image = .{ .format = .png, .base64 = "iVBORw0KGgo=", .bytes = 8, .key = 8 };
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    try showDiff(j, .{ .path = "notes.txt", .content = .image, .oldImage = image, .newImage = image });
    const view = struct {
        fn of(at: *const Journey) !t.ImageDiffView {
            return (try at.shown()).top().view_model.ChangesView.diff.image;
        }
    }.of;
    try expectEqual(.difference, (try view(j)).compare);
    // The saved state isn't written: the tab stays as it was.
    j.send(.@"diff.image.compare", .{ .compare = .onionSkin });
    try j.fail(.@"Op.CompareImages", .{ .name = .@"Git.Failed", .cause = "The disk is full." });
    try expectEqual(.difference, (try view(j)).compare);
}

test "a long diff shows its first rows, and the list has the rest" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const a = j.arena.allocator();
    const lines = try a.alloc(t.DiffLine, 500);
    for (lines, 1..) |*line, n| line.* = .{ .kind = .added, .newLine = @intCast(n), .text = "line" };
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    try showDiff(j, .{
        .path = "notes.txt",
        .hunks = &.{.{
            .header = "@@ -0,0 +1,500 @@",
            .oldStart = 0,
            .oldLines = 0,
            .newStart = 1,
            .newLines = 500,
            .lines = lines,
        }},
    });
    const diff = try linesOf((try j.shown()).top().view_model.ChangesView);
    try expectEqual(501, diff.lines.total);
    try expectEqual(200, diff.lines.items.len);
    const rest = j.slice(a, .diffLines, 200, 1000, null).?;
    try expectEqual(301, rest.len);
    try expectEqual(200, rest[0].diffLines.newLine.?);
    try expectEqual(500, rest[300].diffLines.newLine.?);
}

test "expanding a diff asks for the lines its hunk grows by in the direction named" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, two_hunks);

    j.send(.@"diff.expand", .{ .hunk = 1, .direction = .down });
    var expand = (try j.request(.@"Op.LoadDiff")).request.@"Op.LoadDiff".extent.expanded;
    try expectEqualStrings("app.js", expand.of.working.path); // the diff that gets more context
    // The first hunk as it is shown, the second with twenty lines more below it.
    try std.testing.expectEqualSlices(
        t.LineSpan,
        &.{ .{ .from = 7, .to = 13 }, .{ .from = 50, .to = 77 } },
        expand.shown,
    );

    // The executor answers with the hunks as they are now; the next expansion starts from them.
    // The second reached the last line of the file: no row after it grows it down.
    var grown = two_hunks;
    var hunks = two_hunks.hunks[0..2].*;
    hunks[1].newLines = 28;
    hunks[1].growsDown = false;
    grown.hunks = &hunks;
    try showDiff(j, grown);
    const shown = try linesOf((try j.shown()).top().view_model.ChangesView);
    try expectEqual(.{ .hunk, .both }, .{ shown.lines.items[9].kind, shown.lines.items[9].expansion });
    try expectEqual(null, shown.end);
    j.send(.@"diff.expand", .{ .hunk = 0, .direction = .up });
    expand = (try j.request(.@"Op.LoadDiff")).request.@"Op.LoadDiff".extent.expanded;
    try std.testing.expectEqualSlices(
        t.LineSpan,
        &.{ .{ .from = 1, .to = 13 }, .{ .from = 50, .to = 77 } },
        expand.shown,
    );
    try showDiff(j, grown);

    // A hunk the diff doesn't have is refused.
    j.send(.@"diff.expand", .{ .hunk = 2, .direction = .up });
    try expectEqual(0, j.unresolved());
    try j.expectStack(&.{ .ChangesView, .ErrorDialog });
    try expectEqualStrings("the diff has no such hunk", (try j.shown()).@"error".?.cause);
}

test "a header's controls grow the hunk above down and its own up, or show a short gap whole" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, two_hunks);
    // The second header's control that grows down names the hunk above, as the shell sends it.
    const header = (try linesOf((try j.shown()).top().view_model.ChangesView)).lines.items[9];
    j.send(.@"diff.expand", .{ .hunk = header.above, .direction = .down });
    var expand = (try j.request(.@"Op.LoadDiff")).request.@"Op.LoadDiff".extent.expanded;
    try expectEqualSlices(t.LineSpan, &.{ .{ .from = 7, .to = 33 }, .{ .from = 50, .to = 57 } }, expand.shown);

    // Sixteen lines are hidden between the hunks now: one control shows them, growing the second
    // hunk up to the line after the first's last, and the executor joins the two.
    var grown = two_hunks;
    var hunks = two_hunks.hunks[0..2].*;
    hunks[0].newLines = 27;
    hunks[0].oldLines = 27;
    grown.hunks = &hunks;
    try showDiff(j, grown);
    const short = (try linesOf((try j.shown()).top().view_model.ChangesView)).lines.items[9];
    try expectEqual(.short, short.expansion);
    j.send(.@"diff.expand", .{ .hunk = short.hunk, .direction = .up });
    expand = (try j.request(.@"Op.LoadDiff")).request.@"Op.LoadDiff".extent.expanded;
    try expectEqualSlices(t.LineSpan, &.{ .{ .from = 7, .to = 33 }, .{ .from = 34, .to = 57 } }, expand.shown);
}

test "while white space is hidden, the headers have their controls and the last hunk its row after it" {
    const j = try Journey.start(.{ .diff = .{ .layout = .unified, .hideWhitespace = true } });
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, two_hunks);
    const shown = try linesOf((try j.shown()).top().view_model.ChangesView);
    try expectEqual(.{ .up, .both }, .{ shown.lines.items[0].expansion, shown.lines.items[9].expansion });
    try expectEqual(.{ .down, 1 }, .{ shown.end.?.expansion, shown.end.?.above });
    // The row after the last hunk grows it down, and the diff it asks for hides white space too.
    j.send(.@"diff.expand", .{ .hunk = shown.end.?.above, .direction = .down });
    const request = (try j.request(.@"Op.LoadDiff")).request.@"Op.LoadDiff";
    try expect(request.hideWhitespace);
    const grown = request.extent.expanded.shown;
    try expectEqualSlices(t.LineSpan, &.{ .{ .from = 7, .to = 13 }, .{ .from = 50, .to = 77 } }, grown);
}

test "a hunk grows only the ways a line of its file is not shown" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    // The hunk starts at the first line of the file, and lines are below it.
    const hunk: t.DiffHunk = .{
        .header = "@@ -1,4 +1,4 @@",
        .oldStart = 1,
        .oldLines = 4,
        .newStart = 1,
        .newLines = 4,
        .lines = &.{
            .{ .kind = .removed, .oldLine = 1, .text = "let a;" },
            .{ .kind = .added, .newLine = 1, .text = "const a = 1;" },
            .{ .kind = .context, .oldLine = 2, .newLine = 2, .text = "" },
            .{ .kind = .context, .oldLine = 3, .newLine = 3, .text = "function main() {" },
            .{ .kind = .context, .oldLine = 4, .newLine = 4, .text = "  return a;" },
        },
        .growsDown = true,
    };
    try showDiff(j, .{ .path = "app.js", .hunks = &.{hunk} });
    // No line is hidden above it: its header has no control, and the row after it grows it down.
    const shown = try linesOf((try j.shown()).top().view_model.ChangesView);
    try expectEqual(.none, shown.lines.items[0].expansion);
    try expectEqual(.{ .down, 0 }, .{ shown.end.?.expansion, shown.end.?.above });
    try expect(try j.can(.@"diff.expand"));

    // It grows down; up is refused.
    j.send(.@"diff.expand", .{ .hunk = 0, .direction = .down });
    const down = (try j.request(.@"Op.LoadDiff")).request.@"Op.LoadDiff".extent.expanded;
    try expectEqualSlices(t.LineSpan, &.{.{ .from = 1, .to = 24 }}, down.shown);
    try showDiff(j, .{ .path = "app.js", .hunks = &.{hunk} });
    j.send(.@"diff.expand", .{ .hunk = 0, .direction = .up });
    try expectEqual(0, j.unresolved());
    try j.expectStack(&.{ .ChangesView, .ErrorDialog });
    const refused = (try j.shown()).@"error".?;
    try expectEqual(.@"Input.Invalid", refused.name);
    try expectEqualStrings("the hunk shows every line of the file that way", refused.cause);
}

test "the app became active: the status is read again, and the diff that is shown with it" {
    const j = try Journey.start(.{});
    defer j.destroy();
    try expect(try j.can(.@"app.activated"));
    // Nothing is selected: the status alone.
    j.send(.@"app.activated", {});
    const request = try j.request(.@"Op.RefreshStatus");
    try expectEqualStrings(journey.demo, request.subject.?.repository.?);
    const more: []const t.Change = &.{
        .{ .path = "app.js", .kind = .modified },
        .{ .path = "notes.txt", .kind = .untracked },
        .{ .path = "todo.md", .kind = .untracked },
    };
    try refreshWith(j, j.status(.{ .changes = more }), null);
    try j.expectSteps(&.{ .@"Git.Status", .@"Git.Issues" });
    try j.expectView(.ChangesView);
    try expectEqual(3, (try j.shown()).top().view_model.ChangesView.files.?.len);

    // A diff is shown and was expanded: once the status is read, it is asked for again as it was
    // asked for last.
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, two_hunks);
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{ .changes = more }) });
    try expectEqualStrings("app.js", (try j.step(.@"Op.RefreshStatus", .@"Git.Diff")).extent.plain.working.path);
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Diff" = two_hunks });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = .{} });
    try j.expectSteps(&.{ .@"Git.Diff", .@"Git.Status", .@"Git.Status", .@"Git.Diff", .@"Git.Issues" });
    j.send(.@"diff.expand", .{ .hunk = 0, .direction = .up });
    try showDiff(j, two_hunks);
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{ .changes = more }) });
    const again = try j.step(.@"Op.RefreshStatus", .@"Git.Diff");
    try expectEqualStrings("app.js", again.extent.expanded.of.working.path);
    try expectEqual(2, again.extent.expanded.shown.len);

    // The file was edited outside: the fresh diff replaces the one shown.
    var edited = two_hunks;
    edited.hunks = &whole_hunk;
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Diff" = edited });
    const diff = try linesOf((try j.shown()).top().view_model.ChangesView);
    try expectEqual(9, diff.lines.total);
    try expectEqual(.{ .none, null }, .{ diff.lines.items[0].expansion, diff.end });
    try expect(!try j.can(.@"diff.expand"));

    // A fresh diff of a file that is not the selected one any more is dropped. The selection
    // starts beside the refresh: both only read the repository.
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{ .changes = more }) });
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    try expectEqual(.@"Git.Diff", (try j.request(.@"Op.LoadDiff")).waitsFor());
    try expectEqualStrings("notes.txt", j.app.selection.file.get().?);
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Diff" = two_hunks });
    try showDiff(j, diffOf("notes.txt"));
    // The diff of notes.txt, which has no lines, is shown, not the rows of app.js.
    try expectEqual(.noLinesChanged, (try j.shown()).top().view_model.ChangesView.diff);
    try expectEqualStrings("notes.txt", j.app.selection.file.get().?);

    // The selected file is no change any more: nothing is selected, no diff is shown or read.
    j.send(.@"app.activated", {});
    try refreshWith(j, j.status(.{ .changes = more[0..1] }), null);
    try expectEqual(.nothingSelected, (try j.shown()).top().view_model.ChangesView.diff);
    try expectEqual(null, j.app.selection.file.get());
}

test "an expansion asked for while a refresh runs starts beside it, and the refresh's older diff leaves it alone" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, two_hunks);
    var first = two_hunks;
    first.hunks = two_hunks.hunks[0..1];
    j.send(.@"diff.expand", .{ .hunk = 0, .direction = .up });
    try showDiff(j, first);
    try expectEqual(9, (try linesOf((try j.shown()).top().view_model.ChangesView)).lines.total);
    try j.expectSteps(&.{ .@"Git.Diff", .@"Git.Status", .@"Git.Diff", .@"Git.Status" });

    // The refresh asks for the expanded diff as it is shown, once its status is read. Both only
    // read the repository: the next expansion asks for its diff at once.
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{ .branch = "fresh" }) });
    try expectEqual(.expanded, std.meta.activeTag((try j.step(.@"Op.RefreshStatus", .@"Git.Diff")).extent));
    try expectEqualStrings("fresh", j.app.st().branch);
    j.send(.@"diff.expand", .{ .hunk = 0, .direction = .down });
    try expectEqual(.@"Git.Diff", (try j.request(.@"Op.LoadDiff")).waitsFor());
    try expectEqual(.begun, j.rt.turnOf(try j.idOf(.@"Op.LoadDiff")).?);

    // The expansion ends first.
    try showDiff(j, two_hunks);
    try expect((try linesOf((try j.shown()).top().view_model.ChangesView)).lines.total > 9);
    // The refresh's diff was asked for before it: it is dropped.
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Diff" = first });
    try expect((try linesOf((try j.shown()).top().view_model.ChangesView)).lines.total > 9);
    try j.expectSteps(&.{ .@"Git.Status", .@"Git.Diff", .@"Git.Diff", .@"Git.Status", .@"Git.Issues" });
}

test "a refresh made while an expansion loads asks for the diff as it is expanded" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, two_hunks);

    // The expansion is in flight when the refresh's status is read: the refresh asks for the
    // diff as the expansion did, and its diff, asked for later, is the one shown.
    j.send(.@"diff.expand", .{ .hunk = 0, .direction = .up });
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    try expectEqual(.expanded, std.meta.activeTag((try j.step(.@"Op.RefreshStatus", .@"Git.Diff")).extent));
    var grown = two_hunks;
    grown.hunks = two_hunks.hunks[0..1];
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Diff" = grown });
    try expectEqual(9, (try linesOf((try j.shown()).top().view_model.ChangesView)).lines.total);
    // The expansion's own diff arrives after it, older: it is dropped, and the diff stays expanded.
    try showDiff(j, two_hunks);
    try expectEqual(9, (try linesOf((try j.shown()).top().view_model.ChangesView)).lines.total);
    try expectEqual(.expanded, std.meta.activeTag(j.app.selection.asked.get().?.extent));
}

/// The remote has a commit the branch lacks, and the user pulls it.
fn pull(j: *Journey) void {
    j.notify(.{ .status = j.status(.{ .behind = 1 }) });
    j.send(.@"remote.pull", {});
}

/// `two_hunks` with its first hunk alone: the file as a pull left it.
fn pulled() t.LoadedDiff {
    var diff = two_hunks;
    diff.hunks = &whole_hunk;
    return diff;
}

test "a pull that changes the file shown reads its diff again once its status is read" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, two_hunks);
    pull(j);
    try j.answer(.@"Op.Pull", .{ .@"Git.Pull" = .{} });
    try j.answer(.@"Op.Pull", .{ .@"Git.SyncIssues" = .{} });
    try j.answer(.@"Op.Pull", .{ .@"Git.Status" = j.status(.{}) });
    // The diff stays shown while it is read again, as it was asked for.
    try expectEqual(12, (try linesOf((try j.shown()).top().view_model.ChangesView)).lines.total);
    try expectEqualStrings("app.js", (try j.step(.@"Op.Pull", .@"Git.Diff")).extent.plain.working.path);
    try j.answer(.@"Op.Pull", .{ .@"Git.Diff" = pulled() });
    try j.answer(.@"Op.Pull", .{ .@"Git.Issues" = .{} });
    try j.expectSteps(&.{
        .@"Git.Diff",   .@"Git.Status", .@"Git.Pull",   .@"Git.SyncIssues",
        .@"Git.Status", .@"Git.Diff",   .@"Git.Issues",
    });
    try j.expectRunning(&.{});
    const diff = try linesOf((try j.shown()).top().view_model.ChangesView);
    try expectEqual(9, diff.lines.total);
    try expectEqual(.{ .none, null }, .{ diff.lines.items[0].expansion, diff.end });
    try expectEqualStrings("app.js", j.app.selection.file.get().?);
}

test "a pull reads no diff when none is shown, or its file is no change any more" {
    const j = try Journey.start(.{});
    defer j.destroy();
    pull(j);
    try j.finishWith(.@"Op.Pull", j.status(.{}));
    try j.expectSteps(&.{ .@"Git.Pull", .@"Git.SyncIssues", .@"Git.Status", .@"Git.Issues" });

    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, two_hunks);
    pull(j);
    try j.finishWith(.@"Op.Pull", j.status(.{ .changes = &.{.{ .path = "notes.txt", .kind = .untracked }} }));
    try j.expectSteps(&.{
        .@"Git.Diff",   .@"Git.Status", .@"Git.Pull", .@"Git.SyncIssues",
        .@"Git.Status", .@"Git.Issues",
    });
    try expectEqual(null, j.app.selection.file.get());
    try expectEqual(.nothingSelected, (try j.shown()).top().view_model.ChangesView.diff);

    // The diff of a commit names it by its sha: it is not read again.
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.select", .{ .shas = &.{"b2"} });
    try showDiff(j, diffOf(null));
    pull(j);
    try j.finishWith(.@"Op.Pull", j.status(.{}));
    try j.expectSteps(&.{
        .@"Git.Diff",   .@"Git.Status", .@"Git.Pull", .@"Git.SyncIssues",
        .@"Git.Status", .@"Git.Issues",
    });
}

test "a diff read during a pull, that arrives half done, is replaced once the pull ends" {
    const j = try Journey.start(.{});
    defer j.destroy();
    pull(j);
    // The file is selected while the pull runs: its diff loads beside it, and reads the file as the
    // pull left it half way.
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, two_hunks);
    try expectEqual(12, (try linesOf((try j.shown()).top().view_model.ChangesView)).lines.total);
    try j.expectRunning(&.{.@"Op.Pull"});

    // The pull ends: the diff is read again, newer than the one shown, and replaces it.
    try j.answer(.@"Op.Pull", .{ .@"Git.Pull" = .{} });
    try j.answer(.@"Op.Pull", .{ .@"Git.SyncIssues" = .{} });
    try j.answer(.@"Op.Pull", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.Pull", .{ .@"Git.Diff" = pulled() });
    try j.answer(.@"Op.Pull", .{ .@"Git.Issues" = .{} });
    try expectEqual(9, (try linesOf((try j.shown()).top().view_model.ChangesView)).lines.total);
    try j.expectRunning(&.{});
}

test "the diff area says the changes load while the call made for the selected file reads them" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    // What the call in flight was made for, its request, is the file selected.
    try expectEqualStrings("app.js", (try j.request(.@"Op.LoadDiff")).request.@"Op.LoadDiff".extent.plain.working.path);
    try expectEqual(.loading, (try j.shown()).top().view_model.ChangesView.diff);
    // The status is read after the diff failed, and the area still says the changes load.
    try j.fail(.@"Op.LoadDiff", .{ .name = .@"Git.Failed", .cause = "unreadable" });
    try expectEqual(.loading, (try j.shown()).top().view_model.ChangesView.diff);
    // The call ends: nothing reads the diff any more, and the area asks for a file again.
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Status" = j.status(.{}) });
    try j.expectRunning(&.{});
    try expectEqual(.nothingSelected, (try j.shown()).top().view_model.ChangesView.diff);
    // The history doesn't say the diff of a file of the changes loads.
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    try expectEqual(.loading, (try j.shown()).top().view_model.ChangesView.diff);
    j.send(.@"area.select", .{ .area = .history });
    try expectEqual(.noCommitSelected, std.meta.activeTag((try j.shown()).top().view_model.HistoryView.diff));
}

test "a diff read during a pull that arrives after the pull's own is dropped" {
    const j = try Journey.start(.{});
    defer j.destroy();
    pull(j);
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    _ = try j.step(.@"Op.LoadDiff", .@"Git.Diff");

    // The pull ends while the diff loads: the file is read again for the pull, asked for later.
    try j.answer(.@"Op.Pull", .{ .@"Git.Pull" = .{} });
    try j.answer(.@"Op.Pull", .{ .@"Git.SyncIssues" = .{} });
    try j.answer(.@"Op.Pull", .{ .@"Git.Status" = j.status(.{}) });
    try expectEqualStrings("app.js", (try j.step(.@"Op.Pull", .@"Git.Diff")).extent.plain.working.path);
    try expectEqual(.loading, (try j.shown()).top().view_model.ChangesView.diff); // the selection's call still reads
    try j.answer(.@"Op.Pull", .{ .@"Git.Diff" = pulled() });
    try expectEqual(9, (try linesOf((try j.shown()).top().view_model.ChangesView)).lines.total);

    // The diff the selection read half way through the pull arrives last, and is dropped.
    try showDiff(j, two_hunks);
    try expectEqual(9, (try linesOf((try j.shown()).top().view_model.ChangesView)).lines.total);
    try j.answer(.@"Op.Pull", .{ .@"Git.Issues" = .{} });
    try j.expectRunning(&.{});
}

test "a pull that stops at conflicts reads the diff shown again, then fails as a conflict" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, two_hunks);
    pull(j);
    const conflicted = j.status(.{ .operation = .merge, .conflicts = journey.app_js_conflicted });
    try j.failWith(.@"Op.Pull", .{ .name = .@"Git.Failed", .cause = "1 file" }, conflicted);
    // A diff read again that fails leaves the diff as it is, and the call ends as its commands did.
    try j.fail(.@"Op.Pull", .{ .name = .@"Git.Failed", .cause = "app.js: unmerged" });
    try j.expectStack(&.{ .ChangesView, .ConflictsDialog });
    try expectEqual(.@"Git.MergeConflict", (try j.shown()).@"error".?.name);
    try expectEqual(2, j.app.shownHunks().len);
}

test "a stash that is gone takes the file of it shown with it; one that is there is read again" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const stashed = journey.app_js_modified;
    j.notify(.{ .status = j.status(.{ .stashes = journey.main_stash }) });
    try j.showStash(stashed);
    // A row of a file the stash doesn't change, as one of a stash since gone sends, is refused.
    j.send(.@"stashFile.select", .{ .path = "gone.js" });
    try j.expectStack(&.{ .StashView, .ErrorDialog });
    try expectEqualStrings("the stash doesn't change the file", (try j.shown()).@"error".?.cause);
    j.send(.@"dialog.cancel", {});
    j.send(.@"stashFile.select", .{ .path = "app.js" });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Diff" = two_hunks });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Status" = j.status(.{ .stashes = journey.main_stash }) });
    try expectEqual(.stash, j.state().selection.diffOf.?);
    // The stash view expands nothing, though the diff could show more of its file.
    const shown = (try j.shown()).top().view_model.StashView.diff.lines;
    try expect(j.state().selection.diffCanExpand);
    const items = shown.lines.items;
    try expectEqual(.{ .none, .none, null }, .{ items[0].expansion, items[9].expansion, shown.end });
    try expect(!try j.can(.@"diff.expand"));

    // Stashing again overwrites the branch's stash, once asked (ADR 0247): its file is read again.
    j.send(.@"area.select", .{ .area = .changes });
    j.send(.@"changes.stashAll", {});
    try j.expectStack(&.{ .ChangesView, .ConfirmOverwriteStashDialog });
    j.send(.@"dialog.cancel", {});
    try j.expectStack(&.{.ChangesView});
    j.send(.@"changes.stashAll", {});
    j.send(.@"dialog.submit", {});
    try j.answer(.@"Op.StashAll", .{ .@"Git.StashPush" = .{ .made = "5a5a5a5a" } });
    try j.answer(.@"Op.StashAll", .{ .@"Git.Status" = j.status(.{ .stashes = journey.main_stash }) });
    try expectEqualStrings("app.js", (try j.step(.@"Op.StashAll", .@"Git.Diff")).extent.plain.stash.path);
    try j.answer(.@"Op.StashAll", .{ .@"Git.Diff" = pulled() });
    try expectEqual(1, j.app.shownHunks().len);

    // Another stash in its place: the file of the one that went is no longer selected.
    var other = journey.stashOf("main", true);
    other.sha = "6b6b6b6b";
    j.notify(.{ .status = j.status(.{ .stashes = &.{other} }) });
    try expectEqual(null, j.app.selection.file.get());
    try expectEqual(null, j.state().selection.diffOf);

    // The stash is dropped outside: the file of it is no longer selected.
    j.notify(.{ .status = j.status(.{ .stashes = journey.main_stash }) });
    try j.showStash(stashed);
    j.send(.@"stashFile.select", .{ .path = "app.js" });
    const with_stash = j.status(.{ .stashes = journey.main_stash });
    try j.finishRead(.@"Op.LoadDiff", .{ .@"Git.Diff" = two_hunks }, with_stash);
    try expectEqual(.stash, j.state().selection.diffOf.?);
    j.notify(.{ .status = j.status(.{ .stashes = &.{} }) });
    try expectEqual(null, j.app.selection.file.get());
    try expectEqual(null, j.state().selection.diffOf);
}

test "a refresh that fails is a notice, and a dialog doesn't offer it" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"app.activated", {});
    try j.fail(.@"Op.RefreshStatus", .{ .name = .@"Git.Failed", .cause = "not a git repository" });
    try j.expectView(.ChangesView);
    try expect((try j.shown()).top().view_model.ChangesView.notice != null);
    try expectEqual(.@"Op.RefreshStatus", j.app.notice.get().?.op);
    j.send(.@"repository.addLocal.open", {});
    try expect(!try j.can(.@"app.activated"));
}

test "a diff that comes with a status in which its file is no change is not shown" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    // The change was taken back outside the app; the status read after the diff says so.
    const only_notes: []const t.Change = &.{.{ .path = "notes.txt", .kind = .untracked }};
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Diff" = diffOf("app.js") });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Status" = j.status(.{ .changes = only_notes }) });
    const model = (try j.shown()).top().view_model.ChangesView;
    try expectEqual(1, model.files.?.len);
    try expect(!model.files.?[0].selected);
    try expectEqual(.nothingSelected, model.diff);
    try expectEqual(null, j.app.selection.file.get());
    try expectEqual(null, j.state().selection.diffOf);
}

test "the latest file selection wins" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    const first = try j.idOf(.@"Op.LoadDiff");
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    const second = try j.idOf(.@"Op.LoadDiff");
    try expectEqual(1, (try j.shown()).running.len); // the newer call replaced the older one
    // A diff only reads the repository: the newer one asks for its diff beside the older one's.
    try expectEqualStrings("notes.txt", (try j.step(.@"Op.LoadDiff", .@"Git.Diff")).of().path().?);
    try expect(j.rt.awaits(first));

    j.resolve(first, .{ .result = .{ .@"Git.Diff" = diffOf("app.js") } });
    // The late result is ignored: the newer call still reads the diff of the file selected.
    try expectEqual(.loading, (try j.shown()).top().view_model.ChangesView.diff);
    var notes = two_hunks;
    notes.path = "notes.txt";
    j.resolve(second, .{ .result = .{ .@"Git.Diff" = notes } });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Status" = j.status(.{}) });
    const model = (try j.shown()).top().view_model.ChangesView;
    try expectEqualStrings("notes.txt", (try linesOf(model)).path);
    try expect(model.files.?[1].selected and !model.files.?[0].selected);
    try j.expectRunning(&.{});
}

test "a file selected during a push is selected at once, and its diff loads while the push runs" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .ahead = 1 }) });
    j.send(.@"remote.push", {});
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    // A diff only reads the repository: its call starts beside the push.
    try expectEqual(.begun, j.rt.turnOf(try j.idOf(.@"Op.LoadDiff")).?);
    try expectEqualStrings("notes.txt", j.app.selection.file.get().?);
    try expect((try j.shown()).top().view_model.ChangesView.files.?[1].selected);
    try expectEqualStrings("notes.txt", (try j.step(.@"Op.LoadDiff", .@"Git.Diff")).of().path().?);

    // The diff, and the status read after it, arrive while the push still runs.
    try showDiff(j, diffOf("notes.txt"));
    try expectEqual(.noLinesChanged, (try j.shown()).top().view_model.ChangesView.diff);
    try j.expectRunning(&.{.@"Op.Push"});
    // The push ends with its own status, newer than the one the diff read: the file stays selected.
    try j.finishWith(.@"Op.Push", j.status(.{}));
    try expectEqualStrings("notes.txt", j.app.selection.file.get().?);
    try expect((try j.shown()).top().view_model.ChangesView.files.?[1].selected);
    try expectEqual(0, j.app.st().ahead);
}

test "a file selected during a fetch has its diff loaded while the fetch runs" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"remote.fetch", {});
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    try expectEqual(.begun, j.rt.turnOf(try j.idOf(.@"Op.LoadDiff")).?);
    try showDiff(j, diffOf("notes.txt"));
    try expectEqualStrings("notes.txt", j.app.selection.file.get().?);
    try j.expectRunning(&.{.@"Op.Fetch"});
}

test "a diff that can't be loaded is a notice, not a dialog" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try j.failWith(.@"Op.LoadDiff", .{ .name = .@"Git.Failed", .cause = "unreadable" }, j.status(.{}));
    try j.expectStack(&.{.ChangesView});
    const shown = try j.shown();
    try expectEqual(null, shown.@"error");
    const failure = j.app.notice.get().?;
    try expectEqual(.@"Op.LoadDiff", failure.op);
    try expectEqual(.@"Git.Failed", failure.err.name);
    try expectEqualStrings("unreadable", failure.err.cause);
    // What a shell shows.
    try expectEqualStrings("Couldn't load the diff: unreadable", shown.top().view_model.ChangesView.notice.?.text);

    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, diffOf("app.js"));
    try expectEqual(null, (try j.shown()).top().view_model.ChangesView.notice); // the next load that works clears it
}

test "a selected file that is no longer changed is not selected" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    try showDiff(j, diffOf("notes.txt"));
    j.notify(.{ .status = j.status(.{ .changes = &.{.{ .path = "app.js", .kind = .modified }} }) });
    const state = j.state();
    try expectEqual(null, j.app.selection.file.get());
    try expect(state.selection.diffOf == null and !state.selection.diffCanExpand);
}

/// Three changed files, of the folder `docs/` or not.
const three_changed: []const t.Change = &.{
    .{ .path = "app.js", .kind = .modified },
    .{ .path = "notes.txt", .kind = .modified },
    .{ .path = "docs/old.md", .kind = .deleted },
};

/// The paths of the changed files the changes view marks selected, joined by spaces.
fn selectedRows(j: *Journey) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    for ((try j.modelOf(.ChangesView)).files.?) |file| if (file.selected) {
        if (out.items.len != 0) try out.append(j.arena.allocator(), ' ');
        try out.appendSlice(j.arena.allocator(), file.path);
    };
    return out.items;
}

test "several changed files are selected together, say how many in place of a diff, and go back to one" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Diff" = two_hunks });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Status" = j.status(.{ .changes = three_changed }) });
    try expectEqualStrings("app.js", (try linesOf(try j.modelOf(.ChangesView))).path);

    // ⇧ selects the others beside it: no diff is read, and the diff area says how many are.
    try expect(try j.can(.@"changes.files.select"));
    j.send(.@"changes.files.select", .{ .paths = &.{ "app.js", "notes.txt", "docs/old.md" } });
    try j.expectRunning(&.{});
    try expectEqualStrings("app.js notes.txt docs/old.md", try selectedRows(j));
    try expectEqualStrings("3 files selected", (try j.modelOf(.ChangesView)).diff.severalSelected.text);
    try expectEqualStrings("", t.DiffArea.text(.severalSelected, .english)); // its text says it
    try expect(j.state().selection.diffOf == null and !try j.can(.@"diff.expand"));
    // The items of the menu bar of one changed file are given none.
    try expectEqual(null, j.app.selectedChangedFile());

    // A status that says one of them is no change takes it out; the others stay selected.
    j.notify(.{ .status = j.status(.{ .changes = &.{ three_changed[0], three_changed[2] } }) });
    try expectEqualStrings("app.js docs/old.md", try selectedRows(j));
    try expectEqualStrings("2 files selected", (try j.modelOf(.ChangesView)).diff.severalSelected.text);

    // A refresh whose status leaves one of them: it is selected alone, and the refresh reads its
    // diff, as GitHub Desktop reads the diff of the one file left selected.
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{ .changes = three_changed[0..1] }) });
    try expectEqualStrings("app.js", try selectedRows(j));
    try expectEqualStrings("app.js", (try j.step(.@"Op.RefreshStatus", .@"Git.Diff")).extent.plain.working.path);
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Diff" = two_hunks });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = .{} });
    try expectEqualStrings("app.js", (try linesOf(try j.modelOf(.ChangesView))).path);
    try expectEqualStrings("app.js", j.app.selectedChangedFile().?);
}

test "files selected together leave as the filter hides them, and one selected alone reads its diff" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .changes = three_changed }) });
    j.send(.@"changes.files.select", .{ .paths = &.{ "docs/old.md", "notes.txt", "app.js" } });
    // The filter hides one: the others stay, by their paths.
    j.send(.@"changes.filter", .{ .filter = "o" });
    try expectEqualStrings("notes.txt docs/old.md", try selectedRows(j));
    try expectEqualStrings("2 files selected", (try j.modelOf(.ChangesView)).diff.severalSelected.text);
    j.send(.@"changes.filter", .{ .filter = "" });
    try expectEqualStrings("notes.txt docs/old.md", try selectedRows(j)); // shown again, not selected again

    // A click on one of them selects it alone, and reads its diff.
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    try expectEqualStrings("notes.txt", try selectedRows(j));
    try showDiff(j, diffOf("notes.txt"));
    try expectEqual(.noLinesChanged, (try j.modelOf(.ChangesView)).diff);

    // The filter hides all but one of several: that one is selected alone, and its diff is read,
    // as its selection would read it.
    j.send(.@"changes.files.select", .{ .paths = &.{ "app.js", "notes.txt" } });
    j.send(.@"changes.filter", .{ .filter = "app" });
    try expectEqualStrings("app.js", try selectedRows(j));
    try expectEqualStrings("app.js", (try j.step(.@"Op.ReadDiffLeft", .@"Git.Diff")).extent.plain.working.path);
    try expectEqual(.loading, (try j.modelOf(.ChangesView)).diff);
    try j.answer(.@"Op.ReadDiffLeft", .{ .@"Git.Diff" = two_hunks });
    try j.expectRunning(&.{});
    try expectEqualStrings("app.js", (try linesOf(try j.modelOf(.ChangesView))).path);
    // Another filter that shows the file reads nothing: its diff is shown.
    j.send(.@"changes.filter", .{ .filter = "ap" });
    try j.expectRunning(&.{});
    // A filter that hides every one of them leaves nothing selected.
    j.send(.@"changes.filter", .{ .filter = "" });
    j.send(.@"changes.files.select", .{ .paths = &.{ "app.js", "notes.txt" } });
    j.send(.@"changes.filter", .{ .filter = "nothing has this" });
    j.send(.@"changes.filter", .{ .filter = "" });
    try expectEqualStrings("", try selectedRows(j));
    try expectEqual(.nothingSelected, (try j.modelOf(.ChangesView)).diff);
}

test "a selection of files together that is no rows of the list selects nothing, and says nothing" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .changes = three_changed }) });
    j.send(.@"changes.files.select", .{ .paths = &.{ "app.js", "notes.txt" } });
    // The modified files show: docs/old.md, deleted, is hidden.
    j.send(.@"changesFilter.open", {});
    j.send(.@"changesFilter.toggle", .{ .filterOption = .modified });
    j.send(.dismiss, {});
    const refused = [_][]const []const u8{
        &.{"app.js"}, // one file is selected alone (`changes.file.select`)
        &.{ "notes.txt", "notes.txt" },
        &.{ "notes.txt", "gone.txt" },
        &.{ "notes.txt", "docs/old.md" },
    };
    for (refused) |paths| {
        j.send(.@"changes.files.select", .{ .paths = paths });
        try expectEqualStrings("app.js notes.txt", try selectedRows(j));
        try expectEqual(null, (try j.modelOf(.ChangesView)).notice);
        try j.expectRunning(&.{});
    }
}

test "leaving a file out needs no request and shapes the commit" {
    const j = try Journey.start(.{});
    defer j.destroy();
    try expectEqualStrings("Commit 2 files to main", (try j.shown()).top().view_model.ChangesView.commitButton);
    j.send(.@"changes.file.toggleInclude", .{ .path = "notes.txt" });
    try expectEqual(0, j.unresolved());
    const model = (try j.shown()).top().view_model.ChangesView;
    try expectEqualStrings("Commit 1 file to main", model.commitButton);
    try expectEqual(.all, model.files.?[0].inclusion);
    try expectEqual(.none, model.files.?[1].inclusion);

    try expect(!try j.can(.@"commit.submit")); // no summary yet
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update app.js" } });
    j.send(.@"commit.submit", {});
    const request = (try j.request(.@"Op.Commit")).request.@"Op.Commit";
    try expectEqualStrings("Update app.js", request.summary);
    try expectEqualStrings("", request.description);
    try expectEqual(1, request.paths.len);
    try expectEqualStrings("app.js", request.paths[0]);
    try expect(!request.allowEmpty and request.options.len == 0);
    try expectEqualStrings("Committing\u{2026}", (try j.busy()).?); // the words of the busy overlay

    // Committing asks for Git.LargeFiles {paths}, Git.ResetIndex, then Git.Add {paths}, then Git.Commit
    // {message}, then Git.Status.
    try expectEqualStrings("app.js", (try j.step(.@"Op.Commit", .@"Git.LargeFiles")).paths[0]);
    try j.noLargeFiles(.@"Op.Commit");
    try expectEqual(null, (try j.step(.@"Op.Commit", .@"Git.ResetIndex")).paths); // the whole index
    try j.answer(.@"Op.Commit", .{ .@"Git.ResetIndex" = {} });
    const add = try j.step(.@"Op.Commit", .@"Git.Add");
    try expectEqual(1, add.paths.len);
    try expectEqualStrings("app.js", add.paths[0]);
    try j.answer(.@"Op.Commit", .{ .@"Git.Add" = {} });
    const message = try j.step(.@"Op.Commit", .@"Git.Commit");
    try expectEqualStrings("Update app.js", message.summary);
    try expect(!message.amend);
    try j.answer(.@"Op.Commit", .{ .@"Git.Commit" = {} });
    try expectEqualStrings(journey.demo, (try j.step(.@"Op.Commit", .@"Git.Status")).worktree);
    try expectEqualStrings("Reading the changes\u{2026}", (try j.busy()).?);
    try j.answer(.@"Op.Commit", .{ .@"Git.Status" = j.status(.{
        .ahead = 1,
        .changes = &.{.{ .path = "notes.txt", .kind = .untracked }},
        .commits = &.{.{ .sha = "c3", .summary = "Update app.js", .pushed = false, .tags = &.{} }},
    }) });
    try j.expectSteps(&.{ .@"Git.LargeFiles", .@"Git.ResetIndex", .@"Git.Add", .@"Git.Commit", .@"Git.Status" });
    const after = (try j.shown()).top().view_model.ChangesView;
    try expectEqualStrings("", (try j.form(.CommitMessageForm)).fields.summary.?); // the form is cleared
    try expectEqualStrings("Committed: Update app.js", after.lastCommit.?); // the words of the label
    try expectEqual(.all, after.files.?[0].inclusion); // what was left out is forgotten
    try expect(try j.can(.@"commit.undo"));
    try expectEqual(.ahead, j.state().repo.remoteStatus);
}

test "the kind of a changed file has its words, as GitHub Desktop words it" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .changes = &.{
        .{ .path = "app.js", .kind = .modified },
        .{ .path = "gone.txt", .kind = .deleted },
        .{ .path = "notes.txt", .kind = .untracked },
        .{ .path = "staged.txt", .kind = .added },
    } }) });
    const files = (try j.shown()).top().view_model.ChangesView.files.?;
    const words = [_][]const u8{ "Modified", "Deleted", "New", "New" };
    try expectEqual(words.len, files.len);
    for (files, words) |file, said| try expectEqualStrings(said, t.ChangeKind.text(file.kind, .english));
}

/// A merge that waits with a file conflicted, one whose conflict a side resolved, which git holds
/// resolved, and one whose markers were all edited out, which git holds conflicted still.
fn conflictedAndResolved(j: *Journey) t.Status {
    return j.status(.{
        .operation = .merge,
        .changes = &.{
            .{ .path = "app.js", .kind = .modified },
            .{ .path = "hand.txt", .kind = .modified },
            .{ .path = "notes.txt", .kind = .untracked },
            .{ .path = "taken.txt", .kind = .modified },
        },
        .conflicts = &.{
            .{ .path = "app.js", .head = .modified, .incoming = .modified, .marked = 2 },
            .{ .path = "hand.txt", .head = .modified, .incoming = .modified, .marked = 0 },
        },
        .resolved = &.{"taken.txt"},
    });
}

test "a conflicted file is marked Conflicted, and one resolved by a side or by hand Resolved" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = conflictedAndResolved(j) });
    const files = (try j.modelOf(.ChangesView)).files.?;
    const kinds = [_]t.ChangeKind{ .conflicted, .resolved, .new, .resolved };
    const words = [_][]const u8{ "Conflicted", "Resolved", "New", "Resolved" };
    try expectEqual(kinds.len, files.len);
    for (files, kinds, words) |file, kind, said| {
        try expectEqual(kind, file.kind);
        try expectEqualStrings(said, t.ChangeKind.text(file.kind, .english));
    }

    // Markers that come back make the file conflicted again.
    j.notify(.{ .status = j.status(.{
        .operation = .merge,
        .changes = &.{.{ .path = "hand.txt", .kind = .modified }},
        .conflicts = &.{.{ .path = "hand.txt", .head = .modified, .incoming = .modified, .marked = 1 }},
    }) });
    try expectEqual(.conflicted, (try j.modelOf(.ChangesView)).files.?[0].kind);

    // Once the merge is over, a file is of the kind git says.
    j.notify(.{ .status = j.status(.{ .changes = &.{.{ .path = "taken.txt", .kind = .modified }} }) });
    try expectEqual(.modified, (try j.modelOf(.ChangesView)).files.?[0].kind);
}

test "a file conflicted or resolved is of no kind of the filter, and always shows" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = conflictedAndResolved(j) });
    j.send(.@"changesFilter.open", {});
    j.send(.@"changesFilter.toggle", .{ .filterOption = .modified });
    // None of them is counted a modified file, as GitHub Desktop's filter takes them.
    const popover = (try j.shown()).top().view_model.ChangesFilterPopover;
    try expectEqualStrings("New files (1)", popover.options[2].title);
    try expectEqualStrings("Modified files (0)", popover.options[3].title);
    j.send(.dismiss, {});
    try expectEqualStrings("app.js hand.txt taken.txt", try listed(j));
    j.send(.@"changes.filter", .{ .filter = "nothing has this" });
    try expectEqualStrings("app.js hand.txt taken.txt", try listed(j));
}

test "the selected file is left out and included again, as the space bar toggles it" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    try showDiff(j, diffOf("notes.txt"));
    // The shell sends the toggle of the selected file's checkbox: the file is left out at once.
    try expect(try j.can(.@"changes.file.toggleInclude"));
    j.send(.@"changes.file.toggleInclude", .{ .path = "notes.txt" });
    try expectEqual(0, j.unresolved());
    var files = (try j.shown()).top().view_model.ChangesView.files.?;
    try expectEqual(.none, files[1].inclusion);
    try expect(files[1].selected);
    j.send(.@"changes.file.toggleInclude", .{ .path = "notes.txt" });
    files = (try j.shown()).top().view_model.ChangesView.files.?;
    try expectEqual(.all, files[1].inclusion);
    try expect(files[1].selected);
}

test "a file that goes away is no longer left out when it comes back" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.toggleInclude", .{ .path = "notes.txt" });
    j.notify(.{ .status = j.status(.{ .changes = &.{.{ .path = "app.js", .kind = .modified }} }) });
    j.notify(.{ .status = j.status(.{}) });
    const files = (try j.shown()).top().view_model.ChangesView.files.?;
    try expectEqual(.all, files[0].inclusion);
    try expectEqual(.all, files[1].inclusion);
}

test "including all toggles between every file and none" {
    const j = try Journey.start(.{});
    defer j.destroy();
    try expectEqual(.on, (try j.shown()).top().view_model.ChangesView.includeAll);
    j.send(.@"changes.includeAll.toggle", {});
    try expect(!j.state().repo.hasIncludedChanges);
    try expectEqual(.off, (try j.shown()).top().view_model.ChangesView.includeAll);
    try expectEqualStrings("Commit to main", (try j.shown()).top().view_model.ChangesView.commitButton);
    try expect(!try j.can(.@"commit.submit"));
    j.send(.@"changes.includeAll.toggle", {});
    try expect(j.state().repo.hasIncludedChanges);
    try expectEqual(.on, (try j.shown()).top().view_model.ChangesView.includeAll);
}

test "including all is mixed while some files are left out, and includes them all from there" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.toggleInclude", .{ .path = "notes.txt" });
    try expectEqual(.mixed, (try j.shown()).top().view_model.ChangesView.includeAll);
    j.send(.@"changes.includeAll.toggle", {});
    try expectEqual(.on, (try j.shown()).top().view_model.ChangesView.includeAll);
    j.notify(.{ .status = j.status(.{ .changes = &.{} }) });
    try expectEqual(.off, (try j.shown()).top().view_model.ChangesView.includeAll); // nothing changed
}

test "commit options allow an empty commit and reach the request" {
    const j = try Journey.start(.{ .status = null });
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .changes = &.{} }) });
    j.edit(.{ .CommitMessageForm = .{ .summary = "Empty", .description = "Nothing changed." } });
    try expect(!try j.can(.@"commit.submit"));
    j.send(.@"commitOptions.open", {});
    j.send(.@"commitOptions.toggle", .{ .option = .allowEmpty });
    try j.expectStack(&.{.ChangesView}); // the menu closes
    j.send(.@"commitOptions.open", {});
    j.send(.@"commitOptions.toggle", .{ .option = .signedOffBy });
    try expect(try j.can(.@"commit.submit"));

    j.send(.@"commit.submit", {});
    const request = (try j.request(.@"Op.Commit")).request.@"Op.Commit";
    try expect(request.allowEmpty and request.paths.len == 0);
    try expectEqualStrings("Nothing changed.", request.description);
    try expectEqual(1, request.options.len);
    try expectEqual(.signedOffBy, request.options[0]);
}

test "the menu of the commit options words each and marks those on, and the commit form counts them" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const plain = (try j.shown()).top().view_model.ChangesView.commitOptions;
    try expectEqual(0, plain.options.len);
    try expectEqual(null, plain.label);

    j.send(.@"commitOptions.open", {});
    const items = (try j.shown()).top().view_model.CommitOptionsMenu.items;
    try expectEqual(3, items.len);
    const words = [_][]const u8{ "Bypass Commit Hooks", "Add Signed-off-by", "Allow Empty Commit" };
    for (items, std.enums.values(t.CommitOption), words) |item, option, label| {
        try expectEqual(option, item.option);
        try expectEqualStrings(label, item.label);
        try expect(!item.on);
    }
    j.send(.@"commitOptions.toggle", .{ .option = .allowEmpty });
    try j.expectStack(&.{.ChangesView});
    const one = (try j.shown()).top().view_model.ChangesView.commitOptions;
    try expectEqualStrings("1 option", one.label.?);
    try expectEqual(1, one.options.len);
    try expectEqual(.allowEmpty, one.options[0]);

    // The menu marks the option on; the changes view under it, drawn from its own entry, counts it.
    j.send(.@"commitOptions.open", {});
    const shown = try j.shown();
    const marked = shown.top().view_model.CommitOptionsMenu.items;
    try expect(!marked[0].on and !marked[1].on and marked[2].on);
    try expectEqualStrings("1 option", shown.modelOf(.ChangesView).?.commitOptions.label.?);
    j.send(.@"commitOptions.toggle", .{ .option = .bypassHooks });
    const two = (try j.shown()).top().view_model.ChangesView.commitOptions;
    try expectEqualStrings("2 options", two.label.?);
    try expectEqualSlices(t.CommitOption, &.{ .bypassHooks, .allowEmpty }, two.options);

    // Toggled again, an option is off, and with none on the form says nothing of them.
    j.send(.@"commitOptions.open", {});
    j.send(.@"commitOptions.toggle", .{ .option = .allowEmpty });
    j.send(.@"commitOptions.open", {});
    j.send(.@"commitOptions.toggle", .{ .option = .bypassHooks });
    const none = (try j.shown()).top().view_model.ChangesView.commitOptions;
    try expectEqual(0, none.options.len);
    try expectEqual(null, none.label);
}

test "a commit is made with each option of the menu, and git is told of those on" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update" } });
    j.send(.@"commitOptions.open", {});
    j.send(.@"commitOptions.toggle", .{ .option = .bypassHooks });
    j.send(.@"commit.submit", {});
    const request = (try j.request(.@"Op.Commit")).request.@"Op.Commit";
    try expect(!request.allowEmpty);
    try expectEqualSlices(t.CommitFlag, &.{.bypassHooks}, request.options);
    try j.finishWith(.@"Op.Commit", j.status(.{ .changes = &.{.{ .path = "app.js", .kind = .modified }} }));
    // The options stay on for the next commit.
    try expectEqualStrings("1 option", (try j.shown()).top().view_model.ChangesView.commitOptions.label.?);

    j.edit(.{ .CommitMessageForm = .{ .summary = "Again" } });
    for ([_]t.CommitOption{ .signedOffBy, .allowEmpty }) |option| {
        j.send(.@"commitOptions.open", {});
        j.send(.@"commitOptions.toggle", .{ .option = option });
    }
    try expectEqualStrings("3 options", (try j.shown()).top().view_model.ChangesView.commitOptions.label.?);
    j.send(.@"commit.submit", {});
    try j.noLargeFiles(.@"Op.Commit");
    try j.answer(.@"Op.Commit", .{ .@"Git.ResetIndex" = {} });
    try j.answer(.@"Op.Commit", .{ .@"Git.Add" = {} });
    const message = try j.step(.@"Op.Commit", .@"Git.Commit");
    try expect(message.allowEmpty);
    try expectEqualSlices(t.CommitFlag, &.{ .bypassHooks, .signedOffBy }, message.options);
}

test "a commit that takes a file the filter hides asks first, and takes it" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update" } });
    j.send(.@"changes.filter", .{ .filter = "app" }); // notes.txt is hidden, and included
    try expect(j.state().filter.hidesIncluded);
    j.send(.@"commit.submit", {});
    try j.expectStack(&.{ .ChangesView, .ConfirmCommitFilteredChangesDialog });
    try expectEqual(0, j.unresolved());
    j.send(.@"dialog.submit", {});
    try expectEqual(2, (try j.request(.@"Op.Commit")).request.@"Op.Commit".paths.len);
    try j.finishWith(.@"Op.Commit", j.status(.{ .changes = &.{}, .ahead = 1 }));
    try j.expectStack(&.{.ChangesView});
}

/// The newest call of `op` read the sizes of the files it takes: `paths` are over 100 MiB.
fn largeFiles(j: *Journey, op: M.Operation, paths: []const []const u8) !void {
    try j.answer(op, .{ .@"Git.LargeFiles" = .{ .paths = paths } });
}

test "a commit that takes a file over 100 MiB asks first, and Commit Anyway commits it" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Add the footage" } });
    j.send(.@"commit.submit", {});
    const sized = try j.step(.@"Op.Commit", .@"Git.LargeFiles");
    try expectEqual(@as(u64, 100 * 1024 * 1024), sized.over);
    try expectEqual(2, sized.paths.len);
    try largeFiles(j, .@"Op.Commit", &.{"app.js"});
    // Nothing was changed, and the question names the file; it shows no error.
    try expectEqual(0, j.unresolved());
    try j.expectStack(&.{ .ChangesView, .ConfirmCommitLargeFilesDialog });
    const shown = try j.shown();
    try expectEqual(null, shown.@"error");
    const model = shown.top().view_model.ConfirmCommitLargeFilesDialog;
    try expectEqualStrings("Files Too Large", model.confirmation.title);
    const said = "This file is over 100 MiB, and Git LFS doesn't store it. A host that limits the size of files " ++
        "refuses a push of a commit that holds it. Leave it out of the commit, or track it with Git LFS.";
    try expectEqualStrings(said, model.confirmation.message);
    try expectEqualStrings("Commit Anyway", model.confirmation.primary);
    try expect(model.confirmation.destructive);
    try expectEqual(1, model.files.len);
    try expectEqualStrings("app.js", model.files[0]);
    try expectEqual(null, model.dontShowAgain);

    // Commit Anyway commits it, reading no sizes again.
    j.send(.@"dialog.submit", {});
    const request = (try j.request(.@"Op.Commit")).request.@"Op.Commit";
    try expect(request.largeFilesConfirmed);
    try expectEqualStrings("Add the footage", request.summary);
    _ = try j.step(.@"Op.Commit", .@"Git.ResetIndex");
    try j.finishWith(.@"Op.Commit", j.status(.{ .changes = &.{}, .ahead = 1 }));
    try j.expectStack(&.{.ChangesView});
    try expectEqualStrings("", (try j.form(.CommitMessageForm)).fields.summary.?);
}

test "the question on files over 100 MiB cancelled leaves the form as it was, and asks again" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Add the footage", .description = "Shot today." } });
    j.send(.@"changes.file.toggleInclude", .{ .path = "notes.txt" });
    j.send(.@"commit.submit", {});
    try largeFiles(j, .@"Op.Commit", &.{"app.js"});
    j.send(.@"dialog.cancel", {});
    try j.expectStack(&.{.ChangesView});
    try expectEqual(0, j.unresolved());
    const form = try j.form(.CommitMessageForm);
    try expectEqualStrings("Add the footage", form.fields.summary.?);
    try expectEqualStrings("Shot today.", form.fields.description.?);
    // The next commit reads the sizes again, of the files it takes.
    j.send(.@"commit.submit", {});
    try expect(!(try j.request(.@"Op.Commit")).request.@"Op.Commit".largeFilesConfirmed);
    const sized = try j.step(.@"Op.Commit", .@"Git.LargeFiles");
    try expectEqual(1, sized.paths.len);
    try expectEqualStrings("app.js", sized.paths[0]);
}

test "the question on files over 100 MiB takes the place of the one on files the filter hides" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update" } });
    j.send(.@"changes.filter", .{ .filter = "app" }); // notes.txt is hidden, and included
    j.send(.@"commit.submit", {});
    try j.expectStack(&.{ .ChangesView, .ConfirmCommitFilteredChangesDialog });
    j.send(.@"dialog.submit", {});
    try largeFiles(j, .@"Op.Commit", &.{ "app.js", "notes.txt" });
    try j.expectStack(&.{ .ChangesView, .ConfirmCommitLargeFilesDialog });
    const model = (try j.shown()).top().view_model.ConfirmCommitLargeFilesDialog;
    try expectEqual(2, model.files.len);
    try expect(std.mem.startsWith(u8, model.confirmation.message, "These 2 files are over 100 MiB"));
    j.send(.@"dialog.submit", {});
    try expect((try j.request(.@"Op.Commit")).request.@"Op.Commit".largeFilesConfirmed);
    try j.finishWith(.@"Op.Commit", j.status(.{ .changes = &.{}, .ahead = 1 }));
    try j.expectStack(&.{.ChangesView});
}

test "an amend that takes a file over 100 MiB asks first, and Commit Anyway amends" {
    const j = try amendingHead(amended);
    defer j.destroy();
    j.send(.@"commit.submit", {});
    try largeFiles(j, .@"Op.AmendCommit", &.{"notes.txt"});
    try j.expectStack(&.{ .ChangesView, .ConfirmCommitLargeFilesDialog });
    j.send(.@"dialog.submit", {});
    const amend = (try j.request(.@"Op.AmendCommit")).request.@"Op.AmendCommit";
    try expect(amend.largeFilesConfirmed);
    try j.finishWith(.@"Op.AmendCommit", j.status(.{ .ahead = 1, .changes = &.{}, .commits = &.{amended} }));
    try j.expectStack(&.{.ChangesView});
    try expect(!j.state().repo.amending);
}

test "a fixup and a squash that take a file over 100 MiB ask first, and Commit Anyway makes them" {
    const j = try Journey.start(.{ .settings = .{ .prompts = .{ .forcePushing = false } } });
    defer j.destroy();
    j.send(.@"area.select", .{ .area = .history });
    for ([_]t.FixupKind{ .fixup, .squash }) |how| {
        j.send(.@"commit.contextMenu", .{ .sha = "a1" });
        switch (how) {
            .fixup => j.send(.@"commit.createFixup", {}),
            .squash => j.send(.@"commit.createSquash", {}),
        }
        try largeFiles(j, .@"Op.CommitFixup", &.{"app.js"});
        try j.expectStack(&.{ .HistoryView, .ConfirmCommitLargeFilesDialog });
        j.send(.@"dialog.submit", {});
        const fixup = (try j.request(.@"Op.CommitFixup")).request.@"Op.CommitFixup";
        try expect(fixup.largeFilesConfirmed);
        try expectEqual(how, fixup.fixup.?.how);
        try expectEqualStrings("a1", fixup.fixup.?.sha);
        _ = try j.step(.@"Op.CommitFixup", .@"Git.ResetIndex");
        try j.finishWith(.@"Op.CommitFixup", j.status(.{ .ahead = 1 }));
        try j.expectStack(&.{.HistoryView});
    }
}

test "a read of the sizes that fails ends the commit with its error, and leaves the index alone" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update" } });
    j.send(.@"commit.submit", {});
    // Its report that comes again once the commit went on is stale.
    try j.answerTwice(.@"Op.Commit", .{ .@"Git.LargeFiles" = .{ .paths = &.{} } });
    try j.finishWith(.@"Op.Commit", j.status(.{ .changes = &.{}, .ahead = 1 }));
    j.notify(.{ .status = j.status(.{}) });
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update" } });
    j.asked.clearRetainingCapacity();
    j.send(.@"commit.submit", {});
    try j.fail(.@"Op.Commit", .{ .name = .@"Git.Failed", .cause = "git check-attr failed" });
    try j.answer(.@"Op.Commit", .{ .@"Git.Status" = j.status(.{}) });
    try j.expectSteps(&.{ .@"Git.LargeFiles", .@"Git.Status" });
    try j.expectStack(&.{ .ChangesView, .ErrorDialog });
    try expectEqualStrings("git check-attr failed", (try j.shown()).@"error".?.cause);
    try expectEqualStrings("Update", j.app.forms.get(.CommitMessageForm).?.summary.?);
}

/// The app's actions, which every view takes.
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

test "the question on files over 100 MiB takes the app's actions" {
    inline for (of_the_app) |action| {
        const j = try Journey.start(.{});
        defer j.destroy();
        j.edit(.{ .CommitMessageForm = .{ .summary = "Add the footage" } });
        j.send(.@"commit.submit", {});
        try largeFiles(j, .@"Op.Commit", &.{"app.js"});
        try j.expectStack(&.{ .ChangesView, .ConfirmCommitLargeFilesDialog });
        try expect(try j.can(action));
        j.send(action, switch (action) {
            .@"help.open" => .{ .topic = .userGuides },
            .@"app.openRequest" => .{ .url = "x-gitdesk://open?path=" ++ journey.demo },
            .@"app.openFolder" => .{ .path = journey.demo },
            else => {},
        });
    }
}

test "a commit asks nothing where the filter hides only files it leaves out" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update" } });
    j.send(.@"changes.file.toggleInclude", .{ .path = "notes.txt" });
    j.send(.@"changes.filter", .{ .filter = "app" });
    try expect(!j.state().filter.hidesIncluded);
    j.send(.@"commit.submit", {});
    try j.expectStack(&.{.ChangesView});
    try expectEqual(1, (try j.request(.@"Op.Commit")).request.@"Op.Commit".paths.len);
}

test "a commit that takes a hidden file asks nothing once its prompt is off" {
    var settings: t.StateSettings = .{};
    settings.prompts.committingHiddenChanges = false;
    const j = try Journey.start(.{ .settings = settings });
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update" } });
    j.send(.@"changes.filter", .{ .filter = "app" });
    j.send(.@"commit.submit", {});
    try j.expectStack(&.{.ChangesView});
    try expectEqual(2, (try j.request(.@"Op.Commit")).request.@"Op.Commit".paths.len);
}

test "a message emptied under the confirmation fails the commit, which closes over the message" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update" } });
    j.send(.@"changes.filter", .{ .filter = "app" });
    j.send(.@"commit.submit", {});
    try j.expectStack(&.{ .ChangesView, .ConfirmCommitFilteredChangesDialog });
    j.edit(.{ .CommitMessageForm = .{ .summary = "" } });
    j.send(.@"dialog.submit", {});
    try expectEqual(0, j.unresolved()); // git is asked for nothing
    try j.expectStack(&.{.ChangesView});
    try expectEqual(.@"Form.Invalid", (try j.shown()).@"error".?.name);
    try expectEqualStrings("Required", (try j.form(.CommitMessageForm)).errors.summary.?);
}

test "no commit is offered while a file is conflicted, and the banner says what is left to do" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Merge feature-x" } });
    try expect(try j.can(.@"commit.submit"));
    j.notify(.{ .status = j.status(.{ .operation = .merge, .conflicts = journey.app_js_conflicted }) });
    try expect(!try j.can(.@"commit.submit"));
    const model = (try j.shown()).top().view_model.ChangesView;
    try expectEqualStrings("Resolve 1 conflicted file to continue the merge", model.banner.?.text);
    try expectEqualStrings("Commit 2 files to main", model.commitButton); // what a click commits once it can

    // Amending and an empty commit are refused as well: git commits no index that holds a conflict.
    j.send(.@"commitOptions.open", {});
    j.send(.@"commitOptions.toggle", .{ .option = .allowEmpty });
    try expect(!try j.can(.@"commit.submit"));

    // Resolved, the merge is committed.
    j.notify(.{ .status = j.status(.{ .operation = .merge }) });
    try expect(try j.can(.@"commit.submit"));
}

test "a file conflicted under the confirmation fails the commit before git is asked" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update" } });
    j.send(.@"changes.filter", .{ .filter = "app" });
    j.send(.@"commit.submit", {});
    try j.expectStack(&.{ .ChangesView, .ConfirmCommitFilteredChangesDialog });
    j.notify(.{ .status = j.status(.{ .operation = .conflictsLeft, .conflicts = journey.app_js_conflicted }) });
    j.send(.@"dialog.submit", {});
    try j.expectSteps(&.{});
    try expectEqual(0, j.unresolved());
    const failure = (try j.shown()).@"error".?;
    try expectEqual(.@"Git.Failed", failure.name);
    try expectEqualStrings("a file is conflicted: resolve it before committing", failure.cause);
}

test "a commit that learns of a conflict between its commands asks for no more, and fails once the status is read" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update" } });
    j.send(.@"commit.submit", {});
    try j.noLargeFiles(.@"Op.Commit");
    _ = try j.step(.@"Op.Commit", .@"Git.ResetIndex");
    const conflicted = j.status(.{ .operation = .conflictsLeft, .conflicts = journey.app_js_conflicted });
    j.notify(.{ .status = conflicted }); // what a status read beside it says
    try j.answer(.@"Op.Commit", .{ .@"Git.ResetIndex" = {} });
    _ = try j.step(.@"Op.Commit", .@"Git.Status"); // neither Git.Add nor Git.Commit
    try j.answer(.@"Op.Commit", .{ .@"Git.Status" = conflicted });
    try j.expectSteps(&.{ .@"Git.LargeFiles", .@"Git.ResetIndex", .@"Git.Status" });
    try expectEqual(.@"Git.Failed", (try j.shown()).@"error".?.name);
}

test "a rebase stopped to edit says what it waits for, and is continued once the working tree has no change" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .operation = .rebase, .editing = true }) });
    const banner = (try j.top()).view_model.ChangesView.banner.?;
    try expectEqual(.rebase, j.app.st().operation.?);
    try expectEqualStrings(
        "The rebase stopped so that you can change a commit. " ++
            "Commit or discard your changes to tracked files, then continue.",
        banner.text,
    );
    j.send(.@"conflicts.view", {});
    try expect(!try j.can(.@"operation.continue"));
    try expect(try j.can(.@"operation.abort"));
    const dialog = (try j.top()).view_model.ConflictsDialog;
    try expectEqualStrings("Continue Rebase", dialog.continueButton.?);
    try expectEqualStrings("Resolve conflicts before Rebase", dialog.title);
    // No file was conflicted: the dialog says nothing of resolving
    // (docs/adr/index.md#0188).
    try expectEqual(null, dialog.summary);
    try expectEqual(null, dialog.elsewhere);
    // Continuing is withheld for the changes, and says so in the app core's words.
    const held = (try j.withheld(.@"operation.continue")).?;
    try expectEqual(journey.M.reasonOf(.canContinue, .changesAtEditStop), held.reason);
    try expectEqualStrings("Commit or discard your changes to tracked files to continue the rebase", held.why);
    // Sent all the same, it is refused, and the refusal names the reason.
    j.send(.@"operation.continue", {});
    try j.expectRejected(.not_available);
    try expectEqualStrings("withheld: the condition canContinue gives changesAtEditStop", j.ev.rejected.detail);
    try expectEqual(0, j.unresolved());

    j.notify(.{ .status = j.status(.{ .operation = .rebase, .editing = true, .changes = &.{} }) });
    try expect(try j.can(.@"operation.continue"));
    try expectEqual(null, try j.withheld(.@"operation.continue"));
}

test "at an edit stop, an untracked file alone doesn't withhold continuing; a tracked file changed or one added does" {
    // git goes on over an untracked file and keeps it untracked; it refuses a change of a tracked
    // file, and amends the commit with one added
    // (docs/adr/index.md#0185).
    const j = try Journey.start(.{});
    defer j.destroy();
    const untracked: []const t.Change = &.{.{ .path = "notes.txt", .kind = .untracked }};
    j.notify(.{ .status = j.status(.{ .operation = .rebase, .editing = true, .changes = untracked }) });
    j.send(.@"conflicts.view", {});
    try expect(try j.can(.@"operation.continue"));
    try expectEqual(null, try j.withheld(.@"operation.continue"));

    const changed = [_][]const t.Change{
        &.{ .{ .path = "app.js", .kind = .modified }, .{ .path = "notes.txt", .kind = .untracked } },
        &.{ .{ .path = "gone.js", .kind = .deleted }, .{ .path = "notes.txt", .kind = .untracked } },
        &.{.{ .path = "notes.txt", .kind = .added }},
    };
    for (changed) |changes| {
        j.notify(.{ .status = j.status(.{ .operation = .rebase, .editing = true, .changes = changes }) });
        try expect(!try j.can(.@"operation.continue"));
        const held = (try j.withheld(.@"operation.continue")).?;
        try expectEqual(journey.M.reasonOf(.canContinue, .changesAtEditStop), held.reason);
    }

    // Continued over the untracked file: the rebase goes on, and the file is still a change.
    j.notify(.{ .status = j.status(.{ .operation = .rebase, .editing = true, .changes = untracked }) });
    j.send(.@"operation.continue", {});
    try j.finishWith(.@"Op.ContinueOperation", j.status(.{ .changes = untracked }));
    try expectEqual(1, (try j.top()).view_model.ChangesView.files.?.len);
}

test "a git am that stopped is worded as applying patches, its sides as a cherry-pick's" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .operation = .am, .conflicts = journey.app_js_conflicted }) });
    const banner = (try j.top()).view_model.ChangesView.banner.?;
    try expectEqualStrings("Resolve 1 conflicted file to continue applying patches", banner.text);
    j.send(.@"conflicts.view", {});
    const model = (try j.top()).view_model.ConflictsDialog;
    try expectEqualStrings("Resolve conflicts before Applying Patches", model.title);
    try expectEqualStrings("Modified on main and in the patch", model.conflicts[0].conflict);
    try expectEqualStrings("Use the modified file from main", model.conflicts[0].useHead);
    try expectEqualStrings("Use the modified file from the patch", model.conflicts[0].useIncoming.?);
    try expectEqualStrings("Abort Applying Patches", model.abortButton.?);
    try expectEqualStrings("Continue Applying Patches", model.continueButton.?);
    try expect(!try j.can(.@"operation.continue"));
    const held = (try j.withheld(.@"operation.continue")).?;
    try expectEqual(journey.M.reasonOf(.canContinue, .conflicted), held.reason);
    try expectEqualStrings("Resolve 1 conflicted file first", held.why);
    j.send(.@"operation.abort", {});
    const confirmation = (try j.top()).view_model.ConfirmAbortOperationDialog.confirmation;
    try expectEqualStrings("Abort Applying Patches", confirmation.title);
}

test "a file with no marker left is resolved: continuing and committing are offered, until one comes back" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const by_hand: []const t.Conflict = &.{
        .{ .path = "app.js", .head = .modified, .incoming = .modified, .marked = 0 },
    };
    const marked: []const t.Conflict = &.{.{ .path = "app.js", .head = .added, .incoming = .added, .marked = 2 }};
    const binary: []const t.Conflict = &.{.{ .path = "app.js", .head = .modified, .incoming = .modified }};
    const gone: []const t.Conflict = &.{.{ .path = "app.js", .head = .modified, .incoming = .deleted }};
    const changed: []const t.Change = &.{.{ .path = "app.js", .kind = .modified }};
    j.notify(.{ .status = j.status(.{ .operation = .merge, .conflicts = by_hand, .changes = changed }) });
    try expectEqualStrings(
        "All conflicts are resolved: continue the merge",
        (try j.top()).view_model.ChangesView.banner.?.text,
    );
    j.send(.@"conflicts.view", {});
    var model = (try j.top()).view_model.ConflictsDialog;
    try expectEqual(0, model.conflicts.len);
    try expectEqualStrings("No conflicts remaining", model.resolved[0].resolution);
    try expect(!model.resolved[0].undo);
    try expectEqualStrings("All conflicted files have been resolved", model.summary.?);
    try expect(try j.can(.@"operation.continue"));

    // Its markers back, it is conflicted again; one with none to count never is resolved.
    for ([_][]const t.Conflict{ marked, binary, gone }) |conflicts| {
        j.notify(.{ .status = j.status(.{ .operation = .merge, .conflicts = conflicts, .changes = changed }) });
        model = (try j.top()).view_model.ConflictsDialog;
        try expectEqual(1, model.conflicts.len);
        try expectEqual(0, model.resolved.len);
        try expect(!try j.can(.@"operation.continue"));
        const held = (try j.withheld(.@"operation.continue")).?;
        try expectEqualStrings("Resolve 1 conflicted file first", held.why);
    }

    // Resolved by hand again, the commit of the merge is offered too, and takes the file.
    j.notify(.{ .status = j.status(.{ .operation = .merge, .conflicts = by_hand, .changes = changed }) });
    j.send(.@"operation.continue", {});
    try j.finishWith(.@"Op.ContinueOperation", j.status(.{ .changes = &.{} }));
    j.notify(.{ .status = j.status(.{ .operation = .merge, .conflicts = by_hand, .changes = changed }) });
    try j.expectStack(&.{.ChangesView});
    // A stash takes no file git holds conflicted.
    try expect(!try j.can(.@"changes.stashAll"));
    j.edit(.{ .CommitMessageForm = .{ .summary = "Merge" } });
    try expect(try j.can(.@"commit.submit"));
    j.send(.@"commit.submit", {});
    const request = (try j.request(.@"Op.Commit")).request.@"Op.Commit";
    try expectEqual(1, request.paths.len);
    try expectEqualStrings("app.js", request.paths[0]);
}

test "a git am stopped at a patch that is not applied says so, withholds continuing, and skips the patch" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const not_applied: journey.Over = .{
        .operation = .am,
        .patchNotApplied = true,
        .patch = "Change a on topic",
        .changes = &.{},
        .resolved = &.{"app.js"},
    };
    j.notify(.{ .status = j.status(not_applied) });
    const banner = (try j.top()).view_model.ChangesView.banner.?;
    try expectEqual(.am, j.app.st().operation.?);
    try expectEqualStrings(
        "The patch \u{201c}Change a on topic\u{201d} is not applied: skip it, or abort applying patches",
        banner.text,
    );
    j.send(.@"conflicts.view", {});
    const model = (try j.top()).view_model.ConflictsDialog;
    try expectEqualStrings("Patch Not Applied", model.title);
    try expectEqualStrings(
        "None of the changes of \u{201c}Change a on topic\u{201d} are in main: they don't apply to its files, " ++
            "or each conflict was resolved to main's side.",
        model.summary.?,
    );
    // No rows: neither a conflicted file nor one resolved, and nothing to resolve elsewhere.
    try expectEqual(null, model.elsewhere);
    try expectEqual(0, model.conflicts.len);
    try expectEqual(0, model.resolved.len);
    try expectEqualStrings("Skip Patch", model.skipButton.?);
    try expectEqualStrings("Abort Applying Patches", model.abortButton.?);
    try expectEqual(null, model.continueButton);
    try expect(try j.can(.@"operation.skip"));
    try expect(try j.can(.@"operation.abort"));
    try expect(!try j.can(.@"operation.continue"));
    const held = (try j.withheld(.@"operation.continue")).?;
    try expectEqual(journey.M.reasonOf(.canContinue, .patchNotApplied), held.reason);
    try expectEqualStrings("None of the patch's changes are applied: skip it instead", held.why);
    j.send(.@"operation.continue", {});
    try j.expectRejected(.not_available);
    try expectEqual(0, j.unresolved());

    // Skipped, the next patch doesn't apply either: the skip is done, with no failure shown, and the
    // dialog stays, saying so of the next patch (ADR 0187).
    j.send(.@"operation.skip", {});
    var next = not_applied;
    next.patch = "Add e on topic";
    try j.finishWith(.@"Op.SkipPatch", j.status(next));
    try j.expectSteps(&.{ .@"Git.Skip", .@"Git.Status" });
    try expectEqual(null, (try j.shown()).@"error");
    try j.expectStack(&.{ .ChangesView, .ConflictsDialog });
    try expect(try j.can(.@"operation.skip"));
    try expectEqualStrings(
        "None of the changes of \u{201c}Add e on topic\u{201d} are in main: they don't apply to its files, " ++
            "or each conflict was resolved to main's side.",
        (try j.top()).view_model.ConflictsDialog.summary.?,
    );

    // Skipped again, the `git am` is over.
    j.send(.@"operation.skip", {});
    try j.finishWith(.@"Op.SkipPatch", j.status(.{ .changes = &.{} }));
    try j.expectSteps(&.{ .@"Git.Skip", .@"Git.Status" });
    try j.expectStack(&.{.ChangesView});
    try expectEqual(null, j.state().repo.operation);
    try expectEqual(null, (try j.top()).view_model.ChangesView.banner);
}

test "a patch not applied skipped, whose next patch stops at a conflict, fails as a conflict and shows it" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{
        .operation = .am,
        .patchNotApplied = true,
        .patch = "Change a on topic",
        .changes = &.{},
    }) });
    j.send(.@"conflicts.view", {});
    j.send(.@"operation.skip", {});
    // git applies the next patch with --3way, and stops at its conflict.
    const conflicted = j.status(.{
        .operation = .am,
        .patch = "Add e on topic",
        .conflicts = journey.app_js_conflicted,
    });
    try j.failWith(.@"Op.SkipPatch", .{ .name = .@"Git.Failed", .cause = "Patch failed at 0002" }, conflicted);
    try j.expectSteps(&.{ .@"Git.Skip", .@"Git.Status" });
    try expectEqual(.@"Git.MergeConflict", (try j.shown()).@"error".?.name);
    try j.expectStack(&.{ .ChangesView, .ConflictsDialog });
    const model = (try j.top()).view_model.ConflictsDialog;
    try expectEqual(1, model.conflicts.len);
    try expectEqual(null, model.skipButton);
}

test "a rebase that applies patches stopped at a commit not applied names the commit, and skips it" {
    const j = try Journey.start(.{});
    defer j.destroy();
    // A rebase waits with HEAD detached, on the base.
    const not_applied: journey.Over = .{
        .branch = "HEAD",
        .operation = .rebase,
        .patchNotApplied = true,
        .patch = "Make a executable",
        .changes = &.{},
    };
    j.notify(.{ .status = j.status(not_applied) });
    const banner = (try j.top()).view_model.ChangesView.banner.?;
    try expectEqual(.rebase, j.app.st().operation.?);
    try expectEqualStrings(
        "The commit \u{201c}Make a executable\u{201d} is not applied: skip it, or abort the rebase",
        banner.text,
    );
    j.send(.@"conflicts.view", {});
    const model = (try j.top()).view_model.ConflictsDialog;
    try expectEqualStrings("Commit Not Applied", model.title);
    try expectEqualStrings(
        "None of the changes of \u{201c}Make a executable\u{201d} are in the base: they don't apply to its " ++
            "files, or each conflict was resolved to the base's side.",
        model.summary.?,
    );
    try expectEqual(null, model.elsewhere);
    try expectEqual(0, model.conflicts.len);
    try expectEqualStrings("Skip Commit", model.skipButton.?);
    try expectEqualStrings("Abort Rebase", model.abortButton.?);
    try expectEqual(null, model.continueButton);
    try expect(try j.can(.@"operation.skip"));
    try expect(!try j.can(.@"operation.continue"));
    const held = (try j.withheld(.@"operation.continue")).?;
    try expectEqual(journey.M.reasonOf(.canContinue, .patchNotApplied), held.reason);
    try expectEqualStrings("None of the commit's changes are applied: skip it instead", held.why);
    j.send(.@"operation.continue", {});
    try j.expectRejected(.not_available);

    // Skipped, the next commit is applied and the rebase is over.
    j.send(.@"operation.skip", {});
    try expectEqualStrings("Skipping the commit\u{2026}", (try j.shown()).running[0].doing);
    try j.finishWith(.@"Op.SkipPatch", j.status(.{ .changes = &.{} }));
    try j.expectSteps(&.{ .@"Git.Skip", .@"Git.Status" });
    try j.expectStack(&.{.ChangesView});
    try expectEqual(null, j.state().repo.operation);
    try expectEqual(null, (try j.top()).view_model.ChangesView.banner);

    // Without a subject, it is the current commit.
    j.notify(.{ .status = j.status(.{ .branch = "HEAD", .operation = .rebase, .patchNotApplied = true }) });
    try expectEqualStrings(
        "The current commit is not applied: skip it, or abort the rebase",
        (try j.top()).view_model.ChangesView.banner.?.text,
    );
}

test "a patch not applied whose subject can't be read is the current patch, and a conflict offers no skip" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .operation = .am, .patchNotApplied = true, .changes = &.{} }) });
    try expectEqualStrings(
        "The current patch is not applied: skip it, or abort applying patches",
        (try j.top()).view_model.ChangesView.banner.?.text,
    );
    j.send(.@"conflicts.view", {});
    try expectEqualStrings(
        "None of the changes of the current patch are in main: they don't apply to its files, " ++
            "or each conflict was resolved to main's side.",
        (try j.top()).view_model.ConflictsDialog.summary.?,
    );
    // A `git am` at a conflict offers no skip, and has no such button.
    const conflicted = j.status(.{ .operation = .am, .patch = "Change a", .conflicts = journey.app_js_conflicted });
    j.notify(.{ .status = conflicted });
    try expect(!try j.can(.@"operation.skip"));
    try expectEqual(null, (try j.top()).view_model.ConflictsDialog.skipButton);
    j.send(.@"operation.skip", {});
    try j.expectRejected(.not_available);
}

test "the summary says it is required once it was touched, and not after a commit empties it" {
    const j = try Journey.start(.{});
    defer j.destroy();
    // Empty and untouched: the summary is quiet, and the form is not valid.
    var form = try j.form(.CommitMessageForm);
    try expectEqual(.quiet, form.state(.summary));
    try expect(!form.valid() and !try j.can(.@"commit.submit"));
    // A description typed touches the summary not.
    j.edit(.{ .CommitMessageForm = .{ .description = "Why." } });
    try expectEqual(.quiet, (try j.form(.CommitMessageForm)).state(.summary));
    j.edit(.{ .CommitMessageForm = .{ .summary = "Up" } });
    j.edit(.{ .CommitMessageForm = .{ .summary = " " } });
    try expectEqualStrings("Required", (try j.form(.CommitMessageForm)).errors.summary.?);
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update" } });
    j.send(.@"commit.submit", {});
    try j.finishWith(.@"Op.Commit", j.status(.{ .changes = &.{}, .ahead = 1 }));
    // The commit emptied the form: the core set it, and nothing is touched.
    form = try j.form(.CommitMessageForm);
    try expectEqualStrings("", form.fields.summary.?);
    try expectEqual(.quiet, form.state(.summary));
}

test "a commit refused for an empty summary shows that it is required, until a commit empties it" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .description = "Why." } });
    j.send(.@"commit.submit", {});
    try expectEqual(0, j.unresolved()); // nothing runs
    var form = try j.form(.CommitMessageForm);
    try expectEqualStrings("Required", form.errors.summary.?);
    try expectEqual(1, (try j.shown()).form.?.refused);
    try expect(!form.valid());
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update" } });
    j.send(.@"commit.submit", {});
    try j.finishWith(.@"Op.Commit", j.status(.{ .changes = &.{}, .ahead = 1 }));
    // The commit set the form: it is untouched again, and the empty summary is quiet.
    form = try j.form(.CommitMessageForm);
    try expectEqual(.quiet, form.state(.summary));
}

const template = "# The summary, in fifty characters\nfeat: \n\n# Why it changed\nWhy:\n";

test "an empty commit form starts from git's commit template, and again after a commit" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .commitTemplate = template }) });
    // The core set it, as git's editor would hold it, comments taken out: nothing is touched.
    var form = try j.form(.CommitMessageForm);
    try expectEqualStrings("feat:", form.fields.summary.?);
    try expectEqualStrings("Why:", form.fields.description.?);
    try expectEqual(0, j.app.touched.get(.CommitMessageForm).count());
    try expectEqual(0, (try j.shown()).form.?.edits);
    // The template is the working tree's draft.
    try expectEqualStrings("feat:", j.core.shared.draftOf(journey.demo).?.summary);

    j.edit(.{ .CommitMessageForm = .{ .summary = "feat: notes" } });
    j.send(.@"commit.submit", {});
    try expectEqualStrings("feat: notes", (try j.request(.@"Op.Commit")).request.@"Op.Commit".summary);
    try j.finishWith(.@"Op.Commit", j.status(.{ .changes = &.{}, .ahead = 1, .commitTemplate = template }));
    form = try j.form(.CommitMessageForm);
    try expectEqualStrings("feat:", form.fields.summary.?);
    try expectEqualStrings("Why:", form.fields.description.?);
    try expectEqual(0, j.app.touched.get(.CommitMessageForm).count());
}

test "a commit template fills no form that holds a message or was edited, amends, or waits on a merge" {
    const j = try Journey.start(.{});
    defer j.destroy();
    // A message typed stays.
    j.edit(.{ .CommitMessageForm = .{ .summary = "Mine" } });
    j.notify(.{ .status = j.status(.{ .commitTemplate = template }) });
    try expectEqualStrings("Mine", (try j.form(.CommitMessageForm)).fields.summary.?);
    // So does a message emptied by hand: the person cleared it.
    j.edit(.{ .CommitMessageForm = .{ .summary = "" } });
    j.notify(.{ .status = j.status(.{ .commitTemplate = template }) });
    try expectEqualStrings("", (try j.form(.CommitMessageForm)).fields.summary.?);

    // A merge that waits has git's message, not the template.
    const k = try Journey.start(.{});
    defer k.destroy();
    k.notify(.{ .status = k.status(.{ .operation = .merge, .commitTemplate = template }) });
    try expectEqualStrings("", (try k.form(.CommitMessageForm)).fields.summary.?);

    // Amend mode starts from the commit it amends, and leaving it keeps that message, as GitHub
    // Desktop keeps it; a status read after it fills nothing either.
    const l = try amendingHead(amended);
    defer l.destroy();
    const head = l.status(.{ .ahead = 1, .commits = &.{amended}, .totalCommits = 1, .commitTemplate = template });
    l.notify(.{ .status = head });
    try expectEqualStrings("Add notes", (try l.form(.CommitMessageForm)).fields.summary.?);
    l.send(.@"amend.stop", {});
    try amendEnded(l, "Add notes");
    l.notify(.{ .status = head });
    try expectEqualStrings("Add notes", (try l.form(.CommitMessageForm)).fields.summary.?);

    // Emptied by hand before amend mode is left, it stays empty: the template fills no form a
    // person edited.
    const m = try amendingHead(amended);
    defer m.destroy();
    m.notify(.{ .status = head });
    m.edit(.{ .CommitMessageForm = .{ .summary = "" } });
    m.send(.@"amend.stop", {});
    try amendEnded(m, "");
}

test "a file row has its folder and its name, and the list counts the files" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const nested: []const t.Change = &.{
        .{ .path = "src/app/main.zig", .kind = .modified },
        .{ .path = "README.md", .kind = .untracked },
    };
    j.notify(.{ .status = j.status(.{ .changes = nested }) });
    const model = (try j.shown()).top().view_model.ChangesView;
    try expectEqualStrings("2 changed files", model.filesLabel);
    try expectEqualStrings("src/app/", model.files.?[0].folder.?);
    try expectEqualStrings("main.zig", model.files.?[0].name);
    try expectEqual(null, model.files.?[1].folder);
    try expectEqualStrings("README.md", model.files.?[1].name);
    j.notify(.{ .status = j.status(.{ .changes = &.{} }) });
    try expectEqualStrings("0 changed files", (try j.shown()).top().view_model.ChangesView.filesLabel);
}

test "undoing a commit puts its message back into the form" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update app.js" } });
    j.send(.@"commit.submit", {});
    try j.finishWith(.@"Op.Commit", j.status(.{
        .changes = &.{},
        .ahead = 1,
        .commits = &.{
            .{ .sha = "c3", .summary = "Update app.js", .pushed = false, .tags = &.{} },
            .{ .sha = "b2", .summary = "Add app.js", .pushed = true, .tags = &.{} },
        },
        .totalCommits = 3,
    }));

    j.send(.@"commit.undo", {});
    try j.expectStack(&.{ .ChangesView, .ConfirmUndoCommitDialog }); // Settings › Prompts asks first
    j.send(.@"dialog.submit", {});
    // The message comes from the commit the model holds; git sets the branch back.
    try expectEqualStrings("Update app.js", (try j.request(.@"Op.UndoCommit")).request.@"Op.UndoCommit".message);
    _ = try j.step(.@"Op.UndoCommit", .@"Git.ResetSoft");
    try j.finishWith(.@"Op.UndoCommit", j.status(.{}));
    try j.expectStack(&.{.ChangesView});
    const model = (try j.shown()).top().view_model.ChangesView;
    try expectEqualStrings("Update app.js", (try j.form(.CommitMessageForm)).fields.summary.?);
    // The core set the summary: the form had no edit since the one the shell sent.
    try expectEqual(1, (try j.shown()).form.?.edits);
    try expectEqual(null, model.lastCommit);
    try expect(!try j.can(.@"commit.undo"));
}

test "undoing a commit, with one commit of the history loaded, names it and puts it back" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update app.js" } });
    j.send(.@"commit.submit", {});
    try j.finishWith(.@"Op.Commit", j.status(.{
        .changes = &.{},
        .ahead = 1,
        .commits = &.{.{ .sha = "c3", .summary = "Update app.js", .pushed = false, .tags = &.{} }},
        .totalCommits = 3,
    }));
    j.send(.@"commit.undo", {});
    const asked = (try j.shown()).top().view_model.ConfirmUndoCommitDialog.confirmation;
    try expect(std.mem.find(u8, asked.message, "\u{201c}Update app.js\u{201d}") != null);
    j.send(.@"dialog.submit", {});
    try expectEqualStrings("Update app.js", (try j.request(.@"Op.UndoCommit")).request.@"Op.UndoCommit".message);
}

test "undoing the first commit of a branch leaves it without a commit, the files to commit again" {
    const first: t.CommitInfo = .{
        .sha = "a1",
        .summary = "Start the project",
        .description = "With its first files.",
        .pushed = false,
        .tags = &.{},
    };
    const j = try Journey.start(.{ .settings = .{ .prompts = .{ .undoCommit = false } } });
    defer j.destroy();
    // A repository of one branch with one commit, and no remote.
    var alone: journey.Over = .{
        .branch = "work",
        .defaultBranch = "work",
        .branches = &.{"work"},
        .published = &.{},
        .remote = false,
        .remoteName = null,
        .remoteBranches = &.{},
        .changes = &.{},
        .commits = &.{first},
        .totalCommits = 1,
    };
    j.notify(.{ .status = j.status(alone) });
    try expect(try j.can(.@"commit.undo"));
    j.send(.@"commit.undo", {});
    // The branch has no commit before it to go back to: its ref goes, which names the commit.
    const undo = (try j.request(.@"Op.UndoCommit")).request.@"Op.UndoCommit";
    try expectEqualStrings("a1", undo.first.?);
    try expectEqualStrings("a1", (try j.step(.@"Op.UndoCommit", .@"Git.UndoFirstCommit")).sha);
    // HEAD is on the branch without a commit, and every file is one to commit again.
    alone.changes = &.{
        .{ .path = "README.md", .kind = .untracked },
        .{ .path = "app.js", .kind = .untracked },
    };
    alone.tip = .unborn;
    alone.commits = &.{};
    alone.totalCommits = 0;
    // A second report of the undo comes late, and changes nothing.
    try j.answerTwice(.@"Op.UndoCommit", .{ .@"Git.UndoFirstCommit" = {} });
    try j.finishWith(.@"Op.UndoCommit", j.status(alone));
    try j.expectStack(&.{.ChangesView});
    const form = (try j.form(.CommitMessageForm)).fields;
    try expectEqualStrings("Start the project", form.summary.?);
    try expectEqualStrings("With its first files.", form.description.?);
    const model = (try j.shown()).top().view_model.ChangesView;
    try expectEqual(null, model.lastCommit);
    try expectEqualStrings("2 changed files", model.filesLabel);
    try expect(!try j.can(.@"commit.undo"));
}

test "amending starts with the message of the last commit" {
    const head: t.CommitInfo = .{ .sha = "c3", .summary = "Add notes", .pushed = false, .tags = &.{} };
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .ahead = 1, .commits = &.{head}, .totalCommits = 1 }) });
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = "c3" });
    try expect(try j.can(.@"commit.amend")); // the menu's commit is HEAD
    j.send(.@"commit.amend", {});
    try j.expectStack(&.{.ChangesView});
    try expectEqual(0, j.unresolved()); // entering amend mode needs no request
    var model = (try j.shown()).top().view_model.ChangesView;
    try expectEqualStrings("Amend last commit", model.commitButton);
    // The form says what it amends, and amend mode can be left.
    try expectEqualStrings("Amending: Add notes", model.amending.?);
    try expect(try j.can(.@"amend.stop"));
    try expectEqualStrings("Add notes", (try j.form(.CommitMessageForm)).fields.summary.?);

    j.edit(.{ .CommitMessageForm = .{ .description = "With the notes." } });
    j.send(.@"commit.submit", {});
    const amend = (try j.request(.@"Op.AmendCommit")).request.@"Op.AmendCommit";
    try expectEqualStrings("Add notes", amend.summary); // what a commit sends
    try expectEqualStrings("With the notes.", amend.description);
    try expectEqual(2, amend.paths.len);
    try j.finishWith(.@"Op.AmendCommit", j.status(.{ .ahead = 1, .changes = &.{}, .commits = &.{head} }));
    model = (try j.shown()).top().view_model.ChangesView;
    // The commit amended is the most recent local commit, which Undo takes back, as after a commit.
    try expect(!j.state().repo.amending and j.state().repo.canUndoCommit);
    try expectEqual(null, model.amending);
    try expect(!try j.can(.@"amend.stop"));
    try expectEqualStrings("", (try j.form(.CommitMessageForm)).fields.summary.?);
}

/// A journey in amend mode of `head`, HEAD of the status, with its message in the form.
fn amendingHead(head: t.CommitInfo) !*Journey {
    const j = try Journey.start(.{});
    errdefer j.destroy();
    j.notify(.{ .status = j.status(.{ .ahead = 1, .commits = &.{head}, .totalCommits = 1 }) });
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = head.sha });
    j.send(.@"commit.amend", {});
    try expect(j.state().repo.amending);
    return j;
}

/// Amend mode is over: the form commits anew and says nothing of amending, and keeps the message
/// it held, as GitHub Desktop keeps it.
fn amendEnded(j: *Journey, summary: []const u8) !void {
    try expect(!j.state().repo.amending);
    try expect(!try j.can(.@"amend.stop"));
    const model = try j.modelOf(.ChangesView);
    try expectEqual(null, model.amending);
    try expect(!std.mem.eql(u8, "Amend last commit", model.commitButton));
    try expectEqualStrings(summary, (try j.form(.CommitMessageForm)).fields.summary.?);
    // The draft, where the form holds one, amends nothing.
    if (j.core.shared.draftOf(journey.demo)) |draft| try expectEqual(null, draft.amends);
}

const amended: t.CommitInfo = .{ .sha = "c3", .summary = "Add notes", .pushed = false, .tags = &.{} };

test "Undo is hidden while the commit it would take back is amended" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const before: t.CommitInfo = .{ .sha = "b2", .summary = "Add app.js", .pushed = true, .tags = &.{} };
    j.notify(.{ .status = j.status(.{ .ahead = 1, .commits = &.{ amended, before }, .totalCommits = 3 }) });
    try expect(try j.can(.@"commit.undo"));
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = amended.sha });
    j.send(.@"commit.amend", {});
    try expect(!try j.can(.@"commit.undo"));
    try expectEqual(null, (try j.modelOf(.ChangesView)).lastCommit);
    j.send(.@"amend.stop", {});
    try expect(try j.can(.@"commit.undo"));
}

test "amend mode stays while a status names the commit it amends as HEAD" {
    const j = try amendingHead(amended);
    defer j.destroy();
    // A file changed outside, and a refresh: HEAD is the same commit.
    j.notify(.{ .status = j.status(.{ .ahead = 1, .commits = &.{amended}, .totalCommits = 1 }) });
    j.send(.@"app.activated", {});
    const same = j.status(.{ .ahead = 1, .commits = &.{amended}, .totalCommits = 1 });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = same });
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = .{} });
    try expect(j.state().repo.amending);
    try expectEqualStrings("Amending: Add notes", (try j.modelOf(.ChangesView)).amending.?);
    try expectEqualStrings("c3", j.core.shared.draftOf(journey.demo).?.amends.?);
}

test "a commit made outside GitDesk ends amend mode, and the message stays" {
    const j = try amendingHead(amended);
    defer j.destroy();
    const outside: t.CommitInfo = .{ .sha = "c4", .summary = "Made in a terminal", .pushed = false, .tags = &.{} };
    j.notify(.{ .status = j.status(.{ .ahead = 2, .commits = &.{ outside, amended }, .totalCommits = 2 }) });
    try amendEnded(j, "Add notes");
}

test "a checkout made outside GitDesk ends amend mode" {
    const j = try amendingHead(amended);
    defer j.destroy();
    const other: t.CommitInfo = .{ .sha = "f1", .summary = "Start the feature", .pushed = false, .tags = &.{} };
    j.notify(.{ .status = j.status(.{ .branch = "feature", .commits = &.{other}, .totalCommits = 1 }) });
    try amendEnded(j, "Add notes");
}

test "a reset made outside GitDesk ends amend mode, and an edit of the message keeps it ended" {
    const j = try amendingHead(amended);
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Add the notes" } });
    // The branch reset to the commit before the one amended.
    j.notify(.{ .status = j.status(.{}) });
    try amendEnded(j, "Add the notes");
    j.edit(.{ .CommitMessageForm = .{ .description = "And why." } });
    try expect(!j.state().repo.amending);
}

test "a conflict that waits ends amend mode, and amending doesn't start while one waits" {
    const j = try amendingHead(amended);
    defer j.destroy();
    const conflicts: []const t.Conflict = &.{.{ .path = "app.js", .head = .modified, .incoming = .modified }};
    const conflicted = j.status(.{
        .ahead = 1,
        .commits = &.{amended},
        .totalCommits = 1,
        .operation = .merge,
        .conflicts = conflicts,
    });
    // HEAD is still the commit amended, and a merge waits with a conflict.
    j.notify(.{ .status = conflicted });
    try amendEnded(j, "Add notes");
    // Asked for again, the message is the commit's, and amend mode doesn't start.
    j.edit(.{ .CommitMessageForm = .{ .summary = "Something else" } });
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = "c3" });
    try expect(try j.can(.@"commit.amend"));
    j.send(.@"commit.amend", {});
    try expect(!j.state().repo.amending);
    try expectEqualStrings("Add notes", (try j.form(.CommitMessageForm)).fields.summary.?);
}

test "amend mode fills the form anew, and nothing of it is touched" {
    // A commit made with an empty message, as `git commit --allow-empty-message` makes one.
    const head: t.CommitInfo = .{ .sha = "c3", .summary = "", .pushed = false, .tags = &.{} };
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .ahead = 1, .commits = &.{head}, .totalCommits = 1 }) });
    j.edit(.{ .CommitMessageForm = .{ .summary = "" } });
    try expectEqual(.@"error", (try j.form(.CommitMessageForm)).state(.summary));
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = "c3" });
    j.send(.@"commit.amend", {});
    try expect(j.state().repo.amending);
    // The summary the commit has is empty, and says nothing until the user edits it.
    try expectEqual(.quiet, (try j.form(.CommitMessageForm)).state(.summary));
}

test "amending a pushed commit warns first, and can be left" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = "b2" });
    j.send(.@"commit.amend", {});
    try j.expectStack(&.{ .HistoryView, .AmendRequiresForcePushDialog });
    j.send(.@"dialog.submit", {});
    try j.expectStack(&.{.ChangesView});
    try expect(j.state().repo.amending);
    try expect((try j.shown()).top().view_model.ChangesView.amending != null);
    // The summary emptied while amending says it is required.
    j.edit(.{ .CommitMessageForm = .{ .summary = "" } });
    try expectEqualStrings("Required", (try j.form(.CommitMessageForm)).errors.summary.?);
    j.send(.@"amend.stop", {});
    // Left, the form says nothing of amending, the commit button commits again, and the message
    // stays as it stands, as GitHub Desktop keeps it: the summary emptied still says it is required.
    try amendEnded(j, "");
    try expectEqualStrings("Required", (try j.form(.CommitMessageForm)).errors.summary.?);
}

test "the warning of an amend's force push has its box, which turns the prompt off as it is confirmed" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = "b2" });
    j.send(.@"commit.amend", {});
    try j.expectStack(&.{ .HistoryView, .AmendRequiresForcePushDialog });
    const box = (try j.shown()).top().view_model.AmendRequiresForcePushDialog.dontShowAgain.?;
    try expectEqualStrings("Do not show this message again", box.text);
    try expect(!box.checked);
    // Cancelled with the box ticked, the prompt stays on.
    j.send(.@"prompt.dontShowAgain.toggle", {});
    j.send(.@"dialog.cancel", {});
    try expect(j.state().settings.prompts.forcePushing);
    j.send(.@"commit.contextMenu", .{ .sha = "b2" });
    j.send(.@"commit.amend", {});
    try expect(!(try j.shown()).top().view_model.AmendRequiresForcePushDialog.dontShowAgain.?.checked);
    j.send(.@"prompt.dontShowAgain.toggle", {});
    j.send(.@"dialog.submit", {});
    try expectEqual(.forcePushing, (try j.step(.@"Op.ConfirmAmend", .@"State.PromptOff")).prompt);
    try j.finishEmpty(.@"Op.ConfirmAmend");
    try j.expectStack(&.{.ChangesView});
    try expect(j.state().repo.amending);
    try expect(!j.state().settings.prompts.forcePushing);
    // The prompt off, the next amend warns of nothing.
    j.send(.@"amend.stop", {});
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = "b2" });
    j.send(.@"commit.amend", {});
    try j.expectStack(&.{.ChangesView});
    try expect(j.state().repo.amending);
}

test "an amend confirmed with the box clear turns nothing off, and one of a commit not pushed warns of nothing" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = "b2" });
    j.send(.@"commit.amend", {});
    j.send(.@"dialog.submit", {});
    try expect(j.state().repo.amending);
    for (j.asked.items) |asked| try expect(asked.effect != .@"State.PromptOff");
    try expect(j.state().settings.prompts.forcePushing);
    j.send(.@"amend.stop", {});
    // The upstream lacks HEAD: no warning, whatever a remote's branch holds.
    j.notify(.{ .status = j.status(.{ .ahead = 1 }) });
    try expect(!j.state().repo.amendRewritesPushed);
    // Without an upstream, a remote's branch that holds HEAD warns, and none that does warns of
    // nothing.
    j.notify(.{ .status = j.status(.{ .published = &.{"feature-x"} }) });
    try expect(j.state().repo.amendRewritesPushed);
    j.notify(.{ .status = j.status(.{ .published = &.{"feature-x"}, .commits = &.{
        .{ .sha = "b2", .summary = "Add app.js", .pushed = false, .tags = &.{} },
        .{ .sha = "a1", .summary = "Initial commit", .pushed = true, .tags = &.{} },
    } }) });
    try expect(!j.state().repo.amendRewritesPushed);
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = "b2" });
    j.send(.@"commit.amend", {});
    try j.expectStack(&.{.ChangesView});
    try expect(j.state().repo.amending);
}

test "an amend of a pushed commit warns of nothing while Settings › Prompts › Force pushing is off" {
    const j = try Journey.start(.{ .settings = .{ .prompts = .{ .forcePushing = false } } });
    defer j.destroy();
    try expect(j.state().repo.amendRewritesPushed);
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = "b2" });
    j.send(.@"commit.amend", {});
    try j.expectStack(&.{.ChangesView});
    try expect(j.state().repo.amending);
}

test "the path of a context menu reaches the discard" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.contextMenu", .{ .path = "notes.txt" });
    j.send(.@"changes.file.discard", {});
    try j.expectStack(&.{ .ChangesView, .ConfirmDiscardChangesDialog });
    j.send(.@"dialog.submit", {});
    const request = try j.request(.@"Op.DiscardChanges");
    try expectEqualStrings("notes.txt", request.call.params.@"Op.DiscardChanges".path.?);
    try expectEqualStrings("notes.txt", request.request.@"Op.DiscardChanges".files.paths[0]);
    try expectEqual(0, request.request.@"Op.DiscardChanges".files.restored.len);
    // A new file: it leaves the index, and is deleted.
    try expectEqualStrings("notes.txt", (try j.step(.@"Op.DiscardChanges", .@"Git.ResetIndex")).paths.?[0]);
    try j.answer(.@"Op.DiscardChanges", .{ .@"Git.ResetIndex" = {} });
    try expectEqualStrings("notes.txt", (try j.step(.@"Op.DiscardChanges", .@"Git.Clean")).paths.?[0]);
    try j.finishWith(.@"Op.DiscardChanges", j.status(.{ .changes = &.{.{ .path = "app.js", .kind = .modified }} }));
    try j.expectSteps(&.{ .@"Git.ResetIndex", .@"Git.Clean", .@"Git.Status" });
    try j.expectStack(&.{.ChangesView});
    try expectEqual(1, (try j.shown()).top().view_model.ChangesView.files.?.len);

    // A file the last commit has comes back from it.
    j.send(.@"changes.file.contextMenu", .{ .path = "app.js" });
    j.send(.@"changes.file.discard", {});
    j.send(.@"dialog.submit", {});
    try j.answer(.@"Op.DiscardChanges", .{ .@"Git.ResetIndex" = {} });
    try expectEqualStrings("app.js", (try j.step(.@"Op.DiscardChanges", .@"Git.RestoreFiles")).paths[0]);
    // A second report of the restore comes late, and changes nothing.
    try j.answerTwice(.@"Op.DiscardChanges", .{ .@"Git.RestoreFiles" = {} });
    try j.finishWith(.@"Op.DiscardChanges", j.status(.{ .changes = &.{} }));
}

test "a failed step is followed by the status it left, and then the operation fails" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update" } });
    j.send(.@"commit.submit", {});
    try j.noLargeFiles(.@"Op.Commit");
    try j.answer(.@"Op.Commit", .{ .@"Git.ResetIndex" = {} });
    try j.answer(.@"Op.Commit", .{ .@"Git.Add" = {} });
    // A hook refuses the commit: the index is set back before the status is read, and holds
    // nothing of the commit.
    try j.fail(.@"Op.Commit", .{ .name = .@"Git.Failed", .cause = "the hook said no" });
    try expectEqual(null, (try j.step(.@"Op.Commit", .@"Git.ResetIndex")).paths);
    try j.answer(.@"Op.Commit", .{ .@"Git.ResetIndex" = {} });
    try j.answer(.@"Op.Commit", .{ .@"Git.Status" = j.status(.{}) });
    try j.expectSteps(&.{
        .@"Git.LargeFiles", .@"Git.ResetIndex", .@"Git.Add", .@"Git.Commit", .@"Git.ResetIndex", .@"Git.Status",
    });
    try j.expectStack(&.{ .ChangesView, .ErrorDialog });
    try expectEqual(.@"Git.Failed", (try j.shown()).@"error".?.name);
    try expectEqualStrings("the hook said no", (try j.shown()).@"error".?.cause);
    try expectEqualStrings("Update", j.app.forms.get(.CommitMessageForm).?.summary.?); // the message stays
}

test "an index that can't be set back after a failed commit ends the call with the commit's error" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.edit(.{ .CommitMessageForm = .{ .summary = "Update" } });
    j.send(.@"commit.submit", {});
    try j.noLargeFiles(.@"Op.Commit");
    try j.answer(.@"Op.Commit", .{ .@"Git.ResetIndex" = {} });
    try j.answer(.@"Op.Commit", .{ .@"Git.Add" = {} });
    try j.fail(.@"Op.Commit", .{ .name = .@"Git.Failed", .cause = "the hook said no" });
    // Setting the index back fails too: the status is still read, and the error is the commit's.
    try j.fail(.@"Op.Commit", .{ .name = .@"Git.Failed", .cause = "the index can't be written" });
    try j.answer(.@"Op.Commit", .{ .@"Git.Status" = j.status(.{}) });
    try j.expectSteps(&.{
        .@"Git.LargeFiles", .@"Git.ResetIndex", .@"Git.Add", .@"Git.Commit", .@"Git.ResetIndex", .@"Git.Status",
    });
    try j.expectStack(&.{ .ChangesView, .ErrorDialog });
    try expectEqual(.@"Git.Failed", (try j.shown()).@"error".?.name);
    try expectEqualStrings("the hook said no", (try j.shown()).@"error".?.cause);
}

test "a repository changed from outside while a switch opens it shows the change" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"repositoryList.toggle", {});
    // The repository of the window, picked from the list, is read and opened again.
    j.send(.@"repository.select", .{ .repository = journey.demo });
    try j.answer(.@"Op.SwitchRepository", .{ .@"Git.Status" = j.status(.{}) });
    // A terminal commits there while the switch saves what is open.
    j.notify(.{ .status = j.status(.{ .ahead = 1 }) });
    try j.answer(.@"Op.SwitchRepository", .{ .@"State.Open" = {} });
    try j.expectStack(&.{.ChangesView});
    try expectEqualStrings(journey.demo, j.app.workTree().?);
    // The window opens with the status of after the commit, not the one the switch read.
    try expectEqual(1, j.app.st().ahead);
}

test "a fetch that waited for a switch runs before the window opens, which then reads the repository" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"repositoryList.toggle", {});
    j.send(.@"repository.select", .{ .repository = journey.demo });
    try j.answer(.@"Op.SwitchRepository", .{ .@"Git.Status" = j.status(.{}) });
    // The fetch is of the repository the switch opens, and waits for it.
    try j.startTask(.AutoFetch);
    try expectEqual(null, (try j.request(.@"Op.Fetch")).effect);
    try j.answer(.@"Op.SwitchRepository", .{ .@"State.Open" = {} });
    // The fetch runs first, and the window that opens waits for it.
    try j.finishWith(.@"Op.Fetch", j.status(.{ .behind = 2 }));
    // The status the switch read is from before the fetch: the window reads the repository.
    try expectEqualStrings(journey.demo, (try j.step(.@"Op.OpenWindow", .@"Git.Status")).worktree);
    try j.answer(.@"Op.OpenWindow", .{ .@"Git.Status" = j.status(.{ .behind = 2 }) });
    try j.expectStack(&.{.ChangesView});
    try expectEqualStrings(journey.demo, j.app.workTree().?);
    try expectEqual(2, j.app.st().behind);
}

test "an outcome for a repository that is no longer current is dropped" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    const diff = try j.idOf(.@"Op.LoadDiff");

    j.send(.@"repositoryList.toggle", {});
    j.send(.@"repository.select", .{ .repository = "/r/other" });
    // The switch acts on the repository it opens, so it doesn't wait for the diff of the one it leaves.
    const switching = try j.request(.@"Op.SwitchRepository");
    try expectEqualStrings("/r/other", switching.request.@"Op.SwitchRepository".repository);
    try expectEqualStrings("/r/other", switching.subject.?.repository.?);
    const other = j.status(.{ .repository = "/r/other", .branch = "trunk", .changes = &.{} });
    try j.answer(.@"Op.SwitchRepository", .{ .@"Git.Status" = other });
    try expectEqualStrings("/r/other", (try j.step(.@"Op.SwitchRepository", .@"State.Open")).repository);
    try j.answer(.@"Op.SwitchRepository", .{ .@"State.Open" = {} });
    try j.answer(.@"Op.ReadIssues", .{ .@"Git.Issues" = .{} });
    try j.expectStack(&.{.ChangesView});
    try expectEqualStrings("trunk", j.app.st().branch);
    // The toolbar names it.
    try expectEqualStrings("other", (try j.shown()).top().view_model.ChangesView.chrome.repository.?);
    try expectEqual(null, j.app.selection.file.get()); // what was selected belongs to the repository left

    j.resolve(diff, .{ .result = .{ .@"Git.Diff" = two_hunks } });
    j.resolve(diff, .{ .result = .{ .@"Git.Status" = j.status(.{ .branch = "late" }) } });
    try expectEqual(.noChanges, (try j.shown()).top().view_model.ChangesView.diff);
    try expectEqualStrings("trunk", j.app.st().branch);
    try j.expectRunning(&.{});
    try expectEqual(2, j.app.repositoryList().len);
}

test "a diff that loads while the user switches away and back is not shown" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    const diff = try j.idOf(.@"Op.LoadDiff");
    try j.switchTo("/r/other", j.status(.{ .repository = "/r/other", .changes = &.{} }));
    try j.switchTo(journey.demo, j.status(.{}));
    // The switch cleared the selection: the diff that loads was asked for before it.
    j.resolve(diff, .{ .result = .{ .@"Git.Diff" = two_hunks } });
    j.resolve(diff, .{ .result = .{ .@"Git.Status" = j.status(.{}) } });
    try expectEqual(null, j.app.selection.file.get());
    try expectEqual(.nothingSelected, (try j.shown()).top().view_model.ChangesView.diff);
    try j.expectRunning(&.{});
}

test "a diff that fails after the user switched away and back ends quietly" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    const diff = try j.idOf(.@"Op.LoadDiff");
    try j.switchTo("/r/other", j.status(.{ .repository = "/r/other", .changes = &.{} }));
    try j.switchTo(journey.demo, j.status(.{}));
    // The switch cleared the selection: the diff that fails was asked for before it.
    j.resolve(diff, .{ .failure = .{ .name = .@"Git.Failed", .cause = "unreadable" } });
    j.resolve(diff, .{ .result = .{ .@"Git.Status" = j.status(.{}) } });
    try expectEqual(null, j.app.notice.get());
    try expectEqual(null, j.app.selection.file.get());
    try j.expectRunning(&.{});
}

test "a status read before the user switches away and back is older than the switch's" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"app.activated", {});
    const refresh = try j.idOf(.@"Op.RefreshStatus");
    // The executor numbers a snapshot when its read begins: this one began before the switches.
    const early = j.status(.{ .branch = "early" });
    try j.switchTo("/r/other", j.status(.{ .repository = "/r/other", .changes = &.{} }));
    try j.switchTo(journey.demo, j.status(.{}));
    j.resolve(refresh, .{ .result = .{ .@"Git.Status" = early } });
    try expectEqualStrings("main", j.app.st().branch);
    // The working tree it was made for is open again: it reads its issues.
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Issues" = .{} });
    try j.expectRunning(&.{});
}

test "a payload that holds what its type can't rule out fails the operation" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "" });
    try j.expectStack(&.{ .ChangesView, .ErrorDialog });
    const err = (try j.shown()).@"error".?;
    try expectEqual(.@"Input.Invalid", err.name);
    try expectEqualStrings("path must not be empty", err.cause);
    try expectEqual(0, j.unresolved());
    try expectEqual(null, j.app.selection.file.get());
}

test "a row of a file the status doesn't hold, which a status since dropped, is neither selected nor left out" {
    const j = try Journey.start(.{});
    defer j.destroy();
    try expect(!j.app.isChanged("gone.txt"));
    j.send(.@"changes.file.toggleInclude", .{ .path = "gone.txt" });
    try j.expectStack(&.{ .ChangesView, .ErrorDialog });
    try expectEqual(.@"Input.Invalid", (try j.shown()).@"error".?.name);
    try expect(!j.app.isExcluded("gone.txt"));
    j.send(.@"dialog.cancel", {});
    j.send(.@"changes.file.select", .{ .path = "gone.txt" });
    try j.expectStack(&.{ .ChangesView, .ErrorDialog });
    try expectEqual(0, j.unresolved());
    try expectEqual(null, j.app.selection.file.get());
}

/// The diff of `app.js` as the journeys of picked lines read it: two hunks, with the rows
/// 1 header, 2 context, 3 removed, 4 added, 5 added, 6 context, then 7 header, 8 context and
/// 9 removed.
const picked_diff: t.LoadedDiff = .{
    .path = "app.js",
    .hunks = &.{
        .{ .header = "@@ -1,3 +1,4 @@", .oldStart = 1, .oldLines = 3, .newStart = 1, .newLines = 4, .lines = &.{
            .{ .kind = .context, .oldLine = 1, .newLine = 1, .text = "one" },
            .{ .kind = .removed, .oldLine = 2, .text = "two" },
            .{ .kind = .added, .newLine = 2, .text = "2" },
            .{ .kind = .added, .newLine = 3, .text = "2a" },
            .{ .kind = .context, .oldLine = 3, .newLine = 4, .text = "three" },
        } },
        .{ .header = "@@ -9,2 +10,1 @@", .oldStart = 9, .oldLines = 2, .newStart = 10, .newLines = 1, .lines = &.{
            .{ .kind = .context, .oldLine = 9, .newLine = 10, .text = "nine" },
            .{ .kind = .removed, .oldLine = 10, .text = "ten" },
        } },
    },
};

/// The rows of the diff the changes view shows.
fn rowsShown(j: *Journey) ![]const t.DiffRow {
    return (try linesOf((try j.shown()).top().view_model.ChangesView)).lines.items;
}

/// How much of `path` the next commit includes, as its row in the list says.
fn inclusionOf(j: *Journey, path: []const u8) !t.Inclusion {
    for ((try j.shown()).top().view_model.ChangesView.files.?) |file| {
        if (std.mem.eql(u8, file.path, path)) return file.inclusion;
    }
    return error.TestFileNotListed;
}

test "a click in the gutter leaves a line out, and the hunk, the file and all files say some" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, picked_diff);
    try expect(j.state().selection.diffSelectable);
    try expect((try linesOf((try j.shown()).top().view_model.ChangesView)).selectable);
    var rows = try rowsShown(j);
    // Every changed line is included, a line of context says nothing, and each toggles but context.
    try expectEqual(.{ .all, true }, .{ rows[0].inclusion.?, rows[0].toggles });
    try expectEqual(.{ null, false }, .{ rows[1].inclusion, rows[1].toggles });
    try expectEqual(.{ .all, true }, .{ rows[2].inclusion.?, rows[2].toggles });
    try expect(try j.can(.@"diff.line.toggleInclude"));

    j.send(.@"diff.line.toggleInclude", .{ .path = "app.js", .from = 4, .to = 4 }); // "+2"
    try expectEqual(0, j.unresolved()); // it needs no request
    rows = try rowsShown(j);
    try expectEqual(.none, rows[3].inclusion.?);
    try expectEqual(.all, rows[4].inclusion.?);
    try expectEqual(.some, rows[0].inclusion.?); // the hunk
    try expectEqual(.all, rows[6].inclusion.?); // the other hunk
    try expectEqual(.some, try inclusionOf(j, "app.js"));
    try expectEqual(.all, try inclusionOf(j, "notes.txt"));
    const model = (try j.shown()).top().view_model.ChangesView;
    try expectEqual(.some, model.files.?[0].inclusion);
    try expectEqual(.mixed, model.includeAll);
    try expectEqualStrings("Commit 2 files to main", model.commitButton);
    // The range `slice` reads says the same.
    const range = j.slice(j.arena.allocator(), .diffLines, 3, 1, null).?;
    try expectEqual(.none, range[0].diffLines.inclusion.?);

    // Clicked again, the file is included whole.
    j.send(.@"diff.line.toggleInclude", .{ .path = "app.js", .from = 4, .to = 4 });
    try expectEqual(.all, try inclusionOf(j, "app.js"));
    try expectEqual(.on, (try j.shown()).top().view_model.ChangesView.includeAll);
    try expectEqual(0, j.app.partialFiles().len);
}

test "a hunk toggles whole, a drag follows the line it starts on, and a checkbox includes the file whole" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, picked_diff);
    j.send(.@"diff.hunk.toggleInclude", .{ .path = "app.js", .hunk = 1 });
    var rows = try rowsShown(j);
    try expectEqual(.none, rows[6].inclusion.?);
    try expectEqual(.none, rows[8].inclusion.?);
    try expectEqual(.all, rows[0].inclusion.?);
    // A drag over the rows 2 to 4 starts at "-two", which is included: it leaves out both lines.
    j.send(.@"diff.line.toggleInclude", .{ .path = "app.js", .from = 2, .to = 4 });
    rows = try rowsShown(j);
    try expectEqual(.{ Inclusion.none, Inclusion.none, Inclusion.all }, .{
        rows[2].inclusion.?, rows[3].inclusion.?, rows[4].inclusion.?,
    });
    // A hunk with some lines included is included whole by a click.
    j.send(.@"diff.hunk.toggleInclude", .{ .path = "app.js", .hunk = 0 });
    try expectEqual(.all, (try rowsShown(j))[0].inclusion.?);
    try expectEqual(.some, try inclusionOf(j, "app.js"));
    // A drag upwards from "+2a", left out, onto "-two" and "+2", included, includes all three: the
    // line it starts on decides, as in GitHub Desktop.
    j.send(.@"diff.line.toggleInclude", .{ .path = "app.js", .from = 5, .to = 5 });
    j.send(.@"diff.line.toggleInclude", .{ .path = "app.js", .from = 5, .to = 2 });
    rows = try rowsShown(j);
    try expectEqual(.{ Inclusion.all, Inclusion.all, Inclusion.all }, .{
        rows[2].inclusion.?, rows[3].inclusion.?, rows[4].inclusion.?,
    });

    // The file's checkbox: some lines, then all of them, then none.
    j.send(.@"changes.file.toggleInclude", .{ .path = "app.js" });
    try expectEqual(.all, try inclusionOf(j, "app.js"));
    j.send(.@"changes.file.toggleInclude", .{ .path = "app.js" });
    try expectEqual(.none, try inclusionOf(j, "app.js"));
    try expectEqual(.none, (try rowsShown(j))[2].inclusion.?);
    // A line of a file left out is the one the next commit includes of it.
    j.send(.@"diff.line.toggleInclude", .{ .path = "app.js", .from = 9, .to = 9 });
    try expectEqual(.some, try inclusionOf(j, "app.js"));
    rows = try rowsShown(j);
    try expectEqual(.{ Inclusion.none, Inclusion.all }, .{ rows[2].inclusion.?, rows[8].inclusion.? });
    // Including all files includes each whole.
    j.send(.@"changes.includeAll.toggle", {});
    try expectEqual(.all, try inclusionOf(j, "app.js"));
    try expectEqual(.on, (try j.shown()).top().view_model.ChangesView.includeAll);
}

const Inclusion = t.Inclusion;

test "a toggle of lines of a file whose diff is not shown, or of rows it hasn't, is refused" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, picked_diff);
    const refused = struct {
        fn by(at: *Journey, cause: []const u8) !void {
            try at.expectStack(&.{ .ChangesView, .ErrorDialog });
            const err = (try at.shown()).@"error".?;
            try expectEqual(.@"Input.Invalid", err.name);
            try expectEqualStrings(cause, err.cause);
            at.send(.@"dialog.submit", {});
        }
    }.by;
    j.send(.@"diff.line.toggleInclude", .{ .path = "notes.txt", .from = 1, .to = 2 });
    try refused(j, "the lines of the file are not shown");
    j.send(.@"diff.line.toggleInclude", .{ .path = "app.js", .from = 9, .to = 10 });
    try refused(j, "the diff has no such rows");
    j.send(.@"diff.hunk.toggleInclude", .{ .path = "app.js", .hunk = 2 });
    try refused(j, "the diff has no such hunk");
    try expectEqual(.all, try inclusionOf(j, "app.js"));
}

test "a commit adds the files included whole, then applies the lines of one included in part" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, picked_diff);
    j.send(.@"diff.line.toggleInclude", .{ .path = "app.js", .from = 4, .to = 4 }); // "+2" stays out
    j.send(.@"changes.file.select", .{ .path = "notes.txt" }); // another diff: the lines stay picked
    try showDiff(j, diffOf("notes.txt"));
    try expectEqual(.some, try inclusionOf(j, "app.js"));

    j.edit(.{ .CommitMessageForm = .{ .summary = "Part of app.js" } });
    j.send(.@"commit.submit", {});
    const request = (try j.request(.@"Op.Commit")).request.@"Op.Commit";
    try expectEqual(1, request.paths.len);
    try expectEqualStrings("notes.txt", request.paths[0]);
    try expectEqual(1, request.lines.len);
    try expectEqualStrings("app.js", request.lines[0].path);
    // The sizes are read of the files taken whole, then of those taken in part.
    const sized = try j.step(.@"Op.Commit", .@"Git.LargeFiles");
    try expectEqual(2, sized.paths.len);
    try expectEqualStrings("notes.txt", sized.paths[0]);
    try expectEqualStrings("app.js", sized.paths[1]);
    try j.noLargeFiles(.@"Op.Commit");
    try j.answer(.@"Op.Commit", .{ .@"Git.ResetIndex" = {} });
    try j.answer(.@"Op.Commit", .{ .@"Git.Add" = {} });
    const patch = try j.step(.@"Op.Commit", .@"Git.Apply");
    try expectEqual(.stage, patch.action);
    const hunks = patch.files[0].hunks;
    try expectEqual(2, hunks.len);
    // "+2" is left out: the hunk has one added line, and the second starts as many lines later.
    try expectEqualStrings("@@ -1,3 +1,3 @@", hunks[0].header);
    try expectEqual(4, hunks[0].lines.len);
    try expectEqualStrings("2a", hunks[0].lines[2].text);
    try expectEqualStrings("@@ -9,2 +9,1 @@", hunks[1].header);
    try j.answer(.@"Op.Commit", .{ .@"Git.Apply" = {} });
    try j.answer(.@"Op.Commit", .{ .@"Git.Commit" = {} });
    // The line left out is still a change of the file.
    try j.answer(.@"Op.Commit", .{ .@"Git.Status" = j.status(.{
        .ahead = 1,
        .changes = &.{.{ .path = "app.js", .kind = .modified }},
        .commits = &.{.{ .sha = "c3", .summary = "Part of app.js", .pushed = false, .tags = &.{} }},
    }) });
    try j.expectSteps(&.{
        .@"Git.Diff",       .@"Git.Status",     .@"Git.Diff", .@"Git.Status",
        .@"Git.LargeFiles", .@"Git.ResetIndex", .@"Git.Add",  .@"Git.Apply",
        .@"Git.Commit",     .@"Git.Status",
    });
    try expectEqual(.all, try inclusionOf(j, "app.js")); // what is left is included whole
}

test "an amend takes picked lines too, and a failed apply sets the index back" {
    const head: t.CommitInfo = .{ .sha = "c3", .summary = "Add notes", .pushed = false, .tags = &.{} };
    const one_file: journey.Over = .{
        .ahead = 1,
        .changes = &.{.{ .path = "app.js", .kind = .modified }},
        .commits = &.{head},
        .totalCommits = 1,
    };
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(one_file) });
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Diff" = picked_diff });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Status" = j.status(one_file) });
    j.send(.@"diff.hunk.toggleInclude", .{ .path = "app.js", .hunk = 0 });
    j.send(.@"commitOptions.open", {});
    j.send(.@"commitOptions.toggle", .{ .option = .signedOffBy });
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = "c3" });
    j.send(.@"commit.amend", {});
    try j.expectStack(&.{.ChangesView});
    j.send(.@"commit.submit", {});
    const request = (try j.request(.@"Op.AmendCommit")).request.@"Op.AmendCommit";
    try expectEqual(0, request.paths.len);
    try expectEqual(1, request.lines[0].hunks.len); // the second hunk alone
    try expectEqual(1, request.options.len);
    try j.noLargeFiles(.@"Op.AmendCommit");
    try j.answer(.@"Op.AmendCommit", .{ .@"Git.ResetIndex" = {} });
    // git refuses the patch: the last commit changed since the diff was read.
    try j.fail(.@"Op.AmendCommit", .{ .name = .@"Git.Failed", .cause = "error: app.js: patch does not apply" });
    _ = try j.step(.@"Op.AmendCommit", .@"Git.ResetIndex");
    try j.answer(.@"Op.AmendCommit", .{ .@"Git.ResetIndex" = {} });
    try j.answer(.@"Op.AmendCommit", .{ .@"Git.Status" = j.status(one_file) });
    try j.expectSteps(&.{
        .@"Git.Diff",  .@"Git.Status",     .@"Git.LargeFiles", .@"Git.ResetIndex",
        .@"Git.Apply", .@"Git.ResetIndex", .@"Git.Status",
    });
    try expectEqualStrings("error: app.js: patch does not apply", (try j.shown()).@"error".?.cause);
    j.send(.@"dialog.submit", {});
    try expectEqual(.some, try inclusionOf(j, "app.js")); // the lines stay picked
    try expect(j.state().repo.amending);
}

test "a diff read again keeps what each line was, and a file that is no change forgets it" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, picked_diff);
    j.send(.@"diff.line.toggleInclude", .{ .path = "app.js", .from = 5, .to = 5 }); // "+2a" stays out
    // Read again, the file has a new line before the others, which moved down a line.
    j.send(.@"app.activated", {});
    try refreshWith(j, j.status(.{}), .{ .path = "app.js", .hunks = &.{.{
        .header = "@@ -1,3 +1,5 @@",
        .oldStart = 1,
        .oldLines = 3,
        .newStart = 1,
        .newLines = 5,
        .lines = &.{
            .{ .kind = .added, .newLine = 1, .text = "zero" },
            .{ .kind = .context, .oldLine = 1, .newLine = 2, .text = "one" },
            .{ .kind = .removed, .oldLine = 2, .text = "two" },
            .{ .kind = .added, .newLine = 3, .text = "2" },
            .{ .kind = .added, .newLine = 4, .text = "2a" },
            .{ .kind = .context, .oldLine = 3, .newLine = 5, .text = "three" },
        },
    }} });
    const rows = try rowsShown(j);
    try expectEqual(.all, rows[1].inclusion.?); // "+zero" is new, and included
    try expectEqual(.none, rows[5].inclusion.?); // "+2a" stays out
    try expectEqual(.some, try inclusionOf(j, "app.js"));

    // The file is no change any more: when it is one again, it is included whole.
    j.notify(.{ .status = j.status(.{ .changes = &.{.{ .path = "notes.txt", .kind = .untracked }} }) });
    j.notify(.{ .status = j.status(.{}) });
    try expectEqual(.all, try inclusionOf(j, "app.js"));
}

test "a diff of ten thousand changed lines read again keeps its picks at once" {
    const j = try Journey.start(.{});
    defer j.destroy();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const n = 10_000;
    const lines = try a.alloc(t.DiffLine, n);
    for (lines, 0..) |*line, i| {
        line.* = .{ .kind = .added, .newLine = @intCast(i + 1), .text = try a.print("line {d:0>6}", .{i}) };
    }
    const hunk: t.DiffHunk = .{
        .header = "@@ -0,0 +1,10000 @@",
        .oldStart = 0,
        .oldLines = 0,
        .newStart = 1,
        .newLines = n,
        .lines = lines,
    };
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, .{ .path = "app.js", .hunks = &.{hunk} });
    j.send(.@"diff.line.toggleInclude", .{ .path = "app.js", .from = 3, .to = 3 }); // "line 000001" stays out
    // Read again, with one more line at the top.
    const moved = try a.alloc(t.DiffLine, n + 1);
    moved[0] = .{ .kind = .added, .newLine = 1, .text = "new" };
    @memcpy(moved[1..], lines);
    var again = hunk;
    again.lines = moved;
    again.newLines = n + 1;
    const io = std.testing.io;
    const start: std.Io.Timestamp = .now(io, .awake);
    j.send(.@"app.activated", {});
    try refreshWith(j, j.status(.{}), .{ .path = "app.js", .hunks = &.{again} });
    const took = start.durationTo(.now(io, .awake));
    const rows = try rowsShown(j);
    try expectEqual(.all, rows[1].inclusion.?); // "+new" is new, and included
    try expectEqual(.none, rows[3].inclusion.?); // "+line 000001" stays out
    // Matched line by line against the lines before, it took seconds, which a person notices.
    try expect(took.nanoseconds < std.time.ns_per_s);
}

test "no line is picked in a deleted or conflicted file, while an operation waits, or with white space hidden" {
    const j = try Journey.start(.{ .status = null });
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, picked_diff);
    j.send(.@"diff.line.toggleInclude", .{ .path = "app.js", .from = 4, .to = 4 });
    try expectEqual(.some, try inclusionOf(j, "app.js"));

    // A merge waits: the file is included whole, and its lines can't be picked.
    j.notify(.{ .status = j.status(.{ .operation = .merge }) });
    try expectEqual(.all, try inclusionOf(j, "app.js"));
    try expect(!j.state().selection.diffSelectable);
    try expect(!try j.can(.@"diff.line.toggleInclude"));
    try expect(!try j.can(.@"diff.gutter.contextMenu"));
    try expect(!(try rowsShown(j))[2].toggles);
    try expectEqual(.all, (try rowsShown(j))[2].inclusion.?); // it still says what is included
    try expect(!(try linesOf((try j.shown()).top().view_model.ChangesView)).selectable);

    // Conflicted, or deleted.
    j.notify(.{ .status = j.status(.{ .operation = .conflictsLeft, .conflicts = journey.app_js_conflicted }) });
    try expect(!j.state().selection.diffSelectable);
    j.notify(.{ .status = j.status(.{ .changes = &.{.{ .path = "app.js", .kind = .deleted }} }) });
    try expect(!j.state().selection.diffSelectable);
    j.notify(.{ .status = j.status(.{}) });
    try expect(j.state().selection.diffSelectable);

    // A line that is not UTF-8 has its bytes replaced, and a patch of it wouldn't apply: no line is
    // picked, and the file is included whole
    // (docs/adr/index.md#0150).
    j.send(.@"diff.line.toggleInclude", .{ .path = "app.js", .from = 4, .to = 4 });
    var latin = picked_diff;
    latin.notUtf8 = true;
    j.send(.@"app.activated", {});
    try refreshWith(j, j.status(.{}), latin);
    try expect(!j.state().selection.diffSelectable);
    try expect(!(try linesOf((try j.shown()).top().view_model.ChangesView)).selectable);
    try expect(!try j.can(.@"diff.line.toggleInclude"));
    try expectEqual(.all, try inclusionOf(j, "app.js"));
    j.send(.@"app.activated", {});
    try refreshWith(j, j.status(.{}), picked_diff);
    try expect(j.state().selection.diffSelectable);

    // White space hidden: a file included in part is left out, as GitHub Desktop leaves it, the
    // diff shown is read again hiding it, and the model says no line can be picked.
    j.send(.@"diff.line.toggleInclude", .{ .path = "app.js", .from = 4, .to = 4 });
    try expectEqual(.some, try inclusionOf(j, "app.js"));
    j.send(.@"diffSettings.open", {});
    j.send(.@"diffSettings.hideWhitespace.toggle", {});
    try j.answer(.@"Op.SaveDiffSettings", .{ .@"State.ShowDiffs" = {} });
    try expectEqual(.none, j.app.inclusionOf("app.js"));
    try j.answer(.@"Op.SaveDiffSettings", .{ .@"Git.Status" = j.status(.{}) });
    const hiding = try j.step(.@"Op.SaveDiffSettings", .@"Git.Diff");
    try expect(hiding.hideWhitespace);
    try expectEqualStrings("app.js", hiding.extent.plain.working.path);
    try j.answer(.@"Op.SaveDiffSettings", .{ .@"Git.Diff" = picked_diff });
    try expectEqual(0, j.unresolved());
    j.send(.dismiss, {});
    try expect(!j.state().selection.diffSelectable);
    try expect(!try j.can(.@"diff.hunk.toggleInclude"));
    try expect(!(try linesOf((try j.shown()).top().view_model.ChangesView)).selectable);
    try expect(!(try rowsShown(j))[2].toggles);

    // Shown again, the diff is read again showing it; until it arrives, the lines read hiding it
    // can't be picked.
    j.send(.@"diffSettings.open", {});
    j.send(.@"diffSettings.hideWhitespace.toggle", {});
    try j.answer(.@"Op.SaveDiffSettings", .{ .@"State.ShowDiffs" = {} });
    try j.answer(.@"Op.SaveDiffSettings", .{ .@"Git.Status" = j.status(.{}) });
    try expect(!(try j.step(.@"Op.SaveDiffSettings", .@"Git.Diff")).hideWhitespace);
    try expect(!j.state().selection.diffSelectable);
    try j.answer(.@"Op.SaveDiffSettings", .{ .@"Git.Diff" = picked_diff });
    j.send(.dismiss, {});
    try expect(j.state().selection.diffSelectable);
}

test "white space hidden as the saved state says goes with the reads of a change and of the stash" {
    const j = try Journey.start(.{ .diff = .{ .layout = .unified, .hideWhitespace = true } });
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try expect((try j.request(.@"Op.LoadDiff")).request.@"Op.LoadDiff".hideWhitespace);
    try showDiff(j, picked_diff);
    try expect(!j.state().selection.diffSelectable);
    // Read again after a status, it hides it still.
    j.send(.@"app.activated", {});
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Status" = j.status(.{}) });
    try expect((try j.step(.@"Op.RefreshStatus", .@"Git.Diff")).hideWhitespace);
    try j.answer(.@"Op.RefreshStatus", .{ .@"Git.Diff" = picked_diff });

    j.notify(.{ .status = j.status(.{ .stashes = journey.main_stash }) });
    try j.showStash(journey.app_js_modified);
    j.send(.@"stashFile.select", .{ .path = "app.js" });
    const stash = (try j.request(.@"Op.LoadDiff")).request.@"Op.LoadDiff";
    try expect(stash.hideWhitespace);
    try expectEqualStrings("app.js", stash.extent.plain.stash.path);
}

test "the menu of the gutter of a change names no commit, after the menu of a tagged one" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const tagged: []const t.CommitInfo = &.{
        .{ .sha = "b2", .summary = "Add app.js", .pushed = true, .tags = &.{"v1"} },
        .{ .sha = "a1", .summary = "Initial commit", .pushed = true, .tags = &.{} },
    };
    j.notify(.{ .status = j.status(.{ .commits = tagged }) });
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = "b2" });
    try expect(try j.can(.@"commit.copyTag"));
    j.send(.dismiss, {});
    j.send(.@"area.select", .{ .area = .changes });
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Diff" = picked_diff });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Status" = j.status(.{ .commits = tagged }) });
    // The gutter of the working tree's diff copies no commit's tag
    // (docs/adr/index.md#0166).
    j.send(.@"diff.gutter.contextMenu", .{ .path = "app.js", .from = 3, .to = 4 });
    try j.expectStack(&.{ .ChangesView, .DiffGutterContextMenu });
    try expect(try j.can(.@"diff.line.discard") and try j.can(.@"diff.hunk.discard"));
    try expect(!try j.can(.@"commit.copyTag") and !try j.can(.@"commit.copySha"));
}

test "Remove Alias of the menu bar acts over the menu of a diff's gutter" {
    // docs/adr/index.md#0172: the global action is taken whatever menu is open.
    const j = try Journey.start(.{ .aliases = &.{.{ .repository = journey.demo, .alias = "Demo app" }} });
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, picked_diff);
    j.send(.@"diff.gutter.contextMenu", .{ .path = "app.js", .from = 3, .to = 4 });
    try j.expectStack(&.{ .ChangesView, .DiffGutterContextMenu });
    try expect(try j.can(.@"repository.alias.remove"));
    j.send(.@"repository.alias.remove", {});
    try expectEqualStrings(journey.demo, (try j.request(.@"Op.RemoveAlias")).request.@"Op.RemoveAlias".repository);
    try j.finishWith(.@"Op.RemoveAlias", j.status(.{}));
    try expectEqual(0, j.app.shared.aliases.get().?.len);
}

test "a discard of lines takes their patch back out of the working tree, and of all of them the file" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, picked_diff);
    j.send(.@"diff.gutter.contextMenu", .{ .path = "app.js", .from = 3, .to = 4 });
    // The menu counts the changed lines it discards (docs/adr/index.md#0141).
    const gutter_menu = (try j.shown()).top().view_model.DiffGutterContextMenu;
    try expectEqualStrings("Discard 2 Lines\u{2026}", gutter_menu.discardLines.?);
    j.send(.@"diff.line.discard", {});
    try j.expectStack(&.{ .ChangesView, .ConfirmDiscardChangesDialog });
    try expectEqualStrings(
        "Are you sure you want to discard 2 changed lines of app.js?",
        (try j.shown()).top().view_model.ConfirmDiscardChangesDialog.confirmation.message,
    );
    j.send(.@"dialog.submit", {});
    const discard = (try j.request(.@"Op.DiscardChanges")).request.@"Op.DiscardChanges".lines;
    try expectEqualStrings("app.js", discard.path);
    // "+2a" and the second hunk stay: the old side of the patch is the file after the discard.
    try expectEqual(1, discard.hunks.len);
    try expectEqualStrings("@@ -1,4 +1,4 @@", discard.hunks[0].header);
    try expectEqual(.context, discard.hunks[0].lines[3].kind); // "2a"
    const patch = try j.step(.@"Op.DiscardChanges", .@"Git.Apply");
    try expectEqual(.discard, patch.action);
    try j.answer(.@"Op.DiscardChanges", .{ .@"Git.Apply" = {} });
    try j.answer(.@"Op.DiscardChanges", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.DiscardChanges", .{ .@"Git.Diff" = picked_diff });
    try j.expectSteps(&.{ .@"Git.Diff", .@"Git.Status", .@"Git.Apply", .@"Git.Status", .@"Git.Diff" });
    try j.expectStack(&.{.ChangesView});

    // The hunk at a row: the second.
    j.send(.@"diff.gutter.contextMenu", .{ .path = "app.js", .from = 8, .to = 8 });
    // A line of context is no changed line: the menu offers the hunk alone.
    try expectEqual(null, (try j.shown()).top().view_model.DiffGutterContextMenu.discardLines);
    j.send(.@"diff.hunk.discard", {});
    try expectEqualStrings(
        "Are you sure you want to discard the changes of the hunk at line 10 of app.js?",
        (try j.shown()).top().view_model.ConfirmDiscardChangesDialog.confirmation.message,
    );
    j.send(.@"dialog.submit", {});
    const hunk = (try j.request(.@"Op.DiscardChanges")).request.@"Op.DiscardChanges".lines;
    // The first hunk stays in the working tree: the file after the discard has its lines too.
    try expectEqualStrings("@@ -10,2 +10,1 @@", hunk.hunks[0].header);
    try j.answer(.@"Op.DiscardChanges", .{ .@"Git.Apply" = {} });
    try j.answer(.@"Op.DiscardChanges", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.DiscardChanges", .{ .@"Git.Diff" = picked_diff });

    // Every changed line of the file: the file is discarded whole. Rows of context alone pick
    // nothing, which the call refuses.
    j.send(.@"diff.gutter.contextMenu", .{ .path = "app.js", .from = 1, .to = 9 });
    j.send(.@"diff.line.discard", {});
    j.send(.@"dialog.submit", {});
    const whole = (try j.request(.@"Op.DiscardChanges")).request.@"Op.DiscardChanges".files;
    try expectEqualStrings("app.js", whole.restored[0]);
    try j.finishWith(.@"Op.DiscardChanges", j.status(.{ .changes = &.{.{ .path = "notes.txt", .kind = .untracked }} }));
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    try showDiff(j, diffOf("notes.txt"));
    try expect(!try j.can(.@"diff.gutter.contextMenu")); // no changed line to pick
}

test "a discard of a run takes back a changed line's two halves in one confirmation" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, picked_diff);
    // "two", removed, stands in a run with "2" and "2a", added: the menu offers the run between
    // the line and the hunk, in GitHub Desktop's words (docs/decisions.md).
    j.send(.@"diff.gutter.contextMenu", .{ .path = "app.js", .from = 3, .to = 3 });
    const gutter_menu = (try j.shown()).top().view_model.DiffGutterContextMenu;
    try expectEqualStrings("Discard Line\u{2026}", gutter_menu.discardLines.?);
    try expectEqualStrings("Discard Modified Lines\u{2026}", gutter_menu.discardRun.?);
    try expect(try j.can(.@"diff.run.discard"));
    j.send(.@"diff.run.discard", {});
    try j.expectStack(&.{ .ChangesView, .ConfirmDiscardChangesDialog });
    try expectEqualStrings(
        "Are you sure you want to discard 3 changed lines of app.js?",
        (try j.shown()).top().view_model.ConfirmDiscardChangesDialog.confirmation.message,
    );
    j.send(.@"dialog.submit", {});
    const discard = (try j.request(.@"Op.DiscardChanges")).request.@"Op.DiscardChanges".lines;
    // Every change of the first hunk goes back, which is its patch as it is; the second stays.
    try expectEqual(1, discard.hunks.len);
    try expectEqualStrings("@@ -1,3 +1,4 @@", discard.hunks[0].header);
    try j.answer(.@"Op.DiscardChanges", .{ .@"Git.Apply" = {} });
    try j.answer(.@"Op.DiscardChanges", .{ .@"Git.Status" = j.status(.{}) });
    try j.answer(.@"Op.DiscardChanges", .{ .@"Git.Diff" = picked_diff });
    try j.expectStack(&.{.ChangesView});

    // Rows that hold their whole run, and "ten", a run of its own: the menu offers no run.
    j.send(.@"diff.gutter.contextMenu", .{ .path = "app.js", .from = 3, .to = 5 });
    try expectEqual(null, (try j.shown()).top().view_model.DiffGutterContextMenu.discardRun);
    j.send(.dismiss, {});
    j.send(.@"diff.gutter.contextMenu", .{ .path = "app.js", .from = 9, .to = 9 });
    try expectEqual(null, (try j.shown()).top().view_model.DiffGutterContextMenu.discardRun);
    j.send(.dismiss, {});
    // A line of context stands in no run.
    j.send(.@"diff.gutter.contextMenu", .{ .path = "app.js", .from = 2, .to = 2 });
    try expectEqual(null, (try j.shown()).top().view_model.DiffGutterContextMenu.discardRun);
}

test "a discard of rows without a changed line is refused" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, picked_diff);
    j.send(.@"diff.gutter.contextMenu", .{ .path = "app.js", .from = 1, .to = 2 });
    j.send(.@"diff.line.discard", {});
    j.send(.@"dialog.submit", {});
    try expectEqual(0, j.unresolved());
    try j.expectStack(&.{ .ChangesView, .ConfirmDiscardChangesDialog, .ErrorDialog });
    try expectEqualStrings("no changed line is picked", (try j.shown()).@"error".?.cause);
}

test "rows past the diff's count open no gutter's menu, and their discard is refused" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, picked_diff);
    // The diff has nine rows: a click past them opens no menu, nor one on another file's rows.
    j.send(.@"diff.gutter.contextMenu", .{ .path = "app.js", .from = 3, .to = 10 });
    try j.expectStack(&.{.ChangesView});
    j.send(.@"diff.gutter.contextMenu", .{ .path = "notes.txt", .from = 3, .to = 4 });
    try j.expectStack(&.{.ChangesView});
    j.send(.@"diff.gutter.contextMenu", .{ .path = "app.js", .from = 3, .to = 9 });
    const gutter_menu = (try j.shown()).top().view_model.DiffGutterContextMenu;
    try expectEqualStrings("Discard 4 Lines\u{2026}", gutter_menu.discardLines.?);
    j.send(.@"diff.line.discard", {});
    // Read again while the confirmation is open, the diff has its first hunk alone, of six rows.
    j.send(.@"app.activated", {});
    try refreshWith(j, j.status(.{}), .{ .path = "app.js", .hunks = picked_diff.hunks[0..1] });
    j.send(.@"dialog.submit", {});
    try expectEqual(0, j.unresolved());
    try j.expectStack(&.{ .ChangesView, .ConfirmDiscardChangesDialog, .ErrorDialog });
    try expectEqualStrings("the diff has no such rows", (try j.shown()).@"error".?.cause);
}

test "the menu of a diff's gutter is of rows of the diff shown, and closes as they go" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, picked_diff);
    j.send(.@"diff.gutter.contextMenu", .{ .path = "app.js", .from = 8, .to = 9 });
    try j.expectStack(&.{ .ChangesView, .DiffGutterContextMenu });
    // Read again, the file has lost its second hunk in a terminal: the rows are gone, and the
    // menu closes.
    j.send(.@"app.activated", {});
    try refreshWith(j, j.status(.{}), .{ .path = "app.js", .hunks = picked_diff.hunks[0..1] });
    try j.expectStack(&.{.ChangesView});
    // Rows the diff still has keep their menu open as it is read again.
    j.send(.@"diff.gutter.contextMenu", .{ .path = "app.js", .from = 3, .to = 4 });
    j.send(.@"app.activated", {});
    try refreshWith(j, j.status(.{}), picked_diff);
    try j.expectStack(&.{ .ChangesView, .DiffGutterContextMenu });
    // The file is no change any more: no diff of it is shown, and the menu closes.
    j.send(.@"app.activated", {});
    try refreshWith(j, j.status(.{ .changes = &.{.{ .path = "notes.txt", .kind = .untracked }} }), null);
    try j.expectStack(&.{.ChangesView});
}

test "discarding all changes sets back the index and the tracked files, then deletes the untracked ones" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.discardAll", {});
    try j.expectStack(&.{ .ChangesView, .ConfirmDiscardAllChangesDialog });
    j.send(.@"dialog.submit", {});
    const discard = (try j.request(.@"Op.DiscardChanges")).request.@"Op.DiscardChanges";
    try expectEqual(.all, discard);
    try j.finishWith(.@"Op.DiscardChanges", j.status(.{ .changes = &.{} }));
    try j.expectSteps(&.{ .@"Git.ResetHard", .@"Git.Clean", .@"Git.Status" });
}

test "ignoring a file or its extension sends the line for .gitignore" {
    const j = try Journey.start(.{});
    defer j.destroy();
    // The menu of a file is of a change the status holds: each status here holds the file whose
    // menu opens next.
    const makefile: t.Change = .{ .path = "Makefile", .kind = .untracked };
    const notes: t.Change = .{ .path = "docs/notes.txt", .kind = .untracked };
    const other_notes: t.Change = .{ .path = "docs/other.txt", .kind = .untracked };
    j.notify(.{ .status = j.status(.{ .changes = &.{ makefile, notes, other_notes } }) });
    j.send(.@"changes.file.contextMenu", .{ .path = "docs/notes.txt" });
    j.send(.@"changes.file.ignore", {});
    try expectEqualStrings("docs/notes.txt", (try j.request(.@"Op.IgnorePath")).request.@"Op.IgnorePath".patterns[0]);
    const line = try j.step(.@"Op.IgnorePath", .@"File.AppendLines");
    try expectEqualStrings(".gitignore", line.path);
    try expectEqualStrings("docs/notes.txt", line.lines[0]);
    try j.finishWith(.@"Op.IgnorePath", j.status(.{ .changes = &.{ makefile, other_notes } }));
    j.send(.@"changes.file.contextMenu", .{ .path = "docs/other.txt" });
    j.send(.@"changes.file.ignoreExtension", .{ .extension = ".txt" });
    try expectEqualStrings("*.txt", (try j.request(.@"Op.IgnorePath")).request.@"Op.IgnorePath".patterns[0]);
    try j.finishWith(.@"Op.IgnorePath", j.status(.{ .changes = &.{makefile} }));

    // An extension no file of the menu has is refused.
    j.send(.@"changes.file.contextMenu", .{ .path = "Makefile" });
    j.send(.@"changes.file.ignoreExtension", .{ .extension = ".txt" });
    try j.expectStack(&.{ .ChangesView, .ErrorDialog });
    try expectEqual(.@"Input.Invalid", (try j.shown()).@"error".?.name);
    try expectEqual(0, j.unresolved());
}

test "a changed file's menu ignores a folder that holds it, and the files of the folder leave the changes" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const makefile: t.Change = .{ .path = "Makefile", .kind = .untracked };
    const notes: t.Change = .{ .path = "docs/api/notes.txt", .kind = .untracked };
    const other: t.Change = .{ .path = "docs/api/other.txt", .kind = .modified };
    const guide: t.Change = .{ .path = "docs/guide.md", .kind = .untracked };
    const build: t.Change = .{ .path = "build/", .kind = .untracked };
    j.notify(.{ .status = j.status(.{ .changes = &.{ makefile, notes, other, guide, build } }) });
    // The folders that hold the file, the deepest first, as the lines they add.
    j.send(.@"changes.file.contextMenu", .{ .path = notes.path });
    const folders = (try j.shown()).top().view_model.ChangedFileContextMenu.ignoreFolders;
    try expectEqual(2, folders.len);
    try expectEqualStrings("docs/api", folders[0].folder);
    try expectEqualStrings("/docs/api", folders[0].title);
    try expectEqualStrings("docs", folders[1].folder);
    try expectEqualStrings("/docs", folders[1].title);
    try expect(try j.can(.@"changes.file.ignoreFolder"));
    // A folder that holds no such file, or not as it is named, is refused.
    j.send(.@"changes.file.ignoreFolder", .{ .folder = "doc" });
    try expectEqual(.@"Input.Invalid", (try j.shown()).@"error".?.name);
    try expectEqual(0, j.unresolved());
    try j.expectStack(&.{ .ChangesView, .ErrorDialog });
    j.send(.@"dialog.cancel", {});
    j.send(.@"changes.file.contextMenu", .{ .path = notes.path });
    j.send(.@"changes.file.ignoreFolder", .{ .folder = "docs/api" });
    const line = try j.step(.@"Op.IgnorePath", .@"File.AppendLines");
    try expectEqualStrings(".gitignore", line.path);
    try expectEqualStrings("/docs/api", line.lines[0]);
    try j.finishWith(.@"Op.IgnorePath", j.status(.{ .changes = &.{ makefile, guide, build } }));
    try expectEqualStrings("Makefile docs/guide.md build/", try listed(j));
    // A file at the top of the working tree, and a folder there the status lists, have none.
    for ([_][]const u8{ makefile.path, build.path }) |path| {
        j.send(.@"changes.file.contextMenu", .{ .path = path });
        try expectEqual(0, (try j.shown()).top().view_model.ChangedFileContextMenu.ignoreFolders.len);
        try expect(!try j.can(.@"changes.file.ignoreFolder"));
        j.send(.dismiss, {});
    }
    // The menu bar's submenu lists the folders of the changed file selected.
    j.send(.@"changes.file.select", .{ .path = guide.path });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Diff" = .{ .path = guide.path } });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Status" = j.status(.{ .changes = &.{ makefile, guide, build } }) });
    const changes = (try j.shown()).top().view_model.ChangesView;
    try expectEqual(1, changes.ignoreFolders.len);
    try expectEqualStrings("/docs", changes.ignoreFolders[0].title);
    j.send(.@"changes.file.ignoreFolder", .{ .folder = "docs" });
    try expectEqualStrings("/docs", (try j.request(.@"Op.IgnorePath")).request.@"Op.IgnorePath".patterns[0]);
    try j.finishWith(.@"Op.IgnorePath", j.status(.{ .changes = &.{ makefile, build } }));
    try expectEqual(0, j.unresolved());
}

test "a changed file's menu tracks it or its extension with Git LFS, and untracks the pattern tracked" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const cover: t.Change = .{ .path = "art/big cover[1].psd", .kind = .untracked };
    const makefile: t.Change = .{ .path = "Makefile", .kind = .untracked };
    j.notify(.{ .status = j.status(.{ .changes = &.{ cover, makefile } }) });
    j.send(.@"changes.file.contextMenu", .{ .path = cover.path });
    const menu = (try j.shown()).top().view_model.ChangedFileContextMenu;
    try expectEqualStrings("Track with Git LFS", menu.lfs);
    try expectEqualStrings("Track All *.psd Files with Git LFS", menu.lfsExtension.?);
    // The file by its name, which Git LFS writes as a pattern of it alone.
    j.send(.@"changes.file.lfs", {});
    const file = try j.step(.@"Op.TrackWithLfs", .@"Git.LfsTrack");
    try expectEqualStrings("art/big[[:space:]]cover\\[1\\].psd", file.pattern);
    try expectEqualStrings(cover.path, file.file.?);
    try expect(!file.untrack);
    const attributes: t.Change = .{ .path = ".gitattributes", .kind = .untracked };
    const tracked: journey.Over = .{
        .changes = &.{ attributes, cover, makefile },
        .lfsPatterns = &.{"art/big[[:space:]]cover\\[1\\].psd"},
    };
    // Its report of the write comes again once the status is read, and is refused as stale.
    try j.answerTwice(.@"Op.TrackWithLfs", .{ .@"Git.LfsTrack" = {} });
    try j.finishWith(.@"Op.TrackWithLfs", j.status(tracked));
    // Tracked by its name, the file's item untracks it; its extension is tracked by none yet.
    j.send(.@"changes.file.contextMenu", .{ .path = cover.path });
    try expectEqualStrings("Untrack from Git LFS", (try j.shown()).top().view_model.ChangedFileContextMenu.lfs);
    j.send(.@"changes.file.lfsExtension", {});
    const extension = try j.step(.@"Op.TrackWithLfs", .@"Git.LfsTrack");
    try expectEqualStrings("*.psd", extension.pattern);
    try expectEqual(null, extension.file);
    try expect(!extension.untrack);
    const both: journey.Over = .{
        .changes = &.{ attributes, cover, makefile },
        .lfsPatterns = &.{ "art/big[[:space:]]cover\\[1\\].psd", "*.psd" },
    };
    try j.finishWith(.@"Op.TrackWithLfs", j.status(both));
    // The menu bar's items word the file selected as its menu does.
    j.send(.@"changes.file.select", .{ .path = cover.path });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Diff" = .{ .path = cover.path, .content = .binary } });
    try j.answer(.@"Op.LoadDiff", .{ .@"Git.Status" = j.status(both) });
    const changes = (try j.shown()).top().view_model.ChangesView;
    try expectEqualStrings("Untrack from Git LFS", changes.lfs.?);
    try expectEqualStrings("Untrack All *.psd Files from Git LFS", changes.lfsExtension.?);
    j.send(.@"changes.file.contextMenu", .{ .path = cover.path });
    j.send(.@"changes.file.lfsExtension", {});
    const untracked = try j.step(.@"Op.TrackWithLfs", .@"Git.LfsTrack");
    try expectEqualStrings("*.psd", untracked.pattern);
    try expect(untracked.untrack);
    // The file selected, its diff is read again.
    try trackedWith(j, j.status(tracked), .{ .path = cover.path, .content = .binary });
    // A file without an extension has the file's item alone.
    j.send(.@"changes.file.contextMenu", .{ .path = "Makefile" });
    try expectEqual(null, (try j.shown()).top().view_model.ChangedFileContextMenu.lfsExtension);
    try expect(try j.can(.@"changes.file.lfs"));
    try expect(!try j.can(.@"changes.file.lfsExtension"));
    try expectEqual(0, j.unresolved());
}

test "the menu of a changed file opens for a change the status holds, and closes as it goes" {
    const j = try Journey.start(.{});
    defer j.destroy();
    // A row of a file a status since took away opens none.
    j.send(.@"changes.file.contextMenu", .{ .path = "gone.js" });
    try j.expectStack(&.{.ChangesView});
    j.send(.@"changes.file.contextMenu", .{ .path = "notes.txt" });
    try j.expectStack(&.{ .ChangesView, .ChangedFileContextMenu });
    // The file is no change any more, as a terminal took it back: its menu closes.
    j.notify(.{ .status = j.status(.{ .changes = &.{.{ .path = "app.js", .kind = .modified }} }) });
    try j.expectStack(&.{.ChangesView});
    // While its item runs, the window waits for the call, and the menu stays over a file a status
    // took away meanwhile, until the call ends and closes it.
    j.send(.@"changes.file.contextMenu", .{ .path = "app.js" });
    j.send(.@"changes.file.ignoreExtension", .{ .extension = ".js" });
    _ = try j.request(.@"Op.IgnorePath");
    j.notify(.{ .status = j.status(.{}) });
    try j.expectStack(&.{ .ChangesView, .ChangedFileContextMenu });
    try j.finishWith(.@"Op.IgnorePath", j.status(.{}));
    try j.expectStack(&.{.ChangesView});
}

test "the menu of a changed file names the extension it ignores, and only a file with one has the item" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .changes = &.{
        .{ .path = "docs/notes.txt", .kind = .untracked },
        .{ .path = "Makefile", .kind = .untracked },
        .{ .path = ".gitignore", .kind = .untracked },
        .{ .path = "build/", .kind = .untracked },
    } }) });
    j.send(.@"changes.file.contextMenu", .{ .path = "docs/notes.txt" });
    const items = (try j.shown()).top().view_model.ChangedFileContextMenu.fileItems;
    try expectEqual(1, items.ignoreExtensions.len);
    try expectEqualStrings(".txt", items.ignoreExtensions[0].extension);
    try expectEqualStrings("Ignore All *.txt Files (Add to .gitignore)", items.ignoreExtensions[0].title);
    try expect(try j.can(.@"changes.file.ignore") and try j.can(.@"changes.file.discard"));
    j.send(.dismiss, {});
    for ([_][]const u8{ "Makefile", ".gitignore", "build/" }) |path| {
        j.send(.@"changes.file.contextMenu", .{ .path = path });
        try expectEqual(0, (try j.shown()).top().view_model.ChangedFileContextMenu.fileItems.ignoreExtensions.len);
        try expect(try j.can(.@"changes.file.ignore"));
        j.send(.dismiss, {});
    }
}

// ---- the filter of the changed files (docs/adr/index.md#0153) ----

/// The paths of the files the changes view lists, joined by spaces.
/// The files the changes view lists, wherever it is in the stack: under the filter's popover too.
fn listed(j: *Journey) ![]const u8 {
    const files = (try j.modelOf(.ChangesView)).files.?;
    var out: std.ArrayList(u8) = .empty;
    for (files, 0..) |file, i| {
        if (i != 0) try out.append(j.arena.allocator(), ' ');
        try out.appendSlice(j.arena.allocator(), file.path);
    }
    return out.items;
}

/// Three files, one of each kind, in a folder or not.
const one_of_each: []const t.Change = &.{
    .{ .path = "src/App.js", .kind = .untracked },
    .{ .path = "notes.txt", .kind = .modified },
    .{ .path = "docs/old.md", .kind = .deleted },
};

test "the filter lists the files whose path holds its text, whatever the case, and counts them against all" {
    const j = try Journey.start(.{ .status = null });
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .changes = one_of_each }) });
    var model = (try j.shown()).top().view_model.ChangesView;
    try expectEqualStrings("3 changed files", model.filesLabel);
    try expectEqualStrings("", model.filter);

    j.send(.@"changes.filter", .{ .filter = "APP" });
    model = (try j.shown()).top().view_model.ChangesView;
    try expectEqualStrings("src/App.js", try listed(j));
    try expectEqualStrings("1 of 3 changed files", model.filesLabel);
    try expectEqualStrings("APP", model.filter);
    try expectEqual(null, model.filterHidesAll);
    try j.expectRunning(&.{}); // the app core filters by itself

    // Anywhere in the path: a folder too.
    j.send(.@"changes.filter", .{ .filter = "/" });
    try expectEqualStrings("src/App.js docs/old.md", try listed(j));
    j.send(.@"changes.filter", .{ .filter = "" });
    try expectEqualStrings("src/App.js notes.txt docs/old.md", try listed(j));
    try expectEqualStrings("3 changed files", (try j.shown()).top().view_model.ChangesView.filesLabel);
}

test "the options of one kind widen, and the kinds narrow" {
    const j = try Journey.start(.{ .status = null });
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .changes = one_of_each }) });
    j.send(.@"changes.file.toggleInclude", .{ .path = "notes.txt" });

    j.send(.@"changesFilter.open", {});
    try expect(!(try j.modelOf(.ChangesView)).filterOptionOn);
    j.send(.@"changesFilter.toggle", .{ .filterOption = .new });
    try j.expectStack(&.{ .ChangesView, .ChangesFilterPopover }); // the popover stays open
    // The list under the popover follows the option while the popover is open, and so does the
    // button that opens it.
    try expectEqualStrings("src/App.js", try listed(j));
    try expect((try j.modelOf(.ChangesView)).filterOptionOn);
    j.send(.@"changesFilter.toggle", .{ .filterOption = .modified });
    try expectEqualStrings("src/App.js notes.txt", try listed(j)); // new or modified
    var popover = (try j.shown()).top().view_model.ChangesFilterPopover;
    // Each option counts the files it holds for, whatever the filter shows.
    const on = [_]bool{ false, false, true, true, false };
    const titles = [_][]const u8{
        "Included in commit (2)", "Excluded from commit (1)", "New files (1)",
        "Modified files (1)",     "Deleted files (1)",
    };
    const options = std.enums.values(t.FilterOption);
    for (popover.options, options, on, titles) |choice, option, is_on, title| {
        try expectEqual(option, choice.option);
        try expectEqual(is_on, choice.on);
        try expectEqualStrings(title, choice.title);
    }
    j.send(.dismiss, {});
    try expectEqualStrings("src/App.js notes.txt", try listed(j)); // new or modified
    try expect((try j.shown()).top().view_model.ChangesView.filterOptionOn);

    j.send(.@"changesFilter.open", {});
    j.send(.@"changesFilter.toggle", .{ .filterOption = .excluded });
    j.send(.dismiss, {});
    try expectEqualStrings("notes.txt", try listed(j)); // and left out
    j.send(.@"changesFilter.open", {});
    j.send(.@"changesFilter.toggle", .{ .filterOption = .included });
    j.send(.dismiss, {});
    try expectEqualStrings("src/App.js notes.txt", try listed(j)); // included or left out
    j.send(.@"changes.filter", .{ .filter = "notes" });
    try expectEqualStrings("notes.txt", try listed(j)); // and the text
    j.send(.@"changesFilter.open", {});
    popover = (try j.shown()).top().view_model.ChangesFilterPopover;
    try expect(popover.options[0].on and popover.options[1].on);
}

test "a conflicted file always shows" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .operation = .merge, .conflicts = journey.app_js_conflicted }) });
    j.send(.@"changes.filter", .{ .filter = "notes" });
    try expectEqualStrings("app.js notes.txt", try listed(j));
    j.send(.@"changes.filter", .{ .filter = "nothing has this" });
    try expectEqualStrings("app.js", try listed(j));
    try expectEqual(null, (try j.shown()).top().view_model.ChangesView.filterHidesAll);
}

test "while the filter hides every file the model says so and offers to clear it" {
    const j = try Journey.start(.{});
    defer j.destroy();
    try expect(!try j.can(.@"changes.filter.clear"));
    j.send(.@"changes.filter", .{ .filter = "nothing has this" });
    var model = (try j.shown()).top().view_model.ChangesView;
    try expectEqual(0, model.files.?.len);
    try expectEqualStrings("0 of 2 changed files", model.filesLabel);
    try expectEqualStrings("None of the 2 changed files matches the filter", model.filterHidesAll.?);
    try expectEqual(.off, model.includeAll);
    try expect(j.state().filter.hidesEveryFile);
    try expect(!try j.can(.@"changes.includeAll.toggle"));
    try expect(try j.can(.@"changes.filter.clear"));

    j.send(.@"changes.filter.clear", {});
    model = (try j.shown()).top().view_model.ChangesView;
    try expectEqualStrings("app.js notes.txt", try listed(j));
    try expectEqualStrings("", model.filter);
    try expectEqual(null, model.filterHidesAll);
    try expect(!try j.can(.@"changes.filter.clear"));
}

test "a filter that hides the one changed file hides every file" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .changes = &.{.{ .path = "app.js", .kind = .modified }} }) });
    j.send(.@"changes.filter", .{ .filter = "nothing has this" });
    const model = (try j.shown()).top().view_model.ChangesView;
    try expectEqual(0, model.files.?.len);
    try expect(model.filterHidesAll != null);
    try expect(j.state().filter.hidesEveryFile);
    try expect(try j.can(.@"changes.filter.clear"));
}

test "a file of a repository of one commit comes back from that commit" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{
        .changes = &.{.{ .path = "app.js", .kind = .modified }},
        .commits = &.{.{ .sha = "a1", .summary = "Initial commit", .pushed = true, .tags = &.{} }},
        .totalCommits = 1,
    }) });
    j.send(.@"changes.file.contextMenu", .{ .path = "app.js" });
    j.send(.@"changes.file.discard", {});
    j.send(.@"dialog.submit", {});
    try expectEqual(1, (try j.request(.@"Op.DiscardChanges")).request.@"Op.DiscardChanges".files.restored.len);
    try j.answer(.@"Op.DiscardChanges", .{ .@"Git.ResetIndex" = {} });
    try expectEqualStrings("app.js", (try j.step(.@"Op.DiscardChanges", .@"Git.RestoreFiles")).paths[0]);
}

test "the popover offers to clear the filter while an option is on, and clearing empties the text too" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.filter", .{ .filter = "app" });
    j.send(.@"changesFilter.open", {});
    try expect(!try j.can(.@"changes.filter.clear"));
    try expect(!(try j.modelOf(.ChangesView)).filterOptionOn);
    j.send(.@"changesFilter.toggle", .{ .filterOption = .deleted });
    try expect(try j.can(.@"changes.filter.clear"));
    try expect((try j.modelOf(.ChangesView)).filterOptionOn);
    j.send(.@"changes.filter.clear", {});
    try j.expectStack(&.{ .ChangesView, .ChangesFilterPopover });
    try expect(!(try j.modelOf(.ChangesView)).filterOptionOn);
    // The list and the field under the popover show the filter cleared while it is open.
    try expectEqualStrings("app.js notes.txt", try listed(j));
    try expectEqualStrings("", (try j.modelOf(.ChangesView)).filter);
    j.send(.dismiss, {});
    try expectEqualStrings("app.js notes.txt", try listed(j));
    try expectEqualStrings("", (try j.shown()).top().view_model.ChangesView.filter);
}

test "a file selected that the filter hides is selected no more, and none it hides is selected" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, two_hunks);
    j.send(.@"changes.filter", .{ .filter = "notes" });
    try expectEqual(null, j.app.selection.file.get());
    try expectEqual(.nothingSelected, (try j.shown()).top().view_model.ChangesView.diff);
    j.send(.@"changes.filter", .{ .filter = "" });
    try expect(!(try j.shown()).top().view_model.ChangesView.files.?[0].selected); // it doesn't come back

    // A file the filter hides is not selected, and the diff that call reads is not shown.
    j.send(.@"changes.filter", .{ .filter = "notes" });
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try expectEqual(null, j.app.selection.file.get());
    try showDiff(j, two_hunks);
    try expectEqual(null, j.state().selection.diffOf);
    try expectEqual(null, j.app.notice.get());
}

test "a file that stops matching as it changes leaves the list at once" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.file.toggleInclude", .{ .path = "app.js" });
    j.send(.@"changesFilter.open", {});
    j.send(.@"changesFilter.toggle", .{ .filterOption = .excluded });
    j.send(.dismiss, {});
    j.send(.@"changes.file.select", .{ .path = "app.js" });
    try showDiff(j, two_hunks);
    try expectEqualStrings("app.js", try listed(j));
    j.send(.@"changes.file.toggleInclude", .{ .path = "app.js" }); // included now
    try expectEqual(0, (try j.shown()).top().view_model.ChangesView.files.?.len);
    try expectEqual(null, j.app.selection.file.get());

    // So does one a status changes: notes.txt left out, then deleted outside, under `new`.
    j.send(.@"changes.filter.clear", {});
    j.send(.@"changesFilter.open", {});
    j.send(.@"changesFilter.toggle", .{ .filterOption = .new });
    j.send(.dismiss, {});
    try expectEqualStrings("notes.txt", try listed(j));
    j.send(.@"changes.file.select", .{ .path = "notes.txt" });
    try expectEqualStrings("notes.txt", j.app.selection.file.get().?);
    j.notify(.{ .status = j.status(.{ .changes = &.{
        .{ .path = "app.js", .kind = .modified },
        .{ .path = "notes.txt", .kind = .deleted },
    } }) });
    try expectEqualStrings("", try listed(j));
    // Selected, it is selected no more.
    try expectEqual(null, j.app.selection.file.get());
}

test "including all includes or leaves out the files that show, and leaves those the filter hides" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.filter", .{ .filter = "app" });
    try expectEqual(.on, (try j.shown()).top().view_model.ChangesView.includeAll);
    j.send(.@"changes.includeAll.toggle", {});
    var model = (try j.shown()).top().view_model.ChangesView;
    try expectEqual(.off, model.includeAll);
    try expectEqualStrings("Commit 1 file to main", model.commitButton); // notes.txt, hidden, is included
    j.send(.@"changes.filter", .{ .filter = "" });
    try expectEqual(.mixed, (try j.shown()).top().view_model.ChangesView.includeAll);

    // From some files left out, those that show are included; the hidden ones stay left out.
    j.send(.@"changes.includeAll.toggle", {}); // every file whole
    j.send(.@"changes.includeAll.toggle", {}); // none
    j.send(.@"changes.filter", .{ .filter = "notes" });
    j.send(.@"changes.includeAll.toggle", {});
    model = (try j.shown()).top().view_model.ChangesView;
    try expectEqual(.on, model.includeAll);
    try expect(j.app.isExcluded("app.js") and !j.app.isExcluded("notes.txt"));
}

test "the filter is empty again when another repository opens" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"changes.filter", .{ .filter = "app" });
    j.send(.@"changesFilter.open", {});
    j.send(.@"changesFilter.toggle", .{ .filterOption = .new });
    j.send(.dismiss, {});
    try j.switchTo("/r/other", j.status(.{ .repository = "/r/other" }));
    const model = (try j.shown()).top().view_model.ChangesView;
    try expectEqualStrings("", model.filter);
    try expect(!model.filterOptionOn);
    try expectEqualStrings("app.js notes.txt", try listed(j));
}

test "a text of the filter sent for a view stack that is gone is refused as stale" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const revision = (try j.shown()).revision;
    j.send(.@"changesFilter.open", {});
    j.send(.dismiss, {});
    j.sendAt(.@"changes.filter", .{ .filter = "app" }, revision);
    try j.expectRejected(.stale);
    try expectEqualStrings("", j.app.filterText());
}

/// The people of the field Co-Authors and those it offers, null while it is hidden.
fn coAuthorsOf(j: *Journey) !?t.CoAuthorsField {
    return (try j.modelOf(.ChangesView)).coAuthors;
}

/// Whether `people` are `names`, in their order.
fn expectNames(people: []const t.CoAuthor, names: []const []const u8) !void {
    try expectEqual(names.len, people.len);
    for (people, names) |who, name| try expectEqualStrings(name, who.name);
}

const grace: t.Author = .{ .name = "Grace Hopper", .email = "grace@example.com", .time = 1794839500 };

/// The issues of a journey of co-authors: Ada's, the person committing, assigned to Bob by his
/// e-mail alone, and commented on by Grace.
const co_author_issues: t.Issues = .{ .issues = &.{.{
    .id = "f0400000-0000-4000-8000-000000000040",
    .shortId = "f040000",
    .title = "Commits name who wrote them",
    .state = .open,
    .author = .{ .name = "Ada Lovelace", .email = "ada@example.com", .time = 1794839400 },
    .assignees = &.{"bob@example.com"},
    .comments = &.{.{ .author = grace, .text = "I helped." }},
}} };

test "the field Co-Authors offers the people the issues and the history name, and a commit names each" {
    const j = try Journey.start(.{ .issues = co_author_issues });
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .commits = &.{
        .{ .sha = "c3", .summary = "Add notes", .pushed = true, .tags = &.{}, .author = .{
            .name = "Linus Torvalds",
            .email = "linus@example.com",
            .time = 1794839600,
        } },
    }, .totalCommits = 1 }) });
    // Hidden, the field holds no one and takes nothing; shown, it is empty and offers no one yet.
    try expectEqual(null, try coAuthorsOf(j));
    try expect(!try j.can(.@"commit.coAuthors.type"));
    j.send(.@"commit.coAuthors.toggle", {});
    try expect(j.state().repo.coAuthorsShown);
    var field = (try coAuthorsOf(j)).?;
    try expectEqual(0, field.people.len);
    try expectEqual(0, field.offered.len);

    // What is typed finds a person of the issues or of the history, by name or e-mail; the person
    // committing and one with no name are left out.
    j.send(.@"commit.coAuthors.type", .{ .typed = "gra" });
    field = (try coAuthorsOf(j)).?;
    try expectNames(field.offered, &.{"Grace Hopper"});
    try expectEqualStrings("grace@example.com", field.offered[0].email);
    j.send(.@"commit.coAuthors.type", .{ .typed = "linus@" });
    try expectNames((try coAuthorsOf(j)).?.offered, &.{"Linus Torvalds"});
    for ([_][]const u8{ "ada", "bob" }) |typed| {
        j.send(.@"commit.coAuthors.type", .{ .typed = typed });
        try expectEqual(0, (try coAuthorsOf(j)).?.offered.len);
    }

    // A row picked is a co-author, and is offered no more; what was typed goes.
    j.send(.@"commit.coAuthors.type", .{ .typed = "gra" });
    j.send(.@"commit.coAuthors.pick", .{ .row = 0 });
    field = (try coAuthorsOf(j)).?;
    try expectNames(field.people, &.{"Grace Hopper"});
    try expectEqual(0, field.offered.len);
    j.send(.@"commit.coAuthors.type", .{ .typed = "gra" });
    try expectEqual(0, (try coAuthorsOf(j)).?.offered.len);
    j.send(.@"commit.coAuthors.pick", .{ .row = 3 });
    try expectNames((try coAuthorsOf(j)).?.people, &.{"Grace Hopper"});

    // A name and an e-mail typed whole are taken, once; another text is no one.
    j.send(.@"commit.coAuthors.type", .{ .typed = "Bo" });
    j.send(.@"commit.coAuthors.take", {});
    try expectNames((try coAuthorsOf(j)).?.people, &.{"Grace Hopper"});
    for ([_][]const u8{ "Bo Ek <bo@example.com>", "Bo <BO@example.com>" }) |typed| {
        j.send(.@"commit.coAuthors.type", .{ .typed = typed });
        j.send(.@"commit.coAuthors.take", {});
    }
    try expectNames((try coAuthorsOf(j)).?.people, &.{ "Grace Hopper", "Bo Ek" });
    j.send(.@"commit.coAuthors.type", .{ .typed = "Lin" });
    j.send(.@"commit.coAuthors.pick", .{ .row = 0 });
    j.send(.@"commit.coAuthors.remove", .{ .coAuthor = 0 });
    j.send(.@"commit.coAuthors.remove", .{ .coAuthor = 5 });
    try expectNames((try coAuthorsOf(j)).?.people, &.{ "Bo Ek", "Linus Torvalds" });

    // The commit names each in a trailer, but those its description's trailers name already.
    const description = "Why\n\nCo-authored-by: Bo <bo@example.com>";
    j.edit(.{ .CommitMessageForm = .{ .summary = "Credit", .description = description } });
    j.send(.@"commit.submit", {});
    const request = (try j.request(.@"Op.Commit")).request.@"Op.Commit";
    try expectNames(request.coAuthors, &.{"Linus Torvalds"});
    try j.noLargeFiles(.@"Op.Commit");
    try j.answer(.@"Op.Commit", .{ .@"Git.ResetIndex" = {} });
    try j.answer(.@"Op.Commit", .{ .@"Git.Add" = {} });
    try expectNames((try j.step(.@"Op.Commit", .@"Git.Commit")).coAuthors, &.{"Linus Torvalds"});
    try j.finishWith(.@"Op.Commit", j.status(.{ .changes = &.{.{ .path = "app.js", .kind = .modified }} }));
    // They stay for the next commit, as GitHub Desktop keeps them, until the field is hidden.
    try expectNames((try coAuthorsOf(j)).?.people, &.{ "Bo Ek", "Linus Torvalds" });
    j.send(.@"commit.coAuthors.toggle", {});
    try expectEqual(null, try coAuthorsOf(j));
    j.send(.@"commit.coAuthors.toggle", {});
    try expectEqual(0, (try coAuthorsOf(j)).?.people.len);
}

test "amending and undoing a commit open its co-authors in the field Co-Authors, out of its description" {
    const head: t.CommitInfo = .{
        .sha = "c3",
        .summary = "Add notes",
        .description = "With notes.\n\nCo-authored-by: Grace Hopper <grace@example.com>",
        .pushed = false,
        .tags = &.{},
    };
    const j = try amendingHead(head);
    defer j.destroy();
    try expectEqualStrings("With notes.", (try j.form(.CommitMessageForm)).fields.description.?);
    try expectNames((try coAuthorsOf(j)).?.people, &.{"Grace Hopper"});
    // Amend mode left, they stay, as GitHub Desktop keeps them.
    j.send(.@"amend.stop", {});
    try expectNames((try coAuthorsOf(j)).?.people, &.{"Grace Hopper"});

    // They commit again with the message amended.
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = "c3" });
    j.send(.@"commit.amend", {});
    try expectNames((try coAuthorsOf(j)).?.people, &.{"Grace Hopper"});
    j.send(.@"commit.submit", {});
    const amend = (try j.request(.@"Op.AmendCommit")).request.@"Op.AmendCommit";
    try expectEqualStrings("With notes.", amend.description);
    try expectNames(amend.coAuthors, &.{"Grace Hopper"});
    try j.finishWith(.@"Op.AmendCommit", j.status(.{
        .ahead = 1,
        .changes = &.{},
        .commits = &.{head},
        .totalCommits = 2,
    }));

    // Undone, the commit puts them back, whom the field had let go.
    j.send(.@"commit.coAuthors.toggle", {});
    try expectEqual(null, try coAuthorsOf(j));
    j.send(.@"commit.undo", {});
    j.send(.@"dialog.submit", {});
    _ = try j.step(.@"Op.UndoCommit", .@"Git.ResetSoft");
    try j.finishWith(.@"Op.UndoCommit", j.status(.{}));
    try expectEqualStrings("With notes.", (try j.form(.CommitMessageForm)).fields.description.?);
    try expectNames((try coAuthorsOf(j)).?.people, &.{"Grace Hopper"});
}

/// What the changes view asks to copy, once the copy is done.
fn copiedText(j: *Journey) ![]const u8 {
    const text = (try j.request(.@"Op.CopyToClipboard")).request.@"Op.CopyToClipboard".text;
    const kept = try j.arena.allocator().dupe(u8, text);
    try j.finishEmpty(.@"Op.CopyToClipboard");
    return kept;
}

test "the menu of a file among several selected acts on them all, and withholds the items of one file" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.notify(.{ .status = j.status(.{ .changes = three_changed }) });
    const all: []const []const u8 = &.{ "app.js", "notes.txt", "docs/old.md" };
    // One file selected: the items of several are not offered.
    try expect(!try j.can(.@"changes.files.exclude"));
    j.send(.@"changes.files.select", .{ .paths = all });

    // The menu bar's items count the files selected.
    const bar = (try j.modelOf(.ChangesView)).fileItems;
    try expectEqualStrings("Discard 3 Selected Changes\u{2026}", bar.discard);
    try expectEqualStrings("Copy Paths", bar.copyPath);
    try expect(try j.can(.@"changes.files.exclude") and try j.can(.@"changes.files.include"));
    j.send(.@"file.copyPath", {});
    try expectEqualStrings("/r/demo/app.js\n/r/demo/notes.txt\n/r/demo/docs/old.md", try copiedText(j));
    j.send(.@"changes.files.exclude", {});
    for (all) |path| try expect(j.app.isExcluded(path));
    j.send(.@"changes.files.include", {});
    for (all) |path| try expect(!j.app.isExcluded(path));

    // The menu of one of them acts on them all, and names each extension once.
    j.send(.@"changes.file.contextMenu", .{ .path = "notes.txt" });
    const items = (try j.modelOf(.ChangedFileContextMenu)).fileItems;
    try expectEqualStrings("Ignore 3 Selected Files (Add to .gitignore)", items.ignore);
    try expectEqual(3, items.ignoreExtensions.len);
    try expectEqualStrings(".md", items.ignoreExtensions[2].extension);
    // The items of one file are withheld, and say why.
    try expectEqual(.notOne, (try j.withheld(.@"file.reveal")).?.reason.hasPath);
    try expectEqual(.notOne, (try j.withheld(.@"file.history")).?.reason.hasPath);
    try expect(!try j.can(.@"file.openInEditor") and !try j.can(.@"changes.file.stash"));
    j.send(.@"file.copyRelativePath", {});
    try expectEqualStrings("app.js\nnotes.txt\ndocs/old.md", try copiedText(j));

    j.send(.@"changes.file.contextMenu", .{ .path = "notes.txt" });
    j.send(.@"changes.files.exclude", {});
    try j.expectStack(&.{.ChangesView});
    for (all) |path| try expect(j.app.isExcluded(path));
    j.send(.@"changes.file.contextMenu", .{ .path = "docs/old.md" });
    j.send(.@"changes.files.include", {});
    try j.expectStack(&.{.ChangesView});
    for (all) |path| try expect(!j.app.isExcluded(path));

    j.send(.@"changes.file.contextMenu", .{ .path = "app.js" });
    j.send(.@"changes.file.ignoreExtension", .{ .extension = ".md" });
    const ext = (try j.request(.@"Op.IgnorePath")).request.@"Op.IgnorePath".patterns;
    try expectEqual(1, ext.len);
    try expectEqualStrings("*.md", ext[0]);
    try j.finishWith(.@"Op.IgnorePath", j.status(.{ .changes = three_changed }));

    j.send(.@"changes.file.contextMenu", .{ .path = "app.js" });
    j.send(.@"changes.file.ignore", {});
    const lines = try j.step(.@"Op.IgnorePath", .@"File.AppendLines");
    try expectEqual(3, lines.lines.len);
    try expectEqualStrings("docs/old.md", lines.lines[2]);
    try j.finishWith(.@"Op.IgnorePath", j.status(.{ .changes = three_changed }));

    // A discard asks first, counting them, and restores them together.
    j.send(.@"changes.file.contextMenu", .{ .path = "docs/old.md" });
    j.send(.@"changes.file.discard", {});
    try j.expectStack(&.{ .ChangesView, .ConfirmDiscardChangesDialog });
    try expectEqualStrings(
        "Are you sure you want to discard all changes to 3 changed files?",
        (try j.modelOf(.ConfirmDiscardChangesDialog)).confirmation.message,
    );
    j.send(.@"dialog.submit", {});
    const discard = (try j.request(.@"Op.DiscardChanges")).request.@"Op.DiscardChanges".files;
    try expectEqual(3, discard.paths.len);
    try expectEqual(3, discard.restored.len);
    try expectEqual(0, discard.deleted.len);
    try expectEqual(3, (try j.step(.@"Op.DiscardChanges", .@"Git.ResetIndex")).paths.?.len);
    try j.answer(.@"Op.DiscardChanges", .{ .@"Git.ResetIndex" = {} });
    try expectEqual(3, (try j.step(.@"Op.DiscardChanges", .@"Git.RestoreFiles")).paths.len);
    try j.finishWith(.@"Op.DiscardChanges", j.status(.{ .changes = &.{} }));
    try expect(!try j.can(.@"changes.file.discard"));
}

test "amending a commit that names no co-authors keeps the field Co-Authors as it was" {
    const j = try amendingHead(amended);
    defer j.destroy();
    // Hidden, it stays hidden.
    try expectEqual(null, try coAuthorsOf(j));
    j.send(.@"amend.stop", {});
    try expectEqual(null, try coAuthorsOf(j));

    // Shown, it keeps its people, through amend mode and after it, as GitHub Desktop keeps them.
    j.send(.@"commit.coAuthors.toggle", {});
    j.send(.@"commit.coAuthors.type", .{ .typed = "Bo Ek <bo@example.com>" });
    j.send(.@"commit.coAuthors.take", {});
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = amended.sha });
    j.send(.@"commit.amend", {});
    try expect(j.state().repo.amending);
    try expectEqualStrings("Add notes", (try j.form(.CommitMessageForm)).fields.summary.?);
    try expectNames((try coAuthorsOf(j)).?.people, &.{"Bo Ek"});
    j.send(.@"amend.stop", {});
    try expectNames((try coAuthorsOf(j)).?.people, &.{"Bo Ek"});
}
