//! quarry: a Python tool that reports on the benches of quarries, with a history to search: a
//! commit found by the words of its message, one by its author, a file's last change, the commit
//! that wrote a line, and a commit a reset lost that the reflog still holds.

const std = @import("std");
const main = @import("main.zig");
const Repo = main.Repo;
const Person = main.Person;

pub const sample: main.Sample = .{
    .name = "quarry",
    .tasks = @embedFile("tasks/quarry.md"),
    .build = build,
    .checks = .{
        .{ .label = "cache-note tags the commit that explains the midnight clearing", .holds = cacheNoteTagged },
        .{ .label = "review/aiko is at Aiko Sato's newest commit", .holds = aikoBranched },
        .{ .label = "config/sites.toml is committed as before its last change, the rest kept", .holds = sitesRestored },
        .{ .label = "ask/max-depth is at the commit that set MAX_DEPTH = 42", .holds = depthBranched },
        .{ .label = "the volume of each bench is back on main, after the newer work", .holds = volumeBack },
    },
};

const cache_subject = "Clear the cache once a day";
const aiko_subject = "Warn about benches that are too narrow";
const depth_subject = "Tidy the limits";
const volume_subject = "Estimate the volume of each bench";
const howto_subject = "Explain how to run the report";

fn build(r: *Repo) !void {
    _ = try r.git(&.{ "init", "--quiet" });
    const day = 24 * 60;
    try r.commitFiles(Person.mara, 0, "Start quarry, reports on the benches of quarries", &.{
        .{ .path = "README.md", .data = readme_first },
        .{ .path = "quarry/__init__.py", .data = "" },
        .{ .path = "config/sites.toml", .data = sites_first },
    });
    try r.commitFiles(Person.tomas, day, "Read the survey points from CSV", &.{
        .{ .path = "quarry/importer.py", .data = importer_first },
    });
    try r.commitFiles(Person.aiko, 2 * day, "Add depth limits", &.{
        .{ .path = "quarry/limits.py", .data = limits_first },
    });
    try r.commitFiles(Person.priya, day, "Cache the parsed surveys", &.{
        .{ .path = "quarry/cache.py", .data = cache_first },
    });
    try r.commitFiles(Person.aiko, 3 * day, "Report the benches of a site", &.{
        .{ .path = "quarry/report.py", .data = report_first },
    });
    try r.commitFiles(Person.lukas, day, cache_subject ++ "\n\n" ++ cache_body, &.{
        .{ .path = "quarry/cache.py", .data = cache_daily },
    });
    try r.commitFiles(Person.tomas, 2 * day, depth_subject, &.{
        .{ .path = "quarry/limits.py", .data = limits_42 },
    });
    try r.commitFiles(Person.aiko, day, "Add the site at Steinbach", &.{
        .{ .path = "config/sites.toml", .data = sites_steinbach },
    });
    try r.commitFiles(Person.priya, 4 * day, "Show the report as a table", &.{
        .{ .path = "quarry/report.py", .data = report_table },
    });
    try r.commitFiles(Person.aiko, day, aiko_subject, &.{
        .{ .path = "quarry/limits.py", .data = limits_narrow },
        .{ .path = "quarry/report.py", .data = report_narrow },
    });
    try r.commitFiles(Person.mara, 2 * day, "Document the configuration", &.{
        .{ .path = "README.md", .data = readme_config },
    });
    try r.commitFiles(Person.lukas, 3 * day, "Import the surveys in parallel and move Kelheim's data", &.{
        .{ .path = "quarry/importer.py", .data = importer_parallel },
        .{ .path = "config/sites.toml", .data = sites_moved },
    });
    try r.commitFiles(Person.tomas, day, "Name the limits in the report", &.{
        .{ .path = "quarry/limits.py", .data = limits_named },
        .{ .path = "quarry/report.py", .data = report_named },
    });
    try r.commitFiles(Person.priya, 2 * day, volume_subject, &.{
        .{ .path = "quarry/volume.py", .data = volume },
    });
    // A reset that went one commit too far, and work made after it.
    try r.as(Person.priya, 60);
    _ = try r.git(&.{ "reset", "--quiet", "--hard", "HEAD~1" });
    try r.commitFiles(Person.mara, day, howto_subject, &.{
        .{ .path = "README.md", .data = readme_howto },
    });
}

