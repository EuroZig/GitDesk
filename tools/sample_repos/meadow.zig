//! meadow: a field guide to meadow flowers in Markdown, kept with git-flow, on `develop` with
//! changes to throw away by the file and by the line and a file renamed and not committed, a
//! release branch to finish, and the bare repository `server/meadow-photos.git` beside it to
//! clone.

const std = @import("std");
const main = @import("main.zig");
const Repo = main.Repo;
const Person = main.Person;

pub const sample: main.Sample = .{
    .name = "meadow",
    .tasks = @embedFile("tasks/meadow.md"),
    .build = build,
    .checks = .{
        .{ .label = "species/poppy.md is as committed, the change to the clover kept", .holds = poppyRestored },
        .{ .label = "the cornflower's rename is committed on develop alone", .holds = renameCommitted },
        .{ .label = "daisy.md keeps the new paragraph alone, not committed", .holds = daisyKept },
        .{ .label = "the photographs are cloned into a folder meadow-photos", .holds = photosCloned },
        .{ .label = "release 1.2 is in main tagged v1.2 and in develop, its branch gone", .holds = releaseFinished },
    },
};

const photos_server = "server/meadow-photos.git";
const release_subject = "Set the version to 1.2";

fn build(r: *Repo) !void {
    // The photographs' server.
    try r.deleteUnder(photos_server);
    const work = ".build-home/meadow-photos";
    _ = try r.git(&.{ "init", "--quiet", try r.under(work) });
    var photos = try r.other(work);
    try photos.commitFiles(Person.aiko, 0, "Start the photographs of the guide", &.{
        .{ .path = "README.md", .data = photos_readme },
        .{ .path = "credits.md", .data = photos_credits },
    });
    _ = try r.git(&.{ "clone", "--quiet", "--bare", try r.under(work), try r.under(photos_server) });

    const day = 24 * 60;
    _ = try r.git(&.{ "init", "--quiet" });
    try r.commitFiles(Person.mara, day, "Start a field guide to meadow flowers", &.{
        .{ .path = "README.md", .data = readme },
        .{ .path = "species/poppy.md", .data = poppy_first },
        .{ .path = "species/cornflower.md", .data = cornflower },
    });
    try r.commitFiles(Person.aiko, 2 * day, "Add the daisy and the clover", &.{
        .{ .path = "species/daisy.md", .data = daisy },
        .{ .path = "species/clover.md", .data = clover },
    });
    try r.commitFiles(Person.tomas, day, "Add yarrow", &.{
        .{ .path = "species/yarrow.md", .data = yarrow },
    });
    try r.as(Person.mara, 60);
    _ = try r.git(&.{ "tag", "--annotate", "v1.1", "--message", "The guide for the spring walks" });

    // git-flow, as `git flow init` sets it up with the version tag's prefix v.
    _ = try r.git(&.{ "switch", "--quiet", "--create", "develop" });
    const flow = [_][2][]const u8{
        .{ "gitflow.branch.master", "main" },      .{ "gitflow.branch.develop", "develop" },
        .{ "gitflow.prefix.feature", "feature/" }, .{ "gitflow.prefix.bugfix", "bugfix/" },
        .{ "gitflow.prefix.release", "release/" }, .{ "gitflow.prefix.hotfix", "hotfix/" },
        .{ "gitflow.prefix.support", "support/" }, .{ "gitflow.prefix.versiontag", "v" },
    };
    for (flow) |key| _ = try r.git(&.{ "config", key[0], key[1] });
    try r.commitFiles(Person.priya, 3 * day, "Describe where poppies grow", &.{
        .{ .path = "species/poppy.md", .data = poppy },
    });
    try r.commitFiles(Person.lukas, day, "Add a glossary", &.{
        .{ .path = "glossary.md", .data = glossary },
    });
    _ = try r.git(&.{ "switch", "--quiet", "--create", "release/1.2" });
    try r.commitFiles(Person.mara, day, release_subject, &.{
        .{ .path = "README.md", .data = readme_12 },
    });
    _ = try r.git(&.{ "switch", "--quiet", "develop" });
    try r.commitFiles(Person.aiko, 2 * day, "Add the field scabious", &.{
        .{ .path = "species/field-scabious.md", .data = scabious },
    });

    // What waits: a poppy changed by mistake, the clover's season, the cornflower renamed to
    // its Latin name, and the daisy with a new paragraph among edits to throw away.
    try r.write("species/poppy.md", poppy_mistake);
    try r.write("species/clover.md", clover_season);
    try r.delete("species/cornflower.md");
    try r.write("species/centaurea-cyanus.md", cornflower);
    try r.write("species/daisy.md", daisy_edited);
}

fn poppyRestored(r: *Repo) !bool {
    for (try r.status()) |line| {
        if (std.mem.endsWith(u8, line, "species/poppy.md")) return false;
    }
    const kept = try r.read("species/clover.md") orelse return false;
    return std.mem.eql(u8, kept, clover_season);
}

fn renameCommitted(r: *Repo) !bool {
    const old = "species/cornflower.md";
    const new = "species/centaurea-cyanus.md";
    for (try r.commits("refs/heads/develop")) |commit| {
        if (!try r.changedOnly(commit, &.{ old, new })) continue;
        if (try r.fileAt(commit, old) != null) continue;
        const renamed = try r.fileAt(commit, new) orelse continue;
        if (std.mem.eql(u8, renamed, cornflower)) return true;
    }
    return false;
}

fn daisyKept(r: *Repo) !bool {
    const committed = try r.fileAt("refs/heads/develop", "species/daisy.md") orelse return false;
    if (!std.mem.eql(u8, committed, daisy)) return false;
    const here = try r.read("species/daisy.md") orelse return false;
    return std.mem.eql(u8, here, daisy_kept);
}

