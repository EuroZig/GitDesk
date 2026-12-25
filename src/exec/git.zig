//! Runs the `git` command line as a child process
//! (docs/adr/index.md#0042). A command runs in
//! a directory, with an environment that keeps git from asking anything, from
//! translating what it prints and from a config of the person's changing what
//! is read of it, and its output is read whole.
//!
//! Only output git makes for programs is parsed: porcelain formats, `-z`,
//! formats the caller spells out, and the numbers of `git --version`. What
//! git prints for people is passed on as the cause of a failure and never read, but for one line
//! where git offers no other way: `git mergetool`, a script of sh, prints what a merge tool the
//! person added printed to its error output, then a line of its own that says the merge failed,
//! `merge of <file> failed`, which it doesn't translate; that line is left out of the cause it
//! passes on (`tools.zig`).

const std = @import("std");
const builtin = @import("builtin");
const Allocator = std.mem.Allocator;
const Io = std.Io;
const Environ = std.process.Environ;
const disk = @import("disk.zig");
pub const GitEnvironment = @import("gitdesk_machine").types.GitEnvironment;
const Version = @import("gitdesk_machine").types.Version;

/// The git program and what its commands get. git is started by the path
/// the shell named, and no path is searched for it.
pub const Git = struct {
    gpa: Allocator,
    /// The git program, absolute.
    program: []const u8,
    /// The environment of every command outside a repository: the variables
    /// of the settings and `fixed`, and nothing else.
    env: Environ.Map,

    /// What GitDesk sets on purpose: the variables of `fixed_variables`, and those that hand git
    /// the config of `fixed_config`.
    const fixed = fixed_variables ++ no_terminal_for_ssh ++ configVariables(&fixed_config);

    /// ssh and ssh-keygen ask the program `SSH_ASKPASS` names, and never a terminal: an app
    /// started from a terminal, as `zig build run` starts it, leaves git that terminal, on which
    /// ssh would ask a passphrase or whether to trust a host where no askpass helper is named, and
    /// be stopped as it reads from a process group that isn't the terminal's. `false` refuses
    /// every question, as ssh with no terminal does; the askpass helper is named over it
    /// (`askpass.zig`). `GIT_ASKPASS` set and empty keeps git from asking the program of
    /// `core.askPass` or of `SSH_ASKPASS` itself, where it would ask `false` and say so: a command
    /// with no helper asks nothing. OpenSSH for Windows has no such terminal to read.
    const no_terminal_for_ssh = if (builtin.os.tag == .windows) [0][2][]const u8{} else [_][2][]const u8{
        .{ "GIT_ASKPASS", "" },
        .{ "SSH_ASKPASS", "false" },
        .{ "SSH_ASKPASS_REQUIRE", "force" },
    };

    const fixed_variables = [_][2][]const u8{
        // Never ask for a password or a passphrase on a terminal nobody sees.
        .{ "GIT_TERMINAL_PROMPT", "0" },
        // Letters of UTF-8, so that a search whatever the case of its letters folds "Ä" to "ä"
        // as it folds "A" to "a"; `C.UTF-8` is a locale of macOS, of glibc and of musl. git's
        // messages untranslated, as the parsers read them: no `LANG` or `LC_ALL` is set, so every
        // other category, the collation and the time among them, is that of no locale; and
        // `LANGUAGE`, which GNU gettext reads before `LC_MESSAGES` that is no C locale.
        .{ "LC_CTYPE", "C.UTF-8" },
        .{ "LC_MESSAGES", "C" },
        .{ "LANGUAGE", "C" },
        // No pager and no editor: a command that wants one fails instead of waiting.
        .{ "GIT_PAGER", "cat" },
        .{ "GIT_EDITOR", "true" },
        // An interactive rebase, as a pull under `pull.rebase=interactive` runs, takes its steps
        // as git wrote them: `sequence.editor` of the person's config is read before
        // `GIT_EDITOR`. A reorder and a squash set their own (`rewrite.zig`).
        .{ "GIT_SEQUENCE_EDITOR", "true" },
        .{ "GIT_MERGE_AUTOEDIT", "no" },
        // No lock a command can do without: a read runs beside a command that changes the
        // repository (ADR 0081), and must not take the lock of the index from it.
        .{ "GIT_OPTIONAL_LOCKS", "0" },
    };

    /// git's config that every command runs with, over the person's, as a `-c` of its command line
    /// would set it: the keys that change what a command the executors read prints, where its
    /// arguments can't say it (docs/architecture-executors.md, "git's config"). A `-c` of the
    /// command itself still sets a key over it.
    const fixed_config = [_][2][]const u8{
        // A blank line of context is a space, as every line of context is.
        .{ "diff.suppressBlankEmpty", "false" },
        // The first commit of a repository is shown against nothing: `git show` prints its patch.
        .{ "log.showRoot", "true" },
        // No line of a signature's check before a commit.
        .{ "log.showSignature", "false" },
        // Messages as UTF-8, the encoding git stores them in by default.
        .{ "i18n.logOutputEncoding", "UTF-8" },
        // A submodule's change in a commit's or a stash's patch is its two lines of `Subproject
        // commit`, as `diff-index` prints it for the working tree whatever the key says.
        .{ "diff.submodule", "short" },
    };

    /// The variables that hand git `config` from its environment: `GIT_CONFIG_COUNT`, and
    /// `GIT_CONFIG_KEY_<n>` and `GIT_CONFIG_VALUE_<n>` of each pair.
    fn configVariables(comptime config: []const [2][]const u8) [1 + 2 * config.len][2][]const u8 {
        var set: [1 + 2 * config.len][2][]const u8 = undefined;
        set[0] = .{ "GIT_CONFIG_COUNT", std.fmt.comptimePrint("{d}", .{config.len}) };
        for (config, 0..) |pair, n| {
            set[1 + 2 * n] = .{ std.fmt.comptimePrint("GIT_CONFIG_KEY_{d}", .{n}), pair[0] };
            set[2 + 2 * n] = .{ std.fmt.comptimePrint("GIT_CONFIG_VALUE_{d}", .{n}), pair[1] };
        }
        return set;
    }

    /// The variables of each field of `GitEnvironment` on the platform the
    /// core runs on. A field without one is ignored there.
    pub const variables: VariablesOf = if (builtin.os.tag == .windows) .{
        .searchPath = &.{"PATH"},
        .home = &.{"HOME"},
        .user = &.{"USERNAME"},
        .tempDir = &.{ "TEMP", "TMP" },
        .sshAgentSocket = &.{"SSH_AUTH_SOCK"},
        .sshCommand = &.{"GIT_SSH_COMMAND"},
        .ssh = &.{"GIT_SSH"},
        .sshVariant = &.{"GIT_SSH_VARIANT"},
        .xdgConfigHome = &.{"XDG_CONFIG_HOME"},
        .noSystemConfig = &.{"GIT_CONFIG_NOSYSTEM"},
        .userProfile = &.{"USERPROFILE"},
        .appData = &.{"APPDATA"},
        .localAppData = &.{"LOCALAPPDATA"},
        .systemRoot = &.{"SYSTEMROOT"},
        .programData = &.{"PROGRAMDATA"},
    } else .{
        .searchPath = &.{"PATH"},
        .home = &.{"HOME"},
        .user = &.{"USER"},
        .tempDir = &.{"TMPDIR"},
        .sshAgentSocket = &.{"SSH_AUTH_SOCK"},
        .sshCommand = &.{"GIT_SSH_COMMAND"},
        .ssh = &.{"GIT_SSH"},
        .sshVariant = &.{"GIT_SSH_VARIANT"},
        .xdgConfigHome = &.{"XDG_CONFIG_HOME"},
        .noSystemConfig = &.{"GIT_CONFIG_NOSYSTEM"},
    };

    /// A list of variable names for each field of `GitEnvironment`, none by default.
    const VariablesOf = blk: {
        const names = @typeInfo(GitEnvironment).@"struct".field_names;
        const T = []const []const u8;
        const none: T = &.{};
        const Attributes = std.lang.Type.Struct.FieldAttributes;
        const attrs: [names.len]Attributes = @splat(.{ .default_value_ptr = @ptrCast(&none) });
        const types: [names.len]type = @splat(T);
        break :blk @Struct(.auto, null, names, &types, &attrs);
    };

    /// `program` is the absolute path of git, and `given` what its commands
    /// run with; both are copied.
    pub fn init(gpa: Allocator, program: []const u8, given: GitEnvironment) Allocator.Error!Git {
        var map: Environ.Map = .init(gpa);
        errdefer map.deinit();
        inline for (@typeInfo(GitEnvironment).@"struct".field_names) |field| {
            if (@field(given, field)) |value| for (@field(variables, field)) |name| try map.put(name, value);
        }
        for (fixed) |pair| try map.put(pair[0], pair[1]);
        return .{ .gpa = gpa, .program = try gpa.dupe(u8, program), .env = map };
    }

    /// The absolute path of the program `name` in the first absolute folder of the search path the
    /// commands run with, where it is a file that runs, as git finds a program it starts by its
    /// name, `git-lfs` among them; null where no folder holds one.
    pub fn searched(git: *const Git, io: Io, a: Allocator, name: []const u8) Allocator.Error!?[]const u8 {
        const search = git.env.get("PATH") orelse return null;
        var folders = std.mem.splitScalar(u8, search, std.fs.path.delimiter);
        while (folders.next()) |folder| {
            if (!std.fs.path.isAbsolute(folder)) continue;
            const path = try std.fs.path.join(a, &.{ folder, name });
            if (runs(io, path)) return path;
            a.free(path);
        }
        return null;
    }

    /// The filters of Git LFS, as `git lfs install` writes them into git's config: handed to git
    /// as `fixed_config` is, where `git-lfs` is on the search path and git's config, read in no
    /// repository, sets no `filter.lfs.process`; so a repository that stores files with Git LFS
    /// works with no `git lfs install`, and nothing is written into the person's config
    /// (docs/adr/0301-git-lfs-is-shipped-with-the-app.md). git ranks them above the config of a
    /// repository, so a repository with filters of its own runs without them (`Environments.of`).
    const lfs_filters = [_][2][]const u8{
        .{ "filter.lfs.clean", lfs_program ++ " clean -- %f" },
        .{ "filter.lfs.smudge", lfs_program ++ " smudge -- %f" },
        .{ "filter.lfs.process", lfs_program ++ " filter-process" },
        .{ "filter.lfs.required", "true" },
    };

    /// The variables of `fixed_config` and `lfs_filters` together, as `handLfsFilters` puts them.
    const with_lfs_filters = configVariables(&(fixed_config ++ lfs_filters));

    /// Whether the environment `env` hands git the filters of Git LFS (`handLfsFilters`).
    fn handsLfsFilters(env: *const Environ.Map) bool {
        return env.get(with_lfs_filters[1 + 2 * fixed_config.len][0]) != null;
    }

    /// Takes the filters of Git LFS out of the environment `env`, which hands them: it hands git
    /// `fixed_config` alone.
    fn leaveLfsFilters(env: *Environ.Map) Allocator.Error!void {
        for (with_lfs_filters[1 + 2 * fixed_config.len ..]) |pair| _ = env.swapRemove(pair[0]);
        const count = comptime configVariables(&fixed_config)[0];
        try env.put(count[0], count[1]);
    }

    /// Hands git the filters of Git LFS (`lfs_filters`) where git-lfs is there and git's config
    /// sets none; nothing where git can't be run to read its config.
    pub fn handLfsFilters(git: *Git, io: Io) Allocator.Error!void {
        var arena: std.heap.ArenaAllocator = .init(git.gpa);
        defer arena.deinit();
        const a = arena.allocator();
        if (try git.searched(io, a, lfs_program) == null) return;
        // In the root folder, where no repository is, git reads the system's and the person's config.
        const read = runProgram(a, io, .{
            .argv = &.{ git.program, "config", "--get", "filter.lfs.process" },
            .cwd = std.fs.path.sep_str,
            .env = &git.env,
        }) catch |e| switch (e) {
            error.OutOfMemory => |other| return other,
            error.Canceled => return io.recancel(),
        };
        // git config exits with 1 where the key is not set.
        if ((read orelse return).code != 1) return;
        for (with_lfs_filters) |pair| try git.env.put(pair[0], pair[1]);
    }

    pub fn deinit(git: *Git) void {
        git.gpa.free(git.program);
        git.env.deinit();
        git.* = undefined;
    }

    /// The environment of the commands in the repository whose working tree
    /// is `cwd`, and in no other: git doesn't look for a repository above
    /// that folder, so a working tree that is gone is an error and not the
    /// repository that happens to be around it. Where the folder around it
    /// can't be named so (`ceilingHolds`), git looks no further up than the
    /// nearest folder above that can. The caller owns it.
    pub fn confinedTo(git: *const Git, gpa: Allocator, cwd: []const u8) Allocator.Error!Environ.Map {
        var map = try git.env.clone(gpa);
        errdefer map.deinit();
        try map.put("GIT_CEILING_DIRECTORIES", ceilingOf(cwd));
        return map;
    }
};

