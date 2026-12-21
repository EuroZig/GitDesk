# A shell trims the address typed for a link

## What a person sees

**What happens now.** In an issue's description or a comment, the command Link opens a small
popover with a field for the address. On Return the spaces and tabs around what was typed are
taken off. With text selected, the selection becomes a link to the address, and an empty address
takes the link off it. With nothing selected the address is put in as the link's text, and an
empty one puts in nothing.

**What GitHub Desktop does.** It has no rich text of an issue, and gives no answer.

**What is decided.** It stays so, and it is the shell's: the popover is a field of the text view,
and what it takes off the ends of a typed address, and that an empty address is no link, is how
that field is read, as the place of the caret is.

**What it costs to undo.** Easy: the rule is two lines in a shell, kept nowhere.

## The machine and the types

- The core reads a link from the document the shell reports (`src/app/links.zig`,
  `src/markdown/`), with the address as it stands there. It relies on no trim: a link whose
  address holds a space is a link that may not open.
- No message carries the address by itself.

## Consequences

- To undo: easy, as above.
- Each shell with rich text trims by itself; they can differ in which white space they take off.
- [ADR 0229](0229-what-is-the-cores-and-what-is-a-shells.md) holds: no logic of the core reads
  the trim.

## Considered options

- **The popover sends the address to the core,** which trims it, makes the link and answers with
  the document. Refused: a new message of the C ABI and a round trip for an edit the text view
  makes in place, whose undo and selection would have to follow the core's answer.
- **The core trims the links of the reported document,** and the shell reads it back. Refused:
  the shell would replace text under the caret, and with nothing selected the text put in would
  differ from the link.
