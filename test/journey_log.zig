//! Journeys: the window Log, which lists what the person did and what happened in the app, the
//! oldest first, and exports it as text to a file the person picks in the save panel.

const std = @import("std");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const t = journey.t;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

const sha_c = "cccccccccccccccccccccccccccccccccccccccc";

/// The entry of the log whose text starts with `start`, the newest such.
fn entryOf(model: t.LogModel, start: []const u8) ?t.LogEntry {
    var i = model.entries.len;
    while (i > 0) {
        i -= 1;
        if (std.mem.startsWith(u8, model.entries[i].text, start)) return model.entries[i];
    }
    return null;
}

test "the log lists the action sent, the call it started, its steps with git's, and how it ended" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const commit: t.CommitInfo = .{ .sha = sha_c, .summary = "Third", .pushed = true, .tags = &.{} };
    j.notify(.{ .status = j.status(.{ .commits = &.{commit} }) });
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"commit.contextMenu", .{ .sha = sha_c });
    j.send(.@"commit.exportZip", {});
    try j.answer(.@"Op.ExportArchive", .{ .@"External.SaveAs" = .{ .path = "/Users/ada/demo.zip" } });
    _ = try j.step(.@"Op.ExportArchive", .@"Git.Archive");
    try j.fail(.@"Op.ExportArchive", .{ .name = .@"Git.Failed", .cause = "fatal: could not create\narchive file" });

    j.send(.@"app.log.open", {});
    try j.expectStack(&.{.LogDialog});
    const model = try j.modelOf(.LogDialog);
    try expectEqualStrings("Log", model.title);
    try expectEqualStrings("Export Log\u{2026}", model.exportLog);
    // The start's calls come first, the newest last.
    try expectEqualStrings("Op.LoadAppState started", model.entries[0].text);
    try expectEqual(.operation, model.entries[0].kind);
    try expectEqual(.action, entryOf(model, "Sent commit.exportZip").?.kind);
    try expectEqual(.operation, entryOf(model, "Op.ExportArchive started").?.kind);
    const picked = entryOf(model, "Op.ExportArchive: External.SaveAs").?;
    try expectEqual(.operation, picked.kind);
    try expectEqualStrings(
        "Op.ExportArchive: External.SaveAs name=demo-ccccccc.zip kind=zip title=Export as ZIP prompt=Export: done",
        picked.text,
    );
    const archive = entryOf(model, "Git.Archive").?;
    try expectEqual(.git, archive.kind);
    try expectEqualStrings(
        "Git.Archive rev=" ++ sha_c ++
            " path=/Users/ada/demo.zip: failed: Git.Failed: fatal: could not create archive file",
        archive.text,
    );
    // The newest entry is the action that opened the window Log, after the call's failure.
    try expectEqualStrings("Sent app.log.open", model.entries[model.entries.len - 1].text);
    const failed = model.entries[model.entries.len - 2];
    try expectEqual(.@"error", failed.kind);
    try expectEqualStrings("Op.ExportArchive failed: Git.Failed: fatal: could not create archive file", failed.text);
    // Each is timed by the clock where the person is.
    try expect(failed.time.len == "2026-11-17 14:03".len);
}

/// How many entries of the log say `text`.
fn countOf(model: t.LogModel, text: []const u8) usize {
    var count: usize = 0;
    for (model.entries) |entry| count += @intFromBool(std.mem.eql(u8, entry.text, text));
    return count;
}

test "the log names each action taken, one that only opens a view and the app's too, and a call's once" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const commit: t.CommitInfo = .{ .sha = sha_c, .summary = "Third", .pushed = true, .tags = &.{} };
    j.notify(.{ .status = j.status(.{ .commits = &.{commit} }) });
    // Actions that start no call: an area chosen, a dialog opened and cancelled.
    j.send(.@"area.select", .{ .area = .history });
    j.send(.@"branch.new.open", {});
    try j.expectStack(&.{ .HistoryView, .CreateBranchDialog });
    j.send(.@"dialog.cancel", {});
    // One that starts a call.
    j.send(.@"commit.contextMenu", .{ .sha = sha_c });
    j.send(.@"commit.exportZip", {});
    try j.fail(.@"Op.ExportArchive", .{ .name = .Cancelled, .cause = "" });
    // The app's, which acts in no window.
    j.send(.@"app.log.open", {});
    const model = try j.modelOf(.LogDialog);

    const selected = entryOf(model, "Sent area.select").?;
    try expectEqual(.action, selected.kind);
    try expectEqualStrings("Sent area.select area=history", selected.text);
    try expectEqual(1, countOf(model, "Sent branch.new.open"));
    try expectEqual(1, countOf(model, "Sent dialog.cancel"));
    try expectEqual(1, countOf(model, "Sent commit.contextMenu sha=" ++ sha_c));
    // The action that started a call, once, just before the call.
    try expectEqual(1, countOf(model, "Sent commit.exportZip"));
    var i: usize = 0;
    while (!std.mem.eql(u8, model.entries[i].text, "Sent commit.exportZip")) i += 1;
    try expectEqualStrings("Op.ExportArchive started", model.entries[i + 1].text);
    // The window Log lists the action that opened it, its newest entry.
    try expectEqualStrings("Sent app.log.open", model.entries[model.entries.len - 1].text);
}