/// Whether `path` is a file that runs.
pub fn runs(io: Io, path: []const u8) bool {
    const cwd = Io.Dir.cwd();
    const stat = cwd.statFile(io, path, .{}) catch return false;
    if (stat.kind != .file) return false;
    cwd.access(io, path, .{ .execute = builtin.os.tag != .windows }) catch return false;
    return true;
}

/// The folder `GIT_CEILING_DIRECTORIES` names for the working tree `cwd`: the one around it, or,
/// where its path holds the list's separator, which the list splits it at, the nearest folder above
/// whose path holds none.
fn ceilingOf(cwd: []const u8) []const u8 {
    var folder = std.fs.path.dirname(cwd) orelse return cwd;
    while (std.mem.findScalar(u8, folder, std.fs.path.delimiter) != null)
        folder = std.fs.path.dirname(folder) orelse break;
    return folder;
}

/// Whether `GIT_CEILING_DIRECTORIES` alone keeps git from looking above the working tree `cwd`:
/// it names the folder around it. Where it doesn't, the commands ask git where the top is
/// (`Run.atTop`).
pub fn ceilingHolds(cwd: []const u8) bool {
    return std.mem.eql(u8, ceilingOf(cwd), std.fs.path.dirname(cwd) orelse cwd);
}

test "the ceiling of a working tree is the folder around it, or the nearest above that the list can name" {
    if (builtin.os.tag == .windows) return error.SkipZigTest;
    try std.testing.expectEqualStrings("/r", ceilingOf("/r/one"));
    try std.testing.expect(ceilingHolds("/r/one"));
    try std.testing.expect(ceilingHolds("/r/a:b"));
    try std.testing.expectEqualStrings("/r", ceilingOf("/r/a:b/c:d/one"));
    try std.testing.expect(!ceilingHolds("/r/a:b/one"));
    try std.testing.expectEqualStrings("/", ceilingOf("/a:b/one"));
}

