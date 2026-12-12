//! atlas: a command line tool in Rust that measures distances on a map, with a history to tidy:
//! a last commit that left a file out, a change that belongs to an older commit, three commits
//! of one piece of work, a commit made too early, and a branch that started from an old main.

const std = @import("std");
const main = @import("main.zig");
const Repo = main.Repo;
const Person = main.Person;

pub const sample: main.Sample = .{
    .name = "atlas",
    .tasks = @embedFile("tasks/atlas.md"),
    .build = build,
    .checks = .{
        .{ .label = "the commit of the --units option holds its test, and no new commit does", .holds = unitsAmended },
        .{ .label = "the fix to the distance is in the commit that computes it", .holds = geoFixedUp },
        .{ .label = "the parser is one commit, 'Parse coordinates in degrees and minutes'", .holds = parserSquashed },
        .{ .label = "the bump to 0.3.0 is main's newest commit, and main keeps its work", .holds = bumpLast },
        .{ .label = "feature/gpx-export starts from main's newest commit, with no merge", .holds = gpxRebased },
    },
};

const units_subject = "Add the --units option";
const geo_subject = "Compute the distance between two points";
const parser_subject = "Parse coordinates in degrees and minutes";
const wip_subjects = [_][]const u8{ "WIP parser", "WIP parser more", "Fix parser typo" };
const bump_subject = "Bump the version to 0.3.0";
const km_subject = "Print distances in kilometres";
const gpx_subjects = [_][]const u8{ "Write a track as GPX", "Name the GPX track after the file" };

fn build(r: *Repo) !void {
    _ = try r.git(&.{ "init", "--quiet" });
    try r.commitFiles(Person.lukas, 0, "Start atlas, a tool that measures maps", &.{
        .{ .path = "Cargo.toml", .data = cargo_first },
        .{ .path = "README.md", .data = readme },
        .{ .path = "src/main.rs", .data = main_first },
    });
    const start = try r.git(&.{ "rev-parse", "HEAD" });
    try r.commitFiles(Person.aiko, 3 * 60, geo_subject, &.{
        .{ .path = "src/geo.rs", .data = geo_first },
    });
    try r.commitFiles(Person.lukas, 24 * 60, wip_subjects[0], &.{
        .{ .path = "src/parse.rs", .data = parse_first },
    });
    try r.commitFiles(Person.lukas, 40, wip_subjects[1], &.{
        .{ .path = "src/parse.rs", .data = parse_second },
    });
    try r.commitFiles(Person.lukas, 25, wip_subjects[2], &.{
        .{ .path = "src/parse.rs", .data = parse_last },
    });
    try r.commitFiles(Person.lukas, 60, bump_subject, &.{
        .{ .path = "Cargo.toml", .data = cargo_bumped },
    });
    try r.commitFiles(Person.aiko, 24 * 60, km_subject, &.{
        .{ .path = "src/main.rs", .data = main_km },
    });
    try r.commitFiles(Person.aiko, 2 * 60, units_subject, &.{
        .{ .path = "src/main.rs", .data = main_units },
        .{ .path = "src/units.rs", .data = units_rs },
    });

    // A branch of GPX export, from the first commit.
    _ = try r.git(&.{ "switch", "--quiet", "--create", "feature/gpx-export", start });
    try r.commitFiles(Person.priya, 5 * 60, gpx_subjects[0], &.{
        .{ .path = "src/gpx.rs", .data = gpx_first },
    });
    try r.commitFiles(Person.priya, 50, gpx_subjects[1], &.{
        .{ .path = "src/gpx.rs", .data = gpx_last },
    });
    _ = try r.git(&.{ "switch", "--quiet", "main" });

    // The test the last commit left out, and the fix to the distance.
    try r.write("tests/units.rs", units_test);
    try r.write("src/geo.rs", geo_fixed);
}

fn unitsAmended(r: *Repo) !bool {
    const commit = try r.findCommit("refs/heads/main", units_subject) orelse return false;
    if (!try r.changedOnly(commit, &.{ "src/main.rs", "src/units.rs", "tests/units.rs" })) return false;
    const test_file = try r.fileAt(commit, "tests/units.rs") orelse return false;
    if (!std.mem.eql(u8, test_file, units_test)) return false;
    // No other commit of main added the test.
    const added = try r.git(&.{ "log", "--format=%H", "--diff-filter=A", "refs/heads/main", "--", "tests/units.rs" });
    return std.mem.eql(u8, added, commit);
}

