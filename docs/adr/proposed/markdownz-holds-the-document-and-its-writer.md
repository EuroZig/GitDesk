# markdownz holds the document of a text and its writer

## What a person sees

An issue's text and a comment are drawn as a document: paragraphs, lists, quotes, code, tables,
links. A person edits it as rich text, and what is saved is Markdown in which every block that
was not touched is as it was, byte for byte. Nothing of this changes.

GitHub Desktop and Tower edit no Markdown as a document, so neither answers where its code
lives. What is recommended is that all of it, from the tree markdownz reads to the Markdown
written again, becomes a part of markdownz, and that GitDesk keeps only what is about issues.
A second app on uim and GitDesk's shell for the terminal then get the document and its editing
from the library, and GitDesk's own tests of it become the library's.

To undo it, the four files come back to `src/markdown/` from the history and `build.zig.zon`
names the commit before. Nothing is stored otherwise: a text is Markdown before and after.

## What is there

- markdownz reads a text into a tree of nodes (its module `markdown`), and renders the tree as
  HTML (`markdown-html`) and for a terminal (`markdown-term`). It writes no Markdown.
- GitDesk's `src/markdown/` goes on from the tree, in 2400 lines and 1560 of tests:
  - `markdown.zig` flattens the tree into a document, a list of blocks with runs of styled text,
    each block with the bytes of its source, and makes opaque what the document has no block for;
  - `runs.zig` reads a block's inlines as runs;
  - `unsure.zig` tells what the reading is not sure GitHub reads so, which is opaque too;
  - `write.zig` writes a document as Markdown, a block as its source or anew in one spelling,
    and `markdown.write` reads each attempt again and writes anew what doesn't read back.
- The document's types, `Document`, `Block` and `Run`, are the machine's (`src/types/documents.zig`),
  which the shells draw through the C functions. A run names what it refers to, an issue, a
  person, a path or a commit, which `src/app/references.zig` sets and no reading does.
- The writer can't be taken from the reader: it reads what it wrote, with the same reading and
  the same rules of what is opaque, to know that a block reads back as it is.
- [ADR 0311](../0311-markdownz-reads-an-issues-text.md) says GitDesk keeps the document and its
  writer, and fetches the branch `gitdesk` of the fork brodo/markdownz, ten commits on
  markdownz's `main`. markdownz's home is EuroZig/markdownz, which git-native-issuez fetches its
  `main` from. That repository has no branch `gitdesk`.

## Recommended

- **markdownz gets a fourth module, `markdown-document`,** beside `markdown-html` and
  `markdown-term`, which imports `markdown` alone. It holds a document of its own, with blocks
  and runs shaped as GitDesk's are, the source of each block, the reading of a text into it, and
  the writer with its reading again: what `markdown.zig`, `runs.zig`, `unsure.zig` and `write.zig`
  hold, with `read_test.zig` and `write_test.zig`. It holds no name of GitDesk and none of an
  issue.
- **What is opaque is the library's rule, in two parts.** What the document has no block or run
  for is always opaque, since the writer could not write it. What the reading is not sure GitHub
  reads so is opaque by an option of the reading, on by default, which GitDesk leaves on.
- **GitDesk keeps the machine's types and what is about issues.** `src/types/documents.zig`
  stays as it is, so the C functions and the shells don't change. `src/markdown/` becomes one
  file that copies markdownz's document into the machine's and back, a run's reference left
  `none` one way and dropped the other. `src/app/references.zig` names the references as it
  does.
- **GitDesk fetches markdownz from EuroZig/markdownz.** The branch `gitdesk` is pushed there
  with the new module, `main` is not touched, and `build.zig.zon` names a commit of the branch
  until the user merges its pull request, and a commit of `main` after. Accepting this proposal
  allows that push of the branch; the pull request is the user's to open and merge.
- **ADR 0311 is brought in line,** in the commit that accepts this: its line on the document and
  its writer, and the repository GitDesk fetches.

## Consequences

- To undo: `markdown.zig`, `runs.zig`, `unsure.zig` and `write.zig` come back from the history
  with their tests, the file that copies is deleted, and `build.zig.zon` names the commit of
  markdownz before. The module may stay in markdownz unused.
- A change to how a text is read, written or held opaque is a change to markdownz, with a new
  hash in `build.zig.zon`, tried first with `zig build <step> --fork=~/repos/markdownz`.
- The document is copied once more on each reading and each writing, a text of an issue at a
  time.
- markdownz's document and the machine's are two types of one shape. A field added to one is
  added to the other, and the file that copies fails to compile until it is.
- The library's tests run in markdownz's `zig build test`, and GitDesk's fast tests keep the
  journeys and the tests of the copy and of the references.

## Considered options

- **The writer alone moves, as a renderer of markdownz's tree** beside the one of HTML: nodes
  in, Markdown out in one spelling. It is the smallest part of what GitDesk has: the writer's
  work is to keep a block's source and to read again what it wrote, both of which need the
  document and the sources of its blocks. GitDesk would keep nearly all of the code and build
  nodes from blocks to use it.
- **The machine uses markdownz's types,** with no copy. The machine would import a library that
  reads text, the shells' C types would be a library's to change, and a run's reference, which
  is GitDesk's, would have no place.
- **The rules of what GitHub may read otherwise stay in GitDesk,** given to the library as a
  function. The writer reads again with them, so every call would carry them, and another app
  that writes for GitHub would write them a second time.
- **ADR 0311 as it stands:** nothing moves. A second app on uim copies `src/markdown/`.
- **The fork brodo/markdownz stays what GitDesk fetches.** GitDesk and git-native-issuez would
  build against two repositories of one library.
