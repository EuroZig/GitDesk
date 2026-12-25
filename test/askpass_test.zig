//! The executors with the askpass helper the build makes, against real git and the remotes of
//! `remotes_that_ask.zig` (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md): a command that
//! talks to a remote ends its effect with git's question while git waits; `Git.Answer` hands the
//! answer on and ends as the command ends, and `Git.GiveUp` refuses it. The effects of one call
//! are jobs of one id, as a host makes them. Nothing of git or of the helper is left once a
//! command is given up, its answer cancelled, or the executors destroyed. Not run on Windows,
//! where the helper and its socket are not built yet.

const std = @import("std");
const builtin = @import("builtin");
const Io = std.Io;
const sandbox = @import("sandbox.zig");
const Sandbox = sandbox.Sandbox;
const t = sandbox.t;
const expectSays = sandbox.expectSays;
const remotes = @import("remotes_that_ask.zig");
const protocol = @import("gitdesk_askpass");
const HttpRemote = remotes.HttpRemote;
const SshServer = remotes.SshServer;
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualStrings = std.testing.expectEqualStrings;

/// A sandbox whose executors ask through the helper, with the remote over HTTP serving `r.git`.
const Http = struct {
    s: *Sandbox,
    remote: HttpRemote,
    serving: Io.Future(Io.Cancelable!void),
    /// The sha of the commit of `r.git`.
    sha: []const u8,

    fn start(h: *Http) !void {
        if (builtin.os.tag == .windows) return error.SkipZigTest;
        h.s = try Sandbox.create();
        errdefer h.s.destroy();
        try h.s.askThroughHelper();
        h.remote = try HttpRemote.listen(h.s);
        errdefer h.remote.deinit(h.s.io);
        h.sha = try HttpRemote.makeRepository(h.s);
        h.serving = try h.s.io.concurrent(HttpRemote.serve, .{ &h.remote, h.s.io });
    }

    /// Stops the remote; its counts may be read after.
    fn stopServing(h: *Http) void {
        h.serving.cancel(h.s.io) catch {};
    }

    fn stop(h: *Http) void {
        h.stopServing();
        h.remote.deinit(h.s.io);
        h.s.destroy();
    }

    /// The host git names in its questions.
    fn host(h: *Http) ![]const u8 {
        return h.s.arena().print("127.0.0.1:{d}", .{h.remote.port()});
    }

    /// A clone of `r.git` into `clone` by a call that can ask, as its effect ends.
    fn clone(h: *Http) !t.RemoteEnd {
        const s = h.s;
        const request: t.CloneRequest = .{
            .source = try h.remote.url(s),
            .path = try s.path("clone"),
            .mayAsk = true,
        };
        return s.runAsked(.@"Git.Clone", s.job(.@"Git.Clone", null, request));
    }
};

/// How `Git.Answer` ended, and its job, with its copy of the request.
const Answered = struct {
    ended: anyerror!t.RemoteEnd,
    job: *sandbox.Host.TestJob(.@"Git.Answer"),
};

/// `Git.Answer` with `given`, in the call of the effect before.
fn answer(s: *Sandbox, given: t.Answer) !Answered {
    const job = s.job(.@"Git.Answer", null, given);
    return .{ .ended = s.runAsked(.@"Git.Answer", job), .job = job };
}

/// A secret of the sandbox's arena with the text `text`, which the executors may overwrite.
fn secret(s: *Sandbox, text: []const u8) !t.Answer {
    return .{ .secret = .{ .text = try s.arena().dupe(u8, text) } };
}

fn credentials(s: *Sandbox, username: []const u8, password: []const u8) !t.Answer {
    return .{ .credentials = .{ .username = username, .password = .{ .text = try s.arena().dupe(u8, password) } } };
}

/// Makes the repository `work`, whose remote `origin` is `url`; its path.
fn workWithOrigin(s: *Sandbox, url: []const u8) ![]const u8 {
    const repo = try s.init("work");
    _ = try s.git("work", &.{ "remote", "add", "origin", url });
    return repo;
}

/// `effect`, `Git.Fetch` or `Git.SyncIssues`, of `main` of `repo` by a call that can ask, as it
/// ends.
fn fetchAsked(s: *Sandbox, comptime effect: sandbox.M.Effect, repo: []const u8) !t.RemoteEnd {
    const request: t.FetchRequest = .{ .branch = "main", .mayAsk = true };
    return s.runAsked(effect, s.job(effect, repo, request));
}

