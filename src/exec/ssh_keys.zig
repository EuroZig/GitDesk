//! The key a repository connects to its remote over SSH with (docs/decisions.md): what ssh
//! resolves for the host of origin, as `ssh -G` prints it; the private keys of `~/.ssh` the
//! repository settings offer; and the repository's own `core.sshCommand`, which GitDesk writes as
//! `ssh -i '<key>' -o IdentitiesOnly=yes` to connect with that key alone, so that the git command
//! line connects with it too.
//!
//! git runs `core.sshCommand` through the shell, with the host and the command for the remote
//! after it: the key's path is quoted for it. A `core.sshCommand` of another form is not
//! GitDesk's: it is read as it is, nothing of it is run, and GitDesk changes it only where the
//! person picks another way to connect.

const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const shared = @import("shared.zig");
const signing = @import("signing.zig");
const Work = @import("work.zig").Work;
const t = shared.t;

/// What the repository settings start with of the key the repository connects with, for origin
/// at `url`.
pub const Read = struct {
    key: ?[]const u8 = null,
    command: ?t.SshCommand = null,
    connection: ?t.SshConnection = null,
    keys: []const t.SshKey = &.{},
};

/// The command git runs ssh with for the repository: its own `core.sshCommand`, else the
/// settings' `GIT_SSH_COMMAND`, else `core.sshCommand` of git's config; the keys of `~/.ssh` that
/// can connect; and, where origin at `url` is reached over SSH, what ssh resolves for its host.
/// The repository's own command wins over the settings' (`git.Environments`), which is told what
/// is read of it.
pub fn read(work: *Work, url: ?[]const u8) !Read {
    const r = &work.run;
    const local = nonEmpty(try r.configLine(&.{ "config", "--local", "--get", "core.sshCommand" }));
    try work.x.environments.ownsSshCommand(work.io, work.repository.?, local != null);
    const in_force = nonEmpty(work.run.git.env.get("GIT_SSH_COMMAND")) orelse
        nonEmpty(try r.configLine(&.{ "config", "--get", "core.sshCommand" }));
    var out: Read = .{ .keys = try keyFiles(work) };
    if (local) |command| {
        if (try keyOf(work.arena, command)) |file| {
            out.key = file;
        } else out.command = .{ .command = command, .local = true };
    } else if (in_force) |command| out.command = .{ .command = command, .local = false };
    const target = targetOf(url orelse return out) orelse return out;
    out.connection = if (out.command != null) .{ .host = target.host } else try resolve(work, target, out.key);
    return out;
}

fn nonEmpty(value: ?[]const u8) ?[]const u8 {
    const text = value orelse return null;
    return if (text.len == 0) null else text;
}

/// Writes the repository's own `core.sshCommand` that connects with `request.key` alone, or unsets
/// it for none; unsetting one that is not set is nothing.
pub fn set(work: *Work, request: t.SshKeyRequest) !void {
    try work.inSubject();
    const r = &work.run;
    if (request.key) |file| {
        _ = try r.out(&.{ "config", "--local", "core.sshCommand", try commandOf(work.arena, file) });
    } else {
        // git says a key that is not set with exit code 5.
        const args = [_][]const u8{ "config", "--local", "--unset-all", "core.sshCommand" };
        const output = try r.exec(&args);
        if (output.code != 0 and output.code != 5) return r.failed(&args, output);
    }
    try work.x.environments.ownsSshCommand(work.io, work.repository.?, request.key != null);
}

/// The `core.sshCommand` GitDesk writes to connect with the key of the file `file` alone.
pub fn commandOf(a: Allocator, file: []const u8) ![]const u8 {
    return std.mem.concat(a, u8, &.{ command_start, try quoted(a, file), command_end });
}

const command_start = "ssh -i ";
const command_end = " -o IdentitiesOnly=yes";

