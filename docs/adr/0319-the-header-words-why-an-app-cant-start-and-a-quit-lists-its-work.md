# The header words why an app can't start, and a quit lists the work it waits for

## What a person sees

**What happens now.** Two sentences the person reads are worded by the macOS shell, and no
other is:

1. *GitDesk can't start.* Where GitDesk can't make what runs behind its windows, an alert says
   "GitDesk can't start" and one sentence of five: "GitDesk's settings could not be read.",
   "There is not enough memory to start GitDesk.", "GitDesk could not start the work it does
   in the background.", "GitDesk could not be set up with its settings." or "GitDesk is put
   together wrongly." The words are GitDesk's, in English and German, but the shell picks the
   sentence: it knows the five reasons and which sentence each has, and for a reason it doesn't
   know it shows the line written for the log.
2. *Quit while work runs.* GitDesk waits for the work to end before it quits, and covers the
   window with what it waits for: the line of each piece of work, "Fetching origin…",
   "Pushing main…", one under the other, with the progress of the first. Each line is
   GitDesk's; the shell joins them, leaves out a piece of work that has no line, and picks
   whose progress shows.

Beside them, where GitDesk stops working, the alert says "GitDesk stopped working" and then the
line written for the log, in English, which is no sentence for a person.

**What GitHub Desktop and Tower do.** Neither has a core behind a shell of its own on each
platform, so neither has the question: it is one of the library GitDesk is built on, which is
written for other apps too, an eBook reader on iPhone and iPad among them.

**What is decided.**

- *Why the app can't start, and why it stopped, are the app's words, and the shell picks none.*
  The app writes, beside its other words, one sentence for each reason the library gives why
  it can't start, and one for each reason the library gives why it stopped, in each language it
  speaks. The shell asks for the sentence of the reason in the person's language and shows it.
  The person sees the same alert as now, and after a stop a sentence of GitDesk's in their
  language in place of the log's line, which stays in the log. A reason the library adds later
  doesn't build until the app words it, so there is no reason a shell doesn't know.
- *A quit lists the work it waits for, and the library adds nothing for it.* The window shows a
  heading of GitDesk's, such as "GitDesk quits once this work is done:", and under it a row for
  each piece of work, its line and its own progress, as the pill of the work that runs beside
  the person lists it. A piece of work with no line shows no row there, as it shows none
  beside the person. The rows are a list the shell draws, as it draws every list, and no
  sentence it composes.

**Why.** The first is wording: which sentence a reason has is a rule, and each shell that
holds it holds a copy, the iPhone's and the Windows' shell as the Mac's, with a fallback that
shows a person the log. The library already writes the app's words into the header the shells
read, for its texts and the cases of its enums; the reasons of a failure are cases of the
library's own enums, so the app words them as it words the cases of its own. The second is
layout: the lines are the app's already, and one sentence made of them would lose the progress
of every piece of work but one, ask each app to word a list of any length in each language,
and add to every event a text that an app on iPhone or iPad, which never quits, never shows.

**What it costs to undo.** The first changes the shape of the header and the form of a
machine: every app on the library that speaks a language writes the two sets of words, and
every shell calls the two functions. Undoing it means each shell words the reasons again and
each app drops its words. Nothing is saved or logged, so no file on disk changes. The second
changes no library and nothing on disk: a shell's drawing, undone in the shell.

## The library and the types

### The words of the core's two failures

- The machine's format gains `core_failures` (`uim.Machine.core_failures`, `src/def.zig`), a
  type of the project's that declares
  - `pub fn created(kind: uim.abi.CreateFailureKind, language: Language) []const u8`, why
    `app_create` made no core, and
  - `pub fn failed(reason: uim.runtime.Failed.Reason, language: Language) []const u8`, why the
    session failed (`APP_EVENT_FAILED`).

  A machine that names `languages` declares both; one with no language declares neither, and
  its shell shows `text` and `cause`. Each is a `switch` over the library's enum, so a kind or a
  reason the library adds is a compile error of every project until it words it.
- The check of the machine (`src/check.zig`) refuses a type that lacks one, that declares one
  of another signature, or whose word for a case in a language is no text, as it refuses an
  enum's words (`wordProblem`).
- The header (`src/header.zig`) writes, beside `app_text` and the words of the enums:

  ```c
  /* NULL for a value that is no kind or no language */
  static inline const char *app_create_failure_text(app_Language language, app_create_failure_kind kind);
  /* NULL for a value that is no reason or no language */
  static inline const char *app_failed_text(app_Language language, app_failed_reason reason);
  ```

  each a `switch` per language, written at compile time from the project's words, as
  `app_<Enum>_text` is. A shell reads them with no core, as it reads `app_text`. The names are
  checked with the header's other names.