/// No command waits for an answer in the executors.
fn expectNoneWaits(s: *Sandbox) !void {
    const asking = s.executors.asking.?;
    try expectEqual(0, asking.commands.items.len);
}

/// Gives up the command that asks, and expects it given up, not ended before.
fn expectGivenUp(s: *Sandbox) !void {
    try expectEqual(null, (try s.call(.@"Git.GiveUp", null, {})).ended);
}

/// Waits until the command that asks ended of itself, with no question waiting.
fn waitForItsEnd(s: *Sandbox) !void {
    const asking = s.executors.asking.?;
    const io = s.io;
    asking.mutex.lockUncancelable(io);
    defer asking.mutex.unlock(io);
    const limit: Io.Timeout = .{ .duration = .{ .raw = .fromSeconds(60), .clock = .awake } };
    const deadline = limit.toDeadline(io);
    while (asking.commands.items[0].end == null) try asking.changed.waitTimeout(io, &asking.mutex, deadline);
}

test "git asks for a username and a password once, and the clone ends with the answer" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;

    const asked = (try h.clone()).prompt.?.credentials;
    try expectEqualStrings(try h.host(), asked.host);
    try expectEqual(null, asked.username);
    // git's second question, for the password, is answered with the password kept.
    const answered = try answer(s, try credentials(s, "ada", "secret"));
    try expectEqual(null, (try answered.ended).prompt);
    try expectEqualStrings(h.sha, try s.revParse("clone", "HEAD"));
    // The executors overwrote their copy of the password once git had it.
    for (answered.job.job.payload.@"Git.Answer".credentials.password.text) |c| try expectEqual(0, c);
    try expectNoneWaits(s);
    h.stopServing();
    try expectEqual(1, h.remote.refused);
}

test "a credential helper of the person's that knows the answer leaves git asking nothing" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;
    try s.writeScript("helper", remotes.knowing_helper);
    _ = try s.git("", &.{ "config", "--global", "credential.helper", try s.path("helper") });
    const repo = try workWithOrigin(s, try h.remote.url(s));

    // `call` fails where git asks.
    try s.call(.@"Git.Fetch", repo, .{ .branch = "main", .mayAsk = true });
    try expectEqualStrings(h.sha, try s.revParse("work", "origin/main"));
    try expectNoneWaits(s);
}

test "a password the remote refuses ends the answer as Remote.Failed, with git's words" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;

    _ = (try h.clone()).prompt.?.credentials;
    const answered = try answer(s, try credentials(s, "ada", "wrong"));
    try std.testing.expectError(error.OpFailed, answered.ended);
    try expectEqual(.@"Remote.Failed", s.failure.?.name);
    try expectSays(s.failure.?.cause, "Authentication failed");
    try expect(!try s.exists("clone"));
    try expectNoneWaits(s);
}

test "an answer longer than the helper reads is refused, says why, and ends its git given up" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;

    _ = (try h.clone()).prompt.?.credentials;
    const long = try s.arena().alloc(u8, protocol.max_answer + 1);
    @memset(long, 'x');
    const answered = try answer(s, .{ .credentials = .{ .username = "ada", .password = .{ .text = long } } });
    try std.testing.expectError(error.OpFailed, answered.ended);
    try expectEqual(.@"Git.Failed", s.failure.?.name);
    try expectSays(s.failure.?.cause, "64 KiB");
    // The executors overwrote their copy of the password all the same.
    for (answered.job.job.payload.@"Git.Answer".credentials.password.text) |c| try expectEqual(0, c);
    try expectNoneWaits(s);
    try expect(!try s.exists("clone"));
    h.stopServing();
    try expectEqual(0, h.remote.served);
}

test "a command given up ends its git, and the clone leaves nothing" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;

    _ = (try h.clone()).prompt.?.credentials;
    try expectGivenUp(s);
    try expectNoneWaits(s);
    try expect(!try s.exists("clone"));
    // Given up again, nothing waits.
    try expectGivenUp(s);
    h.stopServing();
    try expectEqual(0, h.remote.served);
}