test "the log is exported to the file the save panel picked, named by the day, a line of each entry" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"app.log.open", {});
    const shown = (try j.modelOf(.LogDialog)).entries.len;
    j.send(.@"log.export", {});
    const save = try j.step(.@"Op.ExportLog", .@"External.SaveAs");
    try expect(std.mem.startsWith(u8, save.name, "GitDesk Log "));
    try expect(std.mem.endsWith(u8, save.name, ".txt"));
    try expectEqual(.text, save.kind);
    try expectEqualStrings("Export Log", save.title);
    try expectEqualStrings("Export", save.prompt);
    try j.answer(.@"Op.ExportLog", .{ .@"External.SaveAs" = .{ .path = "/Users/ada/log.txt" } });
    const written = try j.step(.@"Op.ExportLog", .@"Log.Write");
    try expectEqualStrings("/Users/ada/log.txt", written.path);
    // The log as it was when the person asked, ending with the action that asked: the export's own
    // entries come after it.
    try expectEqual(shown + 1, std.mem.count(u8, written.text, "\n"));
    try expect(std.mem.indexOf(u8, written.text, "\toperation\tOp.LoadAppState started\n") != null);
    try expect(std.mem.endsWith(u8, written.text, "\taction\tSent log.export\n"));
    try j.finishEmpty(.@"Op.ExportLog");
    try j.expectStack(&.{.LogDialog});
    const after = try j.modelOf(.LogDialog);
    const written_entry = after.entries[after.entries.len - 2].text;
    try expectEqualStrings("Op.ExportLog: Log.Write path=/Users/ada/log.txt: done", written_entry);
    try expectEqualStrings("Op.ExportLog done", after.entries[after.entries.len - 1].text);
    j.send(.@"dialog.cancel", {});
}

test "a save panel cancelled writes no log and shows no error; a file that can't be written shows why" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"app.log.open", {});
    j.send(.@"log.export", {});
    _ = try j.step(.@"Op.ExportLog", .@"External.SaveAs");
    try j.fail(.@"Op.ExportLog", .{ .name = .Cancelled, .cause = "" });
    try j.expectStack(&.{.LogDialog});
    try expectEqual(null, try j.busy());
    const cancelled = try j.modelOf(.LogDialog);
    try expectEqualStrings("Op.ExportLog cancelled", cancelled.entries[cancelled.entries.len - 1].text);

    j.send(.@"log.export", {});
    try j.answer(.@"Op.ExportLog", .{ .@"External.SaveAs" = .{ .path = "/nowhere/log.txt" } });
    _ = try j.step(.@"Op.ExportLog", .@"Log.Write");
    try j.fail(.@"Op.ExportLog", .{ .name = .@"Git.Failed", .cause = "/nowhere/log.txt can't be written" });
    try j.expectView(.ErrorDialog);
    try expectEqualStrings("Couldn't Export the Log", (try j.modelOf(.ErrorDialog)).title);
}

test "the window Log takes the app's actions, comes to the front again, and closes after its export" {
    const j = try Journey.start(.{});
    defer j.destroy();
    j.send(.@"app.log.open", {});
    const log = j.window.?;
    // The app's actions, sent in the window Log as a menu of the app sends them.
    j.sendIn(log, .@"app.about.open", {});
    try j.expectStack(&.{.AboutDialog});
    j.sendIn(log, .@"app.keyboardShortcuts.open", {});
    try j.expectStack(&.{.KeyboardShortcutsDialog});
    j.sendIn(log, .@"app.log.open", {});
    try expectEqual(log, j.window.?);
    try j.expectStack(&.{.LogDialog});
    j.sendIn(log, .@"help.open", .{ .topic = .userGuides });
    try j.fail(.@"Op.OpenHelp", .{ .name = .@"Shell.Refused", .cause = "no browser" });
    j.sendIn(log, .@"app.error.dismiss", {});
    // A request from outside runs one at a time: each ends before the next is sent.
    j.sendIn(log, .@"app.openFolder", .{ .path = "/r/demo" });
    try j.fail(.@"Op.OpenFromOutside", .{ .name = .@"Git.Failed", .cause = "no folder" });
    j.sendIn(log, .@"app.error.dismiss", {});
    j.sendIn(log, .@"app.openRequest", .{ .url = "x-gitdesk://open?path=%2Fr%2Fdemo" });
    try j.fail(.@"Op.OpenFromOutside", .{ .name = .@"Git.Failed", .cause = "no folder" });
    j.sendIn(log, .@"app.error.dismiss", {});
    try expectEqual(null, try j.busy());
    j.sendIn(log, .@"window.new", {});
    j.sendIn(log, .@"app.settings.open", {});
    // A close while an export runs waits for its call, and the window goes once it ended.
    j.sendIn(log, .@"log.export", {});
    _ = try j.step(.@"Op.ExportLog", .@"External.SaveAs");
    j.sendIn(log, .@"window.close", {});
    try j.fail(.@"Op.ExportLog", .{ .name = .Cancelled, .cause = "" });
    for (j.windows()) |w| try expect(w.id != log);
}

test "Close and Quit in the window Log" {
    const j = try Journey.start(.{});
    defer j.destroy();
    // Under a dialog too.
    j.send(.@"branch.new.open", {});
    j.send(.@"app.log.open", {});
    try j.expectStack(&.{.LogDialog});
    j.send(.@"dialog.cancel", {});
    try expectEqual(1, j.windows().len);
    try j.expectStack(&.{ .ChangesView, .CreateBranchDialog });
    j.send(.@"dialog.cancel", {});
    j.send(.@"app.log.open", {});
    j.send(.@"app.quit", {});
    try expect(j.holds(.@"Op.SaveWindows"));
}
