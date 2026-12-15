//! Journeys of the key a repository connects over SSH with (docs/decisions.md): the repository
//! settings show the key ssh resolves for the host of origin, and pick one of the keys found, or
//! ssh's own way, which the repository's own `core.sshCommand` holds; one GitDesk didn't write is
//! shown as it is and kept unless another is picked.

const std = @import("std");
const journey = @import("journey.zig");
const Journey = journey.Journey;
const t = journey.t;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

const home = "/Users/ada";
/// A shell that can do every case, in the person's folder `home`.
const given: journey.App.Given = .{ .can = .full, .home = home, .started = journey.started };
const work_key: t.SshKey = .{ .file = home ++ "/.ssh/work", .name = "ada@work", .detail = "~/.ssh/work" };
const own_key: t.SshKey = .{ .file = home ++ "/.ssh/id_ed25519", .name = "ada@home", .detail = "~/.ssh/id_ed25519" };
const keys = [_]t.SshKey{ own_key, work_key };
const url = "git@github.com:ada/r.git";

/// The choices of the key by name, the one chosen marked `*`, a mark after `/`.
fn itemNames(j: *Journey, items: []const t.SshKeyItem) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    const a = j.arena.allocator();
    for (items, 0..) |item, i| {
        if (i != 0) try out.appendSlice(a, ", ");
        try out.appendSlice(a, item.name);
        if (item.mark) |mark| try out.print(a, "/{s}", .{mark});
        if (item.chosen) try out.append(a, '*');
    }
    return out.items;
}

/// Opens the repository settings on what `read` says.
fn open(j: *Journey, read: t.RepositorySettings) !void {
    j.send(.@"repository.settings.open", {});
    try j.answer(.@"Op.LoadRepositorySettings", .{ .@"Git.SigningKeys" = .{} });
    try j.answer(.@"Op.LoadRepositorySettings", .{ .@"Git.RepositorySettings" = read });
}

fn model(j: *Journey) !t.FormDialogModel {
    return (try j.shown()).top().view_model.RepositorySettingsDialog;
}

