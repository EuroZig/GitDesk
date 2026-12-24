//! A place for tests with real git: a temporary folder outside every
//! repository, with settings in which git's home and config home are in the
//! folder, so git reads and writes no global config of the user, and reads
//! no system config of the machine. It holds
//! the executors as a core has them, and runs one on a test job of the
//! library, without a host. The harness finds git on the `PATH` of the test
//! process, as a shell would; a test that needs git is skipped if there is
//! none.

const std = @import("std");
const builtin = @import("builtin");
const Allocator = std.mem.Allocator;
const Io = std.Io;
const Environ = std.process.Environ;
const core = @import("gitdesk_core");
pub const exec = core.exec;
pub const M = exec.M;
pub const t = exec.t;
pub const Host = exec.Host;

/// Where git keeps the global config in the sandbox: in its home.
pub const global_config = "home/.gitconfig";

/// The identity of the sandbox's user, which `Sandbox.identify` gives a repository and
/// `Sandbox.welcome` the global config.
pub const user = .{ .name = "Ada Lovelace", .email = "ada@example.com" };

/// When a shell started the core of a sandbox, in milliseconds since 1970-01-01 00:00 UTC, as it
/// passes it in its settings: when the shell of a journey started it.
pub const started = @import("journey.zig").started;

/// The first file named `git` (`git.exe` on Windows) in a folder of
/// `search_path` that can be run, the way a shell looks for it.
pub fn findGit(arena: Allocator, io: Io, search_path: []const u8) !?[]const u8 {
    return findProgram(arena, io, search_path, if (builtin.os.tag == .windows) "git.exe" else "git");
}

/// The first file named `name` in a folder of `search_path` that can be run.
pub fn findProgram(arena: Allocator, io: Io, search_path: []const u8, name: []const u8) !?[]const u8 {
    const windows = builtin.os.tag == .windows;
    var folders = std.mem.tokenizeScalar(u8, search_path, if (windows) ';' else ':');
    while (folders.next()) |folder| {
        if (!std.fs.path.isAbsolute(folder)) continue;
        const file = try std.fs.path.join(arena, &.{ folder, name });
        Io.Dir.cwd().access(io, file, .{ .execute = !windows }) catch continue;
        return file;
    }
    return null;
}

/// The log a shell that records keeps, as `gd_record` hands it the lines: each one and a
/// newline, as a shell appends them to its file. The core thread appends, and a test reads,
/// under `mutex`.
pub const Recording = struct {
    gpa: Allocator,
    io: Io,
    mutex: Io.Mutex = .init,
    text: std.ArrayList(u8) = .empty,

    pub fn deinit(r: *Recording) void {
        r.text.deinit(r.gpa);
        r.* = undefined;
    }

    /// The `gd_line_fn` of the shell.
    pub fn onLine(ctx: ?*anyopaque, line: [*c]const u8, len: usize) callconv(.c) void {
        const r: *Recording = @ptrCast(@alignCast(ctx.?));
        r.mutex.lockUncancelable(r.io);
        defer r.mutex.unlock(r.io);
        r.text.appendSlice(r.gpa, line[0..len]) catch @panic("out of memory");
        r.text.append(r.gpa, '\n') catch @panic("out of memory");
    }

    /// The log so far, in `gpa`.
    pub fn copy(r: *Recording) ![]u8 {
        r.mutex.lockUncancelable(r.io);
        defer r.mutex.unlock(r.io);
        return r.gpa.dupe(u8, r.text.items);
    }

    /// Does the log so far hold `part`?
    pub fn holds(r: *Recording, part: []const u8) bool {
        r.mutex.lockUncancelable(r.io);
        defer r.mutex.unlock(r.io);
        return std.mem.find(u8, r.text.items, part) != null;
    }
};