fn cacheNoteTagged(r: *Repo) !bool {
    const tagged = try r.commitOf("refs/tags/cache-note") orelse return false;
    const wanted = try r.findCommit("--all", cache_subject) orelse return false;
    return std.mem.eql(u8, tagged, wanted);
}

fn aikoBranched(r: *Repo) !bool {
    const branch = try r.commitOf("refs/heads/review/aiko") orelse return false;
    const wanted = try r.findCommit("--all", aiko_subject) orelse return false;
    return std.mem.eql(u8, branch, wanted);
}

fn sitesRestored(r: *Repo) !bool {
    const sites = try r.fileAt("refs/heads/main", "config/sites.toml") orelse return false;
    if (!std.mem.eql(u8, sites, sites_steinbach)) return false;
    const importer = try r.fileAt("refs/heads/main", "quarry/importer.py") orelse return false;
    return std.mem.eql(u8, importer, importer_parallel);
}

fn depthBranched(r: *Repo) !bool {
    const branch = try r.commitOf("refs/heads/ask/max-depth") orelse return false;
    const wanted = try r.findCommit("--all", depth_subject) orelse return false;
    return std.mem.eql(u8, branch, wanted);
}

fn volumeBack(r: *Repo) !bool {
    if (try r.findCommit("refs/heads/main", volume_subject) == null) return false;
    if (try r.findCommit("refs/heads/main", howto_subject) == null) return false;
    const file = try r.fileAt("refs/heads/main", "quarry/volume.py") orelse return false;
    return std.mem.eql(u8, file, volume);
}

const cache_body =
    \\The surveyors upload the day's points in the evening, and the import runs at night.
    \\Clearing the cache at midnight means the morning's reports read the new surveys, and
    \\nobody waits for a cold cache during the working day.
;

const readme_first =
    \\# quarry
    \\
    \\Reports on the benches of our quarries, from the surveyors' points.
    \\
;

const readme_config =
    \\# quarry
    \\
    \\Reports on the benches of our quarries, from the surveyors' points.
    \\
    \\## Configuration
    \\
    \\`config/sites.toml` names each site, the folder its surveys are uploaded to, and the depth
    \\it may be worked to.
    \\
;

const readme_howto =
    \\# quarry
    \\
    \\Reports on the benches of our quarries, from the surveyors' points.
    \\
    \\    python -m quarry.report kelheim
    \\
    \\prints the benches of a site as a table, with a warning for each one that is too narrow.
    \\
    \\## Configuration
    \\
    \\`config/sites.toml` names each site, the folder its surveys are uploaded to, and the depth
    \\it may be worked to.
    \\
;

const sites_first =
    \\[kelheim]
    \\surveys = "/srv/surveys/kelheim"
    \\depth = 35
    \\
;

const sites_steinbach =
    \\[kelheim]
    \\surveys = "/srv/surveys/kelheim"
    \\depth = 35
    \\
    \\[steinbach]
    \\surveys = "/srv/surveys/steinbach"
    \\depth = 28
    \\
;

const sites_moved =
    \\[kelheim]
    \\surveys = "/mnt/surveys/kelheim-2026"
    \\depth = 35
    \\
    \\[steinbach]
    \\surveys = "/srv/surveys/steinbach"
    \\depth = 28
    \\
;

const importer_first =
    \\import csv
    \\from pathlib import Path
    \\
    \\
    \\def read_points(folder):
    \\    points = []
    \\    for path in sorted(Path(folder).glob("*.csv")):
    \\        with open(path, newline="") as f:
    \\            for row in csv.DictReader(f):
    \\                points.append((float(row["x"]), float(row["y"]), float(row["z"])))
    \\    return points
    \\
