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
/// reached, the rounds and messages of each seed, the time and the memory at its peak. 900000
/// messages a seed, in 5424 to 6203 rounds, reach 5492 to 5717 of the 6384 points, 6012
/// together, the same rounds and points in Debug and in `ReleaseSafe`. `zig build test` builds it
/// `ReleaseSafe`: there it takes 533 s and 1684 s of CPU on the rented server's 32 cores, holding
/// 158 MiB at the peak, and 305 s and 1166 s on an M1 Pro; in Debug, 2729 s and 10259 s on the
/// rented server (docs/adr/0243-the-simulation-runs-through-the-host-alone.md).
/// More seeds of fewer messages took no less time there in Debug: 32 seeds of 450000 reach 6021
/// points together, 14 of the four's among those they miss, but took 7082 s against the four's
/// 6466 s, as each of 32 threads there runs at about half the speed of one of four (36f292e;
/// a1807ca for 8 and 16 seeds).
/// One round in four is replayed through its message log on a fresh app core
/// (docs/adr/0249-a-value-says-what-a-log-holds-of-it.md): a replay costs about what its round
/// does, as the brief exploration takes 14 s with none, 17 s with one in four and 27 s to 30 s
/// with every round, so one in four adds about a fifth.
/// One round in two is directed (docs/adr/0282-an-exploration-has-directed-rounds.md): where
/// nothing in view is new, it heads by the machine's graph for a view where something is left.
/// Together the seeds reach so in 600000 messages what they reach in 900000 at random, and a
/// directed round replays less of its prefix, so the run is cheaper too.
pub const seeds = [_]u64{ 2, 3, 4, 5 };
pub const budget: S.Budget = .{
    .rounds = 20_000,
    .messages = 100,
    .total_messages = 900_000,
    .directed = 2,
    .replay_every = 4,
};

/// The seeds of the sessions through a host, 1 to `sessions`, and how many messages each chooses
/// before it sends a quit of its own. A session chooses `app.quit` once in `quit_weight` sends of
/// an action (docs/adr/index.md#0202): it runs a few hundred messages, and some reach their
/// budget.
pub const sessions = 128;
pub const session_budget = 400;
