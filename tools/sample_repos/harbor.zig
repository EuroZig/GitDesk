//! harbor: a C library of tide tables, with two submodules, one at another commit than the
//! one recorded and one at a newer one to record, the output of a build to ignore, a fix ready
//! on a branch of its own to pick onto a release branch beside unfinished work, and no identity
//! of its own. The submodules' servers
//! are the bare repositories `server/tide-data.git` and `server/unity.git` beside it.

const std = @import("std");
const main = @import("main.zig");
const Repo = main.Repo;
const Person = main.Person;

pub const sample: main.Sample = .{
    .name = "harbor",
    .tasks = @embedFile("tasks/harbor.md"),
    .build = build,
    .checks = .{
        .{ .label = "the folder build is ignored by a committed rule", .holds = buildIgnored },
        .{ .label = "the repository's own identity is Sam Okafor at the harbour office", .holds = identitySet },
        .{ .label = "data is at the commit the project records, the 2027 tables", .holds = dataRestored },
        .{ .label = "release/2.4 has the fix picked in a second worktree, main's work intact", .holds = releaseFixed },
        .{ .label = "the project records the test framework 2.6, in a commit of its own", .holds = unityRecorded },
    },
};

const tide_server = "server/tide-data.git";
const unity_server = "server/unity.git";
const tables_2027 = "Add the tables for 2027";
const release_subject = "Prepare release 2.4";
const fix_branch = "fix/high-water";
const fix_subject = "Spell high water right";
const identity_name = "Sam Okafor";
const identity_email = "sam.okafor@harbour-office.example";

/// Builds a bare repository at `server` from the commits `commits` makes in a working copy.
fn serve(r: *Repo, server: []const u8, work: []const u8, commits: *const fn (w: *Repo) anyerror!void) !void {
    try r.deleteUnder(server);
    _ = try r.git(&.{ "init", "--quiet", try r.under(work) });
    var w = try r.other(work);
    w.clock = r.clock;
    try commits(&w);
    r.clock = w.clock;
    _ = try r.git(&.{ "clone", "--quiet", "--bare", try r.under(work), try r.under(server) });
}

fn tideCommits(w: *Repo) !void {
    try w.commitFiles(Person.tomas, 0, "Add the tables for 2026", &.{
        .{ .path = "README.md", .data = data_readme },
        .{ .path = "ports/kiel.csv", .data = kiel_2026 },
    });
    try w.commitFiles(Person.tomas, 3 * 24 * 60, tables_2027, &.{
        .{ .path = "ports/kiel.csv", .data = kiel_2027 },
    });
}

fn unityCommits(w: *Repo) !void {
    try w.commitFiles(Person.lukas, 0, "Unity 2.5", &.{
        .{ .path = "src/unity.h", .data = unity_25 },
    });
    _ = try w.git(&.{ "tag", "v2.5" });
    try w.commitFiles(Person.lukas, 24 * 60, "Unity 2.6", &.{
        .{ .path = "src/unity.h", .data = unity_26 },
    });
    _ = try w.git(&.{ "tag", "v2.6" });
}

fn build(r: *Repo) !void {
    try serve(r, unity_server, ".build-home/unity", unityCommits);
    try serve(r, tide_server, ".build-home/tide-data", tideCommits);

    _ = try r.git(&.{ "init", "--quiet" });
    try r.commitFiles(Person.priya, 24 * 60, "Start harbor, a library of tide tables", &.{
        .{ .path = "README.md", .data = readme },
        .{ .path = ".gitignore", .data = "*.swp\n" },
        .{ .path = "Makefile", .data = makefile },
        .{ .path = "src/tide.h", .data = tide_h },
        .{ .path = "src/tide.c", .data = tide_c },
    });
    try r.commitFiles(Person.priya, 4 * 60, "Format the times of high and low water", &.{
        .{ .path = "src/format.c", .data = format_typo },
    });
    _ = try r.git(&.{ "branch", "release/2.4" });

    // The test framework at 2.5, and the tables.
    try r.as(Person.lukas, 24 * 60);
    const allow = "protocol.file.allow=always";
    _ = try r.git(&.{ "-c", allow, "submodule", "--quiet", "add", "../" ++ unity_server, "vendor/unity" });
    var unity = try r.other("harbor/vendor/unity");
    _ = try unity.git(&.{ "checkout", "--quiet", "v2.5" });
    try r.commit(Person.lukas, 0, "Add the test framework");
    try r.as(Person.tomas, 2 * 60);
    _ = try r.git(&.{ "-c", allow, "submodule", "--quiet", "add", "../" ++ tide_server, "data" });
    try r.commit(Person.tomas, 0, "Add the tide tables as a submodule");
    try r.commitFiles(Person.priya, 24 * 60, "Read the tables of a port", &.{
        .{ .path = "src/tide.c", .data = tide_c_tables },
    });

    // The release branch, prepared.
    _ = try r.git(&.{ "switch", "--quiet", "release/2.4" });
    try r.commitFiles(Person.priya, 3 * 60, release_subject, &.{
        .{ .path = "README.md", .data = readme_release },
    });

    // The fix of the release, ready on a branch of its own from where the release branched.
    _ = try r.git(&.{ "switch", "--quiet", "--create", fix_branch, "release/2.4~1" });
    try r.commitFiles(Person.tomas, 2 * 60, fix_subject, &.{
        .{ .path = "src/format.c", .data = format_fixed },
    });
    _ = try r.git(&.{ "switch", "--quiet", "main" });

    // What waits on main: the tables at 2026 from a test, the framework at 2.6 to try, work on
    // the reading of the tables, and the output of a build.
    var data = try r.other("harbor/data");
    _ = try data.git(&.{ "checkout", "--quiet", "HEAD~1" });
    _ = try unity.git(&.{ "checkout", "--quiet", "v2.6" });
    try r.write("src/tide.c", tide_c_wip);
    try r.write("build/tide.o", "\x7fELF object of tide.c\n");
    try r.write("build/libtide.a", "!<arch>\nlibtide\n");
}