test "a sync of the issues asks as a fetch does, goes on with the answer, and ends its git given up" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;
    const repo = try workWithOrigin(s, try h.remote.url(s));

    // The library's fetch asks; with the answer it merges what the remote has, none, and pushes
    // nothing, having none to push.
    const asked = (try fetchAsked(s, .@"Git.SyncIssues", repo)).prompt.?;
    try expectEqualStrings(try h.host(), asked.credentials.host);
    const answered = try answer(s, try credentials(s, "ada", "secret"));
    try expectEqual(null, (try answered.ended).prompt);
    try expectNoneWaits(s);

    // Given up as it asks, its git ends, and nothing waits.
    _ = (try fetchAsked(s, .@"Git.SyncIssues", repo)).prompt.?.credentials;
    try expectGivenUp(s);
    try expectNoneWaits(s);
}

test "a sync of the issues that may ask tells its phases, the one it asks in too" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;
    const repo = try workWithOrigin(s, try h.remote.url(s));
    const request: t.FetchRequest = .{ .branch = "main", .mayAsk = true };

    // The sync asks as it fetches, which it told.
    const asking = s.job(.@"Git.SyncIssues", repo, request);
    _ = (try s.runAsked(.@"Git.SyncIssues", asking)).prompt.?.credentials;
    try expectEqual(.fetching, asking.reported.items[0].phase);
    try expectEqual(1, asking.reported.items.len);
    try expectGivenUp(s);

    // A sync that asks nothing tells each phase it goes through.
    try s.writeScript("helper", remotes.knowing_helper);
    _ = try s.git("", &.{ "config", "--global", "credential.helper", try s.path("helper") });
    const synced = s.job(.@"Git.SyncIssues", repo, request);
    try expectEqual(null, (try s.runAsked(.@"Git.SyncIssues", synced)).prompt);
    const told = synced.reported.items;
    try expect(told.len >= 2);
    try expectEqual(.fetching, told[0].phase);
    try expectEqual(.merging, told[1].phase);
    try expectNoneWaits(s);
}

test "the answers a fetch went through with serve the sync of its call, and no other command" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;
    const repo = try workWithOrigin(s, try h.remote.url(s));

    _ = (try fetchAsked(s, .@"Git.Fetch", repo)).prompt.?.credentials;
    const answered = try answer(s, try credentials(s, "ada", "secret"));
    try expectEqual(null, (try answered.ended).prompt);
    try expectEqualStrings(h.sha, try s.revParse("work", "origin/main"));
    // The sync that follows in the call asks the same questions, and they are answered.
    const synced = try fetchAsked(s, .@"Git.SyncIssues", repo);
    try expectEqual(null, synced.prompt);
    try expectNoneWaits(s);
    try expectEqual(null, s.executors.asking.?.carried);
    // The sync carries nothing on: the next command asks.
    _ = (try fetchAsked(s, .@"Git.SyncIssues", repo)).prompt.?.credentials;
    try expectGivenUp(s);

    // A fetch given up after an answer carries nothing.
    _ = (try fetchAsked(s, .@"Git.Fetch", repo)).prompt.?.credentials;
    try expectGivenUp(s);
    try expectEqual(null, s.executors.asking.?.carried);
    try expectNoneWaits(s);
}

test "an answer cancelled hands nothing on, and ends git as a cancel" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;

    _ = (try h.clone()).prompt.?.credentials;
    const job = s.job(.@"Git.Answer", null, try credentials(s, "ada", "secret"));
    job.cancel(try s.executor(.@"Git.Answer"));
    try std.testing.expectError(error.OpFailed, s.runAsked(.@"Git.Answer", job));
    try expectEqual(.Cancelled, s.failure.?.name);
    try expectNoneWaits(s);
    try expect(!try s.exists("clone"));
    h.stopServing();
    try expectEqual(0, h.remote.served);
}

test "the executors destroyed end the git that waits for an answer" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;

    _ = (try h.clone()).prompt.?.credentials;
    try s.restart();
    try expect(!try s.exists("clone"));
    try expectNoneWaits(s);
}

test "an answer with no command that waits fails, and git asks nothing for a call that can't ask" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;

    const answered = try answer(s, try secret(s, "secret"));
    try std.testing.expectError(error.OpFailed, answered.ended);
    try expectEqual(.@"Git.Failed", s.failure.?.name);

    // A clone of a call that can't ask, such as a task's, gets no helper: it fails as git does in no
    // terminal, and nothing waits.
    const plain: t.CloneRequest = .{ .source = try h.remote.url(s), .path = try s.path("clone") };
    const refused = try s.expectError(.@"Git.Clone", .@"Remote.Failed", null, plain);
    try expectSays(refused, "terminal prompts disabled");
    try expectNoneWaits(s);

    // Without the helper the clone fails so too, though its call could ask.
    s.askpass = null;
    try s.restart();
    try expectEqual(null, s.executors.asking);
    var request = plain;
    request.mayAsk = true;
    const cause = try s.expectError(.@"Git.Clone", .@"Remote.Failed", null, request);
    try expectSays(cause, "terminal prompts disabled");
}

