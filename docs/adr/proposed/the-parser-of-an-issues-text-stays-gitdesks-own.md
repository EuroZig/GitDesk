# The parser of an issue's text stays GitDesk's own

## What a person sees

An issue's text and a comment are drawn as a document: paragraphs, lists with what their items
hold, quotes, code, tables, links. A paragraph written over three lines is one paragraph, an
item of a list holds its second line and a list within it, `\*` is a star, and
`<https://example.org>` is a link.

Read by markdownz as it stands, with what its branch `gitdesk` adds, the same text is drawn
otherwise: each line is a paragraph of its own, an item of a list is its first line alone, a
list with `*` or `1)` is plain text, a code block of indented lines or between `~~~` is text, a
backslash stays, an address in angle brackets and a link by reference are no links. The comment
of issue 633731b lists each difference.

GitHub Desktop draws no issue. Tower and GitHub's site read an issue's text as GitHub's
flavour of CommonMark, which is what GitDesk draws today.

**Recommended:** GitDesk keeps the parser it has in `src/markdown/`, and the todo that replaces
it (6e3bd51) is dropped. The five commits of the branch `gitdesk` of brodo/markdownz stand by
themselves and can still be offered to markdownz as pull requests.

**Why.** markdownz reads a text one line at a time. To read what GitDesk draws it needs
another reading of blocks and of inlines, which is GitDesk's parser moved into it: its nodes
change, and with them what its HTML renderer, its terminal renderer and its widget take. That
is no pull request markdownz is sure to take, and until it does the parser is kept in a fork
that shares little with its origin, which is more to keep than `src/markdown/` is now.

**What it costs to undo.** Nothing is stored otherwise: the text is Markdown before and after.
To take markdownz later, the document is built from its nodes in `src/markdown/markdown.zig`,
once markdownz reads CommonMark.

## The options

1. **Keep GitDesk's parser (recommended).** 6e3bd51 and its steps 0a58357 and 833d8cb are
   closed as not planned. ADR 0303 stands.
2. **GitDesk's reading of blocks and inlines is moved into markdownz,** on the branch
   `gitdesk`: `blocks.zig`, `inlines.zig` and `tables.zig` behind markdownz's nodes, its three
   renderers brought in line, then 0a58357 and 833d8cb as written. Some four steps in
   markdownz before GitDesk changes, and a fork to keep until markdownz takes them.
3. **Take markdownz's reading as it is.** What a person sees changes as above, `read_test.zig`
   is written again for it, and ADR 0303 is superseded: a text written on GitHub's site is
   drawn otherwise in GitDesk.

## The types

`src/markdown/` (`blocks.zig`, `inlines.zig`, `tables.zig`, `chars.zig`, `markdown.zig`,
`write.zig`) stays as it is under option 1. Under option 2 `markdown.zig` reads markdownz's
`Node` and `Element` with `sourceOf` and `elementSourceOf`, and `build.zig.zon` names
brodo/markdownz by the hash of a commit of the branch.