fn buildIgnored(r: *Repo) !bool {
    const committed = try r.fileAt("HEAD", ".gitignore") orelse return false;
    const here = try r.read(".gitignore") orelse return false;
    if (!std.mem.eql(u8, committed, here)) return false;
    if (try r.tryGit(&.{ "ls-files", "build" })) |tracked| if (tracked.len != 0) return false;
    return try r.tryGit(&.{ "check-ignore", "--quiet", "build/tide.o" }) != null and
        try r.tryGit(&.{ "check-ignore", "--quiet", "build/libtide.a" }) != null;
}

fn identitySet(r: *Repo) !bool {
    const name = try r.tryGit(&.{ "config", "--local", "user.name" }) orelse return false;
    const email = try r.tryGit(&.{ "config", "--local", "user.email" }) orelse return false;
    return std.mem.eql(u8, name, identity_name) and std.mem.eql(u8, email, identity_email);
}

fn dataRestored(r: *Repo) !bool {
    var server = try r.other(tide_server);
    const tables = try server.findCommit("refs/heads/main", tables_2027) orelse return false;
    const recorded = try r.tryGit(&.{ "rev-parse", "HEAD:data" }) orelse return false;
    if (!std.mem.eql(u8, recorded, tables)) return false;
    const status = try r.git(&.{ "submodule", "status", "data" });
    return std.mem.startsWith(u8, status, " ");
}

fn releaseFixed(r: *Repo) !bool {
    const branch = "refs/heads/release/2.4";
    if (!std.mem.eql(u8, try r.subject(branch ++ "~1"), release_subject)) return false;
    if (!std.mem.eql(u8, try r.subject(branch), fix_subject)) return false;
    if (!try r.changedOnly(branch, &.{"src/format.c"})) return false;
    const format = try r.fileAt(branch, "src/format.c") orelse return false;
    if (!std.mem.eql(u8, format, format_fixed)) return false;
    // In a worktree of its own, the work on main where it was.
    const worktrees = try r.git(&.{ "worktree", "list", "--porcelain" });
    if (!main.contains(worktrees, "branch " ++ branch)) return false;
    const head = try r.tryGit(&.{ "symbolic-ref", "HEAD" }) orelse return false;
    if (!std.mem.eql(u8, head, "refs/heads/main")) return false;
    const tide = try r.read("src/tide.c") orelse return false;
    return std.mem.eql(u8, tide, tide_c_wip);
}

fn unityRecorded(r: *Repo) !bool {
    var server = try r.other(unity_server);
    const wanted = try server.commitOf("refs/tags/v2.6") orelse return false;
    const recorded = try r.tryGit(&.{ "rev-parse", "HEAD:vendor/unity" }) orelse return false;
    if (!std.mem.eql(u8, recorded, wanted)) return false;
    const commit = try r.git(&.{ "log", "-1", "--format=%H", "HEAD", "--", "vendor/unity" });
    return r.changedOnly(commit, &.{"vendor/unity"});
}

const readme =
    \\# harbor
    \\
    \\A small C library that reads the tide tables of a port and says when the water is high
    \\and low. The tables are a repository of their own, in `data`, and the tests use Unity, in
    \\`vendor/unity`.
    \\
    \\    make
    \\    make test
    \\
    \\builds the library into `build/` and runs the tests.
    \\
;

const readme_release =
    \\# harbor
    \\
    \\A small C library that reads the tide tables of a port and says when the water is high
    \\and low.
    \\
    \\Version 2.4.
    \\
    \\    make
    \\
    \\builds the library into `build/`.
    \\
;