/// The environment of git in each repository (`Git.confinedTo`), built once
/// when a command first runs there and kept as long as the executors.
///
/// git takes `GIT_SSH_COMMAND` over `core.sshCommand`. Where the settings carry one, a repository
/// with a `core.sshCommand` of its own, the key picked in its settings (`ssh_keys.zig`), runs git
/// without it, so that the nearer setting wins, as everywhere else in git's config
/// (docs/decisions.md). Whether it has one is read once, as its environment is built, and told
/// again where the repository settings read or write it (`ownsSshCommand`).
///
/// git ranks the filters of Git LFS the executors hand it (`Git.handLfsFilters`) above the config
/// of a repository: one whose own config sets `filter.lfs.process`, as `git lfs install --local
/// --skip-smudge` writes it, runs git without them, so that its own filters are git's. Whether it
/// sets one is read once, as its environment is built.
pub const Environments = struct {
    gpa: Allocator,
    git: *const Git,
    /// Guards `maps` and `replaced`.
    mutex: Io.Mutex = .init,
    /// By the path of the working tree. A map never changes once it is here: `ownsSshCommand`
    /// replaces it with another.
    maps: std.StringArrayHashMapUnmanaged(*Environ.Map) = .empty,
    /// The maps a repository's own `core.sshCommand` replaced: a command may still run with one.
    replaced: std.ArrayList(*Environ.Map) = .empty,

    const ssh_command = "GIT_SSH_COMMAND";

    /// `git` must outlive them.
    pub fn init(gpa: Allocator, git: *const Git) Environments {
        return .{ .gpa = gpa, .git = git };
    }

    pub fn deinit(e: *Environments) void {
        for (e.maps.keys(), e.maps.values()) |path, map| {
            e.gpa.free(path);
            e.destroy(map);
        }
        e.maps.deinit(e.gpa);
        for (e.replaced.items) |map| e.destroy(map);
        e.replaced.deinit(e.gpa);
        e.* = undefined;
    }

    fn destroy(e: *Environments, map: *Environ.Map) void {
        map.deinit();
        e.gpa.destroy(map);
    }

    /// The environment of git in the repository whose working tree is `path`.
    pub fn of(e: *Environments, io: Io, path: []const u8) (Allocator.Error || Io.Cancelable)!*const Environ.Map {
        {
            try e.mutex.lock(io);
            defer e.mutex.unlock(io);
            if (e.maps.get(path)) |known| return known;
        }
        // git is asked outside the lock, so that no other repository waits for it.
        const map = try e.gpa.create(Environ.Map);
        errdefer e.gpa.destroy(map);
        map.* = try e.git.confinedTo(e.gpa, path);
        errdefer map.deinit();
        if (map.get(ssh_command) != null and try e.readsOwn(io, path, map, "core.sshCommand"))
            _ = map.swapRemove(ssh_command);
        if (Git.handsLfsFilters(map) and try e.readsOwn(io, path, map, "filter.lfs.process"))
            try Git.leaveLfsFilters(map);
        try e.mutex.lock(io);
        defer e.mutex.unlock(io);
        // Another command built it meanwhile: the first one stays.
        if (e.maps.get(path)) |known| {
            e.destroy(map);
            return known;
        }
        try e.put(path, map);
        return map;
    }

    /// The repository whose working tree is `path` has a `core.sshCommand` of its own, as `own`
    /// says: its commands from now on run without the settings' `GIT_SSH_COMMAND` where it has.
    pub fn ownsSshCommand(
        e: *Environments,
        io: Io,
        path: []const u8,
        own: bool,
    ) (Allocator.Error || Io.Cancelable)!void {
        const command = e.git.env.get(ssh_command) orelse return;
        // Built as `of` builds it, with what else its config takes out of it, which stays.
        _ = try e.of(io, path);
        try e.mutex.lock(io);
        defer e.mutex.unlock(io);
        const known = e.maps.getPtr(path).?;
        if ((known.*.get(ssh_command) == null) == own) return;
        const map = try e.gpa.create(Environ.Map);
        errdefer e.gpa.destroy(map);
        map.* = try known.*.clone(e.gpa);
        errdefer map.deinit();
        if (own) _ = map.swapRemove(ssh_command) else try map.put(ssh_command, command);
        try e.replaced.append(e.gpa, known.*);
        known.* = map;
    }

    fn put(e: *Environments, path: []const u8, map: *Environ.Map) Allocator.Error!void {
        const key = try e.gpa.dupe(u8, path);
        errdefer e.gpa.free(key);
        try e.maps.put(e.gpa, key, map);
    }

    /// Whether the repository at `path` sets `key` in a config of its own, as git, run with `env`,
    /// reads it (`ownValue`). Not where git can't be run, or `path` is no repository yet.
    fn readsOwn(
        e: *Environments,
        io: Io,
        path: []const u8,
        env: *const Environ.Map,
        key: []const u8,
    ) (Allocator.Error || Io.Cancelable)!bool {
        var arena: std.heap.ArenaAllocator = .init(e.gpa);
        defer arena.deinit();
        const argv = [_][]const u8{e.git.program} ++ ownConfigArgs(key);
        const read = try runProgram(arena.allocator(), io, .{
            .argv = &argv,
            .cwd = path,
            .env = env,
        }) orelse return false;
        return ownValue(read.succeeded() orelse return false) != null;
    }
};

/// The command of git's config that lists every value of `key` with its scope, which `ownValue`
/// reads. `-z` ends the scope and the value each with a NUL, so that a newline in a value stays.
fn ownConfigArgs(key: []const u8) [5][]const u8 {
    return .{ "config", "-z", "--show-scope", "--get-all", key };
}

/// The repository's own value of a key, of what `ownConfigArgs` printed as `listed`: the last value
/// of the scope `local` (`.git/config` and the files it includes) or `worktree`, which git 2.26 and
/// later name; null where it is empty or there is none.
fn ownValue(listed: []const u8) ?[]const u8 {
    var own: ?[]const u8 = null;
    var fields = std.mem.splitScalar(u8, listed, 0);
    while (fields.next()) |scope| {
        const value = fields.next() orelse break;
        if (std.mem.eql(u8, scope, "local") or std.mem.eql(u8, scope, "worktree"))
            own = if (value.len == 0) null else value;
    }
    return own;
}

/// The program of Git LFS, as git starts it for `git lfs` and for the filters of its files.
pub const lfs_program = "git-lfs";

/// A program the executors run to its end beside the commands of a piece of work (`Run`): git
/// asked as they start, and the other programs whose output they read.
pub const Program = struct {
    /// The file to start, an absolute path, as no search path is searched for it, and its
    /// arguments.
    argv: []const []const u8,
    /// The folder it runs in; GitDesk's own where null.
    cwd: ?[]const u8 = null,
    /// Its environment, and nothing else.
    env: *const Environ.Map,
    /// How much it may print on stdout; on stderr it may print 64 KiB.
    limit: usize = 64 * 1024,
};

/// What a program run to its end (`runProgram`) printed on stdout, and its exit code.
pub const Ran = struct {
    stdout: []const u8,
    /// Null for a program a signal ended.
    code: ?u8,

    /// What it printed where it exited with 0; null where it didn't.
    pub fn succeeded(ran: Ran) ?[]const u8 {
        return if (ran.code == 0) ran.stdout else null;
    }
};

/// Runs `program` to its end, what it prints allocated in `a`; null where it can't be started, or
/// fails as it runs, printing more than its limits among it.
pub fn runProgram(a: Allocator, io: Io, program: Program) (Allocator.Error || Io.Cancelable)!?Ran {
    const ran = std.process.run(a, io, .{
        // `argv[0]` is the file to start, and no path is searched.
        .exe = .{ .path = Io.Dir.cwd() },
        .argv = program.argv,
        .cwd = if (program.cwd) |path| .{ .path = path } else .inherit,
        .environ_map = program.env,
        .stdout_limit = .limited(program.limit),
        .stderr_limit = .limited(64 * 1024),
    }) catch |e| switch (e) {
        error.OutOfMemory, error.Canceled => |other| return other,
        else => return null,
    };
    return .{ .stdout = ran.stdout, .code = switch (ran.term) {
        .exited => |code| code,
        else => null,
    } };
}

/// `text` as one word of `sh`: in single quotes, each single quote of its own written as `'\''`.
pub fn shellQuoted(a: Allocator, text: []const u8) Allocator.Error![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(a);
    try out.append(a, '\'');
    for (text) |c| if (c == '\'') try out.appendSlice(a, "'\\''") else try out.append(a, c);
    try out.append(a, '\'');
    return out.toOwnedSlice(a);
}

test "a word of sh keeps its quotes" {
    const a = std.testing.allocator;
    const word = try shellQuoted(a, "/Apps/It's here/code");
    defer a.free(word);
    try std.testing.expectEqualStrings("'/Apps/It'\\''s here/code'", word);
}

/// Sorts `texts` by their bytes.
pub fn sortTexts(texts: [][]const u8) void {
    std.mem.sort([]const u8, texts, {}, struct {
        fn before(_: void, one: []const u8, other: []const u8) bool {
            return std.mem.lessThan(u8, one, other);
        }
    }.before);
}

/// The parts of a remote's URL as git reads it: of a scheme's, `ssh://ada@example.com:2222/r.git`,
/// or of scp's, `ada@example.com:r.git`.
pub const Url = struct {
    /// `ssh`, `https`; null for scp's.
    scheme: ?[]const u8 = null,
    /// What is before the last `@` of the host's part, empty where nothing is; null for no `@`.
    user: ?[]const u8 = null,
    /// The host with its port, as the URL writes them: `example.com:2222`, `[::1]:22`.
    address: []const u8,
    /// The host alone, an address of IPv6 without its brackets: `::1`.
    host: []const u8,
    port: ?[]const u8 = null,
};

/// The parts of `url`; null for a local path, `file://` and a drive of Windows, `C:\r`, among
/// them, and for a URL that names no host.
pub fn urlOf(url: []const u8) ?Url {
    var out: Url = .{ .address = undefined, .host = undefined };
    if (std.mem.find(u8, url, "://")) |scheme| {
        out.scheme = url[0..scheme];
        if (std.mem.eql(u8, url[0..scheme], "file")) return null;
        var rest = url[scheme + 3 ..];
        rest = rest[0 .. std.mem.findScalar(u8, rest, '/') orelse rest.len];
        if (std.mem.findScalarLast(u8, rest, '@')) |at| {
            out.user = rest[0..at];
            rest = rest[at + 1 ..];
        }
        out.address = rest;
        if (std.mem.startsWith(u8, rest, "[")) {
            const end = std.mem.findScalar(u8, rest, ']') orelse return null;
            out.host = rest[1..end];
            const after = rest[end + 1 ..];
            if (std.mem.startsWith(u8, after, ":") and after.len > 1) out.port = after[1..];
        } else if (std.mem.findScalarLast(u8, rest, ':')) |colon| {
            out.host = rest[0..colon];
            if (colon + 1 < rest.len) out.port = rest[colon + 1 ..];
        } else out.host = rest;
    } else {
        // scp's: a colon before any slash, after more than one character, and after the `]` of an
        // address in brackets, `[::1]:r.git` and `git@[::1]:r.git`.
        const open: ?usize = if (std.mem.startsWith(u8, url, "[")) 0 else if (std.mem.find(u8, url, "@[")) |at|
            if (std.mem.findAny(u8, url[0..at], ":/") == null) at + 1 else null
        else
            null;
        const from = if (open) |at| std.mem.findScalarPos(u8, url, at, ']') orelse return null else 0;
        const colon = std.mem.findScalarPos(u8, url, from, ':') orelse return null;
        if (colon <= 1 or std.mem.findScalar(u8, url[0..colon], '/') != null) return null;
        var host = url[0..colon];
        if (std.mem.findScalarLast(u8, host, '@')) |at| {
            out.user = host[0..at];
            host = host[at + 1 ..];
        }
        out.address = host;
        if (host.len > 2 and host[0] == '[' and host[host.len - 1] == ']') host = host[1 .. host.len - 1];
        out.host = host;
    }
    return if (out.address.len == 0) null else out;
}