fn geoFixedUp(r: *Repo) !bool {
    const commit = try r.findCommit("refs/heads/main", geo_subject) orelse return false;
    if (!try r.changedOnly(commit, &.{"src/geo.rs"})) return false;
    const geo = try r.fileAt(commit, "src/geo.rs") orelse return false;
    if (!std.mem.eql(u8, geo, geo_fixed)) return false;
    const subjects = try r.git(&.{ "log", "--format=%s", "refs/heads/main" });
    if (main.contains(subjects, "fixup!") or main.contains(subjects, "squash!")) return false;
    // The fix waits in the files no more.
    for (try r.status()) |line| {
        if (std.mem.endsWith(u8, line, "src/geo.rs")) return false;
    }
    return true;
}

fn parserSquashed(r: *Repo) !bool {
    for (wip_subjects) |wip| {
        if (try r.findCommit("refs/heads/main", wip) != null) return false;
    }
    const commit = try r.findCommit("refs/heads/main", parser_subject) orelse return false;
    if (!try r.changedOnly(commit, &.{"src/parse.rs"})) return false;
    const parse = try r.fileAt(commit, "src/parse.rs") orelse return false;
    return std.mem.eql(u8, parse, parse_last);
}

fn bumpLast(r: *Repo) !bool {
    if (!std.mem.eql(u8, try r.subject("refs/heads/main"), bump_subject)) return false;
    if (!try r.changedOnly("refs/heads/main", &.{"Cargo.toml"})) return false;
    return try r.findCommit("refs/heads/main", units_subject) != null and
        try r.findCommit("refs/heads/main", km_subject) != null and
        try r.findCommit("refs/heads/main", geo_subject) != null;
}

fn gpxRebased(r: *Repo) !bool {
    const branch = "refs/heads/feature/gpx-export";
    for (gpx_subjects) |gpx| {
        if (try r.findCommit(branch, gpx) == null) return false;
        if (try r.findCommit("refs/heads/main", gpx) != null) return false;
    }
    if (!try r.isAncestor("refs/heads/main", branch)) return false;
    const merges = try r.git(&.{ "rev-list", "--merges", "refs/heads/main.." ++ branch });
    if (merges.len != 0) return false;
    const gpx = try r.fileAt(branch, "src/gpx.rs") orelse return false;
    return std.mem.eql(u8, gpx, gpx_last);
}

const readme =
    \\# atlas
    \\
    \\Measures distances on a map from the command line.
    \\
    \\    atlas "52°31'N 13°24'E" "48°08'N 11°34'E"
    \\
    \\prints the distance between two points along the earth's surface.
    \\
;

const cargo_first =
    \\[package]
    \\name = "atlas"
    \\version = "0.2.0"
    \\edition = "2021"
    \\
    \\[dependencies]
    \\
;

const cargo_bumped =
    \\[package]
    \\name = "atlas"
    \\version = "0.3.0"
    \\edition = "2021"
    \\
    \\[dependencies]
    \\
;

const main_first =
    \\fn main() {
    \\    let args: Vec<String> = std::env::args().skip(1).collect();
    \\    if args.len() != 2 {
    \\        eprintln!("usage: atlas <from> <to>");
    \\        std::process::exit(2);
    \\    }
    \\    println!("{} -> {}", args[0], args[1]);
    \\}
    \\
;

const main_km =
    \\mod geo;
    \\mod parse;
    \\
    \\fn main() {
    \\    let args: Vec<String> = std::env::args().skip(1).collect();
    \\    if args.len() != 2 {
    \\        eprintln!("usage: atlas <from> <to>");
    \\        std::process::exit(2);
    \\    }
    \\    let from = parse::point(&args[0]).expect("a point such as 52°31'N 13°24'E");
    \\    let to = parse::point(&args[1]).expect("a point such as 52°31'N 13°24'E");
    \\    println!("{:.1} km", geo::distance(from, to) / 1000.0);
    \\}
    \\