pub const Sandbox = struct {
    gpa: Allocator,
    io: Io,
    /// Holds the paths and the results a test reads; freed with the sandbox.
    arena_state: std.heap.ArenaAllocator,
    /// The temporary folder, as git names it.
    root: []const u8,
    /// Where the app's state lives.
    state_dir: []const u8,
    /// The git program the harness found.
    git_program: []const u8,
    /// What git runs with: the `PATH` of the test process, and a home, a
    /// config home and a folder for temporary files in the sandbox.
    git_environment: t.GitEnvironment,
    /// What the commands of the harness run with: git's, without a
    /// repository above the sandbox.
    harness_env: Environ.Map,
    executors: *exec.Executors,
    /// The askpass helper the executors name, none by default (`askThroughHelper`).
    askpass: ?[]const u8 = null,
    /// Why the last call of an executor failed.
    failure: ?Host.OpError = null,

    /// A sandbox with an empty global git config but `init.defaultBranch = main`.
    pub fn create() !*Sandbox {
        const gpa = std.testing.allocator;
        const io = std.testing.io;
        const s = try gpa.create(Sandbox);
        errdefer gpa.destroy(s);
        s.* = .{
            .gpa = gpa,
            .io = io,
            .arena_state = .init(gpa),
            .root = undefined,
            .state_dir = undefined,
            .git_program = undefined,
            .git_environment = .{},
            .harness_env = undefined,
            .executors = undefined,
        };
        errdefer s.arena_state.deinit();
        const a = s.arena();

        var process_env = try std.testing.environ.createMap(gpa);
        defer process_env.deinit();
        const tmp = process_env.get("TMPDIR") orelse "/tmp";
        var random: [8]u8 = undefined;
        io.random(&random);
        const made = try std.fs.path.join(a, &.{ tmp, try a.print("gitdesk-test-{x}", .{random}) });
        const cwd = Io.Dir.cwd();
        try cwd.createDirPath(io, made);
        errdefer s.clean(made);
        // git names a folder by its real path, without the links on the way to it.
        var dir = try cwd.openDir(io, made, .{});
        defer dir.close(io);
        var buffer: [std.fs.max_path_bytes]u8 = undefined;
        s.root = try a.dupe(u8, buffer[0..try dir.realPath(io, &buffer)]);
        s.state_dir = try s.path("state");

        // Nothing of the user's environment but the PATH git and its helpers are found on.
        const search_path = try a.dupe(u8, process_env.get("PATH") orelse "/usr/local/bin:/usr/bin:/bin");
        s.git_program = try findGit(a, io, search_path) orelse return error.SkipZigTest;
        s.git_environment = .{
            .searchPath = search_path,
            .home = try s.path("home"),
            .xdgConfigHome = try s.path("home/.config"),
            // git reads no system config, such as the credential helper beside Apple's git
            // (ADR 0250); the commands the harness runs itself have it too.
            .noSystemConfig = "1",
            .tempDir = s.root,
        };
        try s.write(global_config, "[init]\n\tdefaultBranch = main\n");

        s.executors = try exec.Executors.create(gpa, io, s.options());
        errdefer s.executors.destroy();
        s.harness_env = try s.executors.shared.git.env.clone(gpa);
        errdefer s.harness_env.deinit();
        try s.harness_env.put("GIT_CEILING_DIRECTORIES", s.root);
        // The harness is a person at a terminal, whose rebase reads `sequence.editor`.
        _ = s.harness_env.swapRemove("GIT_SEQUENCE_EDITOR");
        var version: exec.git.Run = .{ .git = &s.executors.shared.git, .io = io, .arena = a, .cwd = s.root };
        _ = try version.out(&.{"--version"});
        return s;
    }

    pub fn destroy(s: *Sandbox) void {
        s.executors.destroy();
        s.clean(s.root);
        s.harness_env.deinit();
        s.arena_state.deinit();
        s.gpa.destroy(s);
    }

    /// Deletes the temporary folder `folder`. One that can't be deleted is left behind and named.
    fn clean(s: *Sandbox, folder: []const u8) void {
        Io.Dir.cwd().deleteTree(s.io, folder) catch |e|
            std.debug.print("the temporary folder {s} could not be deleted: {t}\n", .{ folder, e });
    }

    pub fn arena(s: *Sandbox) Allocator {
        return s.arena_state.allocator();
    }

    /// The executors again, as after a restart of the app: with the state the file holds.
    pub fn restart(s: *Sandbox) !void {
        const executors = try exec.Executors.create(s.gpa, s.io, s.options());
        s.executors.destroy();
        s.executors = executors;
    }

    /// What the executors are created with, as a core creates them from its settings.
    pub fn options(s: *Sandbox) exec.Options {
        return .{
            .git = s.git_program,
            .git_environment = s.git_environment,
            .state_dir = s.state_dir,
            .askpass = s.askpass,
        };
    }

    /// The executors again, with the askpass helper the build made: git and ssh ask through it
    /// (docs/adr/0252-git-asks-for-credentials-in-a-dialog.md).
    pub fn askThroughHelper(s: *Sandbox) !void {
        // The build names it relative to the folder the test runs in.
        const built = @import("askpass_paths").askpass;
        s.askpass = try Io.Dir.cwd().realPathFileAlloc(s.io, built, s.arena());
        try s.restart();
    }

    /// The absolute path of `sub` in the sandbox.
    pub fn path(s: *Sandbox, sub: []const u8) ![]const u8 {
        return std.fs.path.join(s.arena(), &.{ s.root, sub });
    }

    /// Writes the file `sub` of the sandbox, and the folders on the way to it.
    pub fn write(s: *Sandbox, sub: []const u8, data: []const u8) !void {
        const file = try s.path(sub);
        const cwd = Io.Dir.cwd();
        if (std.fs.path.dirname(file)) |folder| try cwd.createDirPath(s.io, folder);
        try cwd.writeFile(s.io, .{ .sub_path = file, .data = data });
    }

    /// Writes the shell script `sub` of the sandbox with `body`, as a program that runs.
    pub fn writeScript(s: *Sandbox, sub: []const u8, body: []const u8) !void {
        try s.write(sub, try s.arena().print("#!/bin/sh\n{s}\n", .{body}));
        try s.makeExecutable(sub);
    }

    /// Makes the file `sub` of the sandbox a program that runs.
    fn makeExecutable(s: *Sandbox, sub: []const u8) !void {
        var file = try Io.Dir.cwd().openFile(s.io, try s.path(sub), .{ .mode = .read_write });
        defer file.close(s.io);
        try file.setPermissions(s.io, .executable_file);
    }

    pub fn read(s: *Sandbox, sub: []const u8) ![]const u8 {
        return Io.Dir.cwd().readFileAlloc(s.io, try s.path(sub), s.arena(), .limited(1 << 20));
    }

    /// The file `sub` of the sandbox, or nothing where it is not there.
    pub fn readOrEmpty(s: *Sandbox, sub: []const u8) ![]const u8 {
        return s.read(sub) catch |e| switch (e) {
            error.FileNotFound => "",
            else => return e,
        };
    }

    /// Runs `argv` in the sandbox's folder with `env`, `input` on its standard input or nothing,
    /// and returns what it printed and its exit code. What goes in and out passes through the files
    /// `input`, `stdout` and `stderr` of the sandbox, which a test may read after.
    pub fn runProgram(
        s: *Sandbox,
        env: *const Environ.Map,
        argv: []const []const u8,
        input: ?[]const u8,
    ) !exec.git.Output {
        const cwd = Io.Dir.cwd();
        var stdin: ?Io.File = null;
        if (input) |text| {
            try s.write("input", text);
            stdin = try cwd.openFile(s.io, try s.path("input"), .{});
        }
        defer if (stdin) |file| file.close(s.io);
        var stdout = try cwd.createFile(s.io, try s.path("stdout"), .{});
        defer stdout.close(s.io);
        var stderr = try cwd.createFile(s.io, try s.path("stderr"), .{});
        defer stderr.close(s.io);
        var child = try std.process.spawn(s.io, .{
            .exe = .{ .path = cwd },
            .argv = argv,
            .cwd = .{ .path = s.root },
            .environ_map = env,
            .stdin = if (stdin) |file| .{ .file = file } else .ignore,
            .stdout = .{ .file = stdout },
            .stderr = .{ .file = stderr },
        });
        const term = try child.wait(s.io);
        return .{
            .stdout = try s.read("stdout"),
            .stderr = try s.read("stderr"),
            .code = switch (term) {
                .exited => |code| code,
                else => 255,
            },
        };
    }

    /// A shell command, on one line, that writes the id of the shell that runs it to the file
    /// `sub` of the sandbox, whole once the file is there: for `expectGone`.
    pub fn pidLine(s: *Sandbox, sub: []const u8) ![]const u8 {
        const file = try s.path(sub);
        return s.arena().print("echo $$ > '{s}.tmp'; mv '{s}.tmp' '{s}'", .{ file, file, file });
    }

    /// Waits, some three seconds at most, until the process whose id the file `sub` holds is
    /// gone, and fails if it lives on: a process the test holds lives on longer. A process ended
    /// is gone once it was reaped: one whose parent ended with it is reaped by the system.
    pub fn expectGone(s: *Sandbox, sub: []const u8) !void {
        if (builtin.os.tag == .windows) return error.SkipZigTest;
        const text = std.mem.trim(u8, try s.read(sub), " \n");
        const pid = try std.fmt.parseInt(std.posix.pid_t, text, 10);
        var wait: Wait = .seconds(s.io, 3);
        while (true) {
            std.posix.kill(pid, @fromBackingInt(@intCast(0))) catch |e| switch (e) {
                error.ProcessNotFound => return,
                else => |other| return other,
            };
            if (!try wait.more()) return error.TestProcessLivedOn;
        }
    }

    pub fn exists(s: *Sandbox, sub: []const u8) !bool {
        Io.Dir.cwd().access(s.io, try s.path(sub), .{}) catch return false;
        return true;
    }

    pub fn remove(s: *Sandbox, sub: []const u8) !void {
        try Io.Dir.cwd().deleteTree(s.io, try s.path(sub));
    }

    /// The git commands of the folder `sub` of the sandbox, run as a user would in a terminal.
    pub fn runIn(s: *Sandbox, sub: []const u8) !exec.git.Run {
        return .{
            .git = &s.executors.shared.git,
            .io = s.io,
            .arena = s.arena(),
            .cwd = try s.path(sub),
            .env = &s.harness_env,
        };
    }

    /// Runs `git <args>` in the folder `sub` of the sandbox, as a user would in a terminal.
    pub fn git(s: *Sandbox, sub: []const u8, args: []const []const u8) ![]const u8 {
        var run = try s.runIn(sub);
        return run.out(args) catch |e| {
            std.debug.print("git {s} in {s} failed: {s}\n", .{ args[0], sub, run.cause });
            return e;
        };
    }

    /// Runs `git <args>` in the folder `sub` and returns what it printed and its exit code, whatever
    /// that is.
    pub fn gitOutput(s: *Sandbox, sub: []const u8, args: []const []const u8) !exec.git.Output {
        var run = try s.runIn(sub);
        return run.exec(args);
    }

    /// Runs `git <args>` in the folder `sub` with `env` in place of the harness's, and returns what
    /// it printed and its exit code, whatever that is. A command that runs longer than some thirty
    /// seconds is stopped, and fails as `error.Canceled`.
    pub fn gitOutputWith(
        s: *Sandbox,
        sub: []const u8,
        env: *const Environ.Map,
        args: []const []const u8,
    ) !exec.git.Output {
        var polls: usize = 0;
        var run: exec.git.Run = .{
            .git = &s.executors.shared.git,
            .io = s.io,
            .arena = s.arena(),
            .cwd = try s.path(sub),
            .env = env,
            .stop = .{ .ctx = &polls, .ask = Deadline.passed },
        };
        return run.exec(args);
    }

    /// A deadline counted in the polls of a command that can be told to stop, each 50 ms apart.
    const Deadline = struct {
        fn passed(ctx: *anyopaque) bool {
            const polls: *usize = @ptrCast(@alignCast(ctx));
            polls.* += 1;
            return polls.* > 600;
        }
    };

    /// Runs `git <args>` in the folder `sub`: null if it succeeded, or what git said if it failed.
    pub fn tryGit(s: *Sandbox, sub: []const u8, args: []const []const u8) !?[]const u8 {
        var run = try s.runIn(sub);
        _ = run.out(args) catch |e| switch (e) {
            error.GitFailed => return run.cause,
            else => return e,
        };
        return null;
    }

    /// The commit `rev` of the repository in the folder `sub` names.
    pub fn revParse(s: *Sandbox, sub: []const u8, rev: []const u8) ![]const u8 {
        return trimmed(try s.git(sub, &.{ "rev-parse", "--verify", rev }));
    }

    /// The commit `rev` of the repository in the folder `sub` names, or null where it names none,
    /// as HEAD of a repository without a commit: a read that says nothing where there is none.
    pub fn tryRevParse(s: *Sandbox, sub: []const u8, rev: []const u8) !?[]const u8 {
        var run = try s.runIn(sub);
        const sha = run.out(&.{ "rev-parse", "--verify", "--quiet", rev }) catch |e| switch (e) {
            error.GitFailed => return null,
            else => return e,
        };
        return trimmed(sha);
    }

    /// How many entries the stash of the repository in the folder `sub` holds, as `git stash list`
    /// lists them.
    pub fn stashCount(s: *Sandbox, sub: []const u8) !usize {
        return std.mem.count(u8, try s.git(sub, &.{ "stash", "list" }), "\n");
    }

    /// Runs `git <args>` in the folder `sub`, where it is expected to fail.
    pub fn gitFails(s: *Sandbox, sub: []const u8, args: []const []const u8) !void {
        var run = try s.runIn(sub);
        try std.testing.expectError(error.GitFailed, run.out(args));
    }

    /// A new repository in the folder `name` with an identity of its own
    /// and no commit. Its path, which identifies it.
    pub fn init(s: *Sandbox, name: []const u8) ![]const u8 {
        try Io.Dir.cwd().createDirPath(s.io, try s.path(name));
        _ = try s.git(name, &.{ "init", "--quiet" });
        try s.identify(name);
        return s.path(name);
    }

    /// Gives the repository in the folder `name` the identity of the sandbox's user, `user`.
    pub fn identify(s: *Sandbox, name: []const u8) !void {
        _ = try s.git(name, &.{ "config", "user.name", user.name });
        _ = try s.git(name, &.{ "config", "user.email", user.email });
    }

    /// The paths `git ls-files --resolve-undo -z` lists in the repository in the folder `sub`, once
    /// each, joined by commas, or `-` where it lists none.
    pub fn resolveUndoPaths(s: *Sandbox, sub: []const u8) ![]const u8 {
        const out = try s.git(sub, &.{ "ls-files", "--resolve-undo", "-z" });
        var paths: std.ArrayList(u8) = .empty;
        var last: []const u8 = "";
        var entries = std.mem.splitScalar(u8, out, 0);
        while (entries.next()) |entry| {
            const tab = std.mem.findScalar(u8, entry, '\t') orelse continue;
            const path_of = entry[tab + 1 ..];
            if (std.mem.eql(u8, path_of, last)) continue;
            if (paths.items.len != 0) try paths.append(s.arena(), ',');
            try paths.appendSlice(s.arena(), path_of);
            last = path_of;
        }
        return dash(paths.items);
    }

    /// Writes the file `file` of the repository `name` and commits it.
    pub fn commitFile(s: *Sandbox, name: []const u8, file: []const u8, data: []const u8, summary: []const u8) !void {
        try s.write(try std.fs.path.join(s.arena(), &.{ name, file }), data);
        _ = try s.git(name, &.{ "add", "--", file });
        _ = try s.git(name, &.{ "commit", "--quiet", "-m", summary });
    }

    /// Commits a change of the mode of the file `file` of the repository `name` alone, which makes
    /// it executable, with `summary`, and checks the file out again, so that the working tree has
    /// its mode too.
    pub fn commitExecutable(s: *Sandbox, name: []const u8, file: []const u8, summary: []const u8) !void {
        _ = try s.git(name, &.{ "update-index", "--chmod=+x", "--", file });
        _ = try s.git(name, &.{ "commit", "--quiet", "-m", summary });
        _ = try s.git(name, &.{ "checkout", "--quiet", "--", file });
    }

    /// Resolves the conflicted file `file` of the repository `name` to `side`, `--ours` or
    /// `--theirs`, as a person in a terminal would: checked out as that side has it, and added.
    pub fn takeSide(s: *Sandbox, name: []const u8, side: []const u8, file: []const u8) !void {
        _ = try s.git(name, &.{ "checkout", "--quiet", side, "--", file });
        _ = try s.git(name, &.{ "add", "--", file });
    }

    /// Whether `git diff-index --cached --quiet HEAD` says the index of the repository `name` holds
    /// what HEAD has.
    pub fn indexIsHead(s: *Sandbox, name: []const u8) !bool {
        return null == try s.tryGit(name, &.{ "diff-index", "--cached", "--quiet", "HEAD", "--" });
    }

    /// What git says where a `git am --continue` or a `git rebase --continue` would commit nothing.
    pub const no_changes = "No changes - did you forget to use 'git add'?";

    /// Makes the branch `branch` of the repository `name` from its HEAD with the commits `theirs`,
    /// then switches back to `main` and makes the commits `ours` there.
    pub fn diverge(
        s: *Sandbox,
        name: []const u8,
        branch: []const u8,
        theirs: []const Commit,
        ours: []const Commit,
    ) !void {
        _ = try s.git(name, &.{ "switch", "--quiet", "-c", branch });
        for (theirs) |made| try s.commitFile(name, made.file, made.data, made.summary);
        _ = try s.git(name, &.{ "switch", "--quiet", "main" });
        for (ours) |made| try s.commitFile(name, made.file, made.data, made.summary);
    }

    /// Writes the issues and milestones of the fake's example (`fake_git/issues.zig`) into the
    /// repository at `repository`, through git-native-issuez over git, as `git issue` writes them.
    pub fn writeIssues(s: *Sandbox, repository: []const u8) !void {
        return s.writeIssuesWith(repository, @import("fake_git/issues.zig").writeExample);
    }

    /// Writes into `repository` what `writer` writes of the fake's issues and milestones
    /// (`test/fake_git/issues.zig`), through the library over its git.
    pub fn writeIssuesWith(s: *Sandbox, repository: []const u8, comptime writer: anytype) !void {
        const GitProcess = @import("issuez").GitProcess;
        var backend = try GitProcess.open(s.io, s.gpa, .{
            .path = repository,
            .environ_map = &s.harness_env,
            .git = s.git_program,
        });
        defer backend.close();
        try writer(GitProcess, s.arena(), &backend);
    }

    /// A commit `commitFile` makes: the file, what it holds, and the summary.
    pub const Commit = struct { file: []const u8, data: []const u8, summary: []const u8 };

    /// The commits of `a.txt` on the branch `topic` and on `main` whose merge conflicts, for `diverge`.
    pub const theirs_a: Commit = .{ .file = "a.txt", .data = "theirs\n", .summary = "Change a on topic" };
    pub const ours_a: Commit = .{ .file = "a.txt", .data = "ours\n", .summary = "Change a on main" };
    /// The commit of the branch `topic` after `theirs_a` whose patch applies to `main`.
    pub const add_e: Commit = .{ .file = "e.txt", .data = "e\n", .summary = "Add e on topic" };
    /// The commit of `b.txt` on the branch `topic` after `theirs_a`.
    pub const theirs_b: Commit = .{ .file = "b.txt", .data = "theirs\n", .summary = "Change b on topic" };

    /// The patches of `theirs_a` and `add_e` that `patchesOfTopic` writes, as `work` names them.
    pub const topic_patches = [_][]const u8{
        "../patches/0001-Change-a-on-topic.patch",
        "../patches/0002-Add-e-on-topic.patch",
    };
    /// The patches of `theirs_a` and `theirs_b` that `seriesOfTopic` writes, as `work` names them.
    pub const series_patches = [_][]const u8{
        "../patches/0001-Change-a-on-topic.patch",
        "../patches/0002-Change-b-on-topic.patch",
    };

    /// Writes the patches of the last `count` commits of the branch `topic` of the repository `work`
    /// into the folder `patches` beside it, named as `git format-patch` names them.
    pub fn formatTopic(s: *Sandbox, comptime count: u8) !void {
        const range = std.fmt.comptimePrint("topic~{d}..topic", .{count});
        _ = try s.git("work", &.{ "format-patch", "--quiet", "-o", "../patches", range });
    }

    /// The repository `work`, whose `main` conflicts with the first of the patches of its branch
    /// `topic`, `topic_patches`, and to which the second applies: `a.txt` is committed as "Add a",
    /// then `base` on `main`, then `theirs_a` and `add_e` on `topic` and `ours_a` on `main`. Its
    /// path.
    pub fn patchesOfTopic(s: *Sandbox, base: []const Commit) ![]const u8 {
        const repo = try s.init("work");
        try s.commitFile("work", "a.txt", "base\n", "Add a");
        for (base) |made| try s.commitFile("work", made.file, made.data, made.summary);
        try s.diverge("work", "topic", &.{ theirs_a, add_e }, &.{ours_a});
        try s.formatTopic(2);
        return repo;
    }

    /// The repository `work` of one commit, "Add a and b", of `a.txt` and `b.txt` that hold `base`.
    /// Its path.
    pub fn aAndB(s: *Sandbox) ![]const u8 {
        const repo = try s.init("work");
        try s.write("work/a.txt", "base\n");
        try s.write("work/b.txt", "base\n");
        _ = try s.git("work", &.{ "add", "." });
        _ = try s.git("work", &.{ "commit", "--quiet", "-m", "Add a and b" });
        return repo;
    }

    /// The repository `work`, whose `main` conflicts with each of the patches of its branch `topic`,
    /// `series_patches`: `aAndB`, then `theirs_a` and `theirs_b` on `topic`, and both files changed
    /// on `main` by one commit. Its path.
    pub fn seriesOfTopic(s: *Sandbox) ![]const u8 {
        const repo = try s.aAndB();
        try s.diverge("work", "topic", &.{ theirs_a, theirs_b }, &.{});
        try s.formatTopic(2);
        try s.write("work/a.txt", "ours\n");
        try s.write("work/b.txt", "ours\n");
        _ = try s.git("work", &.{ "commit", "--quiet", "-a", "-m", "Change a and b on main" });
        return repo;
    }

    /// A remote and two clones of it: the bare repository `origin.git`; its clone `other`, which
    /// makes `commits` and pushes `main`; and its clone `work` after that push, to work in. Each
    /// clone has an identity. The path of `work`.
    pub fn originAndClones(s: *Sandbox, commits: []const Commit) ![]const u8 {
        _ = try s.git("", &.{ "init", "--quiet", "--bare", "origin.git" });
        const origin = try s.path("origin.git");
        _ = try s.git("", &.{ "clone", "--quiet", origin, "other" });
        try s.identify("other");
        for (commits) |made| try s.commitFile("other", made.file, made.data, made.summary);
        _ = try s.git("other", &.{ "push", "--quiet", "origin", "main" });
        _ = try s.git("", &.{ "clone", "--quiet", origin, "work" });
        try s.identify("work");
        return s.path("work");
    }

    /// Makes `commits` in the clone `other` of `originAndClones` and pushes its `main`.
    pub fn pushFromOther(s: *Sandbox, commits: []const Commit) !void {
        for (commits) |made| try s.commitFile("other", made.file, made.data, made.summary);
        _ = try s.git("other", &.{ "push", "--quiet", "origin", "main" });
    }

    /// `originAndClones` with `main` diverged: `origin` holds "First" and then "Second", which
    /// `work` lacks, and `work` "First" and then "Third". The path of `work`.
    pub fn divergedFromOrigin(s: *Sandbox) ![]const u8 {
        const repo = try s.originAndClones(&.{.{ .file = "a.txt", .data = "a\n", .summary = "First" }});
        try s.pushFromOther(&.{.{ .file = "b.txt", .data = "b\n", .summary = "Second" }});
        try s.commitFile("work", "c.txt", "c\n", "Third");
        return repo;
    }

    /// A job of the effect `effect` with `request`, in a call whose subject
    /// is the repository `repository`, as a host makes one. It records the
    /// progress its executor reports.
    pub fn job(
        s: *Sandbox,
        comptime effect: M.Effect,
        repository: ?[]const u8,
        request: M.RequestOf(effect),
    ) *Host.TestJob(effect) {
        return Host.TestJob(effect).create(s.arena(), s.io, request, .{ .repository = repository });
    }

    /// The executor of `effect`.
    pub fn executor(s: *Sandbox, effect: M.Effect) !Host.Executor {
        for (s.executors.routes) |route| if (route.effect == effect) return route.executor;
        return error.NotRouted;
    }

    /// Runs the executor of `effect` on `test_job`. `error.OpFailed` if the
    /// effect failed; `failure` then says why. A command that talks to a remote ends with no
    /// question of git's, or fails as `error.TestGitAsked`.
    pub fn runJob(s: *Sandbox, comptime effect: M.Effect, test_job: *Host.TestJob(effect)) !Plain(effect) {
        return plain(effect, try s.runAsked(effect, test_job));
    }

    /// Runs the executor of `effect` on `test_job`, and returns its result, a question of git's
    /// among them.
    pub fn runAsked(s: *Sandbox, comptime effect: M.Effect, test_job: *Host.TestJob(effect)) !M.ResultOf(effect) {
        s.failure = null;
        return test_job.run(try s.executor(effect)) catch |e| {
            s.failure = test_job.job.failure;
            return e;
        };
    }

    /// Runs the executor of `effect` with `request`, for the repository `repository`.
    pub fn call(
        s: *Sandbox,
        comptime effect: M.Effect,
        repository: ?[]const u8,
        request: M.RequestOf(effect),
    ) !Plain(effect) {
        return s.runJob(effect, s.job(effect, repository, request));
    }

    /// Expects `effect` to fail as `Git.Failed`, and returns why it did.
    pub fn expectFailure(
        s: *Sandbox,
        comptime effect: M.Effect,
        repository: ?[]const u8,
        request: M.RequestOf(effect),
    ) ![]const u8 {
        return s.expectError(effect, .@"Git.Failed", repository, request);
    }

    /// Expects `effect` to fail as `name`, and returns why it did.
    pub fn expectError(
        s: *Sandbox,
        comptime effect: M.Effect,
        name: M.Error,
        repository: ?[]const u8,
        request: M.RequestOf(effect),
    ) ![]const u8 {
        try std.testing.expectError(error.OpFailed, s.call(effect, repository, request));
        std.testing.expectEqual(name, s.failure.?.name) catch |e| {
            std.debug.print("{t} failed with {t}: {s}\n", .{ effect, s.failure.?.name, s.failure.?.cause });
            return e;
        };
        return s.failure.?.cause;
    }

    /// The steps of the onboarding, as the app core asks for them: the identity of the sandbox's
    /// user, `user`, and that it is done.
    pub fn welcome(s: *Sandbox) !void {
        try s.call(.@"Git.SetGlobalConfig", null, .{ .key = .userName, .value = user.name });
        try s.call(.@"Git.SetGlobalConfig", null, .{ .key = .userEmail, .value = user.email });
        try s.call(.@"State.Welcomed", null, {});
    }

    /// The status of the repository `repository`, as `Git.Status` reads it.
    pub fn status(s: *Sandbox, repository: []const u8) !t.Status {
        return s.call(.@"Git.Status", null, readIn(repository));
    }

    /// The steps of a commit of `paths` with the message `request`, as the app core asks for them,
    /// and the status after.
    pub fn commit(s: *Sandbox, repository: []const u8, request: t.CommitMessage, paths: []const []const u8) !t.Status {
        try s.call(.@"Git.ResetIndex", repository, .{});
        if (paths.len != 0) try s.call(.@"Git.Add", repository, .{ .paths = paths });
        try s.call(.@"Git.Commit", repository, request);
        return s.status(repository);
    }
};