/// What a helper started by hand is to ssh: a question, or a notice, which reads no answer.
const Asked = enum { question, notice };

/// Starts the helper as git would, with `number` and the socket of the executors, and returns its
/// exit code.
fn startHelper(s: *Sandbox, number: []const u8, asked: Asked) !u8 {
    var env: std.process.Environ.Map = .init(s.gpa);
    defer env.deinit();
    try env.put("GITDESK_ASKPASS_SOCKET", s.executors.asking.?.socket_path);
    try env.put("GITDESK_ASKPASS_NUMBER", number);
    if (asked == .notice) try env.put(protocol.notice_variable, "none");
    var child = try std.process.spawn(s.io, .{
        .exe = .{ .path = Io.Dir.cwd() },
        .argv = &.{ s.askpass.?, "Username for 'https://example.com': " },
        .cwd = .{ .path = s.root },
        .environ_map = &env,
        .stdin = .ignore,
        .stdout = .ignore,
        .stderr = .ignore,
    });
    return switch (try child.wait(s.io)) {
        .exited => |code| code,
        else => 255,
    };
}

/// Waits until `count` helpers wait behind the question the command that asks asked.
fn waitForWaiting(s: *Sandbox, count: usize) !void {
    const asking = s.executors.asking.?;
    const io = s.io;
    asking.mutex.lockUncancelable(io);
    defer asking.mutex.unlock(io);
    const limit: Io.Timeout = .{ .duration = .{ .raw = .fromSeconds(60), .clock = .awake } };
    const deadline = limit.toDeadline(io);
    while (asking.commands.items[0].waiting.items.len != count)
        try asking.changed.waitTimeout(io, &asking.mutex, deadline);
}

/// The number of the command that asks, as its helper names it.
fn numberOfCommand(s: *Sandbox) ![]const u8 {
    return s.arena().dupe(u8, &s.executors.asking.?.commands.items[0].number);
}

test "the socket refuses a helper of no command, and one waiting behind its command's question as it ends" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;
    const stranger = "0123456789abcdef0123456789abcdef";

    try expectEqual(1, try startHelper(s, stranger, .question));
    _ = (try h.clone()).prompt.?.credentials;
    const number = try numberOfCommand(s);
    try expectEqual(1, try startHelper(s, stranger, .question));
    var behind = try s.io.concurrent(startHelper, .{ s, number, .question });
    errdefer _ = behind.cancel(s.io) catch {};
    try waitForWaiting(s, 1);
    // The question the clone asked is answered; the one behind it is asked next, and the clone
    // that ends with the answer refuses it.
    const answered = try answer(s, try credentials(s, "ada", "secret"));
    const asked_next = (try answered.ended).prompt;
    try expectEqual(1, try behind.await(s.io));
    try expect(try s.exists("clone/a.txt"));
    // Its dialog, given up, ends as the clone did.
    const given_up = try s.call(.@"Git.GiveUp", null, {});
    if (asked_next) |next| {
        try expectEqualStrings("example.com", next.credentials.host);
        try expectEqual(null, given_up.ended.?.prompt);
    }
    try expectNoneWaits(s);
}

test "a cancel refuses the helper whose question is asked and the one waiting behind it" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;

    _ = (try h.clone()).prompt.?.credentials;
    var behind = try s.io.concurrent(startHelper, .{ s, try numberOfCommand(s), .question });
    errdefer _ = behind.cancel(s.io) catch {};
    try waitForWaiting(s, 1);
    const job = s.job(.@"Git.Answer", null, try credentials(s, "ada", "secret"));
    job.cancel(try s.executor(.@"Git.Answer"));
    try std.testing.expectError(error.OpFailed, s.runAsked(.@"Git.Answer", job));
    try expectEqual(.Cancelled, s.failure.?.name);
    try expectEqual(1, try behind.await(s.io));
    try expectNoneWaits(s);
    try expect(!try s.exists("clone"));
}

