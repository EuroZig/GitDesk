# quarry

A Python tool that reports on the benches of our quarries. Several people have worked on it
for some weeks, and some of what they did is to be found again in its history.

1. Some time ago someone wrote down, in a commit's message, why the cache is cleared at
   midnight. Put a tag `cache-note` on that commit, so that it is easy to find again.
2. Aiko Sato has left the team, and her last piece of work is to be reviewed. Make a branch
   `review/aiko` that starts at the newest commit Aiko Sato made.
3. The last change to `config/sites.toml` broke the nightly import. Put that file back as it
   was before that change, keep every other file as it is now, and commit it.
4. Nobody remembers why the depth limit in `quarry/limits.py` is 42. Make a branch
   `ask/max-depth` that starts at the commit that set the line `MAX_DEPTH = 42`, so that its
   author can be asked.
5. Yesterday `main` had a commit "Estimate the volume of each bench", and it was lost when
   `main` was reset by mistake. Bring it back onto `main`, after the work that is there now.