test "the repository settings show the key ssh resolves, and pick one into the repository's config" {
    const j = try Journey.start(.{ .given = given });
    defer j.destroy();
    // ssh offers the agent's keys, then its default files that are there.
    try open(j, .{
        .remoteUrl = url,
        .connection = .{ .host = "github.com", .agent = true, .files = &.{ own_key.file, "/keys/old" } },
        .sshKeys = &keys,
    });
    var shown = try model(j);
    try expectEqualStrings("github.com", shown.connection.?.host);
    try expectEqualStrings("The SSH agent's and ssh's own", shown.connection.?.key);
    try expectEqual(2, shown.connection.?.files.len);
    try expectEqualStrings("~/.ssh/id_ed25519", shown.connection.?.files[0]);
    try expectEqualStrings("/keys/old", shown.connection.?.files[1]);
    try expectEqualStrings(
        "SSH Agent and Config*, ada@home/~/.ssh/id_ed25519, ada@work/~/.ssh/work",
        try itemNames(j, shown.sshKeys.?),
    );
    // Saved untouched, nothing is written of it.
    j.send(.@"dialog.submit", {});
    var saved = (try j.request(.@"Op.SaveRepositorySettings")).request.@"Op.SaveRepositorySettings";
    try expectEqual(null, saved.sshKey);
    try j.finishWith(.@"Op.SaveRepositorySettings", j.status(.{}));

    // The work key picked is written to the repository's own config.
    try open(j, .{ .remoteUrl = url, .connection = .{ .host = "github.com", .agent = true }, .sshKeys = &keys });
    j.edit(.{ .RepositorySettingsDialog = .{ .sshKey = .{ .key = work_key.file } } });
    try expectEqualStrings(
        "SSH Agent and Config, ada@home/~/.ssh/id_ed25519, ada@work/~/.ssh/work*",
        try itemNames(j, (try model(j)).sshKeys.?),
    );
    j.send(.@"dialog.submit", {});
    const written = try j.step(.@"Op.SaveRepositorySettings", .@"Git.SetSshKey");
    try expectEqualStrings(work_key.file, written.key.?);
    try j.answer(.@"Op.SaveRepositorySettings", .{ .@"Git.SetSshKey" = {} });
    try j.finishWith(.@"Op.SaveRepositorySettings", j.status(.{}));

    // Opened again, ssh is held to it alone, which is shown and chosen.
    try open(j, .{
        .remoteUrl = url,
        .sshKey = work_key.file,
        .connection = .{ .host = "github.com", .files = &.{work_key.file}, .identitiesOnly = true },
        .sshKeys = &keys,
    });
    shown = try model(j);
    try expectEqualStrings("~/.ssh/work", shown.connection.?.key);
    try expectEqualStrings(
        "SSH Agent and Config, ada@home/~/.ssh/id_ed25519, ada@work/~/.ssh/work*",
        try itemNames(j, shown.sshKeys.?),
    );
    j.send(.@"dialog.submit", {});
    saved = (try j.request(.@"Op.SaveRepositorySettings")).request.@"Op.SaveRepositorySettings";
    try expectEqual(null, saved.sshKey);
    try j.finishWith(.@"Op.SaveRepositorySettings", j.status(.{}));

    // ssh's own way picked unsets it.
    try open(j, .{
        .remoteUrl = url,
        .sshKey = work_key.file,
        .connection = .{ .host = "github.com" },
        .sshKeys = &keys,
    });
    j.edit(.{ .RepositorySettingsDialog = .{ .sshKey = .ssh } });
    j.send(.@"dialog.submit", {});
    try expectEqual(null, (try j.step(.@"Op.SaveRepositorySettings", .@"Git.SetSshKey")).key);
    try j.finishWith(.@"Op.SaveRepositorySettings", j.status(.{}));
}

test "a key the config names that none found is is marked, and a key of no id written is none" {
    const j = try Journey.start(.{ .given = given });
    defer j.destroy();
    try open(j, .{
        .remoteUrl = url,
        .sshKey = "/Volumes/key/ada",
        .connection = .{ .host = "github.com", .identitiesOnly = true },
        .sshKeys = &keys,
    });
    const shown = try model(j);
    try expectEqualStrings("No key", shown.connection.?.key);
    try expectEqualStrings(
        "SSH Agent and Config, ada@home/~/.ssh/id_ed25519, ada@work/~/.ssh/work, /Volumes/key/ada/Not found*",
        try itemNames(j, shown.sshKeys.?),
    );
    // A key that is none of the keys found is not written.
    j.edit(.{ .RepositorySettingsDialog = .{ .sshKey = .{ .key = "/tmp/elsewhere" } } });
    j.send(.@"dialog.submit", {});
    const saved = (try j.request(.@"Op.SaveRepositorySettings")).request.@"Op.SaveRepositorySettings";
    try expectEqual(null, saved.sshKey);
    try j.finishWith(.@"Op.SaveRepositorySettings", j.status(.{}));
}