/// `text` in single quotes, for the shell: each of its own as `'\''`.
fn quoted(a: Allocator, text: []const u8) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    try out.append(a, '\'');
    for (text) |byte| {
        if (byte == '\'') try out.appendSlice(a, "'\\''") else try out.append(a, byte);
    }
    try out.append(a, '\'');
    return out.items;
}

/// The key's file of `command`, where it is a `core.sshCommand` GitDesk wrote; null where not.
pub fn keyOf(a: Allocator, command: []const u8) !?[]const u8 {
    if (!std.mem.startsWith(u8, command, command_start) or !std.mem.endsWith(u8, command, command_end)) return null;
    const middle = command[command_start.len .. command.len - command_end.len];
    if (middle.len < 2 or middle[0] != '\'' or middle[middle.len - 1] != '\'') return null;
    const file = try std.mem.replaceOwned(u8, a, middle[1 .. middle.len - 1], "'\\''", "'");
    if (file.len == 0) return null;
    // Written again, it is the command: no quote of it was left open.
    return if (std.mem.eql(u8, try commandOf(a, file), command)) file else null;
}

/// Where git connects for a remote over SSH, as its URL names it.
pub const Target = struct {
    user: ?[]const u8 = null,
    host: []const u8,
    port: ?[]const u8 = null,
};

/// The user, the host and the port git hands ssh for the remote at `url`: of `ssh://`,
/// `git+ssh://` and `ssh+git://`, and of scp's `[user@]host:path`. Null for any other, HTTPS, a
/// path and `file://` among them, and for a host or a user that starts with `-`, which git refuses.
pub fn targetOf(url: []const u8) ?Target {
    var user: ?[]const u8 = null;
    var host: []const u8 = undefined;
    var port: ?[]const u8 = null;
    if (std.mem.find(u8, url, "://")) |scheme| {
        const name = url[0..scheme];
        const ssh = std.mem.eql(u8, name, "ssh") or std.mem.eql(u8, name, "git+ssh") or
            std.mem.eql(u8, name, "ssh+git");
        if (!ssh) return null;
        var rest = url[scheme + 3 ..];
        rest = rest[0 .. std.mem.findScalar(u8, rest, '/') orelse rest.len];
        if (std.mem.findScalarLast(u8, rest, '@')) |at| {
            user = rest[0..at];
            rest = rest[at + 1 ..];
        }
        if (std.mem.startsWith(u8, rest, "[")) {
            const end = std.mem.findScalar(u8, rest, ']') orelse return null;
            host = rest[1..end];
            const after = rest[end + 1 ..];
            if (std.mem.startsWith(u8, after, ":") and after.len > 1) port = after[1..];
        } else if (std.mem.findScalarLast(u8, rest, ':')) |colon| {
            host = rest[0..colon];
            if (colon + 1 < rest.len) port = rest[colon + 1 ..];
        } else host = rest;
    } else {
        // scp's: a colon before any slash; a drive of Windows, `C:\r`, is a path.
        const colon = std.mem.findScalar(u8, url, ':') orelse return null;
        if (colon <= 1 or std.mem.findScalar(u8, url[0..colon], '/') != null) return null;
        host = url[0..colon];
        if (std.mem.findScalarLast(u8, host, '@')) |at| {
            user = host[0..at];
            host = host[at + 1 ..];
        }
        if (host.len > 2 and host[0] == '[' and host[host.len - 1] == ']') host = host[1 .. host.len - 1];
    }
    if (host.len == 0 or host[0] == '-') return null;
    if (user) |name| if (name.len == 0 or name[0] == '-') return null;
    return .{ .user = user, .host = host, .port = port };
}