/// What a test reads of the result of `effect`: none of a command that talks to a remote, which
/// asks nothing where nothing answers, nor of a revert or a cherry-pick, which ends with what was
/// in its way.
pub fn Plain(comptime effect: M.Effect) type {
    const Result = M.ResultOf(effect);
    return if (Result == t.RemoteEnd or Result == t.PickEnd) void else Result;
}

/// What a test reads of `result`, the result of `effect`, as `Plain` names it, for real git and
/// the fake alike. A command that talks to a remote and ends with a question fails as
/// `error.TestGitAsked`; a pull, a revert or a cherry-pick that did nothing over changes in its
/// way fails as `error.TestInTheWay`.
pub fn plain(comptime effect: M.Effect, result: M.ResultOf(effect)) !Plain(effect) {
    if (comptime M.ResultOf(effect) == t.RemoteEnd) {
        if (result.prompt) |prompt| {
            std.debug.print("{t} ended with git's question: {any}\n", .{ effect, prompt });
            return error.TestGitAsked;
        }
        if (result.inTheWay.len != 0) {
            std.debug.print("{t} merged nothing, as changes are in the way: {any}\n", .{ effect, result.inTheWay });
            return error.TestInTheWay;
        }
        return;
    }
    if (comptime M.ResultOf(effect) == t.PickEnd) {
        if (result.inTheWay.len != 0) {
            std.debug.print("{t} did nothing, as changes are in the way: {any}\n", .{ effect, result.inTheWay });
            return error.TestInTheWay;
        }
        return;
    }
    return result;
}

