//! beacon: the controller of a lighthouse, in Ruby, with a remote, the bare repository
//! `server/beacon.git` beside it, that its main is even with: a release to tag and push, one
//! change of several to put aside, a photograph to store with Git LFS, a branch to merge as one
//! commit, and a colleague's patch, a file beside the changes, to apply.

const std = @import("std");
const main = @import("main.zig");
const Repo = main.Repo;
const Person = main.Person;

pub const sample: main.Sample = .{
    .name = "beacon",
    .tasks = @embedFile("tasks/beacon.md"),
    .build = build,
    .checks = .{
        .{ .label = "v2.1.0 tags main's newest commit, here and on the server", .holds = tagPushed },
        .{ .label = "the change to the schedule alone is stashed, the other change kept", .holds = scheduleStashed },
        .{ .label = "the photo is committed with Git LFS, and so is every .jpg", .holds = photoInLfs },
        .{ .label = "the retries are on main as one commit, with no merge", .holds = retrySquashed },
        .{ .label = "the colleague's fix is applied as her commit", .holds = patchApplied },
    },
};

const server = "server/beacon.git";
const tip_subject = "Add a photograph of the tower";
const retry_subjects = [_][]const u8{
    "Retry a failed lamp twice",
    "Wait a second between the retries",
    "Log each retry",
};
const fix_subject = "Fix the beam timer";
const patch_path = "incoming/0001-Fix-the-beam-timer.patch";
const photo_path = "assets/photos/north-light.jpg";

fn build(r: *Repo) !void {
    const bare = try r.under(server);
    try r.deleteUnder(server);
    _ = try r.git(&.{ "init", "--quiet", "--bare", bare });
    _ = try r.git(&.{ "init", "--quiet" });
    try r.commitFiles(Person.lukas, 0, "Start beacon, the controller of the lighthouse", &.{
        .{ .path = "README.md", .data = readme },
        .{ .path = "lib/beacon.rb", .data = beacon_rb },
        .{ .path = "lib/beacon/beam.rb", .data = beam },
        .{ .path = "lib/beacon/schedule.rb", .data = schedule_first },
        .{ .path = "docs/operations.md", .data = operations },
    });
    try r.commitFiles(Person.tomas, 24 * 60, "Switch the beam on at dusk", &.{
        .{ .path = "lib/beacon/schedule.rb", .data = schedule },
    });
    try r.commitFiles(Person.priya, 2 * 60, tip_subject, &.{
        .{ .path = "assets/photos/tower.jpg", .data = jpeg("tower") },
    });
    _ = try r.git(&.{ "remote", "add", "origin", bare });
    _ = try r.git(&.{ "push", "--quiet", "--set-upstream", "origin", "main" });

    // A colleague's fix, sent as a patch.
    const colleague_path = try r.under(".build-home/beacon-colleague");
    _ = try r.git(&.{ "clone", "--quiet", bare, colleague_path });
    var colleague = try r.other(".build-home/beacon-colleague");
    colleague.clock = r.clock;
    try colleague.commitFiles(Person.priya, 24 * 60, fix_subject ++ "\n\n" ++ fix_body, &.{
        .{ .path = "lib/beacon/beam.rb", .data = beam_fixed },
    });
    const patch = try colleague.git(&.{ "format-patch", "--stdout", "--no-signature", "-1" });
    r.clock = colleague.clock;

    // The retries, on a branch of their own.
    _ = try r.git(&.{ "switch", "--quiet", "--create", "feature/retry" });
    try r.commitFiles(Person.aiko, 3 * 60, retry_subjects[0], &.{
        .{ .path = "lib/beacon/retry.rb", .data = retry_first },
    });
    try r.commitFiles(Person.aiko, 40, retry_subjects[1], &.{
        .{ .path = "lib/beacon/retry.rb", .data = retry_wait },
    });
    try r.commitFiles(Person.aiko, 30, retry_subjects[2], &.{
        .{ .path = "lib/beacon/retry.rb", .data = retry_last },
    });
    _ = try r.git(&.{ "switch", "--quiet", "main" });

    // What waits: the schedule half done, a note in the operations, a new photograph, the patch.
    try r.write("lib/beacon/schedule.rb", schedule_wip);
    try r.write("docs/operations.md", operations_storm);
    try r.write(photo_path, jpeg("north light"));
    try r.write(patch_path, try std.mem.concat(r.arena, u8, &.{ patch, "\n" }));
}

