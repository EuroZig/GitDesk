# The words of a case are tables of each language that take its enum

## What a person sees

**The reader of the app sees nothing change.** Every choice, button and label reads as it did,
in English now and in German after the German steps. This proposal is about the person who
writes GitDesk: the one who adds a choice to a list (a case), a field to a form, or a language.

**Now.** A choice that is a word of the app, such as "Discarding changes" under "Show a
confirmation dialog before", or the label "Email" of a form, is written beside the list of
choices it belongs to, in English, in the same file. To add a choice, the person adds it to the
list and writes its words under it. [ADR 0312](../0312-each-language-is-a-table-of-the-cores-words.md)
decided that these words leave that file for a table of each language, beside every other word of
that language, and that the table names the list of choices it words, so that a choice with no
word in German doesn't build. Building it showed that this can't stand as written: the list of
choices reads its words from the table, and the table names the list, so each needs the other,
which GitDesk's map of what depends on what refuses. The step that met it wrote each choice's
words where they were, one block per language, English alone for now.

**What GitHub Desktop and Tower do.** Neither speaks a language but English, so neither answers
where a second language's words of a choice go.

**What is recommended.** Every word of a language is in that language's folder, the words of the
choices too: a table per list of choices, a line per choice, as the other words are. The table
doesn't name the list it words; the list hands itself to the table when it reads it, so the
compiler still holds the table to the choices of the list, and nothing needs the other both ways.

- **A person who adds a choice** adds it to the list, and a line with its words to the list's
  table in each language. Where a language lacks it, the build stops at that language's table:
  `missing struct field: forcePushing`.
- **A person who adds a language** writes its folder of tables, and touches no list of choices.
  A table it lacks stops the build where the list reads it: `has no member named 'prompt'`.
- **A misspelt choice** in a table stops the build there:
  `no field named 'discardingChange' in struct 'enums.EnumFieldStruct(types.settings.Prompt,…)'`.
- **The test that no words are written outside the tables** (step 4 of ADR 0312) holds for the
  lists of choices too, with no exception for them.

**What it costs to undo.** Little: the words of each choice go back beside its list, a block per
language, as the step built them; no setting, log or header changes either way. It is proposed
because it changes a sentence of ADR 0312 and what the German steps write.

## The words of a case today