/// The message of a commit with `summary` and nothing else to it.
pub fn message(summary: []const u8) t.CommitMessage {
    return .{ .summary = summary, .description = "", .amend = false, .allowEmpty = false, .options = &.{} };
}

/// The read of the status of the working tree `path`, which the list names as its repository.
pub fn readIn(path: []const u8) t.StatusRead {
    return .{ .worktree = path, .repository = path };
}

/// The read of the diff of `of`: its changes and the context around them, white space shown.
pub fn plainDiff(of: t.DiffOf) t.DiffRequest {
    return .{ .extent = .{ .plain = of } };
}

/// The five lines of `a.txt` of the tests of a rebase and of `git am`, with `word` the third.
pub fn linesWith(comptime word: []const u8) []const u8 {
    return "one\ntwo\n" ++ word ++ "\nfour\nfive\n";
}

/// `text` without the newlines at its end, as git prints a line.
pub fn trimmed(text: []const u8) []const u8 {
    return std.mem.trimEnd(u8, text, "\n");
}

/// `text`, or `-` where it is empty: a field of a line that compares what git did.
pub fn dash(text: []const u8) []const u8 {
    return if (text.len == 0) "-" else text;
}

/// `text` with each run of seven or more hexadecimal digits said as `<sha>`.
pub fn withoutShas(a: Allocator, text: []const u8) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    var i: usize = 0;
    while (i < text.len) {
        var j = i;
        while (j < text.len and std.ascii.isHex(text[j])) j += 1;
        if (j - i >= 7) {
            try out.appendSlice(a, "<sha>");
        } else try out.appendSlice(a, text[i..@max(j, i + 1)]);
        i = @max(j, i + 1);
    }
    return out.items;
}