fn photosCloned(r: *Repo) !bool {
    var server = try r.other(photos_server);
    const wanted = try server.commitOf("refs/heads/main") orelse return false;
    // Beside the guide, or where the app proposes a clone, in the home's Documents/GitDesk.
    var places: std.ArrayList([]const u8) = .empty;
    try places.append(r.arena, try r.under("meadow-photos"));
    if (r.env.get("HOME")) |home| {
        try places.append(r.arena, try std.fs.path.join(r.arena, &.{ home, "Documents/GitDesk/meadow-photos" }));
    }
    for (places.items) |place| {
        var clone: Repo = .{ .arena = r.arena, .io = r.io, .root = r.root, .path = place, .env = r.env };
        // The folder is the top of a working tree of its own: no folder around it is.
        const up = (clone.tryGit(&.{ "rev-parse", "--show-cdup" }) catch continue) orelse continue;
        if (up.len != 0) continue;
        const head = try clone.commitOf("HEAD") orelse continue;
        if (std.mem.eql(u8, head, wanted)) return true;
    }
    return false;
}

fn releaseFinished(r: *Repo) !bool {
    if (try r.commitOf("refs/heads/release/1.2") != null) return false;
    const release = try r.findCommit("--all", release_subject) orelse return false;
    const tagged = try r.commitOf("refs/tags/v1.2") orelse return false;
    if (!try r.isAncestor(tagged, "refs/heads/main")) return false;
    // The tag is on the merge into main, of the release's last commit.
    const parents = try r.git(&.{ "log", "-1", "--format=%P", tagged });
    if (!main.contains(parents, " ") or !main.contains(parents, release)) return false;
    return r.isAncestor(release, "refs/heads/develop");
}

const photos_readme =
    \\# Photographs of the meadow guide
    \\
    \\The photographs of each flower, at full size, apart from the guide so that it stays small.
    \\
;

const photos_credits =
    \\# Credits
    \\
    \\- Poppy, cornflower: Aiko Sato
    \\- Daisy, clover: Tomás Ortega
    \\
;

const readme =
    \\# Meadow flowers
    \\
    \\A field guide to the flowers of the meadows around the town, for the club's walks. A file
    \\a species in `species/`, named as people call the flower.
    \\
;

const readme_12 =
    \\# Meadow flowers
    \\
    \\A field guide to the flowers of the meadows around the town, for the club's walks. A file
    \\a species in `species/`, named as people call the flower.
    \\
    \\Version 1.2, for the summer walks.
    \\
;

const poppy_first =
    \\# Poppy
    \\
    \\*Papaver rhoeas*. Four scarlet petals, often with a black spot at their base. May to July.
    \\
;

const poppy =
    \\# Poppy
    \\
    \\*Papaver rhoeas*. Four scarlet petals, often with a black spot at their base. May to July.
    \\
    \\Grows on disturbed ground: field margins, new verges and building sites. Its seeds wait in
    \\the soil for years until the ground is turned.
    \\
;

const poppy_mistake =
    \\# Poppy
    \\
    \\*Papaver somniferum*. Four scarlet petals, often with a black spot at their base. May to July.
    \\
    \\Grows on disturbed ground: field margins, new verges and building sites.
    \\
;

const cornflower =
    \\# Cornflower
    \\
    \\*Centaurea cyanus*. A ring of bright blue, frayed florets around darker ones. June to
    \\August, in cornfields that are not sprayed.
    \\
;

const daisy =
    \\# Daisy
    \\
    \\*Bellis perennis*. White rays, often tipped pink, around a yellow disc. Flowers almost all
    \\year, and closes at night and in rain.
    \\
    \\Leaves in a flat rosette that the mower passes over.
    \\
;

const daisy_edited =
    \\# Common daisy
    \\
    \\*Bellis perennis*. White rays, often tipped red, around a yellow disc. Flowers almost all
    \\year, and closes at night and in rain.
    \\
    \\Leaves in a flat rosette that the mower passes over.
    \\
    \\Grows in short grass everywhere: lawns, parks and grazed meadows, rarely in tall grass.
    \\
;

const daisy_kept =
    \\# Daisy
    \\
    \\*Bellis perennis*. White rays, often tipped pink, around a yellow disc. Flowers almost all
    \\year, and closes at night and in rain.
    \\
    \\Leaves in a flat rosette that the mower passes over.
    \\
    \\Grows in short grass everywhere: lawns, parks and grazed meadows, rarely in tall grass.
    \\
;

const clover =
    \\# Red clover
    \\
    \\*Trifolium pratense*. Round heads of pink-purple flowers over leaves of three, each with a
    \\pale chevron.
    \\
;

const clover_season =
    \\# Red clover
    \\
    \\*Trifolium pratense*. Round heads of pink-purple flowers over leaves of three, each with a
    \\pale chevron. May to September, a favourite of bumblebees.
    \\
;

const yarrow =
    \\# Yarrow
    \\
    \\*Achillea millefolium*. Flat clusters of small white flowers over feathery leaves that smell
    \\sharp when crushed. June to October.
    \\
;

const scabious =
    \\# Field scabious
    \\
    \\*Knautia arvensis*. Lilac pincushions on tall, hairy stems, July to September, on dry
    \\meadows and verges.
    \\
;

const glossary =
    \\# Glossary
    \\
    \\- **Disc floret**: one of the small flowers in the middle of a daisy's head.
    \\- **Ray floret**: one of the flowers around its edge, each with a single long petal.
    \\- **Rosette**: leaves that spread flat from one point at the ground.
    \\
;