test urlOf {
    const expectEqualStrings = std.testing.expectEqualStrings;
    const expectEqual = std.testing.expectEqual;
    const https = urlOf("https://example.com/ada/r.git").?;
    try expectEqualStrings("https", https.scheme.?);
    try expectEqual(null, https.user);
    try expectEqualStrings("example.com", https.address);
    try expectEqualStrings("example.com", https.host);
    try expectEqual(null, https.port);
    const ssh = urlOf("ssh://ada@127.0.0.1:2222/tmp/r.git").?;
    try expectEqualStrings("ada", ssh.user.?);
    try expectEqualStrings("127.0.0.1:2222", ssh.address);
    try expectEqualStrings("127.0.0.1", ssh.host);
    try expectEqualStrings("2222", ssh.port.?);
    const v6 = urlOf("git+ssh://[::1]:22/r").?;
    try expectEqualStrings("[::1]:22", v6.address);
    try expectEqualStrings("::1", v6.host);
    try expectEqualStrings("22", v6.port.?);
    const scp = urlOf("git@github.com:ada/r.git").?;
    try expectEqual(null, scp.scheme);
    try expectEqualStrings("git", scp.user.?);
    try expectEqualStrings("github.com", scp.address);
    try expectEqualStrings("github.com", scp.host);
    const scp_v6 = urlOf("git@[::1]:r.git").?;
    try expectEqualStrings("git", scp_v6.user.?);
    try expectEqualStrings("[::1]", scp_v6.address);
    try expectEqualStrings("::1", scp_v6.host);
    const bare_v6 = urlOf("[::1]:r.git").?;
    try expectEqual(null, bare_v6.user);
    try expectEqualStrings("[::1]", bare_v6.address);
    try expectEqualStrings("::1", bare_v6.host);
    try expectEqualStrings("example.com", urlOf("example.com:r.git").?.address);
    try expectEqualStrings("example.com", urlOf("example.com:ada@[x]:r.git").?.host);
    try expectEqualStrings("", urlOf("https://@example.com").?.user.?);
    try expectEqual(null, urlOf("/tmp/r.git"));
    try expectEqual(null, urlOf("file:///tmp/r.git"));
    try expectEqual(null, urlOf("../r.git"));
    try expectEqual(null, urlOf("../r:x"));
    try expectEqual(null, urlOf("C:\\r.git"));
    try expectEqual(null, urlOf("https:///r.git"));
}

test "a repository keeps the environment of git in it, built once" {
    if (builtin.os.tag == .windows) return error.SkipZigTest;
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var git: Git = try .init(gpa, "/usr/bin/git", .{ .searchPath = "/bin" });
    defer git.deinit();
    var environments: Environments = .init(gpa, &git);
    defer environments.deinit();
    const own = try environments.of(io, "/r/one");
    try std.testing.expectEqualStrings("/r", own.get("GIT_CEILING_DIRECTORIES").?);
    try std.testing.expectEqualStrings("/bin", own.get("PATH").?);
    try std.testing.expectEqualStrings("0", own.get("GIT_TERMINAL_PROMPT").?);
    try std.testing.expectEqual(own, try environments.of(io, "/r/one"));
    try std.testing.expectEqualStrings("/s", (try environments.of(io, "/s/two")).get("GIT_CEILING_DIRECTORIES").?);
}

test "a key is the repository's own where its last value of the local or the worktree's config is set" {
    try std.testing.expectEqual(null, ownValue(""));
    try std.testing.expectEqual(null, ownValue("global\x00ssh -v\x00command\x00ssh\x00"));
    try std.testing.expectEqualStrings("a\tb\nc", ownValue("global\x00a\x00local\x00a\tb\nc\x00command\x00d\x00").?);
    try std.testing.expectEqualStrings("wt", ownValue("local\x00a\x00worktree\x00wt\x00").?);
    try std.testing.expectEqual(null, ownValue("local\x00a\x00worktree\x00\x00"));
}

pub const Output = struct {
    stdout: []const u8,
    stderr: []const u8,
    /// The exit code; 255 for a command that a signal ended.
    code: u8,
};

pub const Error = error{
    /// git ended with an exit code that says it failed; `Run.cause` says why.
    GitFailed,
    /// The git the shell named can't be started: it is not there, or is no program that runs.
    GitNotFound,
    /// A command that talks to a remote failed; `Run.cause` says why
    /// (docs/adr/index.md#0165).
    RemoteFailed,
    /// A command of Git LFS can't run: the search path the commands run with holds no `git-lfs`
    /// (`Git.searched`); `Run.cause` says what needed it.
    LfsNotFound,
    /// The command was told to stop.
    Canceled,
    /// It printed more than the limit allows.
    OutputTooLong,
} || Allocator.Error || std.process.RunError;

/// The config a command of git's config reads or writes: the repository's own, or the person's
/// global one.
pub const ConfigScope = enum {
    local,
    global,

    /// The option of `git config` that names it.
    pub fn option(scope: ConfigScope) []const u8 {
        return switch (scope) {
            .local => "--local",
            .global => "--global",
        };
    }
};

/// The refs of local branches, `refs/heads/`, or of tags, `refs/tags/`.
pub const RefKind = enum { heads, tags };

/// How far a command that reports its progress has come.
pub const Progress = struct {
    /// What git is doing, such as `Receiving objects`.
    phase: []const u8,
    percent: f64,
};