/// The bytes of a small JPEG's start and end around `what`, which git takes as binary.
fn jpeg(comptime what: []const u8) []const u8 {
    return "\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x01\x00\x00\x01\x00\x01\x00\x00" ++ what ++ "\xff\xd9";
}

fn tagPushed(r: *Repo) !bool {
    var bare = try r.other(server);
    const tip = try bare.findCommit("refs/heads/main", tip_subject) orelse return false;
    const there = try bare.commitOf("refs/tags/v2.1.0") orelse return false;
    const here = try r.commitOf("refs/tags/v2.1.0") orelse return false;
    return std.mem.eql(u8, there, tip) and std.mem.eql(u8, here, tip);
}

fn scheduleStashed(r: *Repo) !bool {
    for (try r.status()) |line| {
        if (std.mem.endsWith(u8, line, "lib/beacon/schedule.rb")) return false;
    }
    const kept = try r.read("docs/operations.md") orelse return false;
    if (!std.mem.eql(u8, kept, operations_storm)) return false;
    const stashes = try r.git(&.{ "stash", "list", "--format=%gd" });
    var it = std.mem.tokenizeScalar(u8, stashes, '\n');
    while (it.next()) |stash| {
        const files = try r.git(&.{ "stash", "show", "--name-only", stash });
        if (!std.mem.eql(u8, files, "lib/beacon/schedule.rb")) continue;
        const stashed = try r.fileAt(stash, "lib/beacon/schedule.rb") orelse continue;
        if (std.mem.eql(u8, stashed, schedule_wip)) return true;
    }
    return false;
}

fn photoInLfs(r: *Repo) !bool {
    const attributes = try r.fileAt("HEAD", ".gitattributes") orelse return false;
    var lines = std.mem.tokenizeScalar(u8, attributes, '\n');
    const tracked = while (lines.next()) |line| {
        if (std.mem.startsWith(u8, line, "*.jpg ") and main.contains(line, "filter=lfs")) break true;
    } else false;
    if (!tracked) return false;
    const photo = try r.fileAt("HEAD", photo_path) orelse return false;
    return std.mem.startsWith(u8, photo, "version https://git-lfs.github.com/spec/v1");
}

fn retrySquashed(r: *Repo) !bool {
    for (retry_subjects) |subject| {
        if (try r.findCommit("refs/heads/main", subject) != null) return false;
    }
    const retry = try r.fileAt("refs/heads/main", "lib/beacon/retry.rb") orelse return false;
    if (!std.mem.eql(u8, retry, retry_last)) return false;
    const tip = try r.findCommit("refs/heads/main", tip_subject) orelse return false;
    const range = try std.mem.concat(r.arena, u8, &.{ tip, "..refs/heads/main" });
    return (try r.git(&.{ "rev-list", "--merges", range })).len == 0;
}

fn patchApplied(r: *Repo) !bool {
    const commit = try r.findCommit("refs/heads/main", fix_subject) orelse return false;
    if (!std.mem.eql(u8, try r.git(&.{ "log", "-1", "--format=%an", commit }), Person.priya.name)) return false;
    if (!try r.changedOnly(commit, &.{"lib/beacon/beam.rb"})) return false;
    const fixed = try r.fileAt("refs/heads/main", "lib/beacon/beam.rb") orelse return false;
    return std.mem.eql(u8, fixed, beam_fixed);
}