;

const main_units =
    \\mod geo;
    \\mod parse;
    \\mod units;
    \\
    \\fn main() {
    \\    let mut args: Vec<String> = std::env::args().skip(1).collect();
    \\    let unit = units::take_option(&mut args).unwrap_or(units::Unit::Kilometres);
    \\    if args.len() != 2 {
    \\        eprintln!("usage: atlas [--units km|mi|nmi] <from> <to>");
    \\        std::process::exit(2);
    \\    }
    \\    let from = parse::point(&args[0]).expect("a point such as 52°31'N 13°24'E");
    \\    let to = parse::point(&args[1]).expect("a point such as 52°31'N 13°24'E");
    \\    println!("{}", unit.format(geo::distance(from, to)));
    \\}
    \\
;

const units_rs =
    \\#[derive(Clone, Copy, Debug, PartialEq)]
    \\pub enum Unit {
    \\    Kilometres,
    \\    Miles,
    \\    NauticalMiles,
    \\}
    \\
    \\impl Unit {
    \\    pub fn parse(text: &str) -> Option<Unit> {
    \\        match text {
    \\            "km" => Some(Unit::Kilometres),
    \\            "mi" => Some(Unit::Miles),
    \\            "nmi" => Some(Unit::NauticalMiles),
    \\            _ => None,
    \\        }
    \\    }
    \\
    \\    pub fn format(self, metres: f64) -> String {
    \\        match self {
    \\            Unit::Kilometres => format!("{:.1} km", metres / 1000.0),
    \\            Unit::Miles => format!("{:.1} mi", metres / 1609.344),
    \\            Unit::NauticalMiles => format!("{:.1} nmi", metres / 1852.0),
    \\        }
    \\    }
    \\}
    \\
    \\/// Takes `--units <unit>` out of the arguments.
    \\pub fn take_option(args: &mut Vec<String>) -> Option<Unit> {
    \\    let at = args.iter().position(|a| a == "--units")?;
    \\    let unit = Unit::parse(args.get(at + 1)?)?;
    \\    args.drain(at..at + 2);
    \\    Some(unit)
    \\}
    \\
;

const units_test =
    \\use atlas::units::Unit;
    \\
    \\#[test]
    \\fn formats_each_unit() {
    \\    assert_eq!(Unit::Kilometres.format(1852.0), "1.9 km");
    \\    assert_eq!(Unit::Miles.format(1609.344), "1.0 mi");
    \\    assert_eq!(Unit::NauticalMiles.format(1852.0), "1.0 nmi");
    \\}
    \\
    \\#[test]
    \\fn reads_the_option() {
    \\    assert_eq!(Unit::parse("nmi"), Some(Unit::NauticalMiles));
    \\    assert_eq!(Unit::parse("furlong"), None);
    \\}
    \\
;

const geo_first =
    \\/// A point on the earth, in degrees.
    \\#[derive(Clone, Copy, Debug)]
    \\pub struct Point {
    \\    pub lat: f64,
    \\    pub lon: f64,
    \\}
    \\
    \\const EARTH_RADIUS: f64 = 6_371_000.0;
    \\
    \\/// The distance between two points along the earth's surface, in metres.
    \\pub fn distance(a: Point, b: Point) -> f64 {
    \\    let dlat = b.lat - a.lat;
    \\    let dlon = b.lon - a.lon;
    \\    let h = (dlat / 2.0).sin().powi(2) + a.lat.cos() * b.lat.cos() * (dlon / 2.0).sin().powi(2);
    \\    2.0 * EARTH_RADIUS * h.sqrt().asin()
    \\}
    \\
;

const geo_fixed =
    \\/// A point on the earth, in degrees.
    \\#[derive(Clone, Copy, Debug)]
    \\pub struct Point {
    \\    pub lat: f64,
    \\    pub lon: f64,
    \\}
    \\
    \\const EARTH_RADIUS: f64 = 6_371_000.0;
    \\
    \\/// The distance between two points along the earth's surface, in metres.
    \\pub fn distance(a: Point, b: Point) -> f64 {
    \\    let (lat_a, lat_b) = (a.lat.to_radians(), b.lat.to_radians());
    \\    let dlat = lat_b - lat_a;
    \\    let dlon = (b.lon - a.lon).to_radians();
    \\    let h = (dlat / 2.0).sin().powi(2) + lat_a.cos() * lat_b.cos() * (dlon / 2.0).sin().powi(2);
    \\    2.0 * EARTH_RADIUS * h.sqrt().asin()
    \\}
    \\
