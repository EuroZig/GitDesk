# harbor

A small C library that reads tide tables. The tables and the test framework it uses are
repositories of their own, kept inside it in the folders `data` and `vendor/unity`. A release,
2.4, is being prepared on a branch of its own, and some work on `main` is half done.

1. Every build leaves its output in the folder `build`, which then shows up among the changes.
   Make git ignore that folder, for everyone who works on the project, and commit that.
2. Commits I make in this project are to be made as "Sam Okafor", with the address
   `sam.okafor@harbour-office.example`. My other projects are to keep the name and address
   they have.
3. The tide tables in `data` were switched to an older version while testing something, and
   now differ from the version the project records. Put them back to that version.
4. The release 2.4 needs a fix: `src/format.c` says "Hight water" where it means "High water".
   A colleague made that fix as a commit of its own, on the branch `fix/high-water`. Bring that
   commit onto `release/2.4`, in a second working folder of the project, so that the half-done
   work on `main` stays where it is, untouched.
5. The test framework in `vendor/unity` has been moved to its newer version, 2.6, to try it,
   and the tests pass with it. Make the project use 2.6 from now on, in a commit of its own.
