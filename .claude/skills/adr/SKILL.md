---
name: adr
description: >-
  The form of a proposal and of an ADR in GitDesk, and when each is written, accepted or
  superseded. Load before writing or editing a file in docs/adr/ or docs/adr/proposed/,
  before putting a choice that is hard to undo to the user, and before a commit message or a
  comment names an ADR by number.
---

# Proposals and ADRs

## Which finding needs one

A finding is sorted first (CLAUDE.md, "Decisions"). A choice is what is left: GitHub Desktop
and Tower differ where GitHub Desktop has none of it, GitDesk would do otherwise than they do,
or it is hard to undo.

- **A choice that is easy to undo is built as recommended** and named in its commit. It has no
  ADR and no proposal.
- **A choice that is hard to undo is proposed and waits:** a file in `docs/adr/proposed/`,
  named by its slug, with no number. When the user accepts it, it gets the next number and
  moves to `docs/adr/`. The numbers go on from the highest in `docs/adr/`.
- One that changes the format of a log, the settings a shell passes or what every world of the
  simulator implements is hard to undo. Such a proposal is put to the user by itself, and is
  built only after the user has read it and said yes to it.

## A proposal

- **It starts with what a person sees,** in the words of the app's screen and with no name of
  the code: what happens now, what GitHub Desktop and Tower do there, what is recommended and
  why, and what it costs to undo. The machine's and the types' names come after that. A
  proposal that can't be said so is a gap with one sensible fix.
- **A session that starts puts the proposals that wait to the user first,** the oldest first,
  before it proposes another.

## An ADR

- **It says what it costs to undo,** as the first of its consequences: "To undo: …".
- **What it relies on is tried before it is decided,** where that is what git or the compiler
  does: a test against git, or a spike on a small machine in uim's `test/`. The ADR links the
  test. Where the spike fails, stop and report.
- **It does not say whether it is built.** An issue with the label `decided` names each ADR
  that is decided and not built.
- **A decision found while building updates the ADR it changes, where that ADR was accepted in
  the milestone that builds it.** The ADR is edited to say what holds now, with no history of
  what it said before, and the commit that edits it names the change. A decision found while
  building an ADR of a milestone that is complete is a new ADR, as below. Either way, the choice
  is sorted as above first: one that is hard to undo is put to the user before the ADR changes.
- An ADR is edited where a fact in it was wrong.
- **When a decision of a milestone that is complete changes,** write a new ADR, give the older
  one the line "Superseded by [ADR NNNN](…)" under its title and nothing else, and bring the
  docs in line.
- **A change to a copy in `third_party/`** is in an ADR.
- **[docs/adr/index.md](../../../docs/adr/index.md) says what each ADR from 0001 to 0226
  said,** for a commit message or a comment that names one.

## An issue and its ADRs

An issue's relations name the ADRs it rests on, by their path, and `conflict` where it can't
be built as one stands.