/// A wait of some time at most, which a loop asks for more after each look at what it waits for.
pub const Wait = struct {
    io: Io,
    /// The steps of 10 ms left.
    left: usize,

    pub fn seconds(io: Io, count: usize) Wait {
        return .{ .io = io, .left = count * 100 };
    }

    /// Sleeps a step and is true, or is false once the time is up.
    pub fn more(w: *Wait) !bool {
        if (w.left == 0) return false;
        w.left -= 1;
        try w.io.sleep(.fromMilliseconds(10), .awake);
        return true;
    }
};

/// Waits, some twenty seconds at most, until the file at the absolute path `path` is there. It
/// takes nothing of a sandbox's arena, which a call may use on its own thread meanwhile.
pub fn awaitFile(io: Io, path: []const u8) !void {
    var wait: Wait = .seconds(io, 20);
    while (true) {
        if (Io.Dir.cwd().access(io, path, .{})) |_| return else |_| {}
        if (!try wait.more()) return error.TestFileNeverWritten;
    }
}

/// The strings `actual` are `expected`, in their order.
pub const expectEqualStringLists = @import("journey.zig").expectStrings;

/// What git or an executor said, `said`, holds `words`: the words of the case a test is about,
/// and not of any failure.
pub fn expectSays(said: []const u8, words: []const u8) !void {
    if (std.mem.find(u8, said, words) != null) return;
    std.debug.print("expected the words \"{s}\" in: {s}\n", .{ words, said });
    return error.TestExpectedWords;
}

