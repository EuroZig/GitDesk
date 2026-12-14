# Each language is a table of the core's words, picked by the language macOS gives the app

## What a person sees

**Now.** GitDesk speaks English, whatever language the Mac is set to. Every word of its own is
English: the titles, buttons and explanations of its views, the names of the panes of the
settings, the commit button ("Commit 3 files to main"), the banner of a merge that waits, the
notices, what a busy overlay says a call is doing, and why a dimmed button can't be clicked. A
count says "1 file" and "3 files" and is written in digits with no separator ("12345 commits").
A time is "just now", "5 minutes ago", "3 hours ago", "6 days ago", and from seven days on a
date and a time in digits, "2026-11-17 14:03". No month or day is named by its word anywhere.
What git says when it fails is English too, as GitDesk runs git in the C locale to read it. The
menus of the system (the app menu's Services and Hide GitDesk, Edit, Window, Help's search) are
English as well, as the app declares no language but English.

**What GitHub Desktop and Tower do.** GitHub Desktop speaks English alone: its maintainers
answered the request for a translation (desktop#8289, 2019) that they lacked the time for it, and
the issue is closed. It formats dates, times and numbers by settings of its own: a date format
(by default "Nov 17, 2026"), a time format of 12 or 24 hours and the separators of a number,
whose defaults follow the country the system names (`formatting-preferences.ts` of
`desktop/desktop`); its relative times are English ("3 hours ago", `formatRelative` with
`en-US`). Tower's help names no language of the app but English, and listings of it disagree;
that it has none other is not confirmed. Neither answers how a second language is held, so this
is a choice.

**What is recommended.** GitDesk speaks the language macOS gives it: English or German first,
English for any other. A person picks it where macOS picks a language for every app: the order
of the preferred languages in System Settings › General › Language & Region, or the language of
GitDesk alone under Applications on the same pane, which macOS offers for an app that has more
than one. GitDesk's own settings have no language: the menus of the system follow macOS's choice
and can't follow one of GitDesk's, so a setting of its own would put German views under English
menus. The language is read when GitDesk starts, as macOS asks an app to be started again for a
new one.

- **Every sentence is whole in each language.** A sentence with a name or a count in it is
  written once per language with its place for the value, so German can put the branch first:
  "Commit 3 files to main" is "3 Dateien auf main committen". A sentence that counts has a form
  per count the language tells apart, one and more in English and German, each a whole sentence,
  not a noun put into an English one. A list of names ends with the language's "and": "v1, v2
  und v3". Quotation marks are the language's: “main” in English, „main“ in German.
- **A count is written as the language writes it:** "1,234 commits" in English, "1.234 Commits"
  in German. This changes English, which writes "1234" now. A number that names something, a
  year, a line or a port, is not grouped.
- **Dates and times stay digits, "2026-11-17 14:03", in every language,** as they are now; how
  long ago is a sentence of the language: "vor 3 Stunden", "gerade eben".
- **What git says stays git's words**, English after a German sentence: "Pull nicht möglich:
  fatal: …". GitDesk reads git's messages, and reads them in the C locale.
- **GitDesk has no word missing in a language.** A language is added with every word of it, and
  the app is not built while one lacks: no English shows up in a German window.

**What it costs to undo.** The language is a value of the settings the app starts its core with,
which every shell passes and every recorded session's first line holds; and the words of the
header that a shell reads with no event, which are constants now, become words picked by a
language. Undone, the value leaves the settings and the header again, and the tables of each
language are folded back into English.

## The texts today

Every text is English, written where it is made. A text reaches a shell one of four ways
([ADR 0229](0229-what-is-the-cores-and-what-is-a-shells.md), section Wording):

| Way | Where | How many |
|---|---|---|
| A constant of the machine's `texts`, `GD_TEXT_<name>` of the header | `src/texts.zig` | 330 constants; the macOS shell reads 284 of them, at 427 places |
| A word of a case of an enum or a union, `gd_<Enum>_<word>(value)` of the header | `text`, `help` and `label` of the types in `src/types/` (8 files) | 26 functions with some 170 cases worded, 24 of them the labels of the fields of a form; the shell calls them at 40 places |
| A text with values, built by the app core into a view model | `src/app/texts.zig` and 19 files of `src/app/texts/`; the hints and errors of the forms in `src/app/forms.zig`; the names of a new template, group and tool in `src/app/shared.zig` | 188 functions and 52 constants, some 1,400 literals; some 40 in `forms.zig` |
| What a call in flight is doing, the hook `doing`, and why an action is withheld, the hook `whyNot` | `doing` of `src/app/texts/calls.zig`, `src/app/texts/withheld.zig` | some 200 literals of `doing`, 22 functions of `whyNot`; counted in the row above |

- **Plurals:** `plural(count, one, more)` of `src/app/texts/words.zig` picks a noun put into an
  English sentence, at 43 places in 12 files: "{d} {s} ago" with "minute" or "minutes".
- **Lists of names:** `listed` joins them with ", " and " and ", at 27 places.
- **Numbers:** `{d}`, digits with no separator.
- **Dates:** `src/app/texts/times.zig` computes the day itself (`civil`) and writes
  "2026-11-17 14:03" and "2026-03-02"; ages are "3 hours ago" by
  [ADR 0152](index.md#0152). No name of a month or a day.
- **Title case:** `expectTitleCase` holds titles to English title case, at 23 places.
- **git's messages:** the executor runs git with `LC_ALL=C` and `LANGUAGE=C`
  (`src/exec/git.zig`), and a notice puts git's cause after the app's sentence.
- **The header:** uim writes `texts` as `#define GD_TEXT_<name> "…"`, and each word of a case as
  a `static inline` function with a `switch` of string literals (`src/header.zig` of uim). Both
  are fixed when the header is written, so neither can change with a language.
- **Tests that check wording:** the 45 journeys of `test/` compare texts at some 1,630 places
  with a literal, some 590 of them sentences or labels, and name `texts.` at 44; the unit tests of
  `src/` at some 430; `shells/macos/smoke.sh` at some 20. The shell's source test lists the
  platform's words a literal of the shell may hold.

## Decision

### The words of each language

- **A language is a case of `Language`, an enum of the machine's types:** `english` and
  `german`. A language is added as a case, with all its words in the same step.
- **Each text has an id, a name declared once, and no string is a key.** English is the
  reference: `src/words/en/<area>.zig` declares the type of the area's words, a field per text
  with a comment that says what it is for, and its English value, `en`. The areas are those of
  `src/app/texts/`, and `machine` for what `src/texts.zig` holds now. `src/words.zig` puts the
  areas together as `Words`, and the id of a text is its field. `src/words/de/<area>.zig` holds
  the German value of the same type.
- **A text with values is a format of the language with named places:**
  `"Commit {[count]d} files to {[branch]s}"`, `"{[count]d} Dateien auf {[branch]s} committen"`.
  The app core formats it with one function, `say(a, language, id, values)`, which switches over
  `Language` with `inline else`, so each language's format is compiled against the same values:
  Zig refuses a place with no value, and a value no place takes, at compile time.
- **A plural is a whole sentence per category of the language,** `Plural` with `one` and `other`
  for English and German, picked by the language's rule of [CLDR](https://cldr.unicode.org)'s
  categories, a function of the language in `src/words.zig`. A language with more categories
  (`few`, `many`) gives `Plural` its fields, null for the languages that lack them, and a test
  holds each language's plurals to the categories its rule returns. `plural(count, one, more)`
  is deleted.
- **A list of names, quotation marks and the grouping of a count are words of the language:**
  `listed` reads the language's "and", `commitName` its marks, and a count passed as `Count` is
  written with the language's separator of thousands ("," English, "." German). A plain number
  is not grouped.
- **The words of a case are a table of each language that takes its enum:**
  `src/words/<lang>/types/<file>.zig` holds, per word of an enum of `src/types/<file>.zig`, a
  function `fn (comptime E: type) Cases(E)` that returns the language's word of each case,
  `Cases(E)` being `std.enums.EnumFieldStruct(E, []const u8, null)`; a field of a form has its
  label so too. The enum's word is one line, `words.word(E, words.in(language).types.<file>.<table>(E),
  value)` under an `inline else` over `Language`, so every language's table is compiled against
  the enum. A case with no word is `missing struct field` at the table that lacks it, a misspelt
  case `no field named …` there. The enum hands itself to the table, so `src/words/` imports
  nothing of `src/types/`, and the two don't tangle, as a table that imports the enum would. A
  test of `src/words.zig` reads every case of every language, at run time and at compile time
  as uim's header does, and holds each language's files to English's declarations. Tried in a
  spike on Zig 0.17.1, with the messages above.
- **Dates stay as they are,** digits in every language; the ages and "Last fetched …" are
  plural sentences of the language.
- **Title case is English's:** `expectTitleCase` checks the English texts alone.

### A word a language lacks

- **The build fails.** A language is a value of the area's type, which has no default: a field
  left out is `missing struct field`, a place with no value is `too few arguments`, one no value
  fills `no argument with name`, and a value no place takes `unused argument`. Each holds for
  every language, as `say` compiles every language's format. Tried in a spike: a struct per
  language, a format with named places and an `inline else` over the language, which refused a
  missing field and an unused value as above.
- **No word falls back to English at run time.** A translation is written whole, by the step
  that adds the language.

### A text of no language

- **The source holds no word outside the tables.** A test of the layers' rules
  (`tools/layers.zig`) reads `src/` but `src/words/`, `src/exec/`, `src/syntax/` and
  `src/markdown/`, and fails, naming the file and the line, on a string literal of two words of
  letters that its list doesn't name, as the macOS shell's source test does for the shell.
- **The simulation explores in German,** and an invariant reads each string of each view model,
  `running` and `withheld` an event carries: once the values the world made are taken out (the
  names of branches, files and people, messages, what the fake git says), it holds no word that
  English's texts have and German's lack. It finds a text a function builds at run time, such
  as one from an enum's name.
- **The journeys stay English,** as they check wording; the fast tests run them in English and
  the exploration in both languages.

### Where the language comes from on macOS

- **The settings the shell creates the core with have the language:** `CoreSettings.language`,
  a `Language`, `gd_Language` of the header, `english` where a log recorded before it has
  none. It doesn't change while the core lives. It is the platform's, as
  [ADR 0229](0229-what-is-the-cores-and-what-is-a-shells.md) says of what a shell passes:
  macOS's choice for the app, not a setting of GitDesk's.
- **The macOS shell reads it from `Bundle.main.preferredLocalizations.first`,** which macOS
  picks from the person's preferred languages, or the language set for GitDesk alone, among
  those the app declares (`CFBundleLocalizations` of `Info.plist`, and a `de.lproj`). `de` is
  `german`, and anything else `english`. A test of the shell holds the localizations the bundle
  declares to the cases of `gd_Language`.
- **The shell passes the same language to the words of the header** it reads with no event,
  and its own words, the platform's, come from its string catalog in that language (issue
  96de4ba).

### The header and uim

uim, a library with no GitDesk in it, gets languages, as a step of its own (skill `uim-change`):

- **A machine names its languages**, an enum, and its `texts` is a table per language of one
  type, checked as the texts are now (UTF-8, no zero byte) for each language.
- **The header writes the texts as ids and tables:** `GD_TEXT_<name>` becomes a case of
  `gd_text`, a `static const char *const` array per language, and
  `static inline const char *gd_text(gd_Language, gd_text)`. A shell can read a text before the
  first event and with no core, as the alerts of a core that wasn't created do now.
- **A word of a case takes the language:** `gd_<Enum>_<word>(gd_Language, value)`, a `switch`
  per language. The library checks every word of every language.
- A machine of one language names an enum of one case. The second app on uim, the reader of
  eBooks, gets its languages the same way.

## Steps

In this order; each step's files counted now, to be named in its issue.

1. **uim: languages of a machine** (`uim`): `def.zig`, `check.zig`, `header.zig`, the docs of
   the format and of the C ABI, its tests and the header test's expected header: some 8 files.
2. **The language in the settings and the machine's words by it** (`core`, fans out): uim
   taken; `Language` with `english` alone; `src/texts.zig` moved to `src/words/en/machine.zig`;
   the words of the cases in `src/types/` take the language; `CoreSettings.language`;
   the shell's 427 reads of `GD_TEXT_*` and 40 calls of a word take the language, mechanically;
   the macOS shell passes `english`. Some 25 files: it can't pass its checks in parts, as the
   header changes under the shell.
3. **The texts with values in the tables, by area** (`core`): `say`, `Plural`, `Count`, the
   language's "and" and marks; `src/app/texts/` moved into `src/words/en/`, cut in two:
   changes, conflicts, confirmations, questions, form dialogs, withheld, words and
   `src/app/forms.zig` (some 14 files), then calls, history, times, authors, issues, log,
   remote, files, completion, outside, repositories and app windows (some 15 files). The
   journeys' expectations change only where English changes, the grouping of a count.
   Beside them, **the words of the cases into the tables** (`core`): the 54 words of the 9 files
   of `src/types/` that have words move to `src/words/en/types/`, each of `src/types/` becoming
   the one line above, with `Cases`, `word` and `in` in `src/words.zig` and their test: some 21
   files.
4. **The source holds no word outside the tables** (`tests`): `tools/layers.zig` and its list,
   some 3 files.
5. **German** (`core`): `german` in `Language`, `src/words/de/` for each area and
   `src/words/de/types/` for the words of the cases, the German
   exploration and its invariant (`test/gitdesk_invariants.zig`, `test/gitdesk_world.zig`), the
   build of the fast tests: some 22 files, cut by area as step 3 is. The German uses git's
   words as GitHub's German docs do ("Branch", "Commit") and addresses the person as macOS's
   German does, which the step looks up.
6. **The macOS shell in German** (`macos-shell`, issue 96de4ba): the language from the bundle,
   `Info.plist`, a string catalog with the shell's own words, its source test, a smoke part
   that runs in German, `docs/architecture-macos-shell.md`: some 7 files.

## Consequences

- To undo: `CoreSettings.language` and `gd_Language` leave the settings every shell passes and
  the first line of every log; the header's texts become constants again and the words of a
  case lose the language, in uim and in every shell's reads of them; `src/words/` is folded back
  into English texts where they are made. German, and every language after it, is lost.
- What git says stays English inside a sentence of another language.
- A text is written in two places at least, its declaration with English and each language's
  value; a new text that lacks German doesn't build, so its step writes the German too.
- The header holds every constant text once per language.
- A count of four digits or more is grouped in English too: "1,234 commits".
- The names GitDesk gives a new template, group or tool ("New Template") are saved in the
  language of the session that made them.
- The journeys check English alone; German is checked by the exploration's invariant and the
  build, not sentence by sentence.

## Considered options

- **A language setting in GitDesk's settings, beside or over macOS's.** Refused: the menus and
  panels of the system follow macOS's language for the app and can't follow GitDesk's, so the
  window would mix two languages; macOS already offers a language per app. As a setting of the
  core it could change while the core runs, and every view's words with it.
- **The language and the region, so a count and a date follow the region,** as GitHub Desktop's
  formats follow the country. Refused for now: a second value in the settings every shell passes,
  for the separator of a count alone, as dates are digits.
- **Files read at build time, a `.po` of gettext, Fluent's `.ftl` or a string catalog,** turned
  into tables by a step of `build.zig`. Refused: a converter to keep, the place of a value checked
  by it and not by the compiler, and a text found by its key, a string; Zig's formats with named
  places check every language at compile time with nothing to write.
- **Words looked up at run time by a string key, as `NSLocalizedString` does.** Refused: a key
  is a string where an id fits, and a missing word is found when it is shown.
- **English as the fallback of a word a language lacks.** Refused: a German window with English
  in it, found by a person, not the build.
- **A noun per count put into the sentence, as `plural` does now.** Refused: the sentence around
  it is English, and a language agrees the rest of the sentence with the count.
- **The texts of the header carried in each event, or read through the core** (`gd_text(core,
  id)`). Refused: the alerts of a core that wasn't created have no core, and a copy per event is
  what [ADR 0229](0229-what-is-the-cores-and-what-is-a-shells.md) keeps texts out of events
  for.
- **Dates in the language's words, "17. November 2026", "Nov 17, 2026".** Refused: GitDesk
  writes dates as digits in every language now, and a named month is a table per language for
  no gain; a format of dates is a choice of its own.
- **The words of a case as a switch per language beside the enum,** in `src/types/`. Refused: a
  language is written in two folders, and the test of the source has to skip `src/types/`.
- **The words of a case in a table that imports the enum,** a value of type
  `EnumFieldStruct(types.E, …)`. Refused: `src/words/` and `src/types/` then need each other,
  a tangle between files.
- **The words of a case in plain structs keyed by the case's name,** read with `@field`.
  Refused: Zig doesn't coerce them to the enum's struct, so a check of GitDesk's own is needed,
  whose message points at the check and not at the table.
- **The enums moved to a module both folders import.** Refused: the enum's word reads the table,
  so the cycle moves with it.
- **A field of the area's table per word of a case, mapped by a switch in the enum.** Refused:
  two names per word, and a case mapped to the wrong word is not caught.
- **A pseudo-language for tests, each text in marks, to find a text of no language.** Refused: a
  third case of `Language` in the header that no shell passes; the German exploration finds the
  same, with the source test.