/// The git commands of one piece of work: they run one after the other in
/// `cwd`, and what they print is allocated in `arena`.
pub const Run = struct {
    git: *const Git,
    io: Io,
    arena: Allocator,
    /// The folder the commands run in.
    cwd: []const u8,
    /// The environment of the commands, if it is not git's own: that of the
    /// repository they run in (`Git.confinedTo`), which outlives them.
    env: ?*const Environ.Map = null,
    /// Why the last command that failed did: what it printed for the user.
    cause: []const u8 = "",
    /// The last failure is of a command git ran and that exited as failed, not one of GitDesk's own.
    git_failed: bool = false,
    /// Asked between reads; a command stops when it says so.
    stop: ?Stop = null,
    /// Told of the progress git reports on stderr, for a command run with `--progress`.
    progress: ?Report = null,

    pub const Stop = struct {
        ctx: *anyopaque,
        ask: *const fn (ctx: *anyopaque) bool,
    };

    pub const Report = struct {
        ctx: *anyopaque,
        tell: *const fn (ctx: *anyopaque, progress: Progress) void,
    };

    /// How much a command may print before it fails as `OutputTooLong`.
    pub const default_limit = 256 * 1024 * 1024;

    /// The same commands in another folder, with git's own environment.
    pub fn in(r: *const Run, cwd: []const u8) Run {
        var other = r.*;
        other.cwd = cwd;
        other.cause = "";
        other.git_failed = false;
        other.env = null;
        return other;
    }

    /// The same commands in the repository whose working tree is `cwd`,
    /// with `env`, the environment of that repository (`Git.confinedTo`).
    pub fn confined(r: *const Run, cwd: []const u8, env: *const Environ.Map) Run {
        var other = r.in(cwd);
        other.env = env;
        return other;
    }

    /// Runs `git <args>` and returns what it printed, whatever its exit code.
    pub fn exec(r: *Run, args: []const []const u8) Error!Output {
        return r.execLimited(args, default_limit);
    }

    /// Like `exec`, and fails as `OutputTooLong` once stdout holds more than `limit` bytes.
    pub fn execLimited(r: *Run, args: []const []const u8, limit: usize) Error!Output {
        return r.execUpTo(args, limit, .fail);
    }

    /// The first `limit` bytes `git <args>` prints, or all it prints where that is less: git is
    /// ended once it printed them. Fails as `out` does where git ends with an exit code other
    /// than 0 before.
    pub fn head(r: *Run, args: []const []const u8, limit: usize) Error![]const u8 {
        const output = try r.execUpTo(args, limit, .cut);
        if (output.code != 0) return r.failed(args, output);
        return output.stdout;
    }

    /// What a command does that prints more than its limit.
    const Over = enum {
        /// It fails as `OutputTooLong`.
        fail,
        /// It is ended, and what it printed up to the limit is taken, as though it exited with 0.
        cut,
    };

    fn execUpTo(r: *Run, args: []const []const u8, limit: usize, over: Over) Error!Output {
        const argv = try r.arena.alloc([]const u8, args.len + 1);
        argv[0] = r.git.program;
        @memcpy(argv[1..], args);

        var child = std.process.spawn(r.io, .{
            // `argv[0]` is the file to start, and no path is searched.
            .exe = .{ .path = Io.Dir.cwd() },
            .argv = argv,
            .cwd = .{ .path = r.cwd },
            .environ_map = r.env orelse &r.git.env,
            .stdin = .ignore,
            .stdout = .pipe,
            .stderr = .pipe,
            .create_no_window = true,
            // A group of its own, which a kill ends whole: git and what it waits for, a hook or
            // the program that serves a fetch.
            .pgid = if (builtin.os.tag == .windows) null else 0,
        }) catch |e| switch (e) {
            error.Canceled => return error.Canceled,
            error.OutOfMemory => return error.OutOfMemory,
            // What is not there is looked for: git, then the folder it runs in.
            else => {
                if (!runs(r.io, r.git.program)) return r.notFound();
                Io.Dir.cwd().access(r.io, r.cwd, .{}) catch
                    return r.fail("git could not be started in {s}: it doesn't exist", .{r.cwd});
                const why = disk.why(e, .start) orelse return e;
                return r.fail("git could not be started in {s}, as {s}", .{ r.cwd, why });
            },
        };
        defer killGroup(r.io, &child);

        // Short waits, so that a command that is told to stop does so soon, and so that git's exit
        // is seen while a process it left running, a hook's `watcher &`, holds its pipes open.
        const poll: Io.Timeout = .{ .duration = .{ .raw = .fromMilliseconds(50), .clock = .awake } };
        // Once git exited, what it printed is in its pipes, and is taken without waiting.
        const drain: Io.Timeout = .{ .duration = .{ .raw = .fromMilliseconds(0), .clock = .awake } };
        var exit: ?Exit = null;
        const printed: [2][]u8 = read: {
            var buffer: Io.File.MultiReader.Buffer(2) = undefined;
            var reader: Io.File.MultiReader = undefined;
            reader.init(r.arena, r.io, buffer.toStreams(), &.{ child.stdout.?, child.stderr.? });
            // Before the pipes are closed: the reads of the batch are ended first.
            defer reader.deinit();
            const stdout = reader.reader(0);
            const stderr = reader.reader(1);

            var reported: usize = 0;
            while (true) {
                if (r.stop) |stop| if (stop.ask(stop.ctx)) return error.Canceled;
                // Asked before the read, so that the read after git exited takes the rest it printed.
                if (exit == null) exit = exited(&child);
                reader.fill(256, if (exit == null) poll else drain) catch |e| switch (e) {
                    error.EndOfStream => break,
                    error.Timeout => if (exit == null) continue else break,
                    else => |other| return other,
                };
                if (stdout.buffered().len > limit) switch (over) {
                    .fail => return error.OutputTooLong,
                    .cut => return .{ .stdout = (try reader.toOwnedSlice(0))[0..limit], .stderr = "", .code = 0 },
                };
                if (r.progress) |report| reported = tellProgress(report, stderr.buffered(), reported);
            }
            if (r.progress) |report| _ = tellProgress(report, stderr.buffered(), reported);
            try reader.checkAnyError();
            break :read .{ try reader.toOwnedSlice(0), try reader.toOwnedSlice(1) };
        };
        const term: std.process.Child.Term = if (builtin.os.tag != .windows and exit != null)
            std.Io.Threaded.statusToTerm(exit.?)
        else
            try child.wait(r.io);
        return .{
            .stdout = printed[0],
            .stderr = printed[1],
            .code = switch (term) {
                .exited => |code| code,
                else => 255,
            },
        };
    }

    /// That a child exited: on POSIX the status `waitpid` took of it.
    const Exit = if (builtin.os.tag == .windows) void else u32;

    /// Whether `child` exited, asked without waiting. On POSIX the child is waited for then, and
    /// `child.id` is null, while its pipes are left open for the reads, which `killGroup` closes.
    fn exited(child: *std.process.Child) ?Exit {
        if (builtin.os.tag == .windows) {
            const now: std.os.windows.LARGE_INTEGER = 0;
            const waited = std.os.windows.ntdll.NtWaitForSingleObject(child.id.?, .FALSE, &now);
            return if (waited == std.os.windows.NTSTATUS.WAIT_0) {} else null;
        }
        var status: c_int = 0;
        if (std.c.waitpid(child.id.?, &status, @intCast(std.c.W.NOHANG)) != child.id.?) return null;
        child.id = null;
        return @bitCast(status);
    }

    /// Ends `child` where it has not been waited for, and its group with it, with `SIGTERM`, as
    /// `Child.kill` ends the child alone: a hook git waits for ends with git. A child that was
    /// waited for leaves its group as it is, so that what git started to outlive it lives on, and
    /// has the pipes `exited` left open closed.
    fn killGroup(io: Io, child: *std.process.Child) void {
        const pid = child.id orelse {
            if (child.stdout) |pipe| pipe.close(io);
            if (child.stderr) |pipe| pipe.close(io);
            child.stdout = null;
            child.stderr = null;
            return;
        };
        if (builtin.os.tag != .windows) std.posix.kill(-pid, .TERM) catch {};
        child.kill(io);
    }

    /// Runs `git <args>` and returns its stdout. An exit code other than 0
    /// fails as `GitFailed`, with what git said in `cause`.
    pub fn out(r: *Run, args: []const []const u8) Error![]const u8 {
        const output = try r.exec(args);
        if (output.code != 0) return r.failed(args, output);
        return output.stdout;
    }

    /// The bytes the arguments of one command of `overPaths` take, their ends counted: so few that
    /// the command line keeps within what each system takes, Windows' 32767 characters the least.
    pub const command_line_bytes = 16 * 1024;

    /// Runs `git <args> <paths>` for a command that reads no file of paths: as many times as name
    /// every path of `paths` with a command line of `command_line_bytes` at most, or of one path
    /// where that alone is longer. Returns what they print, one after the other; none runs where
    /// `paths` is empty. Each runs, also after one that exits with a code above `highest_success`:
    /// then all fail, once the last ran, as `out` does of the first such. A cancel, and a git that
    /// can't be started, end them at once.
    pub fn overPaths(
        r: *Run,
        args: []const []const u8,
        paths: []const []const u8,
        highest_success: u8,
    ) Error![]const u8 {
        var room: usize = command_line_bytes -| (r.git.program.len + 1);
        for (args) |arg| room -|= arg.len + 1;
        var printed: std.ArrayList(u8) = .empty;
        // Of the first that failed, whose cause the later ones, which set none, leave.
        var failure: ?Error = null;
        var rest = paths;
        while (rest.len != 0) {
            const count = pathsWithin(room, rest);
            const command = try std.mem.concat(r.arena, []const u8, &.{ args, rest[0..count] });
            const output = try r.exec(command);
            if (output.code > highest_success and failure == null) failure = r.failed(command, output);
            try printed.appendSlice(r.arena, output.stdout);
            rest = rest[count..];
        }
        if (failure) |e| return e;
        return printed.items;
    }

    /// How many paths at the start of `paths` take `room` bytes at most with their ends: one at
    /// least, where `paths` has one.
    fn pathsWithin(room: usize, paths: []const []const u8) usize {
        var taken: usize = 0;
        for (paths, 0..) |path, count| {
            taken += path.len + 1;
            if (taken > room) return @max(count, 1);
        }
        return paths.len;
    }

    /// Like `out`, without the line end git adds.
    pub fn line(r: *Run, args: []const []const u8) Error![]const u8 {
        return std.mem.trimEnd(u8, try r.out(args), "\r\n");
    }

    /// Like `out`, for a command that talks to a remote: one that fails is `RemoteFailed`
    /// (docs/adr/index.md#0165).
    pub fn talk(r: *Run, args: []const []const u8) Error![]const u8 {
        return r.out(args) catch |e| return if (e == error.GitFailed) error.RemoteFailed else e;
    }

    /// Whether `git <args>` exits with 0. For commands that answer with their exit code.
    pub fn succeeds(r: *Run, args: []const []const u8) Error!bool {
        return (try r.exec(args)).code == 0;
    }

    /// Fails as `GitFailed` because of `output`. The cause of a command run with `--progress` leaves
    /// out the lines of progress it printed (`withoutProgress`).
    pub fn failed(r: *Run, args: []const []const u8, output: Output) Error {
        const progress = for (args) |arg| {
            if (std.mem.eql(u8, arg, "--progress")) break true;
        } else false;
        const stderr = if (progress) try withoutProgress(r.arena, output.stderr) else output.stderr;
        const said = std.mem.trim(u8, if (stderr.len != 0) stderr else output.stdout, " \t\r\n");
        r.cause = if (said.len != 0)
            said
        else
            r.arena.print("git {s} failed with exit code {d}", .{
                if (args.len != 0) args[0] else "", output.code,
            }) catch return error.OutOfMemory;
        r.git_failed = true;
        return error.GitFailed;
    }

    /// Why the last command failed, `cause` and `git_failed`, kept while others run (`Kept.restore`).
    pub const Kept = struct {
        cause: []const u8,
        git_failed: bool,

        /// `r` says again why the command kept failed.
        pub fn restore(failure: Kept, r: *Run) void {
            r.cause = failure.cause;
            r.git_failed = failure.git_failed;
        }
    };

    /// Why the last command failed, kept (`Kept`).
    pub fn kept(r: *const Run) Kept {
        return .{ .cause = r.cause, .git_failed = r.git_failed };
    }

    /// Runs `git <args>` to clean up after a failure, whatever it does: a failure of it is ignored,
    /// and `cause` and `git_failed` still say why the first failed.
    pub fn cleanUp(r: *Run, args: []const []const u8) void {
        const failure = r.kept();
        _ = r.exec(args) catch {};
        failure.restore(r);
    }

    /// Fails as `RemoteFailed` because of `output` of a command that talks to a remote.
    pub fn failedTalking(r: *Run, args: []const []const u8, output: Output) Error {
        const failure = r.failed(args, output);
        return if (failure == error.GitFailed) error.RemoteFailed else failure;
    }

    /// A copy of `r` for commands that run beside other commands of the same work (`Io.async`).
    /// Only `arena`, which is thread-safe, is shared; progress is not reported.
    pub fn beside(r: Run) Run {
        var own = r;
        own.progress = null;
        return own;
    }

    /// Runs a command of git's config and returns its stdout; null where no key matches, which git
    /// says with exit code 1. It fits any command that says so that what it was asked for is not
    /// there, as `rev-parse --verify --quiet` of a ref.
    pub fn config(r: *Run, args: []const []const u8) Error!?[]const u8 {
        const output = try r.exec(args);
        return switch (output.code) {
            0 => output.stdout,
            1 => null,
            else => r.failed(args, output),
        };
    }

    /// Like `config`, for a command that prints one value: the value without the line end git adds.
    pub fn configLine(r: *Run, args: []const []const u8) Error!?[]const u8 {
        return std.mem.trimEnd(u8, try r.config(args) orelse return null, "\r\n");
    }

    /// The repository's own value of `key`, as git reads it: the last of `.git/config`, the files
    /// it includes and the worktree's config; null where none of them sets it, or sets it empty.
    pub fn ownConfig(r: *Run, key: []const u8) Error!?[]const u8 {
        const args = ownConfigArgs(key);
        return ownValue(try r.config(&args) orelse return null);
    }

    /// Unsets every value of `key` in the config of `scope`; one that is not set is no failure,
    /// which git says with exit code 5.
    pub fn unsetConfig(r: *Run, scope: ConfigScope, key: []const u8) Error!void {
        const args = [_][]const u8{ "config", scope.option(), "--unset-all", key };
        const output = try r.exec(&args);
        if (output.code != 0 and output.code != 5) return r.failed(&args, output);
    }

    /// Like `out`, as its lines that are not empty, without their ends.
    pub fn lines(r: *Run, args: []const []const u8) Error![]const []const u8 {
        var found: std.ArrayList([]const u8) = .empty;
        var each = std.mem.tokenizeAny(u8, try r.out(args), "\r\n");
        while (each.next()) |one| try found.append(r.arena, one);
        return found.items;
    }

    /// The sha of the commit `rev` names; null where it names none, as HEAD of a branch without a
    /// commit, or where git can't read it, as a reflog's entry past its end, which fails with exit
    /// code 128 and not 1. `rev` is given after `--end-of-options`, so it is never read as an option.
    pub fn commitOf(r: *Run, rev: []const u8) Error!?[]const u8 {
        const commit = try r.arena.print("{s}^{{commit}}", .{rev});
        const output = try r.exec(&.{ "rev-parse", "--verify", "--quiet", "--end-of-options", commit });
        if (output.code != 0) return null;
        return std.mem.trimEnd(u8, output.stdout, "\r\n");
    }

    /// The full ref HEAD names, as `refs/heads/main`, the one of a branch without a commit too; null
    /// while HEAD is detached.
    pub fn headRef(r: *Run) Error!?[]const u8 {
        return r.configLine(&.{ "symbolic-ref", "--quiet", "HEAD" });
    }

    /// The branch HEAD is on, the one without a commit too; null while HEAD is detached.
    pub fn currentBranch(r: *Run) Error!?[]const u8 {
        const ref = try r.headRef() orelse return null;
        const heads = "refs/heads/";
        return if (std.mem.startsWith(u8, ref, heads)) ref[heads.len..] else ref;
    }

    /// Checks out the local branch `branch` where another is checked out, or HEAD is detached.
    pub fn switchUnlessCurrent(r: *Run, branch: []const u8) Error!void {
        if (try r.currentBranch()) |current| if (std.mem.eql(u8, current, branch)) return;
        _ = try r.out(&.{ "switch", "--quiet", "--end-of-options", branch });
    }

    /// The name git reads as the ref `refs/<kind>/<name>`, which a merge's message and markers name
    /// as given: the name alone where git reads it as that ref, or else the full ref. git reads a
    /// name as a file of the git folder first, as `ORIG_HEAD`, then as `refs/<name>`, as the stash,
    /// then as a tag and then as a branch, and finds one of both kinds ambiguous.
    pub fn refName(r: *Run, kind: RefKind, name: []const u8) Error![]const u8 {
        const full = try r.arena.print("refs/{t}/{s}", .{ kind, name });
        // A name that looks like an option is read as one, and names no ref.
        if (std.mem.startsWith(u8, name, "-")) return full;
        const read = try r.exec(&.{ "rev-parse", "--verify", "--quiet", "--symbolic-full-name", name });
        const as = std.mem.trimEnd(u8, read.stdout, "\r\n");
        return if (read.code == 0 and std.mem.eql(u8, as, full)) name else full;
    }

    /// Whether the repository has the ref `ref`, a full one, as `refs/heads/main`.
    pub fn hasRef(r: *Run, ref: []const u8) Error!bool {
        return r.succeeds(&.{ "show-ref", "--verify", "--quiet", ref });
    }

    /// `path`, which git names from the folder the commands run in, as an absolute path.
    pub fn absolute(r: *const Run, path: []const u8) Allocator.Error![]const u8 {
        return if (std.fs.path.isAbsolute(path)) path else std.fs.path.join(r.arena, &.{ r.cwd, path });
    }

    /// Fails where the folder the commands run in is not the top of a working tree: where git
    /// finds no repository there, or one above it. For a working tree whose folder
    /// `GIT_CEILING_DIRECTORIES` can't confine git to (`ceilingHolds`).
    pub fn atTop(r: *Run) Error!void {
        const up = try r.line(&.{ "rev-parse", "--show-cdup" });
        if (up.len != 0) return r.fail("{s} holds no repository of its own", .{r.cwd});
    }

    /// The absolute path of the file `name` of the git folder, as `git rev-parse --git-path` names
    /// it: in the folder of a linked worktree, or of the repository.
    pub fn gitPath(r: *Run, name: []const u8) Error![]const u8 {
        return r.absolute(try r.line(&.{ "rev-parse", "--git-path", name }));
    }

    /// Fails as `GitFailed` with a cause of GitDesk's own.
    pub fn fail(r: *Run, comptime fmt: []const u8, args: anytype) Error {
        r.cause = r.arena.print(fmt, args) catch return error.OutOfMemory;
        r.git_failed = false;
        return error.GitFailed;
    }

    /// Fails as `GitNotFound`: the git the settings name can't be started.
    pub fn notFound(r: *Run) Error {
        r.cause = r.arena.print("git was not found at {s}", .{r.git.program}) catch return error.OutOfMemory;
        r.git_failed = false;
        return error.GitNotFound;
    }

    /// The newest commit all of `commits` descend from, by its full sha, as
    /// `git merge-base --octopus` finds it; null where they have none in common, which git says with
    /// exit code 1.
    pub fn mergeBase(r: *Run, commits: []const []const u8) Error!?[]const u8 {
        const named: []const []const u8 = &.{ "merge-base", "--octopus", "--end-of-options" };
        return r.configLine(try std.mem.concat(r.arena, []const u8, &.{ named, commits }));
    }
};

