//! GitDesk's invariants about the live state: what must hold after every
//! message the core handles. GitDesk's simulation checks them in the `check`
//! hook of its `World` (uim's docs/architecture.md, section 5.1). And the words
//! of a German run: no text of what it shows holds a word English's texts have
//! and German's lack, but in a value the world made (`EnglishAlone`).

const std = @import("std");
const Allocator = std.mem.Allocator;
const uim = @import("uim");
const gitdesk = @import("gitdesk_machine");
const g = gitdesk.M;
const Rt = uim.Runtime(g);
const words = gitdesk.words;
const Language = words.Language;
/// An issue's text read as the app core reads it, which the world's texts are read with.
const markdown = @import("gitdesk_markdown");
/// What the app core writes a new repository with, as texts (`build.zig`).
const new_repository = @import("new_repository");

/// Adds each invariant that doesn't hold for `state`, the live state of a window, while `view` is
/// on top in it to `problems`. `held` says that the views stay as they are, the window closing or
/// the app quitting: a call that ends meanwhile follows no target, and the model may have moved on
/// from what they show
/// (docs/adr/0265-a-quit-runs-the-machines-quit-operation-whatever-blocks.md).
pub fn check(state: gitdesk.types.WindowState, view: g.View, held: bool, problems: *uim.sim.Problems) !void {
    const repo = state.repo;
    if (repo.hasIncludedChanges and !repo.hasChanges)
        try problems.add("IncludedChangesAreChanges: only a changed file can be included in a commit", .{});
    if (state.selection.diffCanExpand and state.selection.diffOf == null)
        try problems.add("ExpandNeedsDiff: a diff can only be expanded while the diff of a file is shown", .{});
    if (state.selection.diffSelectable and (state.selection.diffOf != .working or repo.operation != null))
        try problems.add("PickedLinesAreChanges: lines are picked in the diff of a change while nothing waits", .{});
    if (repo.conflicted and repo.operation == null) try problems.add(
        "ConflictsNeedOperation: conflicted files exist only while the status names an operation",
        .{},
    );
    if (repo.branchPublished and !repo.hasRemote)
        try problems.add("PublishedBranchNeedsRemote: a branch can only be published to a remote that exists", .{});
    const history = state.history;
    if (history.moving and history.comparing) try problems.add(
        "MoveNotInComparison: commits are moved by the keyboard in the history, and a comparison ends a move",
        .{},
    );
    if ((history.placeUp or history.placeDown or history.placeByMoved) and !history.moving)
        try problems.add("PlaceNeedsMove: the place of a move is only while commits are moved", .{});
    // Each requires it, and is left where it doesn't hold, once the views move again.
    if (gitdesk.conditions.showsRepository(view) and !state.repositoryOpen and !held) try problems.add(
        "RepositoryViewsNeedRepository: the repository's main views, and the menus and popovers over them, " ++
            "are only shown while a repository is open",
        .{},
    );
}

