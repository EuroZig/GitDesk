# meadow

A field guide to meadow flowers, in Markdown, for a walking club. Its releases are made the
way the team always makes them: work goes on in `develop`, and each release is prepared on a
branch of its own before it goes into `main`. Some edits to the guide are not committed yet.

1. The changes to `species/poppy.md` were a mistake. Put that file back as it was last
   committed, and leave the other changes as they are.
2. `species/cornflower.md` has been renamed to `species/centaurea-cyanus.md`, its Latin name.
   Commit that rename, and nothing else, in a commit of its own.
3. In `species/daisy.md`, keep the new paragraph on where daisies grow, but throw away the other
   edits to that file. Don't commit it yet.
4. The photographs of the guide are kept in a repository of their own, `server/meadow-photos.git`,
   in the same folder as this project's folder. Get a copy of it to work in, in a folder named
   `meadow-photos`.
5. Release 1.2 has been prepared. Finish it as the team's release workflow does: it goes into
   `main`, tagged `v1.2`, its changes are brought into `develop` as well, and the branch it was
   prepared on is removed.