const fix_body =
    \\The timer counted the flashes from the moment the beam was asked for, not from the moment
    \\the lamp was lit, so the first period after dusk was short by the lamp's warm-up.
;

const readme =
    \\# beacon
    \\
    \\The controller of the lighthouse at the north mole: it switches the beam on at dusk and
    \\off at dawn, flashes it in the light's character, and retries a lamp that fails.
    \\
;

const beacon_rb =
    \\require_relative "beacon/beam"
    \\require_relative "beacon/schedule"
    \\
;

const beam =
    \\module Beacon
    \\  # Flashes the lamp in the light's character: Fl(2) 10s, two flashes every ten seconds.
    \\  class Beam
    \\    PERIOD = 10.0
    \\
    \\    def initialize(lamp)
    \\      @lamp = lamp
    \\      @started = nil
    \\    end
    \\
    \\    def start
    \\      @started = Time.now
    \\      @lamp.light
    \\    end
    \\
    \\    def phase
    \\      (Time.now - @started) % PERIOD
    \\    end
    \\  end
    \\end
    \\
;

const beam_fixed =
    \\module Beacon
    \\  # Flashes the lamp in the light's character: Fl(2) 10s, two flashes every ten seconds.
    \\  class Beam
    \\    PERIOD = 10.0
    \\
    \\    def initialize(lamp)
    \\      @lamp = lamp
    \\      @started = nil
    \\    end
    \\
    \\    def start
    \\      @lamp.light
    \\      @started = Time.now
    \\    end
    \\
    \\    def phase
    \\      (Time.now - @started) % PERIOD
    \\    end
    \\  end
    \\end
    \\
;

const schedule_first =
    \\module Beacon
    \\  module Schedule
    \\    def self.on?(time)
    \\      time.hour >= 20 || time.hour < 6
    \\    end
    \\  end
    \\end
    \\
;

const schedule =
    \\module Beacon
    \\  module Schedule
    \\    # On from dusk to dawn, as the almanac gives them for the day.
    \\    def self.on?(time, almanac)
    \\      day = almanac.day(time.to_date)
    \\      time >= day.dusk || time < day.dawn
    \\    end
    \\  end
    \\end
    \\
;

const schedule_wip =
    \\module Beacon
    \\  module Schedule
    \\    # On from dusk to dawn, as the almanac gives them for the day, and in fog.
    \\    def self.on?(time, almanac, visibility = nil)
    \\      day = almanac.day(time.to_date)
    \\      return true if visibility && visibility < 2.0 # TODO: in nautical miles?
    \\      time >= day.dusk || time < day.dawn
    \\    end
    \\  end
    \\end
    \\
;

const operations =
    \\# Operations
    \\
    \\The controller runs as the service `beacon` on the tower's computer. `systemctl status
    \\beacon` says whether it runs; its log is in `/var/log/beacon.log`.
    \\
;

const operations_storm =
    \\# Operations
    \\
    \\The controller runs as the service `beacon` on the tower's computer. `systemctl status
    \\beacon` says whether it runs; its log is in `/var/log/beacon.log`.
    \\
    \\In a storm, check the log every hour: a lamp that failed twice is changed by hand.
    \\
;

const retry_first =
    \\module Beacon
    \\  def self.with_retries(lamp)
    \\    2.times do
    \\      return if lamp.light
    \\    end
    \\    raise "the lamp failed"
    \\  end
    \\end
    \\
;

const retry_wait =
    \\module Beacon
    \\  def self.with_retries(lamp)
    \\    2.times do
    \\      return if lamp.light
    \\      sleep 1
    \\    end
    \\    raise "the lamp failed"
    \\  end
    \\end
    \\
;

const retry_last =
    \\module Beacon
    \\  def self.with_retries(lamp, log)
    \\    2.times do |attempt|
    \\      return if lamp.light
    \\      log.warn("the lamp failed, retry #{attempt + 1}")
    \\      sleep 1
    \\    end
    \\    raise "the lamp failed"
    \\  end
    \\end
    \\
;
