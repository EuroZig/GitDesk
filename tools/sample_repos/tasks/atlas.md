# atlas

A command line tool in Rust that measures distances on a map. Its history has never been
shared with anyone, and before it is, it is to be tidied up.

1. The last commit, "Add the --units option", left out its test, `tests/units.rs`, which is
   there but not committed. Put the test into that commit, rather than into a new one.
2. The change to `src/geo.rs` that is not committed fixes a mistake of the commit "Compute the
   distance between two points". Make it part of that commit, so that the history has no
   commit with the mistake and no separate commit of the fix.
3. The three commits "WIP parser", "WIP parser more" and "Fix parser typo" are one piece of
   work. Make them a single commit with the message "Parse coordinates in degrees and
   minutes".
4. The commit "Bump the version to 0.3.0" was made too early. Move it so that it is the
   newest commit of `main`, after the work it releases.
5. The branch `feature/gpx-export` was started from an old state of `main`. Bring it up to
   date, so that its commits come after the newest commit of `main`, without a merge commit.