/// The words English's texts have and German's lack, which a German run shows nowhere but in a
/// value the world made (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md, "A text of
/// no language"). The texts of a language are those of its tables: the areas of the app core's
/// texts, the machine's texts and the words of the cases of the machine's types. The values the
/// world made are the literals of the source of the fake git, the world and its scripts: the names
/// of branches, files and people, messages, what the fake git says and what a round types, each
/// split at the places of a format and at each `/` and line break, and one that holds a mark of
/// Markdown's styles also as an issue's text has it (`addMarkdown`); beside them what uim's
/// simulator types, the documents the app ships and the names of the machine's errors and
/// effects; and the files the app core writes a new repository with, the literals of
/// src/app/templates.zig, split as the world's are, and each line of the licenses it embeds. A
/// word of a name (`Path.Missing`, `my-trunk`), of a request's value as the log names it and of
/// the cause after an error's name is none of the language's. A word is a run of
/// letters and digits that holds no digit, compared with its ASCII letters in lower case.
pub const EnglishAlone = struct {
    arena: std.heap.ArenaAllocator,
    /// The words English's texts have and German's lack, in lower case.
    words: Set,
    /// By each word of `words`, the parts of the world's literals that hold it, each once with
    /// each place it holds the word at.
    made: std.StringHashMapUnmanaged([]const Made),
    /// The texts that are a name the world made alone, in lower case.
    names: Set,
    /// Every part of the world's literals, each once, which a part of `made` may follow or be
    /// followed by with no space between, as the runs of an issue's text are joined.
    literals: Set,
    /// The length of the longest of `literals`.
    longest: usize,

    const Set = std.StringHashMapUnmanaged(void);

    /// A part of a literal of the world's, and where in it a word is.
    const Made = struct { part: []const u8, at: usize };

    /// The parts of the world's literals as they are gathered, by word, each once, and every part.
    const Gathered = struct {
        alone: *const Set,
        by_word: std.StringHashMapUnmanaged(std.ArrayList(Made)) = .empty,
        seen: std.AutoHashMapUnmanaged(u64, void) = .empty,
        literals: Set = .empty,
        longest: usize = 0,
    };

    /// The sources whose literals are the values the world makes.
    const world_sources = [_][:0]const u8{
        @embedFile("gitdesk_world.zig"),
        @embedFile("scripts.zig"),
        @embedFile("fake_git/causes.zig"),
        @embedFile("fake_git/commands.zig"),
        @embedFile("fake_git/effects.zig"),
        @embedFile("fake_git/effects_branches.zig"),
        @embedFile("fake_git/effects_changes.zig"),
        @embedFile("fake_git/effects_integrate.zig"),
        @embedFile("fake_git/effects_issues.zig"),
        @embedFile("fake_git/effects_remote.zig"),
        @embedFile("fake_git/effects_state.zig"),
        @embedFile("fake_git/executor.zig"),
        @embedFile("fake_git/issues.zig"),
        @embedFile("fake_git/outside.zig"),
        @embedFile("fake_git/repository.zig"),
        @embedFile("fake_git/syncs.zig"),
        @embedFile("fake_git/text.zig"),
        @embedFile("fake_git/world.zig"),
    };

    /// The licenses src/app/templates.zig embeds, by the path it embeds each by.
    const licenses = [_][]const u8{ "licenses/apache-2.0.txt", "licenses/gpl-3.0.txt", "licenses/mpl-2.0.txt" };

    pub fn init(gpa: Allocator) !EnglishAlone {
        var arena: std.heap.ArenaAllocator = .init(gpa);
        errdefer arena.deinit();
        const a = arena.allocator();
        var english: Set = .empty;
        var german: Set = .empty;
        try textsOf(a, .english, &english);
        try textsOf(a, .german, &german);
        var alone: Set = .empty;
        var each = english.keyIterator();
        while (each.next()) |word| if (!german.contains(word.*)) try alone.put(a, word.*, {});
        var made: Gathered = .{ .alone = &alone };
        for (world_sources) |source| try madeOf(a, source, &made);
        // What uim's simulator types into a field the world names no values for (uim's
        // src/sim.zig), and the names of the machine's errors, which the log names.
        for ([_][]const u8{ "topic", "two words" }) |typed| try addMade(a, typed, &made);
        inline for (comptime std.meta.fieldNames(g.Error)) |name| try addMade(a, name, &made);
        // The last step of the name of each of the machine's effects, which the fake git's reflog
        // names an entry by: a text that is one of them alone.
        var names: Set = .empty;
        inline for (comptime std.meta.fieldNames(g.Effect)) |name| {
            const step = comptime name[(std.mem.findScalar(u8, name, '.') orelse 0) + 1 ..];
            try names.put(a, try std.ascii.allocLowerString(a, step), {});
        }
        // The documents the app ships, which About shows as they are written, in English.
        for ([_][]const u8{ gitdesk.shipped.release_notes, gitdesk.shipped.third_party_notices }) |document| {
            var lines = std.mem.tokenizeScalar(u8, document, '\n');
            while (lines.next()) |line| try addMade(a, line, &made);
        }
        // What git-native-issuez writes to `.gitissuez` around the values the world gives it, the
        // heads of its sections and the keys of its mirrors (its src/engine/repo_config.zig),
        // which a diff of the file shows.
        for ([_][]const u8{ "[mirror \"", "[mirrors]", "[issue]", "url = ", "alias = ", "default = " }) |written|
            try addMade(a, written, &made);
        // The files the app core writes a new repository with, which a diff of its first commit
        // shows: the literals of src/app/templates.zig, its ignore templates and the licenses it
        // fills in with a year and a holder, split at those places, and each line of the licenses
        // it embeds as they are. Its README is a name and a description the world made.
        try madeOf(a, new_repository.templates, &made);
        inline for (licenses) |path| {
            var lines = std.mem.tokenizeScalar(u8, new_repository.license(path), '\n');
            while (lines.next()) |line| try addMade(a, std.mem.trim(u8, line, " \t\r\x0c"), &made);
        }
        var parts: std.StringHashMapUnmanaged([]const Made) = .empty;
        var it = made.by_word.iterator();
        while (it.next()) |entry| try parts.put(a, entry.key_ptr.*, entry.value_ptr.items);
        return .{
            .arena = arena,
            .words = alone,
            .made = parts,
            .names = names,
            .literals = made.literals,
            .longest = made.longest,
        };
    }

    pub fn deinit(alone: *EnglishAlone) void {
        alone.arena.deinit();
    }

    /// Adds a problem for each open view of `shown` whose texts, its view model and why its actions
    /// are withheld, hold a word of `words` outside the values the world made, and so
    /// for what a call in flight is doing and the app's error.
    /// `clean` holds the hashes of the texts a check of the session found to hold no such word,
    /// which a later check reads no more: most texts of an event are those of the one before.
    /// The cause of a fault of a shell or an executor, `Input.Invalid` and `Result.Invalid`, is
    /// English in every language (`no_language_calls` of tools/layers.zig), and that of
    /// `Form.Invalid` names fields as the machine does: a text that holds the cause of such an
    /// error a view or the app holds is not read.
    pub fn check(
        alone: *const EnglishAlone,
        gpa: Allocator,
        clean: *Clean,
        rt: *const Rt,
        shown: *const Rt.Shown,
        problems: *uim.sim.Problems,
    ) !void {
        const a = problems.arena;
        var faults: std.ArrayList([]const u8) = .empty;
        if (shown.@"error") |err| try faultOf(a, &faults, err.name, err.cause);
        for (shown.windows) |*window| {
            if (window.@"error") |err| try faultOf(a, &faults, err.name, err.cause);
            for (0..window.stack.len) |i| if (rt.frameAt(window.id, i).@"error") |err|
                try faultOf(a, &faults, err.name, err.cause);
        }
        var texts: std.ArrayList([]const u8) = .empty;
        for (shown.windows) |*window| for (window.stack) |*open| {
            texts.clearRetainingCapacity();
            try textsIn(a, &texts, open.view_model);
            try textsIn(a, &texts, open.withheld);
            for (texts.items) |text| if (try alone.foreignNew(gpa, clean, faults.items, text)) |word| {
                const at = try whereIs(a, open.*, text) orelse "";
                try problems.add("{t} of a German run says {s}, which English's texts have and German's lack, " ++
                    "at {s}: {s}", .{ open.view, word, at, text });
                break;
            };
        };
        for (shown.running) |entry| if (try alone.foreignNew(gpa, clean, faults.items, entry.doing)) |word|
            try problems.add("{t} of a German run is doing {s}, which English's texts have and German's lack: {s}", .{
                entry.op, word, entry.doing,
            });
        texts.clearRetainingCapacity();
        try textsIn(a, &texts, shown.@"error");
        try textsIn(a, &texts, shown.app_error_model);
        for (texts.items) |text| if (try alone.foreignNew(gpa, clean, faults.items, text)) |word|
            try problems.add("the app's error in a German run says {s}, which English's texts have and German's " ++
                "lack: {s}", .{ word, text });
    }

    /// The hashes of texts that hold no word English's texts have and German's lack.
    pub const Clean = std.AutoHashMapUnmanaged(u64, void);

    /// `foreign` of `text`, read where `clean` doesn't hold it, which then holds it where it is
    /// clean, and where it holds none of `faults`, the causes of faults.
    fn foreignNew(
        alone: *const EnglishAlone,
        gpa: Allocator,
        clean: *Clean,
        faults: []const []const u8,
        text: []const u8,
    ) !?[]const u8 {
        for (faults) |cause| if (std.mem.find(u8, text, cause) != null) return null;
        const hash = std.hash.Wyhash.hash(0, text);
        if (clean.contains(hash)) return null;
        const word = alone.foreign(text) orelse {
            try clean.put(gpa, hash, {});
            return null;
        };
        return word;
    }

    /// The first word of `text` that English's texts have and German's lack, outside every part
    /// of the world's literals that holds it, and before the cause of a failure the text names
    /// after the name of its error, as the log does, which holds what the call ended with as it
    /// came, the words of git or of uim's runtime; null for none.
    fn foreign(alone: *const EnglishAlone, text: []const u8) ?[]const u8 {
        // The parts a view joins with a middle dot, such as a reflog entry's subject, git's, and
        // when it was moved, are each read alone, as a name the world made may be one of them.
        if (std.mem.find(u8, text, " \u{00b7} ") != null) {
            var parts = std.mem.splitSequence(u8, text, " \u{00b7} ");
            while (parts.next()) |part| if (alone.foreign(part)) |word| return word;
            return null;
        }
        var at: usize = 0;
        var buffer: [64]u8 = undefined;
        if (text.len <= buffer.len and alone.names.contains(std.ascii.lowerString(&buffer, text))) return null;
        const words_of_ours = text[0..causeAt(text)];
        const values: Values = .of(words_of_ours);
        while (nextWord(words_of_ours, &at)) |word| {
            const span = text[word.start..word.end];
            if (span.len > buffer.len) continue;
            const key = std.ascii.lowerString(&buffer, span);
            if (!alone.words.contains(key) or ofName(text, word) or values.hold(word)) continue;
            if (!alone.madeHolds(text, word, key)) return span;
        }
        return null;
    }

    /// Whether a part of the world's literals that holds `key` is where `word` is in `text`, whole
    /// words at both its ends, its letters in any case.
    fn madeHolds(alone: *const EnglishAlone, text: []const u8, word: Word, key: []const u8) bool {
        for (alone.made.get(key) orelse &.{}) |made| {
            // The part holds the word where it holds it.
            if (made.at > word.start) continue;
            const at = word.start - made.at;
            if (at + made.part.len > text.len) continue;
            if (sameLetters(text[at..][0..made.part.len], made.part) and alone.bounded(text, at, made.part))
                return true;
        }
        return false;
    }

    /// Whether `part` at `at` of `text` starts and ends at the ends of words, or beside another
    /// part of the world's literals that does at its other end: values the world made one after
    /// another, in any form an issue's text gives them, its runs joined
    /// (`*marks* and \`code\`Plain wordsPlain words`). A run of letters
    /// and digits that holds a digit is no word (`nextWord`): a part that starts or ends within
    /// one, as `See #a0` does in `See #a0See`, cuts none.
    fn bounded(alone: *const EnglishAlone, text: []const u8, at: usize, part: []const u8) bool {
        const starts = at == 0 or wordByte(part) == 0 or !std.ascii.isAlphanumeric(text[at - 1]) or
            runHoldsDigit(text, at) or alone.madeEndsAt(text, at);
        const end = at + part.len;
        return starts and (end == text.len or !std.ascii.isAlphanumeric(part[part.len - 1]) or
            !std.ascii.isAlphanumeric(text[end]) or runHoldsDigit(text, end) or alone.madeStartsAt(text, end));
    }

    /// Whether `text` before `end` ends with a part of the world's literals that starts where
    /// `bounded` takes a part to start.
    fn madeEndsAt(alone: *const EnglishAlone, text: []const u8, end: usize) bool {
        var start = end -| alone.longest;
        while (start < end) : (start += 1) {
            const part = text[start..end];
            if (!alone.literals.contains(part)) continue;
            if (start == 0 or wordByte(part) == 0 or !std.ascii.isAlphanumeric(text[start - 1]) or
                runHoldsDigit(text, start) or alone.madeEndsAt(text, start)) return true;
        }
        return false;
    }

    /// Whether `text` from `start` starts with a part of the world's literals that ends where
    /// `bounded` takes a part to end.
    fn madeStartsAt(alone: *const EnglishAlone, text: []const u8, start: usize) bool {
        var end = @min(text.len, start + alone.longest);
        while (end > start) : (end -= 1) {
            const part = text[start..end];
            if (!alone.literals.contains(part)) continue;
            if (end == text.len or !std.ascii.isAlphanumeric(part[part.len - 1]) or
                !std.ascii.isAlphanumeric(text[end]) or runHoldsDigit(text, end) or alone.madeStartsAt(text, end))
                return true;
        }
        return false;
    }

    /// Whether `x` and `y` are the same, their ASCII letters in any case: what
    /// `std.ascii.eqlIgnoreCase` says, at a cost the check of every event carries in Debug.
    fn sameLetters(x: []const u8, y: []const u8) bool {
        for (x, y) |p, q| {
            if (p == q) continue;
            const lower = p | 0x20;
            if (lower != q | 0x20 or lower < 'a' or lower > 'z') return false;
        }
        return true;
    }
};