test "a core.sshCommand GitDesk didn't write is shown as it is, and kept unless another is picked" {
    const j = try Journey.start(.{});
    defer j.destroy();
    const command = "ssh -F ~/.ssh/work_config";
    // The repository's own: ssh's own way replaces it.
    try open(j, .{
        .remoteUrl = url,
        .sshCommand = .{ .command = command, .local = true },
        .connection = .{ .host = "github.com" },
        .sshKeys = &keys,
    });
    var shown = try model(j);
    try expectEqualStrings(command, shown.connection.?.key);
    try expectEqual(0, shown.connection.?.files.len);
    try expectEqualStrings(
        command ++ "/core.sshCommand*, SSH Agent and Config, ada@home/~/.ssh/id_ed25519, ada@work/~/.ssh/work",
        try itemNames(j, shown.sshKeys.?),
    );
    j.send(.@"dialog.submit", {});
    const saved = (try j.request(.@"Op.SaveRepositorySettings")).request.@"Op.SaveRepositorySettings";
    try expectEqual(null, saved.sshKey);
    try j.finishWith(.@"Op.SaveRepositorySettings", j.status(.{}));

    try open(j, .{
        .remoteUrl = url,
        .sshCommand = .{ .command = command, .local = true },
        .connection = .{ .host = "github.com" },
        .sshKeys = &keys,
    });
    j.edit(.{ .RepositorySettingsDialog = .{ .sshKey = .ssh } });
    j.send(.@"dialog.submit", {});
    try expectEqual(null, (try j.step(.@"Op.SaveRepositorySettings", .@"Git.SetSshKey")).key);
    try j.finishWith(.@"Op.SaveRepositorySettings", j.status(.{}));

    // Of git's global config: ssh's own way would leave it in force, and is not offered; a key
    // picked is written over it in the repository's own.
    try open(j, .{
        .remoteUrl = url,
        .sshCommand = .{ .command = command, .local = false },
        .connection = .{ .host = "github.com" },
        .sshKeys = &keys,
    });
    shown = try model(j);
    try expectEqualStrings(
        command ++ "/core.sshCommand*, ada@home/~/.ssh/id_ed25519, ada@work/~/.ssh/work",
        try itemNames(j, shown.sshKeys.?),
    );
    j.edit(.{ .RepositorySettingsDialog = .{ .sshKey = .{ .key = own_key.file } } });
    j.send(.@"dialog.submit", {});
    try expectEqualStrings(own_key.file, (try j.step(.@"Op.SaveRepositorySettings", .@"Git.SetSshKey")).key.?);
    try j.answer(.@"Op.SaveRepositorySettings", .{ .@"Git.SetSshKey" = {} });
    try j.finishWith(.@"Op.SaveRepositorySettings", j.status(.{}));
}

test "a key written twice is taken once, and one git can't write says so" {
    const j = try Journey.start(.{ .given = given });
    defer j.destroy();
    const read: t.RepositorySettings = .{ .remoteUrl = url, .connection = .{ .host = "github.com" }, .sshKeys = &keys };
    try open(j, read);
    j.edit(.{ .RepositorySettingsDialog = .{ .sshKey = .{ .key = work_key.file } } });
    j.send(.@"dialog.submit", {});
    _ = try j.step(.@"Op.SaveRepositorySettings", .@"Git.SetSshKey");
    // A second report of the key written comes late, and changes nothing.
    try j.answerTwice(.@"Op.SaveRepositorySettings", .{ .@"Git.SetSshKey" = {} });
    try j.finishWith(.@"Op.SaveRepositorySettings", j.status(.{}));
    try j.expectStack(&.{.ChangesView});

    // The repository's config locked by another git: the write fails, and says so.
    try open(j, read);
    j.edit(.{ .RepositorySettingsDialog = .{ .sshKey = .{ .key = own_key.file } } });
    j.send(.@"dialog.submit", {});
    _ = try j.step(.@"Op.SaveRepositorySettings", .@"Git.SetSshKey");
    const failed: journey.Rt.OpError = .{ .name = .@"Git.Failed", .cause = "could not lock config file" };
    try j.failWith(.@"Op.SaveRepositorySettings", failed, j.status(.{}));
    try expectEqual(.@"Git.Failed", (try j.shown()).@"error".?.name);
}

test "a remote over HTTPS, or none, shows no key" {
    const j = try Journey.start(.{});
    defer j.destroy();
    try open(j, .{ .remoteUrl = "https://github.com/ada/r.git", .sshKeys = &keys });
    var shown = try model(j);
    try expectEqual(null, shown.connection);
    try expectEqual(null, shown.sshKeys);
    j.send(.@"dialog.cancel", {});
    try open(j, .{});
    shown = try model(j);
    try expectEqual(null, shown.connection);
}