/// What commands run beside others on a copy of a run (`Run.beside`) brought: `T`, or the error and
/// why.
pub fn Beside(comptime T: type) type {
    return struct {
        result: Error!T,
        failure: Run.Kept,

        /// What `own`, the copy of the run, brought with `result`.
        pub fn of(result: Error!T, own: *const Run) @This() {
            return .{ .result = result, .failure = own.kept() };
        }

        /// The result, or the error, whose cause is then the cause of `r`.
        pub fn take(brought: @This(), r: *Run) Error!T {
            return brought.result catch |e| {
                brought.failure.restore(r);
                return e;
            };
        }
    };
}

/// `f`, a function of a run and more, as it runs beside other commands of the same work
/// (`Io.async`): on a copy of the run it is handed, with the rest of its arguments as a tuple, and
/// with what that copy brought. `f` returns an `Error` union.
pub fn besideOf(comptime f: anytype) fn (Run, RestOf(f)) Beside(PayloadOf(f)) {
    return struct {
        fn run(r: Run, rest: RestOf(f)) Beside(PayloadOf(f)) {
            var own = r.beside();
            return .of(@call(.auto, f, .{&own} ++ rest), &own);
        }
    }.run;
}

/// The arguments of `f` after its run, as a tuple.
fn RestOf(comptime f: anytype) type {
    const params = @typeInfo(@TypeOf(f)).@"fn".param_types;
    var rest: [params.len - 1]type = undefined;
    for (params[1..], &rest) |param, *of| of.* = param.?;
    return @Tuple(&rest);
}

