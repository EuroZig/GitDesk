# A placeholder in a template names the values it takes

## What a person sees

**What happens now.** A commit template marks what the person fills in with placeholders, drawn
as pills: Conventional Commits starts with `type`. The pill takes any text. Which types there are
stands in the template's comments, which a pick takes out, so the person has to know them while
they write.

**What GitHub Desktop and Tower do.** GitHub Desktop has no commit templates. Tower's help
(*Commit Templates*) names no placeholder and no values for one. Xcode, whose form a placeholder
has, has no values either.

**What is recommended.** A placeholder may have a list of values.

1. *Filling in.* When a placeholder with values is selected, by the pick of the template, Tab or a
   click, its values open in a list under it, the list the form completes words with. The arrows
   and Return, or a click, put one in its place, and the next placeholder is selected, so a pick
   of Conventional Commits, `fix`, Return, goes on at the scope. Typing narrows the list. The pill
   has a small chevron, which tells it from one without values.
2. *Another text is taken too.* A text typed that is none of the values stays, as the message is
   the person's and they can edit it after any pick.
3. *The settings.* In the pane Templates, under the Message, the placeholder selected in it shows
   its values in a list with + and −, where they are added, renamed, removed and moved. With no
   placeholder selected the list is dimmed and says to select one.
4. *Where they are kept: in the template's text,* after the placeholder's name, each behind a
   `|`: `<#type|feat|fix|docs#>`. The pill shows `type` alone, in the settings and in the form, and
   the list in the settings writes the text. They can be typed in the Message as well, and git's
   own template file can have them.

The starter, Conventional Commits, gets the eleven types its comments name as the values of
`type`, `feat` and `fix` first. A saved template whose text is the starter's as it was, unchanged,
is read as the new starter; any other is left as written.

**What it costs to undo.** The fourth point is hard to undo: the form is in the texts of the
templates the person saved, in `state.json`, and in git's template files. The others are kept
nowhere and are easy to undo.

## The machine and the types

- `forms.placeholders` (`src/app/forms.zig`) reads the name up to the first `|` and the values
  after it, each trimmed, an empty one and one there twice left out. `t.Placeholder` gets `values`.
- The commit form's model offers the values of the placeholder the selection is on as a
  `t.Completion` of a kind of its own, so a shell draws the list it has.
- The settings' form of a template gets actions that add, rename, remove and move a value of the
  placeholder selected, each of which writes the Message again.
- `withStarterOfNow` (`src/exec/store.zig`) reads the starter's former text, in each language, as
  the starter.

## Consequences

- To undo: hard, as above: `|` and the values are in the saved templates' texts.
- A placeholder whose name holds a `|` now is read as a name and values.
- A value holds no `|`, no `#>` and no line break: the settings take none of them.
- A GitDesk without values shows the pill as `type|feat|fix`, and it is filled in by typing.
- Two placeholders of one name each have values of their own.

## Considered options

- **The values kept beside the text,** a list for each name in the template's saved state. The
  text stays short, but git's template can have none, and a placeholder renamed in the Message
  loses its values or leaves them behind.
- **A list of values shared by all templates.** One edit changes every template, but a template
  can't be read by itself, and few templates share a placeholder.
- **Only the values taken,** a commit refused for any other. The placeholder is gone from the
  message once it is filled in, so GitDesk would have to keep where it was, and a type used once
  would mean a visit to the settings.