/// How ssh connects to `target`, as `ssh -G` prints it, held to the key of the file `key` where
/// GitDesk's command names one, as git runs it. Where there is no ssh, or it fails, nothing is
/// resolved.
fn resolve(work: *Work, target: Target, key: ?[]const u8) !t.SshConnection {
    const a = work.arena;
    const none: t.SshConnection = .{ .host = target.host };
    const ssh = try work.onSearchPath("ssh") orelse return none;
    var argv: std.ArrayList([]const u8) = .empty;
    try argv.appendSlice(a, &.{ ssh, "-G" });
    if (key) |file| try argv.appendSlice(a, &.{ "-i", file, "-o", "IdentitiesOnly=yes" });
    if (target.port) |port| try argv.appendSlice(a, &.{ "-p", port });
    if (target.user) |user| try argv.appendSlice(a, &.{ "-l", user });
    try argv.appendSlice(a, &.{ "--", target.host });
    const printed = try signing.ran(work, argv.items) orelse return none;
    const env = &work.run.git.env;
    const said = try options(a, printed);
    const home = env.get("HOME");
    var files: std.ArrayList([]const u8) = .empty;
    for (said.files) |named| {
        const file = try expanded(a, home, named) orelse continue;
        Io.Dir.cwd().access(work.io, file, .{}) catch continue;
        try files.append(a, file);
    }
    const socket = if (env.get("SSH_AUTH_SOCK")) |path| path.len != 0 else false;
    const agent = if (said.agent) |named|
        !std.mem.eql(u8, named, "none") and (!std.mem.eql(u8, named, "SSH_AUTH_SOCK") or socket)
    else
        socket;
    return .{
        .host = target.host,
        .agent = agent and !said.identities_only,
        .files = files.items,
        .identitiesOnly = said.identities_only,
    };
}

/// What `ssh -G` prints of the identities: the files of `identityfile`, in its order, as it
/// writes them, `~` and all; `identitiesonly`; and `identityagent`, which it prints where it is
/// set.
pub const Options = struct {
    files: []const []const u8 = &.{},
    identities_only: bool = false,
    agent: ?[]const u8 = null,
};

pub fn options(a: Allocator, printed: []const u8) !Options {
    var files: std.ArrayList([]const u8) = .empty;
    var out: Options = .{};
    var lines = std.mem.tokenizeAny(u8, printed, "\r\n");
    while (lines.next()) |line| {
        const space = std.mem.findScalar(u8, line, ' ') orelse continue;
        const name = line[0..space];
        const value = std.mem.trim(u8, line[space + 1 ..], " ");
        if (std.ascii.eqlIgnoreCase(name, "identityfile")) {
            try files.append(a, value);
        } else if (std.ascii.eqlIgnoreCase(name, "identitiesonly")) {
            out.identities_only = std.ascii.eqlIgnoreCase(value, "yes");
        } else if (std.ascii.eqlIgnoreCase(name, "identityagent")) out.agent = value;
    }
    out.files = files.items;
    return out;
}

/// `named` as a path: `~/` in the home `home`; null for one in the home where none is named.
fn expanded(a: Allocator, home: ?[]const u8, named: []const u8) !?[]const u8 {
    if (!std.mem.startsWith(u8, named, "~/")) return named;
    return try std.fs.path.join(a, &.{ home orelse return null, named[2..] });
}

/// The private keys of `~/.ssh`: each file beside a public key of the same name and `.pub`, in the
/// order of their names; none where the home or the folder is not there.
fn keyFiles(work: *Work) ![]const t.SshKey {
    const a = work.arena;
    const home = work.run.git.env.get("HOME") orelse return &.{};
    const folder = try std.fs.path.join(a, &.{ home, ".ssh" });
    var dir = Io.Dir.cwd().openDir(work.io, folder, .{ .iterate = true }) catch return &.{};
    defer dir.close(work.io);
    var names: std.ArrayList([]const u8) = .empty;
    var entries = dir.iterate();
    while (entries.next(work.io) catch null) |entry| {
        if (entry.kind != .file or !std.mem.endsWith(u8, entry.name, ".pub")) continue;
        try names.append(a, try a.dupe(u8, entry.name));
    }
    std.mem.sort([]const u8, names.items, {}, signing.lessThan);
    var found: std.ArrayList(t.SshKey) = .empty;
    for (names.items) |pub_name| {
        const name = pub_name[0 .. pub_name.len - ".pub".len];
        const file = try std.fs.path.join(a, &.{ folder, name });
        dir.access(work.io, name, .{}) catch continue;
        const text = dir.readFileAlloc(work.io, pub_name, a, .limited(64 * 1024)) catch continue;
        const key = signing.publicKey(text) orelse continue;
        try found.append(a, .{
            .file = file,
            .name = if (key.comment.len != 0) key.comment else name,
            .detail = try std.fs.path.join(a, &.{ "~", ".ssh", name }),
        });
    }
    return found.items;
}