/// Adds the words of each text of `language` to `set`.
fn textsOf(a: Allocator, comptime language: Language, set: *EnglishAlone.Set) !void {
    const tables = words.in(language);
    inline for (comptime @typeInfo(tables.areas).@"struct".decl_names) |area|
        try addTexts(a, set, @field(tables.areas, area));
    try addTexts(a, set, words.Machine.of(language));
    // The words of a case, each a public function of a type of the machine that takes a case and
    // the language, as uim reads it for the header.
    const types = gitdesk.types;
    @setEvalBranchQuota(1_000_000);
    inline for (comptime @typeInfo(types).@"struct".decl_names) |name| {
        const T = @field(types, name);
        if (@TypeOf(T) != type) continue;
        inline for (comptime declNames(T)) |decl| {
            const info = @typeInfo(@TypeOf(@field(T, decl)));
            if (info != .@"fn") continue;
            const params = info.@"fn".param_types;
            if (params.len != 2 or params[1] != Language or info.@"fn".return_type != []const u8) continue;
            const Case = params[0] orelse continue;
            if (@typeInfo(Case) != .@"enum") continue;
            inline for (comptime std.enums.values(Case)) |case|
                try addText(a, set, @field(T, decl)(case, language));
        }
    }
}

fn declNames(comptime T: type) []const [:0]const u8 {
    return switch (@typeInfo(T)) {
        inline .@"struct", .@"enum", .@"union" => |info| info.decl_names,
        else => &.{},
    };
}