;

const importer_parallel =
    \\import csv
    \\from concurrent.futures import ThreadPoolExecutor
    \\from pathlib import Path
    \\
    \\
    \\def read_file(path):
    \\    with open(path, newline="") as f:
    \\        return [(float(row["x"]), float(row["y"]), float(row["z"])) for row in csv.DictReader(f)]
    \\
    \\
    \\def read_points(folder):
    \\    with ThreadPoolExecutor() as pool:
    \\        files = pool.map(read_file, sorted(Path(folder).glob("*.csv")))
    \\    return [point for points in files for point in points]
    \\
;

const limits_first =
    \\MAX_DEPTH = 40
    \\MIN_BENCH_WIDTH = 6
    \\
;

const limits_42 =
    \\# Limits of the permit, in metres.
    \\MIN_BENCH_WIDTH = 6
    \\MAX_DEPTH = 42
    \\
;

const limits_narrow =
    \\# Limits of the permit, in metres.
    \\MIN_BENCH_WIDTH = 6
    \\MAX_DEPTH = 42
    \\
    \\
    \\def too_narrow(width):
    \\    return width < MIN_BENCH_WIDTH
    \\
;

const limits_named =
    \\"""The limits of the permit, in metres, by the names the report gives them."""
    \\
    \\# Limits of the permit, in metres.
    \\MIN_BENCH_WIDTH = 6
    \\MAX_DEPTH = 42
    \\
    \\NAMES = {"MIN_BENCH_WIDTH": "narrowest bench", "MAX_DEPTH": "deepest cut"}
    \\
    \\
    \\def too_narrow(width):
    \\    return width < MIN_BENCH_WIDTH
    \\
;

const cache_first =
    \\_surveys = {}
    \\
    \\
    \\def get(site, read):
    \\    if site not in _surveys:
    \\        _surveys[site] = read(site)
    \\    return _surveys[site]
    \\
;

const cache_daily =
    \\import datetime
    \\
    \\_surveys = {}
    \\_day = None
    \\
    \\
    \\def get(site, read):
    \\    global _day
    \\    today = datetime.date.today()
    \\    if today != _day:
    \\        _surveys.clear()
    \\        _day = today
    \\    if site not in _surveys:
    \\        _surveys[site] = read(site)
    \\    return _surveys[site]
    \\
;

const report_first =
    \\def report(benches):
    \\    for bench in benches:
    \\        print(bench.name, bench.width, bench.depth)
    \\
;

const report_table =
    \\def report(benches):
    \\    print(f"{'bench':<12}{'width':>8}{'depth':>8}")
    \\    for bench in benches:
    \\        print(f"{bench.name:<12}{bench.width:>8.1f}{bench.depth:>8.1f}")
    \\
;

const report_narrow =
    \\from quarry.limits import too_narrow
    \\
    \\
    \\def report(benches):
    \\    print(f"{'bench':<12}{'width':>8}{'depth':>8}")
    \\    for bench in benches:
    \\        warning = "  too narrow" if too_narrow(bench.width) else ""
    \\        print(f"{bench.name:<12}{bench.width:>8.1f}{bench.depth:>8.1f}{warning}")
    \\
;

const report_named =
    \\from quarry.limits import NAMES, too_narrow
    \\
    \\
    \\def report(benches):
    \\    print(f"{'bench':<12}{'width':>8}{'depth':>8}")
    \\    for bench in benches:
    \\        warning = f"  {NAMES['MIN_BENCH_WIDTH']} too small" if too_narrow(bench.width) else ""
    \\        print(f"{bench.name:<12}{bench.width:>8.1f}{bench.depth:>8.1f}{warning}")
    \\
;

const volume =
    \\def bench_volume(bench):
    \\    """The rock a bench holds, in cubic metres: its width, its height and its length."""
    \\    return bench.width * bench.height * bench.length
    \\
    \\
    \\def site_volume(benches):
    \\    return sum(bench_volume(bench) for bench in benches)
    \\
;