/// What `f` returns where it succeeds.
fn PayloadOf(comptime f: anytype) type {
    return @typeInfo(@typeInfo(@TypeOf(f)).@"fn".return_type.?).error_union.payload;
}

/// Paths are taken as they are, not as patterns.
pub const literal = "--literal-pathspecs";

/// The files of the git folder GitDesk writes a patch to for `git apply`, and the paths for
/// `git add` (`changes.zig`). The calls of a repository that change it run one at a time, so one
/// name serves them all.
pub const patch_file = "GITDESK_PATCH";
pub const paths_file = "GITDESK_PATHS";

/// The files of the git folder that a patch of the changes is made with (`patch_files.create`),
/// apart from those of a commit, so a commit made meanwhile uses its own: the index of the patch,
/// the paths it adds and the lines it takes.
pub const patch_index_file = "GITDESK_PATCH_INDEX";
pub const patch_paths_file = "GITDESK_PATCH_PATHS";
pub const patch_lines_file = "GITDESK_PATCH_LINES";

/// The file of the git folder that holds the steps of a rewrite for git's sequence editor
/// (`rewrite.zig`).
pub const steps_file = "GITDESK_REBASE_STEPS";

/// All the files GitDesk writes in the git folder, which the watcher takes for no change
/// (`watcher.noise`).
pub const own_files = [_][]const u8{
    patch_file, paths_file, patch_index_file, patch_paths_file, patch_lines_file, steps_file,
};

/// Reports the last progress line that is complete in `text` after
/// `from`, and returns where the next one starts. git ends a progress line
/// with a carriage return while it counts and with a line end when done.
fn tellProgress(report: Run.Report, text: []const u8, from: usize) usize {
    var start = @min(from, text.len);
    var last: ?Progress = null;
    while (std.mem.findAnyPos(u8, text, start, "\r\n")) |end| {
        if (parseProgress(text[start..end])) |progress| last = progress;
        start = end + 1;
    }
    if (last) |progress| report.tell(report.ctx, progress);
    return start;
}

/// What a progress line of git says: `Receiving objects:  45% (9/20)`, with
/// `remote: ` before it for what the other side counts.
fn parseProgress(text: []const u8) ?Progress {
    var rest = std.mem.trim(u8, text, " \t");
    if (std.mem.startsWith(u8, rest, "remote: ")) rest = rest["remote: ".len..];
    const colon = std.mem.findScalar(u8, rest, ':') orelse return null;
    const percent_sign = std.mem.findScalarPos(u8, rest, colon, '%') orelse return null;
    const number = std.mem.trim(u8, rest[colon + 1 .. percent_sign], " ");
    const percent = std.fmt.parseInt(u8, number, 10) catch return null;
    if (percent > 100 or colon == 0) return null;
    return .{ .phase = rest[0..colon], .percent = @floatFromInt(percent) };
}

/// `text` of git's error output without its progress: what `parseProgress` reads, and the counts
/// git prints of what has no total (`counted`). Of a line, each update git ended with a carriage
/// return is left out, and the line with them where nothing else is left of it.
fn withoutProgress(arena: Allocator, text: []const u8) Allocator.Error![]const u8 {
    var kept: std.ArrayList(u8) = .empty;
    var lines = std.mem.splitScalar(u8, text, '\n');
    var first = true;
    while (lines.next()) |whole| {
        var pieces = std.mem.splitScalar(u8, whole, '\r');
        var said: std.ArrayList(u8) = .empty;
        var told = false;
        while (pieces.next()) |piece| {
            if (parseProgress(piece) != null or counted(piece)) {
                told = true;
            } else if (std.mem.trim(u8, piece, " \t").len != 0) {
                if (said.items.len != 0) try said.append(arena, ' ');
                try said.appendSlice(arena, piece);
            }
        }
        if (told and said.items.len == 0) continue;
        if (!first) try kept.append(arena, '\n');
        first = false;
        try kept.appendSlice(arena, if (told) said.items else whole);
    }
    return kept.items;
}

/// Whether `text` is a line of progress of what has no total: `Enumerating objects: 5, done.`,
/// a phase and a count, with `remote: ` before it for what the other side counts.
fn counted(text: []const u8) bool {
    var rest = std.mem.trim(u8, text, " \t");
    if (std.mem.startsWith(u8, rest, "remote: ")) rest = rest["remote: ".len..];
    const colon = std.mem.findScalar(u8, rest, ':') orelse return false;
    if (colon == 0) return false;
    const count = std.mem.trimStart(u8, rest[colon + 1 ..], " ");
    const digits = for (count, 0..) |c, i| {
        if (!std.ascii.isDigit(c)) break i;
    } else count.len;
    return digits != 0 and (digits == count.len or std.mem.startsWith(u8, count[digits..], ", "));
}

/// The version `git --version` prints: `git version ` and its numbers, the first word after it.
/// The first three numbers are read, and what follows them is left out, as the build of Apple's
/// git in `2.54.0 (Apple Git-157)` and that of Git for Windows in `2.56.1.windows.1`. A version of
/// two numbers, `2.36`, has a patch of 0, and so has one whose third part is no number. Null for a
/// text that names no version of at least two numbers
/// (docs/adr/index.md#0162).
pub fn parseVersion(text: []const u8) ?Version {
    const prefix = "git version ";
    const said = std.mem.trim(u8, text, " \t\r\n");
    if (!std.mem.startsWith(u8, said, prefix)) return null;
    const rest = said[prefix.len..];
    const word = rest[0 .. std.mem.findAny(u8, rest, " \t") orelse rest.len];
    var parts = std.mem.splitScalar(u8, word, '.');
    const major = decimal(parts.next() orelse return null) orelse return null;
    const minor = decimal(parts.next() orelse return null) orelse return null;
    const patch = if (parts.next()) |part| decimal(part) orelse 0 else 0;
    return .{ .major = major, .minor = minor, .patch = patch };
}

/// `text` as a number of decimal digits alone; null for anything else.
fn decimal(text: []const u8) ?u32 {
    if (text.len == 0) return null;
    for (text) |c| if (!std.ascii.isDigit(c)) return null;
    return std.fmt.parseInt(u32, text, 10) catch null;
}

test "a command over paths takes those its room holds, and one that alone is longer" {
    const expectEqual = std.testing.expectEqual;
    const paths: []const []const u8 = &.{ "ab", "cd", "efgh", "i" };
    try expectEqual(4, Run.pathsWithin(100, paths));
    try expectEqual(4, Run.pathsWithin(13, paths));
    try expectEqual(3, Run.pathsWithin(12, paths));
    try expectEqual(2, Run.pathsWithin(6, paths));
    try expectEqual(1, Run.pathsWithin(5, paths));
    try expectEqual(1, Run.pathsWithin(0, paths));
    try expectEqual(1, Run.pathsWithin(3, paths[2..]));
    try expectEqual(0, Run.pathsWithin(10, &.{}));
}