/// Adds the words of every text of `value`, a table of texts or a text, to `set`.
fn addTexts(a: Allocator, set: *EnglishAlone.Set, value: anytype) !void {
    const T = @TypeOf(value);
    if (T == []const u8) return addText(a, set, value);
    if (@typeInfo(T) != .@"struct") return;
    inline for (@typeInfo(T).@"struct".field_names) |name| try addTexts(a, set, @field(value, name));
}

/// Adds the words of `text`, a format whose places are left out, to `set`, in lower case.
fn addText(a: Allocator, set: *EnglishAlone.Set, text: []const u8) !void {
    var at: usize = 0;
    var place = false;
    const plain = try a.dupe(u8, text);
    for (plain) |*c| {
        if (c.* == '{') place = true;
        const in_place = place;
        if (c.* == '}') place = false;
        if (in_place) c.* = ' ';
    }
    while (nextWord(plain, &at)) |word| {
        const key = try std.ascii.allocLowerString(a, plain[word.start..word.end]);
        try set.put(a, key, {});
    }
}

/// Adds each part of a literal of `source` that holds a word of `made.alone`, by that word, to
/// `made`: a literal split at the places of a format. A literal of a test, and one among the
/// arguments of a call of `apart` is none.
fn madeOf(a: Allocator, source: [:0]const u8, made: *EnglishAlone.Gathered) !void {
    // A problem the world names, and the name of a field it compares or reads.
    const apart = [_][]const u8{ "add", "eql", "fieldOneOf", "@hasField", "@FieldType", "@field" };
    var tokenizer: std.zig.Tokenizer = .init(source);
    var previous: std.zig.Token.Tag = .invalid;
    // Of each bracket open, whether it is of a call of `apart`.
    var open: std.ArrayList(bool) = .empty;
    var adds: usize = 0;
    // The number of brackets open that a test's body closes at, while one is read.
    var test_closes: ?usize = null;
    var previous_name: []const u8 = "";
    while (true) {
        const token = tokenizer.next();
        defer previous = token.tag;
        const literal = switch (token.tag) {
            .eof => return,
            .keyword_test => {
                if (test_closes == null) test_closes = open.items.len;
                continue;
            },
            .identifier, .builtin => {
                previous_name = source[token.loc.start..token.loc.end];
                continue;
            },
            .l_paren, .l_brace, .l_bracket => {
                const of_add = token.tag == .l_paren and (previous == .identifier or previous == .builtin) and
                    for (apart) |name| {
                        if (std.mem.eql(u8, previous_name, name)) break true;
                    } else false;
                adds += @intFromBool(of_add);
                try open.append(a, of_add);
                continue;
            },
            .r_paren, .r_brace, .r_bracket => {
                if (open.pop()) |of_add| adds -= @intFromBool(of_add);
                if (token.tag == .r_brace and test_closes == open.items.len) test_closes = null;
                continue;
            },
            .string_literal => std.zig.string_literal.parseAlloc(a, source[token.loc.start..token.loc.end]) catch
                continue,
            .multiline_string_literal_line => std.mem.trimEnd(u8, source[token.loc.start + 2 .. token.loc.end], "\r\n"),
            else => continue,
        };
        if (test_closes != null or adds != 0) continue;
        var rest = literal;
        while (rest.len != 0) {
            const place = std.mem.findScalar(u8, rest, '{') orelse rest.len;
            const part = rest[0..place];
            try addMade(a, part, made);
            try addMarkdown(a, part, made);
            // A step of a path or a ref, its last one a file's name, and a line, which the core
            // shows of a value alone, in a sentence of its own.
            if (std.mem.findAny(u8, part, "/\n") != null) {
                var pieces = std.mem.tokenizeAny(u8, part, "/\n");
                while (pieces.next()) |piece| try addMade(a, piece, made);
            }
            const after = std.mem.findScalarPos(u8, rest, place, '}') orelse rest.len;
            rest = rest[@min(after + 1, rest.len)..];
        }
    }
}

