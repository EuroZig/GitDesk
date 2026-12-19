//! The fixed seeds of the simulation and the budget of each: those of the exploration of
//! test/simulation_test.zig and of the sessions through a host of test/hosted_simulation_test.zig,
//! which the probe for a planted fault runs too (test/mutant_probe_test.zig). They are fixed, so
//! that a run of `zig build test` repeats.

const world = @import("gitdesk_world.zig");
const S = world.S;

/// The seeds of the exploration `zig build test` runs, each on a thread of its own, and the budget
/// of each (docs/adr/index.md#0180). Each round leaves out features of its own, one in three none
/// (`uim.sim.Swarm`): such a round runs longer, as it leaves out `app.quit` and the actions that
/// leave a view, and reaches more in fewer rounds.
/// The budget is in messages, those a round replays up to its last turn too, so each seed takes
/// about as long: in rounds, a seed whose prefixes are long takes twice as long as the others. No
/// seed comes to the rounds. `zig build test -Dthin=N` prints the points fewer than N seeds
/// reached, the rounds and messages of each seed, the time and the memory at its peak.
/// The 32 seeds, 2 to 33, one for each core of the rented server, explore 2400000 messages each,
/// so that the full suite takes some 45 minutes, within the hour the server is billed by: in
/// 14306 to 17973 rounds a seed reaches 5771 to 6016 of the 6396 points, 6223 together.
/// `zig build test` builds it `ReleaseSafe`: there it takes 1740 s and 39942 s of CPU, holding
/// 9966 MiB at the peak (docs/adr/0243-the-simulation-runs-through-the-host-alone.md). Each seed
/// allocates from an allocator of its own, so that the seeds share no lock. At 900000 messages a
/// seed the 32 reach 6182 points together in 665 s.
/// One round in four is replayed through its message log on a fresh app core
/// (docs/adr/0249-a-value-says-what-a-log-holds-of-it.md): a replay costs about what its round
/// does, as the brief exploration takes 14 s with none, 17 s with one in four and 27 s to 30 s
/// with every round, so one in four adds about a fifth.
/// One round in two is directed (docs/adr/0282-an-exploration-has-directed-rounds.md): where
/// nothing in view is new, it heads by the machine's graph for a view where something is left.
/// Together the seeds reach so in 600000 messages what they reach in 900000 at random, and a
/// directed round replays less of its prefix, so the run is cheaper too.
pub const seeds = seeds: {
    var each: [32]u64 = undefined;
    for (&each, 2..) |*s, seed| s.* = seed;
    break :seeds each;
};

/// The seeds the probe for a planted fault explores (test/mutant_probe_test.zig): the first four,
/// whose results in results/ the probe's runs compare with.
pub const probe_seeds = seeds[0..4];
pub const budget: S.Budget = .{
    .rounds = 100_000,
    .messages = 100,
    .total_messages = 2_400_000,
    .directed = 2,
    .replay_every = 4,
};

/// The budget of each of the ten seeds of a day (`zig build test-sim-daily`), which share the four
/// cores of a runner of GitHub's.
pub const day_budget: S.Budget = day: {
    var b = budget;
    b.total_messages = 900_000;
    break :day b;
};

/// The seeds of the sessions through a host, 1 to `sessions`, and how many messages each chooses
/// before it sends a quit of its own. A session chooses `app.quit` once in `quit_weight` sends of
/// an action (docs/adr/index.md#0202): it runs a few hundred messages, and some reach their
/// budget.
pub const sessions = 128;
pub const session_budget = 400;