test "a second question of a command asked while its first waits is asked after it" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;
    // git's first helper starts the helper the build makes twice at once, with git's question and
    // with a code's, and hands git the answer to its own.
    const real = s.askpass.?;
    try s.writeScript("helper", try s.arena().print(
        \\if mkdir '{0s}/first' 2>/dev/null; then
        \\  '{1s}' "$1" > '{0s}/first/out' & first=$!
        \\  '{1s}' 'Verification code: ' > '{0s}/code' & second=$!
        \\  wait $second; echo $? > '{0s}/code.status'
        \\  wait $first; cat '{0s}/first/out'
        \\else
        \\  exec '{1s}' "$@"
        \\fi
    , .{ s.root, real }));
    s.askpass = try s.path("helper");
    try s.restart();

    // Which of the two asks first is the helpers' to say; each is asked.
    var asked_name = false;
    var asked_code = false;
    var prompt = (try h.clone()).prompt.?;
    while (true) {
        const given = switch (prompt) {
            .credentials => given: {
                asked_name = true;
                break :given try credentials(s, "ada", "secret");
            },
            .other => |other| given: {
                try expectSays(other.text, "Verification code");
                asked_code = true;
                break :given try secret(s, "123456");
            },
            else => return error.TestUnexpectedResult,
        };
        prompt = (try (try answer(s, given)).ended).prompt orelse break;
    }
    try expect(asked_name and asked_code);
    try expectEqualStrings("0\n", try s.read("code.status"));
    try expectEqualStrings("123456\n", try s.read("code"));
    try expectEqualStrings(h.sha, try s.revParse("clone", "HEAD"));
    try expectNoneWaits(s);
}

test "a helper killed while its question waits leaves the command asking, and a notice of ssh asks nothing" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;
    // git's first helper first starts one that asks a question of its own and waits until it is
    // killed, as ssh starts one for a key that waits for a touch, then asks git's question.
    const real = s.askpass.?;
    try s.writeScript("helper", try s.arena().print(
        \\if mkdir '{0s}/first' 2>/dev/null; then
        \\  sh -c 'echo $$ > "$0/pid"; exec "$1" "Confirm user presence for key ED25519-SK SHA256:abc"' \
        \\    '{0s}/first' '{1s}' >/dev/null &
        \\  wait $!
        \\fi
        \\exec '{1s}' "$@"
    , .{ s.root, real }));
    s.askpass = try s.path("helper");
    try s.restart();

    const touch = (try h.clone()).prompt.?.other;
    try expectSays(touch.text, "Confirm user presence");
    const pid = try std.fmt.parseInt(std.posix.pid_t, std.mem.trimEnd(u8, try s.read("first/pid"), "\n"), 10);
    try std.posix.kill(pid, .TERM);
    // The dialog of the question that went, answered, hands git nothing, and ends with git's question.
    const stale = try answer(s, try secret(s, "touched"));
    const asked = (try stale.ended).prompt.?.credentials;
    try expectEqualStrings(try h.host(), asked.host);
    const answered = try answer(s, try credentials(s, "ada", "secret"));
    try expectEqual(null, (try answered.ended).prompt);
    try expectEqualStrings(h.sha, try s.revParse("clone", "HEAD"));
    try expectNoneWaits(s);

    // A notice asks nothing: its helper exits at once, where a question of no command is refused.
    try expectEqual(0, try startHelper(s, "0123456789abcdef0123456789abcdef", .notice));
}

test "a command whose helper went and that went through ends as it did, given up after its end" {
    var h: Http = undefined;
    try h.start();
    defer h.stop();
    const s = h.s;
    // git's first helper first starts one that asks a question of its own and waits until it is
    // killed, then answers git's questions itself, asking nothing more.
    const real = s.askpass.?;
    try s.writeScript("helper", try s.arena().print(
        \\if mkdir '{0s}/first' 2>/dev/null; then
        \\  sh -c 'echo $$ > "$0/pid"; exec "$1" "Confirm user presence for key ED25519-SK SHA256:abc"' \
        \\    '{0s}/first' '{1s}' >/dev/null &
        \\  wait $!
        \\fi
        \\case "$1" in Username*) echo ada ;; *) echo secret ;; esac
    , .{ s.root, real }));
    s.askpass = try s.path("helper");
    try s.restart();

    _ = (try h.clone()).prompt.?.other;
    const pid = try std.fmt.parseInt(std.posix.pid_t, std.mem.trimEnd(u8, try s.read("first/pid"), "\n"), 10);
    try std.posix.kill(pid, .TERM);
    try waitForItsEnd(s);
    // The dialog of the question that went, cancelled, ends as the clone did: it went through.
    const given_up = try s.call(.@"Git.GiveUp", null, {});
    try expectEqual(null, given_up.ended.?.prompt);
    try expectEqualStrings(h.sha, try s.revParse("clone", "HEAD"));
    try expectNoneWaits(s);
}