/// Adds `part`, a part of a literal of the world's that holds a mark of Markdown's styles, as an
/// issue's text has it, to `made`: as a paragraph's run is written, its marks escaped, which the
/// description shows; and as Markdown reads it, each block's runs joined, as the world types it
/// into an opaque block, which is Markdown, and the read view shows it styled, its marks gone.
fn addMarkdown(a: Allocator, part: []const u8, made: *EnglishAlone.Gathered) !void {
    if (std.mem.findAny(u8, part, "*`~") == null) return;
    const typed: gitdesk.types.Document = .{ .blocks = &.{.{ .kind = .paragraph, .runs = &.{.{ .text = part }} }} };
    try addMade(a, try markdown.write(a, typed, ""), made);
    const document = try markdown.read(a, part);
    for (document.blocks) |block| {
        var text: std.ArrayList(u8) = .empty;
        for (block.runs) |run| try text.appendSlice(a, run.text);
        try addMade(a, text.items, made);
    }
}

/// Adds `part`, a part of a literal of the world's, by each word of `made.alone` it holds, with
/// where it holds it, to `made`, once, and to its literals.
fn addMade(a: Allocator, part: []const u8, made: *EnglishAlone.Gathered) !void {
    if (part.len != 0 and !(try made.literals.getOrPut(a, part)).found_existing)
        made.longest = @max(made.longest, part.len);
    var at: usize = 0;
    var buffer: [64]u8 = undefined;
    while (nextWord(part, &at)) |word| {
        const span = part[word.start..word.end];
        if (span.len > buffer.len) continue;
        const key = std.ascii.lowerString(&buffer, span);
        const held = made.alone.getKey(key) orelse continue;
        var hash: std.hash.Wyhash = .init(word.start);
        hash.update(held);
        hash.update(&.{0});
        hash.update(part);
        if ((try made.seen.getOrPut(a, hash.final())).found_existing) continue;
        const entry = try made.by_word.getOrPutValue(a, held, .empty);
        try entry.value_ptr.append(a, .{ .part = part, .at = word.start });
    }
}

/// A word of a text: where it starts and ends.
const Word = struct { start: usize, end: usize };

/// The next word of `text` from `at`, which it moves past it: a run of letters and digits that
/// holds no digit; null at the end.
fn nextWord(text: []const u8, at: *usize) ?Word {
    while (at.* < text.len) {
        const start = at.*;
        var end = start;
        var digit = false;
        while (end < text.len) {
            const len = wordByte(text[end..]);
            if (len == 0) break;
            digit = digit or std.ascii.isDigit(text[end]);
            end += len;
        }
        if (end == start) {
            at.* += 1;
            continue;
        }
        at.* = end;
        if (!digit) return .{ .start = start, .end = end };
    }
    return null;
}

