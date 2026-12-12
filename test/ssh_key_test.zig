//! The key the repository settings pick to connect over SSH with, against an `sshd` of the test's
//! (`remotes_that_ask.zig`), with an agent of the test's that holds a key the server lets in
//! (docs/decisions.md):
//!
//! - Where none is picked, ssh offers the agent's key first, and the fetch goes through with it.
//! - A key picked, which the repository's own `core.sshCommand` holds ssh to, is the one key a
//!   fetch offers: a key the server refuses fails it, though the agent holds one it lets in, and a
//!   key with a passphrase is asked for, the agent's not offered before it.
//!
//! git runs the command of the repository's config with the options of the test after it, as
//! `GIT_SSH_COMMAND`: no config of ssh's, and the sandbox's known hosts, as ssh reads neither from
//! the home git names. The tests are skipped where there is no `sshd`, `ssh-keygen` or `ssh-agent`,
//! and on Windows.

const std = @import("std");
const sandbox = @import("sandbox.zig");
const Sandbox = sandbox.Sandbox;
const remotes = @import("remotes_that_ask.zig");
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;
const expect = std.testing.expect;

/// What the test adds to the command git runs ssh with.
fn testOptions(s: *Sandbox) ![]const u8 {
    return s.arena().print(
        " -F /dev/null -o UserKnownHostsFile='{s}' -o GlobalKnownHostsFile=/dev/null -o UpdateHostKeys=no " ++
            "-o ControlMaster=no -o ControlPath=none -o PreferredAuthentications=publickey -o ConnectTimeout=10",
        .{try s.path("known_hosts")},
    );
}

/// Fetches origin of `work` with `command` for ssh, the agent's socket named, and the script
/// `askpass` answering the passphrase of the server's key and writing each question to `asked`.
fn fetch(s: *Sandbox, agent: *const remotes.SshAgent, command: []const u8) !sandbox.exec.git.Output {
    var map = try s.harness_env.clone(s.gpa);
    defer map.deinit();
    try map.put("SSH_AUTH_SOCK", agent.socket);
    try map.put("SSH_ASKPASS", try s.path("askpass"));
    try map.put("SSH_ASKPASS_REQUIRE", "force");
    try map.put("GIT_SSH_COMMAND", command);
    return s.gitOutputWith("work", &map, &.{ "fetch", "origin" });
}

fn asked(s: *Sandbox) ![]const u8 {
    if (!try s.exists("asked")) return "";
    return s.read("asked");
}

test "a key picked in the repository settings is the one key a fetch offers, the agent's not" {
    const s = try Sandbox.create();
    defer s.destroy();
    var server = try remotes.SshServer.start(s);
    defer server.stop();
    try server.know();
    var agent = try remotes.SshAgent.start(s);
    defer agent.stop();
    // A key the server lets in, which the agent holds, and one it doesn't.
    const held = try s.path("keys/held");
    const refused = try s.path("keys/refused");
    const keygen = try sandbox.findProgram(s.arena(), s.io, s.git_environment.searchPath.?, "ssh-keygen") orelse
        return error.SkipZigTest;
    for ([_][]const u8{ held, refused }) |file| {
        _ = try remotes.run(s, &.{ keygen, "-q", "-t", "ed25519", "-N", "", "-C", "test", "-f", file });
    }
    try s.write("authorized_keys", try std.mem.concat(s.arena(), u8, &.{
        try s.read("authorized_keys"),
        try s.read("keys/held.pub"),
    }));
    try agent.add(held);
    try s.write("askpass",
        \\#!/bin/sh
        \\printf '%s\n' "$1" >> "$(dirname "$0")/asked"
        \\case "$1" in
        \\Enter\ passphrase*) echo 'pass phrase' ;;
        \\*) exit 1 ;;
        \\esac
        \\
    );
    try s.makeExecutable("askpass");
    const repo = try s.init("work");
    _ = try s.git("work", &.{ "remote", "add", "origin", server.url });
    const options = try testOptions(s);

    // None picked: the agent's key, offered first, lets the fetch in; ssh's own files stand in for
    // the key the server refuses.
    var out = try fetch(s, &agent, try std.mem.concat(s.arena(), u8, &.{
        "ssh", options, " -o IdentityFile='", refused, "'",
    }));
    errdefer std.debug.print("{s}\n", .{out.stderr});
    try expectEqual(0, out.code);
    try expectEqualStrings("", try asked(s));

    // The refused key picked: the fetch offers it alone, and fails, the agent's key not offered.
    try s.call(.@"Git.SetSshKey", repo, .{ .key = refused });
    const command = std.mem.trimEnd(u8, try s.git("work", &.{ "config", "core.sshCommand" }), "\n");
    out = try fetch(s, &agent, try std.mem.concat(s.arena(), u8, &.{ command, options }));
    try expectEqual(128, out.code);
    try expect(std.mem.find(u8, out.stderr, "Permission denied (publickey)") != null);
    try expectEqualStrings("", try asked(s));

    // The server's key with a passphrase picked: it is asked for, and lets the fetch in.
    try s.call(.@"Git.SetSshKey", repo, .{ .key = server.user_key });
    const with_passphrase = std.mem.trimEnd(u8, try s.git("work", &.{ "config", "core.sshCommand" }), "\n");
    out = try fetch(s, &agent, try std.mem.concat(s.arena(), u8, &.{ with_passphrase, options }));
    try expectEqual(0, out.code);
    try expectEqualStrings(try s.arena().print("{s}\n", .{try server.passphraseQuestion()}), try asked(s));
}
