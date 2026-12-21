# An area's menu item is offered where the sidebar lists the area

## What a person sees

**What happens now.** The menu bar has an item with a key for each area: Changes, History,
Stashed Changes, Issues, Reflog, Files, Authors and Refs. The sidebar lists fewer: Stashed
Changes has a row while the repository holds a stash, and Issues, Reflog and Refs while View
shows them. The item of an area the sidebar does not list is dimmed.

**What GitHub Desktop does.** It has two areas, Changes and History, and both are always there,
so it has no area to dim and gives no answer.

**What is decided.** An area's item of the menu bar is drawn as its row of the sidebar is: it can
be chosen where the event offers the action and the sidebar of the main view's model lists the
area, and is dimmed otherwise. A shell reads the list and applies no rule of its own beyond it.

**What it costs to undo.** Easy: the rule is one check in a shell's menu bar, kept nowhere.

## The machine and the types

- `area.select` carries the area as its payload (`t.AreaChoice`) and is offered while a
  repository is open. Whether an action is offered does not depend on its payload, so the machine
  withholds no single area.
- `t.Sidebar.areas` of a main view's `Chrome` lists the areas, in order; an area that is not
  listed has no item (`t.AreaItem`). It is what a shell draws the rows from, and what it enables
  the menu bar's items of the areas by.
- An area sent though it is not listed is no failure: the route of `area.select` shows the
  changes where the area's view can't be shown.

## Consequences

- To undo: easy, as above.
- The list of the sidebar is the one place that says which areas there are, for the rows and for
  the menu bar; [ADR 0229](0229-what-is-the-cores-and-what-is-a-shells.md) holds, as the list is
  the core's and a shell draws it.
- Every shell with a menu bar makes this check.

## Considered options

- **An action for each area,** each with a condition of its own, in place of the payload: the
  event alone would say what is dimmed. Refused: eight actions for one, and every sender of
  `area.select` changes, for an item the list already answers.
- **A condition that reads an action's payload,** in uim. Refused: it changes what an action is
  in the library, for this one item.