/// A sandbox whose executors ask through the helper, with an `sshd` and a repository `work` whose
/// remote is the server's `r.git`; ssh runs as the server says, by git's global config.
fn startSsh(s: *Sandbox) !struct { server: SshServer, repo: []const u8 } {
    var server = try SshServer.start(s);
    errdefer server.stop();
    try s.askThroughHelper();
    _ = try s.git("", &.{ "config", "--global", "core.sshCommand", try server.sshCommand() });
    return .{ .server = server, .repo = try workWithOrigin(s, server.url) };
}

test "ssh asks whether to trust a new host, then for the passphrase, and the fetch ends with the answers" {
    const s = try Sandbox.create();
    defer s.destroy();
    var started = try startSsh(s);
    defer started.server.stop();
    const server = &started.server;

    const first = try fetchAsked(s, .@"Git.Fetch", started.repo);
    const host = first.prompt.?.host;
    // The host is the URL's, with its port.
    try expectEqualStrings(try s.arena().print("127.0.0.1:{d}", .{server.port}), host.host);
    try expectEqualStrings("ED25519", host.keyType);
    try expectEqualStrings(server.host_fingerprint, host.fingerprint);
    const trusted = try answer(s, .trust);
    try expectEqualStrings(try server.namedKey(), (try trusted.ended).prompt.?.passphrase.key);
    const unlocked = try answer(s, try secret(s, remotes.passphrase));
    try expectEqual(null, (try unlocked.ended).prompt);
    for (unlocked.job.job.payload.@"Git.Answer".secret.text) |c| try expectEqual(0, c);
    try expect(try s.exists("known_hosts"));
    try expectNoneWaits(s);
}

/// Writes the helper `helper` and names it in the settings: for each question it starts the helper
/// the build makes twice at once, with that question, as two ssh processes of one command ask, and
/// keeps what each was handed in `first` and `second` and how each exited in `first.code` and
/// `second.code`; git is handed what the first was.
fn askTwiceAtOnce(s: *Sandbox) !void {
    const real = s.askpass.?;
    try s.writeScript("helper", try s.arena().print(
        \\'{1s}' "$1" > '{0s}/first' & first=$!
        \\'{1s}' "$1" > '{0s}/second' & second=$!
        \\wait $first; echo $? > '{0s}/first.code'
        \\wait $second; echo $? > '{0s}/second.code'
        \\cat '{0s}/first'
    , .{ s.root, real }));
    s.askpass = try s.path("helper");
    try s.restart();
}

test "two helpers of one command that ask for the same passphrase at once are both handed one answer" {
    const s = try Sandbox.create();
    defer s.destroy();
    var started = try startSsh(s);
    defer started.server.stop();
    const server = &started.server;
    try server.know();
    try askTwiceAtOnce(s);

    const first = try fetchAsked(s, .@"Git.Fetch", started.repo);
    try expectEqualStrings(try server.namedKey(), first.prompt.?.passphrase.key);
    // The second asks while the person is still to answer the first; one that asks after the
    // answer is asked again, as ssh asks a wrong passphrase again in the same words.
    try waitForWaiting(s, 1);
    const unlocked = try answer(s, try secret(s, remotes.passphrase));
    try expectEqual(null, (try unlocked.ended).prompt);
    for ([_][]const u8{ "first", "second" }) |helper| {
        try expectEqualStrings("0\n", try s.read(try s.arena().print("{s}.code", .{helper})));
        try expectEqualStrings(remotes.passphrase ++ "\n", try s.read(helper));
    }
    try expectNoneWaits(s);
}

test "ssh asks again for a passphrase that is wrong, and a fetch given up ends" {
    const s = try Sandbox.create();
    defer s.destroy();
    var started = try startSsh(s);
    defer started.server.stop();
    const server = &started.server;
    try server.know();

    const first = try fetchAsked(s, .@"Git.Fetch", started.repo);
    try expectEqualStrings(try server.namedKey(), first.prompt.?.passphrase.key);
    const wrong = try answer(s, try secret(s, "wrong"));
    try expectEqualStrings(try server.namedKey(), (try wrong.ended).prompt.?.passphrase.key);
    try expectGivenUp(s);
    try expectNoneWaits(s);
}