// A literal here can't hold the tabs a Makefile's recipes start with.
const makefile = "CFLAGS = -std=c11 -Wall -O2\n" ++
    "\n" ++
    "build/libtide.a: build/tide.o build/format.o\n" ++
    "\tar rcs $@ $^\n" ++
    "\n" ++
    "build/%.o: src/%.c src/tide.h\n" ++
    "\tmkdir -p build\n" ++
    "\t$(CC) $(CFLAGS) -c $< -o $@\n";

const tide_h =
    \\#ifndef TIDE_H
    \\#define TIDE_H
    \\
    \\#include <time.h>
    \\
    \\struct tide {
    \\    time_t when;
    \\    int high;
    \\    double metres;
    \\};
    \\
    \\int tide_next(const char *port, time_t after, struct tide *out);
    \\int tide_format(const struct tide *tide, char *buf, size_t len);
    \\
    \\#endif
    \\
;

const tide_c =
    \\#include "tide.h"
    \\
    \\int tide_next(const char *port, time_t after, struct tide *out) {
    \\    (void)port;
    \\    out->when = after + 6 * 3600;
    \\    out->high = 1;
    \\    out->metres = 1.0;
    \\    return 0;
    \\}
    \\
;

const tide_c_tables =
    \\#include <stdio.h>
    \\#include "tide.h"
    \\
    \\int tide_next(const char *port, time_t after, struct tide *out) {
    \\    char path[256];
    \\    snprintf(path, sizeof path, "data/ports/%s.csv", port);
    \\    FILE *f = fopen(path, "r");
    \\    if (!f) return -1;
    \\    long when;
    \\    char kind;
    \\    double metres;
    \\    while (fscanf(f, "%ld,%c,%lf\n", &when, &kind, &metres) == 3) {
    \\        if (when <= after) continue;
    \\        out->when = when;
    \\        out->high = kind == 'H';
    \\        out->metres = metres;
    \\        fclose(f);
    \\        return 0;
    \\    }
    \\    fclose(f);
    \\    return -1;
    \\}
    \\
;

const tide_c_wip =
    \\#include <stdio.h>
    \\#include <string.h>
    \\#include "tide.h"
    \\
    \\int tide_next(const char *port, time_t after, struct tide *out) {
    \\    char path[256];
    \\    if (strlen(port) > 64) return -1;
    \\    snprintf(path, sizeof path, "data/ports/%s.csv", port);
    \\    FILE *f = fopen(path, "r");
    \\    if (!f) return -1;
    \\    char line[128];
    \\    while (fgets(line, sizeof line, f)) {
    \\        long when;
    \\        char kind;
    \\        double metres;
    \\        if (line[0] == '#') continue;
    \\        if (sscanf(line, "%ld,%c,%lf", &when, &kind, &metres) != 3) continue;
    \\        if (when <= after) continue;
    \\        out->when = when;
    \\        out->high = kind == 'H';
    \\        out->metres = metres;
    \\        fclose(f);
    \\        return 0;
    \\    }
    \\    fclose(f);
    \\    return -1;
    \\}
    \\
;

const format_typo =
    \\#include <stdio.h>
    \\#include "tide.h"
    \\
    \\int tide_format(const struct tide *tide, char *buf, size_t len) {
    \\    char when[32];
    \\    strftime(when, sizeof when, "%H:%M", localtime(&tide->when));
    \\    return snprintf(buf, len, "%s at %s, %.1f m", tide->high ? "Hight water" : "Low water", when, tide->metres);
    \\}
    \\
;

const format_fixed =
    \\#include <stdio.h>
    \\#include "tide.h"
    \\
    \\int tide_format(const struct tide *tide, char *buf, size_t len) {
    \\    char when[32];
    \\    strftime(when, sizeof when, "%H:%M", localtime(&tide->when));
    \\    return snprintf(buf, len, "%s at %s, %.1f m", tide->high ? "High water" : "Low water", when, tide->metres);
    \\}
    \\
;

const data_readme =
    \\# Tide tables
    \\
    \\A file a port: the time of each high and low water, H or L, and the height in metres.
    \\
;

const kiel_2026 =
    \\1767254400,H,0.4
    \\1767276600,L,-0.3
    \\
;

const kiel_2027 =
    \\1798790400,H,0.5
    \\1798812600,L,-0.2
    \\
;

const unity_25 =
    \\#define UNITY_VERSION "2.5.2"
    \\#define TEST_ASSERT(c) do { if (!(c)) unity_fail(__FILE__, __LINE__); } while (0)
    \\void unity_fail(const char *file, int line);
    \\
;

const unity_26 =
    \\#define UNITY_VERSION "2.6.0"
    \\#define TEST_ASSERT(c) do { if (!(c)) unity_fail(__FILE__, __LINE__, #c); } while (0)
    \\void unity_fail(const char *file, int line, const char *what);
    \\
;