/// The bytes of the letter or digit `rest` starts with; 0 where it starts with none. A letter past
/// ASCII is a code point of the Latin letters or of a script after them, but punctuation and
/// symbols.
fn wordByte(rest: []const u8) usize {
    const c = rest[0];
    if (c < 0x80) return @intFromBool(std.ascii.isAlphanumeric(c));
    const len = std.unicode.utf8ByteSequenceLength(c) catch return 0;
    if (len > rest.len) return 0;
    const point = std.unicode.utf8Decode(rest[0..len]) catch return 0;
    const letter = point >= 0xc0 and point != 0xd7 and point != 0xf7 and (point < 0x2000 or point >= 0x3000);
    return if (letter) len else 0;
}

/// Adds `cause` to `faults` where `name` is the error of a fault of a shell or an executor, or
/// `Form.Invalid`, whose cause names each field by the machine's name of it before its error
/// (`forms.errorText`; gap ef6a5f3).
fn faultOf(a: Allocator, faults: *std.ArrayList([]const u8), name: g.Error, cause: []const u8) !void {
    const unread = name == .@"Input.Invalid" or name == .@"Result.Invalid" or name == .@"Form.Invalid";
    if (cause.len != 0 and unread) try faults.append(a, cause);
}

/// The values of the fields of a request as the log names them in a text: each after `name=`, a
/// name after a space, up to the next field, or to the last colon, after which the log says how
/// the step ended: `File.Write path=LICENSE text=Mozilla Public License…: erledigt`. Past the
/// first eight fields, one value runs to that colon.
const Values = struct {
    spans: [8]Word = undefined,
    len: usize = 0,

    fn of(text: []const u8) Values {
        var values: Values = .{};
        if (std.mem.findScalar(u8, text, '=') == null) return values;
        const ends = std.mem.findLast(u8, text, ": ") orelse text.len;
        var open: ?usize = null;
        var from: usize = 0;
        while (std.mem.findScalarPos(u8, text, from, '=')) |equals| : (from = equals + 1) {
            var name = equals;
            while (name > 0 and std.ascii.isAlphanumeric(text[name - 1])) name -= 1;
            if (name == equals or (name > 0 and text[name - 1] != ' ')) continue;
            if (open) |start| {
                if (values.len == values.spans.len - 1) break;
                values.spans[values.len] = .{ .start = start, .end = name };
                values.len += 1;
            }
            open = equals + 1;
        }
        if (open) |start| {
            values.spans[values.len] = .{ .start = start, .end = if (ends > start) ends else text.len };
            values.len += 1;
        }
        return values;
    }

    /// Whether `word` is in one of the values.
    fn hold(values: *const Values, word: Word) bool {
        for (values.spans[0..values.len]) |span| if (word.start >= span.start and word.end <= span.end) return true;
        return false;
    }
};

/// Where the cause of a failure starts in `text`, after the name of its error and a colon:
/// `Superseded: call 8 replaced it`; the end of `text` where it names none.
fn causeAt(text: []const u8) usize {
    var from: usize = 0;
    while (std.mem.findPos(u8, text, from, ": ")) |colon| : (from = colon + 1) {
        var start = colon;
        while (start > 0 and (std.ascii.isAlphanumeric(text[start - 1]) or text[start - 1] == '.')) start -= 1;
        if (std.meta.stringToEnum(g.Error, text[start..colon]) != null) return colon + 2;
    }
    return text.len;
}

/// Whether `word` of `text` is a part of a name of the machine's, a file's or a field's, which no
/// language words: a step of a dotted name, `Path.Missing`, `app.js`; a part of a name with
/// underscores or hyphens, `my-trunk` as a branch's name is made of `my trunk`; and a field and
/// its value as the log names them, `order=date`.
fn ofName(text: []const u8, word: Word) bool {
    if (word.end < text.len and text[word.end] == '=') return true;
    const joins = ".=_-";
    if (word.start >= 2 and std.mem.findScalar(u8, joins, text[word.start - 1]) != null and
        std.ascii.isAlphanumeric(text[word.start - 2])) return true;
    return word.end + 1 < text.len and std.mem.findScalar(u8, joins, text[word.end]) != null and
        std.ascii.isAlphanumeric(text[word.end + 1]);
}

/// Whether the run of ASCII letters and digits of `text` that holds the bytes before and at `at`
/// holds a digit.
fn runHoldsDigit(text: []const u8, at: usize) bool {
    var start = at;
    while (start > 0 and std.ascii.isAlphanumeric(text[start - 1])) start -= 1;
    var end = at;
    while (end < text.len and std.ascii.isAlphanumeric(text[end])) end += 1;
    for (text[start..end]) |c| if (std.ascii.isDigit(c)) return true;
    return false;
}

/// The fields of a view model that show back what the person typed, which a world's candidate for
/// it, such as the start of a file's name, made and no text of the app's is.
const typed_fields: std.StaticStringMap(void) = .initComptime(.{ .{"filter"}, .{"search"} });