`src/types/` declares 54 words of cases and fields in 9 files: `text`, `help`, `item` and
`placeholder` of enums and unions, and `label` and `placeholder` of the fields of forms (30 of
them in `forms.zig`). uim reads each as `fn (E, Language) []const u8`, a form's label as
`fn (std.meta.FieldEnum(F), Language) []const u8`, at compile time as it writes the header and at
run time for the app core (uim's `docs/ui-machine-format.md`, section 1.3). Step 2 of ADR 0312
(issue 45f53cc), not yet committed, wrote each as
`switch (language) { .english => switch (value) { … } }`, as uim's own example does; 6 of them,
in `issues.zig` and `params.zig`, return a field of the machine's table `words.Machine` instead.
`src/types/settings.zig` reads `Language` from `src/words/language.zig`, and `params.zig` and
`issues.zig` read `src/words.zig`: the types import the words, and the words import no type.

ADR 0312 says: "The words of a case are read from the table: `Area.text(area, language)` returns
the language's word of the case. A case's words are an `std.enums.EnumFieldStruct` of the area's
`Words`, so a case with no word is a missing field." The table's type names the enum, so
`src/words/<lang>/` imports `src/types/`, whose enum's `text` imports the table: the two files
depend on each other. Zig compiles that; zam reports it as "1 tangle between files or
directories" (tried in the spike below), and CLAUDE.md accepts no tangle between files.

## Options

### (a) A switch per language beside each enum, as built

`Prompt.text` switches over the language, then over the case; German is a second arm in each.

- **A new case:** its words in each arm of the same function, in the enum's file.
  `switch must handle all possibilities`, `unhandled enumeration value: 'discardingChanges'`, at
  the arm that lacks it.
- **A new language:** an arm in each of the 54 functions in 9 files of `src/types/`, beside its
  folder of tables for every other word: a language is written in two places.
- **Tangle:** none. **Moves:** nothing.
- **The German step** (0e98a90, e13eae5) edits 9 files of `src/types/` as well as writing
  `src/words/de/`.
- **Against it:** step 4's test (93a99e1) fails on every literal of words in `src/types/`, so it
  skips `src/types/`, and a word written there by mistake, outside any switch over the language,
  goes unseen. ADR 0312's "the source holds no word outside the tables" no longer holds.

### (b) Plain structs per language keyed by the case's name

`src/words/<lang>/` holds `pub const prompt = .{ .removingRepositories = "…", … }`, typed by
nothing; `src/types/` reads it with `@field(table, @tagName(case))`.

- **Coercion fails:** Zig 0.17 gives an untyped literal a struct type of its own, which doesn't
  coerce to `EnumFieldStruct(Prompt, …)` where it is read: `expected type
  'enums.EnumFieldStruct(main.Prompt,[]const u8,null)', found 'words.prompt__struct_999'`.
- **So a check of GitDesk's own** compares the case names with the field names at compile time.
  It works, and its message is the one GitDesk writes ("the words of main.Prompt lack the case
  forcePushing"), but it points at the check in `src/types/`, not at the table that lacks the
  word. A struct type declared per table in `src/words/en/` instead names every case twice.
- **Tangle:** none. **Moves:** the 54 bodies into `src/words/en/`, plus the check.
- **The German step** writes `src/words/de/` alone.

### (c) The enums move to a module both import

- **It doesn't remove the tangle.** uim reads a case's words from a function of the enum, so the
  enum declares `text`, which reads the table, which names the enum: wherever the enum goes, the
  cycle goes with it. It holds only if the words are declared in the module of the enum, which is
  (a) in another folder.
- **Moves:** the 9 files' enums and the fields of the forms, which bring the types they hold
  (`Document`, `WorkflowColumn`, `MirrorRow`, …): most of `src/types/`, for a reason that is no
  part of the domain.

### (d) The tables take the enum as a parameter (recommended)

Each table of a language is a function of the enum it words, which the enum passes in:

```zig
// src/words/de/types/settings.zig
pub fn promptText(comptime Prompt: type) Cases(Prompt) {
    return .{
        .removingRepositories = "Repositorys entfernen",
        .discardingChanges = "Änderungen verwerfen",
    };
}

// src/types/settings.zig, in Prompt
pub fn text(prompt: Prompt, language: Language) []const u8 {
    return switch (language) {
        inline else => |in| words.word(Prompt, words.in(in).types.settings.promptText(Prompt), prompt),
    };
}
```

`Cases(E)` is `std.enums.EnumFieldStruct(E, []const u8, null)`, and `words.word` reads the case
from it through an `EnumArray` made at compile time. The `inline else` compiles every language's
table against the enum.

- **A new case:** the case, and its line in each language's table.
  `missing struct field: forcePushing` at the table's literal; English is reported first, then
  German once English has it.
- **A new language:** its folder; no file of `src/types/` changes. A table it lacks, in the
  spike's paths: `root source file struct 'words.de.settings' has no member named 'prompt'`, at
  the enum's `text`.
- **A misspelt case:** `no field named 'discardingChange' in struct
  'enums.EnumFieldStruct(types.settings.Prompt,[]const u8,null)'` at the table.
- **Tangle:** none: `src/words/` imports nothing of `src/types/`.
- **Moves:** the 54 bodies into `src/words/en/types/`, a file per file of `src/types/` that has
  words (9); each function of `src/types/` becomes the one line above. The 6 words that read the
  machine's table today become tables of their own where they word a case alone, and stay fields
  of the machine's table where a shell reads them as texts too.
- **The German step** writes `src/words/de/types/` (9 files) beside the other areas of
  `src/words/de/`, and touches no file of `src/types/`.
- **What it doesn't catch:** a table of a type that was deleted is never compiled, as Zig reads
  only what is used. A test of `src/words.zig` holds each language's files to English's
  declarations, so one left in German alone fails; one left in every language is unused code.

### (d') A field of the area's table per word, mapped by a switch in the enum

What `IssueState.text` does today: `.open => texts.of(language).issue_open`.

- **A new case:** the case, its arm in the enum, a field in English's type and its value, and its
  value in each language: three places, and two names for one word.
- **A case mapped to the wrong field,** or two cases to one, is not caught.
- **Tangle:** none. **The German step** writes `src/words/de/` alone.

## Spike

Tried in a scratch project on Zig 0.17.1, not committed: `types/settings.zig` with an enum and a
form's fields, `words/en/` and `words/de/` with their tables, and a test that reads every word of
every language at run time and at compile time, as uim's header reads it
(`comptime @field(E, "text")(@field(E, case), @field(Language, in))`).

- (d) passed both. Its failures are those quoted under (d): a word a language lacks, a misspelt
  case, a new case with no words, a field of a form with no label (`missing struct field:
  signingKey`), and a language's table missing.
- zam reported no tangle for (d), and "1 tangle between files or directories" for ADR 0312's
  form, a table `pub const prompt: Cases(types.Prompt)` that imports the enum, which Zig compiled.
- (b): the untyped table didn't coerce; the check by names gave its own message at the check.
- (a): `switch must handle all possibilities`, with `unhandled enumeration value`.

The step that builds (d) keeps it as a test of `src/words.zig`: each language reads every case,
and at compile time.

## Recommendation

(d). It keeps what ADR 0312 wanted of the words of a case: a table per language, checked by the
compiler at the table that lacks a word, with the message Zig gives for a missing field, and no
word outside `src/words/`. It needs nothing of GitDesk's own to check it but `Cases` and `word`,
it doesn't tangle, and the German steps write German alone.

## When it is accepted

- It is ADR 0313, and it supersedes the sentence of ADR 0312 on the words of a case alone.
  ADR 0312's other decisions stand, so its line under the title is "The words of a case:
  superseded by [ADR 0313](…)".
- Issue 45f53cc commits as built, a switch per language with English alone, as no language but
  English exists in it. A step of its own (`core`, some 21 files: 9 of `src/types/`, 9 of
  `src/words/en/types/`, `src/words.zig`, `src/words/en.zig` and the test) moves the words into
  the tables before the German steps, blocking 0e98a90 and 93a99e1.
- 0e98a90 or e13eae5 takes `src/words/de/types/` (9 files): the session that cuts them says which,
  as 0e98a90 already says the build fails until every area has German.

## Consequences

- To undo: the 54 functions take their bodies back from `src/words/<lang>/types/`, a switch per
  language; `Cases`, `word` and `in` leave `src/words.zig`; step 4's test skips `src/types/`.
- A case's words are in another folder than its enum: a person who adds a case is sent there by
  the build.
- The tables are functions, `fn (comptime E: type) Cases(E)`, where the other tables of a
  language are values.

## Considered options

- **(a) A switch per language beside each enum.** Refused: a language is written in two places,
  and the test that no words are written outside the tables has to skip `src/types/`.
- **(b) Plain structs keyed by the case's name.** Refused: Zig doesn't coerce them to the enum's
  struct, so a check of GitDesk's own is needed, whose message points at the check and not at the
  table.
- **(c) The enums move to a module both import.** Refused: the enum's `text` reads the table, so
  the cycle moves with it, and most of `src/types/` moves for nothing.
- **(d') A field of the area's table per word.** Refused: two names per word, and a case mapped to
  the wrong word is not caught.