;

const parse_first =
    \\use crate::geo::Point;
    \\
    \\// TODO minutes
    \\pub fn point(text: &str) -> Option<Point> {
    \\    let mut parts = text.split_whitespace();
    \\    let lat = parts.next()?.trim_end_matches(|c| c == 'N' || c == 'S');
    \\    let lon = parts.next()?.trim_end_matches(|c| c == 'E' || c == 'W');
    \\    Some(Point { lat: lat.parse().ok()?, lon: lon.parse().ok()? })
    \\}
    \\
;

const parse_second =
    \\use crate::geo::Point;
    \\
    \\pub fn point(text: &str) -> Option<Point> {
    \\    let mut parts = text.split_whitespace();
    \\    let lat = angle(parts.next()?, 'N', 'S')?;
    \\    let lon = angle(parts.next()?, 'E', 'W')?;
    \\    Some(Point { lat, lon })
    \\}
    \\
    \\/// An angle such as 52°31'N, negative to the south or the west.
    \\fn angle(text: &str, positive: char, negative: char) -> Option<f64> {
    \\    let sign = if text.ends_with(negative) { -1.0 } else if text.ends_with(positive) { 1.0 } else { return None };
    \\    let (degrees, rest) = text.split_once('°')?;
    \\    let minutes = rest.trim_end_matches(|c| c == positive || c == negative).trim_end_matches('\'');
    \\    Some(sign * (degrees.parse::<f64>().ok()? + minutes.parse::<f64>().ok()? / 06.0))
    \\}
    \\
;

const parse_last =
    \\use crate::geo::Point;
    \\
    \\pub fn point(text: &str) -> Option<Point> {
    \\    let mut parts = text.split_whitespace();
    \\    let lat = angle(parts.next()?, 'N', 'S')?;
    \\    let lon = angle(parts.next()?, 'E', 'W')?;
    \\    Some(Point { lat, lon })
    \\}
    \\
    \\/// An angle such as 52°31'N, negative to the south or the west.
    \\fn angle(text: &str, positive: char, negative: char) -> Option<f64> {
    \\    let sign = if text.ends_with(negative) { -1.0 } else if text.ends_with(positive) { 1.0 } else { return None };
    \\    let (degrees, rest) = text.split_once('°')?;
    \\    let minutes = rest.trim_end_matches(|c| c == positive || c == negative).trim_end_matches('\'');
    \\    Some(sign * (degrees.parse::<f64>().ok()? + minutes.parse::<f64>().ok()? / 60.0))
    \\}
    \\
;

const gpx_first =
    \\use crate::geo::Point;
    \\
    \\/// A track as GPX 1.1.
    \\pub fn track(points: &[Point]) -> String {
    \\    let mut out = String::from("<?xml version=\"1.0\"?>\n<gpx version=\"1.1\" creator=\"atlas\">\n");
    \\    out += "<trk><trkseg>\n";
    \\    for p in points {
    \\        out += &format!("<trkpt lat=\"{}\" lon=\"{}\"/>\n", p.lat, p.lon);
    \\    }
    \\    out + "</trkseg></trk>\n</gpx>\n"
    \\}
    \\
;

const gpx_last =
    \\use crate::geo::Point;
    \\
    \\/// A track as GPX 1.1, named `name`.
    \\pub fn track(name: &str, points: &[Point]) -> String {
    \\    let mut out = String::from("<?xml version=\"1.0\"?>\n<gpx version=\"1.1\" creator=\"atlas\">\n");
    \\    out += &format!("<trk><name>{}</name><trkseg>\n", name);
    \\    for p in points {
    \\        out += &format!("<trkpt lat=\"{}\" lon=\"{}\"/>\n", p.lat, p.lon);
    \\    }
    \\    out + "</trkseg></trk>\n</gpx>\n"
    \\}
    \\
;