/// The types whose slices are the parts of one text the core split, each part's `text` one after
/// another: a commit's message at what it links (`MessagePart`), and a block of a document at its
/// styles and links (`Run`). Their texts are read joined, as a value the world made may run across
/// them: "Leave app.js" is "Leave " and the path `app.js`.
fn isSplit(comptime T: type) bool {
    return T == gitdesk.types.MessagePart or T == gitdesk.types.Run;
}

/// Appends every text `x` holds, a value of a view model or of an event, to `texts`.
fn textsIn(a: Allocator, texts: *std.ArrayList([]const u8), x: anytype) !void {
    const T = @TypeOf(x);
    switch (@typeInfo(T)) {
        .pointer => |p| switch (p.size) {
            .slice => {
                if (p.child == u8) return texts.append(a, x);
                if (comptime isSplit(p.child)) return partsIn(a, texts, x);
                for (x) |item| try textsIn(a, texts, item);
            },
            .one => switch (@typeInfo(p.child)) {
                .@"fn", .@"opaque" => {},
                else => try textsIn(a, texts, x.*),
            },
            else => {},
        },
        .optional => if (x) |value| try textsIn(a, texts, value),
        .@"struct" => |s| inline for (s.field_names) |name| {
            // What the person typed, shown back as it was typed: a filter or a search of a list.
            if (comptime typed_fields.has(name)) continue;
            try textsIn(a, texts, @field(x, name));
        },
        .@"union" => |u| if (u.tag_type != null) switch (x) {
            inline else => |value| try textsIn(a, texts, value),
        },
        .array => for (x) |item| try textsIn(a, texts, item),
        else => {},
    }
}

/// Appends the texts of `parts`, the parts of one text (`isSplit`), to `texts`: their `text`s
/// joined, and the texts of their other fields each alone.
fn partsIn(a: Allocator, texts: *std.ArrayList([]const u8), parts: anytype) !void {
    if (parts.len == 1) {
        try texts.append(a, parts[0].text);
    } else if (parts.len > 1) {
        var joined: std.ArrayList(u8) = .empty;
        for (parts) |part| try joined.appendSlice(a, part.text);
        try texts.append(a, joined.items);
    }
    for (parts) |part| inline for (@typeInfo(@TypeOf(part)).@"struct".field_names) |name| {
        if (comptime std.mem.eql(u8, name, "text")) continue;
        try textsIn(a, texts, @field(part, name));
    };
}

/// Whether the `text`s of `parts` joined are `text`.
fn joinedIs(parts: anytype, text: []const u8) bool {
    var at: usize = 0;
    for (parts) |part| {
        if (!std.mem.startsWith(u8, text[at..], part.text)) return false;
        at += part.text.len;
    }
    return at == text.len;
}

/// Where in `x` the text `text` is, the very slice, by the fields and the items to it, or the
/// parts of a text whose `text`s joined it is (`isSplit`); null where it is nowhere.
fn whereIs(a: Allocator, x: anytype, text: []const u8) Allocator.Error!?[]const u8 {
    const T = @TypeOf(x);
    switch (@typeInfo(T)) {
        .pointer => |p| switch (p.size) {
            .slice => {
                if (p.child == u8) return if (x.ptr == text.ptr and x.len == text.len) "" else null;
                if (comptime isSplit(p.child)) if (x.len > 1 and joinedIs(x, text)) return "";
                for (x, 0..) |item, i| if (try whereIs(a, item, text)) |rest|
                    return try std.fmt.allocPrint(a, "[{d}]{s}", .{ i, rest });
                return null;
            },
            .one => return switch (@typeInfo(p.child)) {
                .@"fn", .@"opaque" => null,
                else => whereIs(a, x.*, text),
            },
            else => return null,
        },
        .optional => return if (x) |value| whereIs(a, value, text) else null,
        .@"struct" => |s| {
            inline for (s.field_names) |name| if (try whereIs(a, @field(x, name), text)) |rest|
                return try std.fmt.allocPrint(a, ".{s}{s}", .{ name, rest });
            return null;
        },
        .@"union" => |u| {
            if (u.tag_type == null) return null;
            switch (x) {
                inline else => |value, tag| return if (try whereIs(a, value, text)) |rest|
                    try std.fmt.allocPrint(a, ".{t}{s}", .{ tag, rest })
                else
                    null,
            }
        },
        .array => {
            for (x, 0..) |item, i| if (try whereIs(a, item, text)) |rest|
                return try std.fmt.allocPrint(a, "[{d}]{s}", .{ i, rest });
            return null;
        },
        else => return null,
    }
}