- `app_create_failure.text` and `app_failed.cause` stay: the sentence for the log.
- Tried in
  [uim/test/typed_test.zig](https://github.com/EuroZig/uim/blob/main/test/typed_test.zig) and
  [uim/test/check_test.zig](https://github.com/EuroZig/uim/blob/main/test/check_test.zig):
  a type beside a machine words every case of `uim.abi.CreateFailureKind` and of
  `uim.runtime.Failed.Reason` in two languages; a type whose word takes no language, or that
  lacks one, is found before a header is written; the two functions are written from it at
  compile time. The C they make, with the header's enums, compiles as C99 with
  `-Wall -Wextra -Werror`, returns the German and English sentences and `NULL` for a kind out
  of range.
- uim's docs: `docs/ui-machine-format.md` section 1 and 1.3, `docs/architecture.md` section 6.5
  ("Words" and the create), and `docs/shells.md` sections 2 and 4, where a shell shows the
  word of the kind and of the reason, and writes `text` and `cause` to the platform's log.

### The quit's list

- uim changes no code. `docs/shells.md` section 13 says that while `quit` is
  `APP_QUIT_WAITING` a shell draws each entry of `running` that has a `doing` as a row, with
  its progress (`app_progress_as_<Type>`), under a heading of the app's, a text of the machine,
  as it draws the calls beside the person (section 9), and nothing to cancel.

### In GitDesk, once uim has it

- `src/machine.zig` names `.core_failures`, a type in `src/types/` whose words are those of
  `core_not_created_*` in `src/words/en/machine.zig` and `src/words/de/machine.zig`, which
  leave `texts`, and a sentence for a stop. `core_not_created_title` and `core_failed_title`
  stay texts.
- `shells/macos/Sources/GitDesk/main.swift` shows `gd_create_failure_text(language, why.kind)`
  and drops its `switch`; `Windows.swift` shows `gd_failed_text(language, reason)` and logs the
  `cause`.
- `texts` gains the quit's heading; `Values.swift` gives the overlay the rows of `running` in
  place of `busy`'s joined lines and the first call's progress, and the overlay draws them as
  [docs/ux/macos-conventions.md](../ux/macos-conventions.md) draws the calls beside the
  person.

## Consequences

- To undo: each shell words the kinds and the reasons again in a `switch` of its own, and each
  project drops `core_failures`; the header loses two functions. The quit's rows are the shell's
  and undone in it.
- Every machine of uim's tests that names `languages` gains a `core_failures` type.
- A kind of a failure is worded by the app only: the project's `create` failing with an error of
  its own is the kind `project`, with one sentence, and the error's name is in `text`.
- The library still words nothing: the header holds what the app wrote, in the app's languages.

## Considered options

- **Leaving both to the shell.** Refused for the reasons of a failure: each shell holds the
  same rule, and a fallback that shows the log's line to a person. Taken for the quit, as above:
  the list is layout, and its lines are the app's.
- **The reasons' words as texts of fixed names,** `create_failure_settings` and the others in
  the machine's `texts`. No new field of the format, but the library would read texts by names
  the app spells, a missing one or a new kind found by a check of names and not by the
  compiler's `switch`, and the header's function would join `texts` to an enum by its name.
- **The words optional for a machine that speaks.** A machine could leave them out and its
  shell word the kinds. Refused: no shell could rely on the functions, and the rule would stay
  in the shells of every app that leaves them out.
- **`app_create` writes the person's sentence,** in a language its settings or a new argument
  name. Refused: the settings are what may have failed, the signature of `app_create` and the
  struct a shell passes change, and a shell already picks the language for every other word.
- **A function of the core's library in place of one of the header.** The same words, but
  every machine exports the same symbols today, and a shell then needs the library loaded to
  word why it isn't; `app_text` is the header's for the same reason.
- **Words for each error of the project's `create`.** The project's errors cross as their
  names in `text`; a sentence per error would make the project's errors part of the ABI. One
  sentence for the kind `project` says what a person can act on.
- **The reasons of a create alone,** without why the session stopped. Smaller, as the issue
  asked, but the alert of a stop would still show the log's line to a person, a gap of the same
  kind that the same type closes.
- **The quit as one text,** a hook of the app core, `quitting(arena, running)`, whose result a
  shown event carries for the overlay. Refused: one text keeps the progress of no piece of work
  or of one the shell picks; each app words a list of any length in each language; every shown
  event and every shell's struct of it gains a field, which an app on iPhone or iPad, which
  never quits, never fills.
- **The quit as an entry of `running`,** a call of its own whose `doing` the app words. Refused:
  the runtime would make a call no operation made, which every count and relation of the calls
  in flight would have to pass over.
