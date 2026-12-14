# markdownz reads an issue's text, with GitDesk's reading moved into it

## What a person sees

An issue's text and a comment are drawn as a document: paragraphs, lists with what their items
hold, quotes, code, tables, links. A paragraph written over three lines is one paragraph, an
item of a list holds its second line and a list within it, `\*` is a star, and
`<https://example.org>` is a link. Nothing of this changes: the text is read as
[CommonMark 0.31.2](https://spec.commonmark.org/0.31.2/) with GitHub's tasks, text struck
through and tables, as [ADR 0303](0303-an-issues-text-is-a-document-read-from-markdown.md)
decided.

## Decision

- **The library markdownz reads the text.** GitDesk depends on it as it depends on uim: by the
  URL of EuroZig/markdownz and the hash of a commit of its branch `gitdesk`, in `build.zig.zon`
  ([ADR 0313](0313-markdownz-holds-the-document-and-its-writer.md)).
- **GitDesk's reading of blocks and inlines is moved into markdownz,** on that branch: what
  `src/markdown/blocks.zig`, `inlines.zig`, `tables.zig` and `chars.zig` read becomes what
  markdownz's parser reads, with the tests that say so, and markdownz's renderers are brought in
  line with the nodes that change. markdownz read a text one line at a time before it (the
  comment of issue 633731b lists what it read otherwise).
- **The branch is one branch and one pull request** to EuroZig/markdownz, which the user opens
  and merges. Nothing is pushed to its `main`.
- **The document and its writer are markdownz's too**
  ([ADR 0313](0313-markdownz-holds-the-document-and-its-writer.md)): the document of ADR 0303 is
  built from markdownz's nodes, each block with the byte range of its source, and an edited
  document is written back. GitDesk has no parser of its own.

## Consequences

- To undo: `src/markdown/` gets its parser back from the history, `markdown.zig` reads it
  again, and `build.zig.zon` loses the dependency. Nothing is stored otherwise: the text is
  Markdown before and after.
- GitDesk builds against the branch until markdownz takes the pull request, and the branch is
  kept in line with `main` until then.
- A change to how a text is read is a change to markdownz, with a new hash in `build.zig.zon`.

## Considered options

- **GitDesk keeps the parser it has,** and markdownz is not used: nothing to move and no fork
  to keep, and a second parser of Markdown in Zig beside markdownz.
- **markdownz's reading as it was:** each line a paragraph, an item of a list its first line,
  no escapes, no autolinks. A text written on GitHub's site would be drawn otherwise in GitDesk.