test "a word English's texts have and German's lack is found, but where the world made it" {
    var alone: EnglishAlone = try .init(std.testing.allocator);
    defer alone.deinit();
    // German's own words, and a value the world made in a German sentence.
    try std.testing.expectEqual(null, alone.foreign("3 Dateien auf main committen"));
    try std.testing.expectEqual(null, alone.foreign("„Draft the menu for the summer party“ rückgängig machen"));
    // An English sentence, and an English word beside a value the world made.
    try std.testing.expectEqualStrings("files", alone.foreign("Commit 3 files to main").?);
    const beside = "„Draft the menu for the summer party“, and the rest";
    try std.testing.expectEqualStrings("and", alone.foreign(beside).?);
    // A reflog entry the fake git names by its effect, beside when it was moved, and an English
    // word in the same place.
    try std.testing.expectEqual(null, alone.foreign("Switch \u{00b7} vor 44 Minuten"));
    try std.testing.expectEqualStrings("files", alone.foreign("3 files \u{00b7} vor 44 Minuten").?);
    // The lines of `.gitissuez` git-native-issuez writes around a mirror the world named, which a
    // diff shows, and the same word in a sentence.
    try std.testing.expectEqual(null, alone.foreign("[mirror \"codeberg\"]"));
    try std.testing.expectEqual(null, alone.foreign("[mirrors]"));
    try std.testing.expectEqualStrings("mirror", alone.foreign("Den mirror codeberg entfernen").?);
    // Runs of an issue's text the world made, one after another, the first ending in a digit: it
    // ends in a run that is no word. A word after them is no part of them.
    try std.testing.expectEqual(null, alone.foreign("See #a0See #a0*marks* and `code`"));
    try std.testing.expectEqualStrings("files", alone.foreign("See #a0See #a0 files").?);
    // The same text typed into an opaque block, which is Markdown, as the read view joins its runs,
    // its marks gone, and typed into a paragraph, which is written with its marks escaped. A word
    // after it is no part of it.
    try std.testing.expectEqual(null, alone.foreign("See #a0See #a0marks and code"));
    try std.testing.expectEqual(null, alone.foreign("\\*marks\\* and \\`code\\`"));
    try std.testing.expectEqualStrings("files", alone.foreign("marks and code files").?);
    // Runs the world typed one after another into a paragraph, joined with no space between, as
    // the read view shows them, and into an opaque block, as Markdown
    // reads them. A value the world made beside letters it didn't make cuts no word.
    try std.testing.expectEqual(null, alone.foreign("*marks* and `code`Plain wordsPlain words"));
    try std.testing.expectEqual(null, alone.foreign("Plain wordsmarks and codePlain words"));
    try std.testing.expectEqualStrings("words", alone.foreign("DateienPlain words").?);
    // Lines of the files a new repository is written with, which a diff of its first commit shows
    // as they are: of the GPL, of an ignore template, and of MIT's, whose line of copyright names
    // the year and the holder the world gave it. An English sentence that is none of them is
    // still found.
    const gpl = [_][]const u8{
        " Everyone is permitted to copy and distribute verbatim copies",
        "  The GNU General Public License is a free, copyleft license for",
    };
    for (gpl) |line| try std.testing.expectEqual(null, alone.foreign(line));
    try std.testing.expectEqual(null, alone.foreign("# Python"));
    try std.testing.expectEqual(null, alone.foreign("Copyright (c) 2026 Ada Lovelace"));
    try std.testing.expectEqual(null, alone.foreign("copies or substantial portions of the Software."));
    try std.testing.expectEqualStrings("Everyone", alone.foreign("Everyone may copy it").?);
}

test "the licenses the check of a German run knows are those the app core embeds" {
    const source = new_repository.templates;
    var tokenizer: std.zig.Tokenizer = .init(source);
    var embedded: usize = 0;
    while (true) {
        const token = tokenizer.next();
        if (token.tag == .eof) break;
        if (token.tag != .builtin or !std.mem.eql(u8, source[token.loc.start..token.loc.end], "@embedFile")) continue;
        try std.testing.expectEqual(.l_paren, tokenizer.next().tag);
        const literal = tokenizer.next();
        const path = source[literal.loc.start + 1 .. literal.loc.end - 1];
        for (EnglishAlone.licenses) |known| {
            if (std.mem.eql(u8, known, path)) break;
        } else return error.TestUnexpectedResult;
        embedded += 1;
    }
    try std.testing.expectEqual(EnglishAlone.licenses.len, embedded);
}

test "the parts of a text the core split are read joined, where a value the world made runs across them" {
    var alone: EnglishAlone = try .init(std.testing.allocator);
    defer alone.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const Part = gitdesk.types.MessagePart;
    const Details = struct { summaryParts: []const Part, descriptionParts: []const Part };
    // A summary a script types, split at the path it links, and an English sentence split at the
    // branch it names.
    const details: Details = .{
        .summaryParts = &.{ .{ .text = "Leave " }, .{ .text = "app.js", .reference = .path, .refersTo = "app.js" } },
        .descriptionParts = &.{ .{ .text = "Commit 3 files to " }, .{ .text = "main", .reference = .none } },
    };
    var texts: std.ArrayList([]const u8) = .empty;
    try textsIn(a, &texts, details);
    var found: std.ArrayList([]const u8) = .empty;
    for (texts.items) |text| if (alone.foreign(text)) |word| {
        try found.append(a, word);
        try std.testing.expectEqualStrings(".descriptionParts", (try whereIs(a, details, text)).?);
    };
    try std.testing.expectEqual(1, found.items.len);
    try std.testing.expectEqualStrings("files", found.items[0]);
}