/// Runs `observe` on each of `cases`, a tuple whose last field is what `observe` is expected to
/// return and whose other fields are its arguments after the first. That first is a sandbox of
/// the case's own where `observe` takes a `*Sandbox`, and else an allocator whose memory lasts
/// the case. Fails after the last case where any returned something else, each of them printed.
pub fn expectCases(comptime observe: anytype, cases: anytype) !void {
    const Args = std.meta.ArgsTuple(@TypeOf(observe));
    const in_sandbox = @FieldType(Args, "0") == *Sandbox;
    var mismatches: usize = 0;
    for (cases) |case| {
        const types = @typeInfo(@TypeOf(case)).@"struct".field_types;
        const last = types.len - 1;
        var memory: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer memory.deinit();
        const s = if (in_sandbox) try Sandbox.create() else {};
        defer if (in_sandbox) s.destroy();
        var args: Args = undefined;
        args[0] = if (in_sandbox) s else memory.allocator();
        inline for (0..last) |i| args[i + 1] = case[i];
        const expected: []const u8 = case[last];
        const got = try @call(.auto, observe, args);
        if (std.mem.eql(u8, expected, got)) continue;
        mismatches += 1;
        inline for (types[0..last], 0..) |T, i| {
            if (i != 0) std.debug.print(" ", .{});
            const format = switch (@typeInfo(T)) {
                .@"enum" => "{t}",
                .pointer => "{s}",
                else => "{any}",
            };
            std.debug.print(format, .{case[i]});
        }
        std.debug.print(":\nexpected \"{s}\"\n     got \"{s}\"\n", .{ expected, got });
    }
    try std.testing.expectEqual(0, mismatches);
}

/// The changes of a status are `expected`.
pub fn expectChanges(expected: []const t.Change, changes: []const t.Change) !void {
    return expectPaths(t.Change, expected, changes);
}

/// The files of commits or of the stash are `expected`.
pub fn expectFiles(expected: []const t.ChangedFile, files: []const t.ChangedFile) !void {
    return expectPaths(t.ChangedFile, expected, files);
}

fn expectPaths(comptime T: type, expected: []const T, changes: []const T) !void {
    errdefer for (changes) |change| std.debug.print("  {t} {s}\n", .{ change.kind, change.path });
    try std.testing.expectEqual(expected.len, changes.len);
    for (expected, changes) |want, got| {
        try std.testing.expectEqualStrings(want.path, got.path);
        try std.testing.expectEqual(want.kind, got.kind);
    }
}