test "the version of git is its first three numbers, whatever follows them" {
    const expectEqual = std.testing.expectEqual;
    const v = struct {
        fn of(major: u32, minor: u32, patch: u32) ?Version {
            return .{ .major = major, .minor = minor, .patch = patch };
        }
    }.of;
    try expectEqual(v(2, 54, 0), parseVersion("git version 2.54.0\n"));
    try expectEqual(v(2, 54, 0), parseVersion("git version 2.54.0 (Apple Git-157)\n"));
    try expectEqual(v(2, 56, 1), parseVersion("git version 2.56.1.windows.1\r\n"));
    try expectEqual(v(2, 36, 0), parseVersion("git version 2.36"));
    try expectEqual(v(2, 45, 0), parseVersion("git version 2.45.rc1"));
    try expectEqual(null, parseVersion("git version 2"));
    try expectEqual(null, parseVersion("git version two.36.0"));
    try expectEqual(null, parseVersion("git version 2.+36.0"));
    try expectEqual(null, parseVersion("git version 99999999999.0.0"));
    try expectEqual(null, parseVersion("hub version 2.14.2"));
    try expectEqual(null, parseVersion(""));
}

test "a progress line of git has a phase and a percentage" {
    const expectEqual = std.testing.expectEqual;
    const expectEqualStrings = std.testing.expectEqualStrings;
    const receiving = parseProgress("Receiving objects:  45% (9/20), 1.2 MiB | 3 MiB/s").?;
    try expectEqualStrings("Receiving objects", receiving.phase);
    try expectEqual(45, receiving.percent);
    const remote = parseProgress("remote: Compressing objects: 100% (3/3), done.").?;
    try expectEqualStrings("Compressing objects", remote.phase);
    try expectEqual(100, remote.percent);
    try expectEqual(null, parseProgress("From /tmp/origin"));
    try expectEqual(null, parseProgress("remote: Enumerating objects: 5, done."));
    try expectEqual(null, parseProgress(""));
}

test "the cause of a command that tells progress is git's words without the lines of progress" {
    const expectEqualStrings = std.testing.expectEqualStrings;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var r: Run = .{ .git = undefined, .io = undefined, .arena = arena.allocator(), .cwd = "" };

    // A push a hook of the remote declines: git's counts, the hook's words after `remote: `, then
    // git's error.
    const pushed =
        "Enumerating objects: 4, done.\n" ++
        "Counting objects:  25% (1/4)\rCounting objects: 100% (4/4)\rCounting objects: 100% (4/4), done.\n" ++
        "Delta compression using up to 10 threads\n" ++
        "Compressing objects: 100% (2/2), done.\n" ++
        "Writing objects:  33% (1/3)\rWriting objects: 100% (3/3), 260 bytes | 260.00 KiB/s, done.\n" ++
        "Total 3 (delta 0), reused 0 (delta 0), pack-reused 0 (from 0)\n" ++
        "remote: no pushes here        \n" ++
        "error: failed to push some refs to '/tmp/origin.git'\n";
    const push: []const []const u8 = &.{ "push", "--porcelain", "--progress", "--", "origin", "main" };
    try std.testing.expectEqual(error.GitFailed, r.failed(push, .{ .stdout = "", .stderr = pushed, .code = 1 }));
    try expectEqualStrings(
        "Delta compression using up to 10 threads\n" ++
            "Total 3 (delta 0), reused 0 (delta 0), pack-reused 0 (from 0)\n" ++
            "remote: no pushes here        \n" ++
            "error: failed to push some refs to '/tmp/origin.git'",
        r.cause,
    );

    // A fetch whose ref git can't update: the other side's counts after `remote: `, then git's.
    const fetched =
        "remote: Enumerating objects: 5, done.        \n" ++
        "remote: Counting objects:  20% (1/5)        \rremote: Counting objects: 100% (5/5)        \r" ++
        "remote: Counting objects: 100% (5/5), done.        \n" ++
        "remote: Compressing objects: 100% (2/2), done.        \n" ++
        "remote: Total 3 (delta 0), reused 0 (delta 0), pack-reused 0 (from 0)        \n" ++
        "Unpacking objects:  33% (1/3)\rUnpacking objects: 100% (3/3)\r" ++
        "Unpacking objects: 100% (3/3), 250 bytes | 250.00 KiB/s, done.\n" ++
        "error: cannot lock ref 'refs/remotes/origin/x': unable to resolve reference\n" ++
        "From /tmp/origin\n" ++
        " ! [new branch]      x          -> origin/x  (unable to update local ref)\n";
    const fetch: []const []const u8 = &.{ "fetch", "--progress", "--prune", "--", "origin" };
    try std.testing.expectEqual(error.GitFailed, r.failed(fetch, .{ .stdout = "", .stderr = fetched, .code = 1 }));
    try expectEqualStrings(
        "remote: Total 3 (delta 0), reused 0 (delta 0), pack-reused 0 (from 0)        \n" ++
            "error: cannot lock ref 'refs/remotes/origin/x': unable to resolve reference\n" ++
            "From /tmp/origin\n" ++
            " ! [new branch]      x          -> origin/x  (unable to update local ref)",
        r.cause,
    );

    // An update of progress the error follows on its line leaves the error.
    try std.testing.expectEqual(error.GitFailed, r.failed(fetch, .{
        .stdout = "",
        .stderr = "Receiving objects:  10% (1/10)\rfatal: early EOF\n",
        .code = 128,
    }));
    try expectEqualStrings("fatal: early EOF", r.cause);

    // A stderr of progress alone leaves what git printed on stdout.
    const porcelain = "To /tmp/origin.git\n!\trefs/heads/main:refs/heads/main\t[rejected] (fetch first)\nDone";
    try std.testing.expectEqual(error.GitFailed, r.failed(push, .{
        .stdout = porcelain ++ "\n",
        .stderr = "Enumerating objects: 3, done.\nWriting objects: 100% (3/3), done.\n",
        .code = 1,
    }));
    try expectEqualStrings(porcelain, r.cause);

    // A command without `--progress` keeps the whole of what git said.
    const merged = "Updating files: 100% (2/2), done.\nerror: your local changes would be overwritten";
    try std.testing.expectEqual(error.GitFailed, r.failed(&.{"merge"}, .{
        .stdout = "",
        .stderr = merged ++ "\n",
        .code = 1,
    }));
    try expectEqualStrings(merged, r.cause);
}

test "git gets the variables the settings name, and those GitDesk sets, and nothing else" {
    const gpa = std.testing.allocator;
    const windows = builtin.os.tag == .windows;
    var git: Git = try .init(gpa, if (windows) "C:\\Git\\cmd\\git.exe" else "/usr/bin/git", .{
        .searchPath = "/bin",
        .home = "/home/ada",
        .tempDir = "/tmp",
        .sshCommand = "ssh -o IdentitiesOnly=yes",
        .noSystemConfig = "1",
        .appData = "C:\\Users\\ada\\AppData\\Roaming",
    });
    defer git.deinit();
    const expected: []const [2][]const u8 = if (windows) &.{
        .{ "PATH", "/bin" },                                 .{ "HOME", "/home/ada" },
        .{ "TEMP", "/tmp" },                                 .{ "TMP", "/tmp" },
        .{ "GIT_CONFIG_NOSYSTEM", "1" },                     .{ "APPDATA", "C:\\Users\\ada\\AppData\\Roaming" },
        .{ "GIT_SSH_COMMAND", "ssh -o IdentitiesOnly=yes" },
    } else &.{
        // A field of Windows only is ignored here.
        .{ "PATH", "/bin" },                                 .{ "HOME", "/home/ada" },
        .{ "TMPDIR", "/tmp" },                               .{ "GIT_CONFIG_NOSYSTEM", "1" },
        .{ "GIT_SSH_COMMAND", "ssh -o IdentitiesOnly=yes" },
    };
    try std.testing.expectEqual(expected.len + Git.fixed.len, git.env.count());
    for (expected) |pair| try std.testing.expectEqualStrings(pair[1], git.env.get(pair[0]).?);
    for (Git.fixed) |pair| try std.testing.expectEqualStrings(pair[1], git.env.get(pair[0]).?);
    // A field that is null leaves its variable out.
    try std.testing.expectEqual(null, git.env.get("SSH_AUTH_SOCK"));
    try std.testing.expectEqual(null, git.env.get("GIT_SSH"));
    try std.testing.expectEqual(null, git.env.get(if (windows) "USERNAME" else "USER"));

    var confined = try git.confinedTo(gpa, if (windows) "C:\\r\\one" else "/r/one");
    defer confined.deinit();
    try std.testing.expectEqual(git.env.count() + 1, confined.count());
    try std.testing.expectEqualStrings(if (windows) "C:\\r" else "/r", confined.get("GIT_CEILING_DIRECTORIES").?);
}
