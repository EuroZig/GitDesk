# beacon

The controller of a lighthouse, written in Ruby. It is shared with colleagues through a server
repository, in the folder `server/beacon.git` beside it, and `main` here is the same as there.
Some changes are under way and not committed.

1. The newest commit of `main` is release 2.1.0. Mark it as `v2.1.0`, here and on the server.
2. The change to `lib/beacon/schedule.rb` is unfinished. Put it aside, so that it can be picked
   up later, and leave the other changes as they are.
3. Photographs make the repository large. Commit the new photograph
   `assets/photos/north-light.jpg` so that git stores it with Git LFS, and so that every
   `.jpg` added from now on is stored that way too.
4. Bring the retries from the branch `feature/retry` into `main` as one single new commit,
   without the branch's separate commits in `main`'s history.
5. A colleague sent a fix as the file `incoming/0001-Fix-the-beam-timer.patch`. Apply it to
   `main` as the commit she made, with her name on it.