test "GitDesk's command is read back, and another is not GitDesk's" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const written = try commandOf(a, "/Users/ada/my keys/ada's key");
    try std.testing.expectEqualStrings("ssh -i '/Users/ada/my keys/ada'\\''s key' -o IdentitiesOnly=yes", written);
    try std.testing.expectEqualStrings("/Users/ada/my keys/ada's key", (try keyOf(a, written)).?);
    try std.testing.expectEqual(null, try keyOf(a, "ssh -i ~/.ssh/work -o IdentitiesOnly=yes"));
    try std.testing.expectEqual(null, try keyOf(a, "ssh -i 'a' 'b' -o IdentitiesOnly=yes"));
    try std.testing.expectEqual(null, try keyOf(a, "ssh -i '' -o IdentitiesOnly=yes"));
    try std.testing.expectEqual(null, try keyOf(a, "ssh -F ~/.ssh/work_config"));
}

test targetOf {
    const expectEqualStrings = std.testing.expectEqualStrings;
    const expectEqual = std.testing.expectEqual;
    const scp = targetOf("git@github.com:ada/r.git").?;
    try expectEqualStrings("git", scp.user.?);
    try expectEqualStrings("github.com", scp.host);
    try expectEqual(null, scp.port);
    const url = targetOf("ssh://ada@127.0.0.1:2222/tmp/r.git").?;
    try expectEqualStrings("ada", url.user.?);
    try expectEqualStrings("127.0.0.1", url.host);
    try expectEqualStrings("2222", url.port.?);
    try expectEqualStrings("work", targetOf("work:r.git").?.host);
    try expectEqualStrings("::1", targetOf("git+ssh://[::1]:22/r").?.host);
    try expectEqualStrings("22", targetOf("git+ssh://[::1]:22/r").?.port.?);
    try expectEqualStrings("example.com", targetOf("ssh+git://example.com/r").?.host);
    try expectEqual(null, targetOf("https://github.com/ada/r.git"));
    try expectEqual(null, targetOf("file:///tmp/r.git"));
    try expectEqual(null, targetOf("/tmp/r.git"));
    try expectEqual(null, targetOf("../r:x"));
    try expectEqual(null, targetOf("C:\\r.git"));
    try expectEqual(null, targetOf("ssh://-oProxyCommand=x/r"));
    try expectEqual(null, targetOf("-oProxyCommand=x:r"));
}

test options {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const printed =
        \\user git
        \\hostname github.com
        \\identitiesonly yes
        \\identityagent none
        \\identityfile ~/.ssh/id_rsa
        \\identityfile /keys/work key
        \\
    ;
    const said = try options(arena.allocator(), printed);
    try std.testing.expectEqual(2, said.files.len);
    try std.testing.expectEqualStrings("~/.ssh/id_rsa", said.files[0]);
    try std.testing.expectEqualStrings("/keys/work key", said.files[1]);
    try std.testing.expect(said.identities_only);
    try std.testing.expectEqualStrings("none", said.agent.?);
    const plain = try options(arena.allocator(), "identitiesonly no\n");
    try std.testing.expect(!plain.identities_only);
    try std.testing.expectEqual(null, plain.agent);
}
