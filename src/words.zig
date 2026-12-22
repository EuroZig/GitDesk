//! The core's words in each language, by area: a type per area, in `words/en/`, with a field per
//! text and its English, and the table of a language picked by the language
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).
//!
//! The machine's words are its `texts`, which the header exports, `Machine`. The app core's are
//! `Words`, the areas of its texts together, a field per text, which is the text's id: a text with
//! values is a format of the language with named places, which `say` formats. The words of the
//! cases of the machine's types are a table per enum in each language's `types/`, picked by `in`.

const std = @import("std");
const Allocator = std.mem.Allocator;
const must = @import("uim").must;

pub const Language = @import("words/language.zig").Language;

/// The machine's words: its `texts`, which the header exports.
pub const Machine = @import("words/en/machine.zig");

pub const Cases = @import("words/cases.zig").Cases;

/// The words of `language`, put together by `words/<lang>.zig`: `in(language).areas` has the tables
/// of the areas of the app core's texts, and `in(language).types` the tables of the cases of the
/// machine's types.
pub fn in(comptime language: Language) type {
    return switch (language) {
        .english => @import("words/en.zig"),
        .german => @import("words/de.zig"),
    };
}

/// The word of `value` in `language`, from the table `table` of each language's
/// `types/<file>.zig`. An enum words its cases with it, `wordIn(E, .<file>, .<table>, language,
/// value)`, passing itself to the table, so that the table is compiled against the enum and
/// `words/` imports nothing of `types/`. `against` is the enum, or a tuple of it and the further
/// types the table takes.
pub fn wordIn(
    comptime against: anytype,
    comptime file: @EnumLiteral(),
    comptime table: @EnumLiteral(),
    language: Language,
    value: EnumOf(against),
) []const u8 {
    const args = if (@TypeOf(against) == type) .{against} else against;
    switch (language) {
        inline else => |lang| {
            const tables = @field(in(lang).types, @tagName(file));
            const cases = comptime @call(.auto, @field(tables, @tagName(table)), args);
            return word(EnumOf(against), cases, value);
        },
    }
}

/// The enum a table of `wordIn` is compiled against: `against`, or the first of its types.
fn EnumOf(comptime against: anytype) type {
    return if (@TypeOf(against) == type) against else against[0];
}

/// The word of `value` in `cases`, a language's table of the cases of `E`.
fn word(comptime E: type, comptime cases: Cases(E), value: E) []const u8 {
    const table = comptime std.enums.EnumArray(E, []const u8).init(cases);
    return table.get(value);
}

/// The areas of the app core's texts, by their names in English's `areas`, each the type of its
/// words, declared by `words/en/<area>.zig`.
const area_names = declNames(in(.english).areas);
const areas = areas: {
    var types: [area_names.len]type = undefined;
    for (area_names, &types) |name, *Area| Area.* = @TypeOf(@field(in(.english).areas, name));
    break :areas types;
};

/// The app core's texts of every area, a field per text: a text of no number, `[]const u8`, or one
/// with a form per plural category of the language, `Plural`. A name two areas give a text is
/// refused here, as `duplicate struct field`.
pub const Words = words: {
    var names: []const [:0]const u8 = &.{};
    var types: []const type = &.{};
    for (areas) |Area| {
        const info = @typeInfo(Area).@"struct";
        names = names ++ info.field_names;
        types = types ++ info.field_types;
    }
    const attributes: [names.len]std.builtin.Type.Struct.FieldAttributes = @splat(.{});
    break :words @Struct(.auto, null, names[0..names.len], types[0..names.len], &attributes);
};

/// A text of the app core, by its field of `Words`.
pub const Id = id: {
    @setEvalBranchQuota(@typeInfo(Words).@"struct".field_names.len * 4);
    break :id std.meta.FieldEnum(Words);
};

pub const Plural = @import("words/plural.zig").Plural;
pub const category = @import("words/plural.zig").category;

/// A number that counts, which a format writes grouped by the language's separator of thousands:
/// "1,234 commits". A number that names something, a line or a year, is passed plain and is not
/// grouped.
pub const Count = struct {
    value: u64,
};

/// `value` as a count.
pub fn count(value: anytype) Count {
    return .{ .value = @intCast(value) };
}

/// The text `id` in `language`, a format with named places, formatted with `values`, a struct of a
/// field per place: a place with no value and a value no place takes are refused at compile time,
/// in each language, as every language's format is compiled against the same values. A count is a
/// `Count`; where the text is a `Plural`, the value `count` picks its form, which alone of the
/// values a form may leave out. A text with no values is returned as it is, with nothing allocated.
pub fn say(a: Allocator, language: Language, comptime id: Id, values: anytype) []const u8 {
    switch (language) {
        inline else => |lang| {
            const text = comptime textOf(lang, id);
            if (@TypeOf(text) == Plural) return switch (category(lang, values.count.value)) {
                inline else => |form| format(a, lang, @field(text, @tagName(form)), values),
            };
            return format(a, lang, text, values);
        },
    }
}

/// A text of the app core with no values, by its field of `Words`: a text of no number whose
/// English has no place.
pub const PlainId = plain_ids: {
    @setEvalBranchQuota(100_000);
    var names: []const [:0]const u8 = &.{};
    for (area_names) |area| {
        const english = @field(in(.english).areas, area);
        const info = @typeInfo(@TypeOf(english)).@"struct";
        for (info.field_names, info.field_types) |name, T| {
            if (T != []const u8 or std.mem.findScalar(u8, @field(english, name), '{') != null) continue;
            names = names ++ .{name};
        }
    }
    const Int = std.math.IntFittingRange(0, names.len - 1);
    break :plain_ids @Enum(Int, .exhaustive, names[0..names.len], &std.simd.iota(Int, names.len));
};

/// The text `id` in `language`, a text with no values: a place in it, in any language, is refused at
/// compile time.
pub fn plain(language: Language, id: PlainId) []const u8 {
    switch (language) {
        inline else => |lang| switch (id) {
            inline else => |known| return comptime std.fmt.comptimePrint(
                textOf(lang, @field(Id, @tagName(known))),
                .{},
            ),
        },
    }
}

/// The text `id` in `language`, from the language's table of the area that declares it.
fn textOf(comptime language: Language, comptime id: Id) @FieldType(Words, @tagName(id)) {
    for (area_names, areas) |area, Area| if (@hasField(Area, @tagName(id))) {
        const table: Area = @field(in(language).areas, area);
        return @field(table, @tagName(id));
    };
    unreachable;
}

/// `form` of `language` formatted with `values`: each `Count` grouped by the language's separator,
/// and the value `count` left out of a plural's form that names no count.
fn format(a: Allocator, comptime language: Language, comptime form: []const u8, values: anytype) []const u8 {
    const Values = @TypeOf(values);
    const Args = ArgsOf(Values, form, textOf(language, .thousands));
    if (@typeInfo(Args).@"struct".field_names.len == 0) return comptime std.fmt.comptimePrint(form, .{});
    var args: Args = undefined;
    inline for (@typeInfo(Args).@"struct".field_names) |name| {
        const value = @field(values, name);
        @field(args, name) = if (@TypeOf(value) == Count) .{ .value = value.value } else value;
    }
    return must(a.print(form, args));
}

/// The values `Values` as `form` takes them: a `Count` as `Grouped`, a number of the source as an
/// `i64`, and without the value `count` where `form` is a plural's form that names no count.
fn ArgsOf(comptime Values: type, comptime form: []const u8, comptime separator: []const u8) type {
    const info = @typeInfo(Values).@"struct";
    const counted = std.mem.find(u8, form, "{[count]") != null;
    var names: []const [:0]const u8 = &.{};
    var types: []const type = &.{};
    for (info.field_names, info.field_types) |name, T| {
        if (std.mem.eql(u8, name, "count") and T == Count and !counted) continue;
        names = names ++ .{name};
        // A number written in the source is held as one of run time, as any other value is.
        types = types ++ .{if (T == Count) Grouped(separator) else if (T == comptime_int) i64 else T};
    }
    const attributes: [names.len]std.builtin.Type.Struct.FieldAttributes = @splat(.{});
    return @Struct(.auto, null, names[0..names.len], types[0..names.len], &attributes);
}

/// A count as a format writes it with `{d}`: its digits in groups of three, `separator` between them.
fn Grouped(comptime separator: []const u8) type {
    return struct {
        value: u64,

        pub fn formatNumber(grouped: @This(), w: *std.Io.Writer, _: std.fmt.Number) std.Io.Writer.Error!void {
            var buffer: [20]u8 = undefined;
            const digits = std.fmt.bufPrint(&buffer, "{d}", .{grouped.value}) catch unreachable;
            for (digits, 0..) |digit, i| {
                if (i != 0 and (digits.len - i) % 3 == 0) try w.writeAll(separator);
                try w.writeByte(digit);
            }
        }
    };
}

/// The public declarations of a container, none of any other type.
fn declNames(comptime T: type) []const [:0]const u8 {
    return switch (@typeInfo(T)) {
        inline .@"struct", .@"enum", .@"union" => |info| info.decl_names,
        else => &.{},
    };
}

test "every word of every case of the machine's types is read in each language, at run time and at compile time" {
    const types = @import("types.zig");
    @setEvalBranchQuota(1_000_000);
    var words: usize = 0;
    inline for (comptime declNames(types)) |name| {
        const T = @field(types, name);
        if (@TypeOf(T) != type) continue;
        // A word is a public function of a type of the machine that takes a case and the language,
        // as uim reads it for the header.
        inline for (comptime declNames(T)) |decl| {
            const info = @typeInfo(@TypeOf(@field(T, decl)));
            if (info != .@"fn") continue;
            const params = info.@"fn".param_types;
            if (params.len != 2 or params[1] != Language or info.@"fn".return_type != []const u8) continue;
            const Case = params[0] orelse continue;
            if (@typeInfo(Case) != .@"enum") continue;
            const f = @field(T, decl);
            inline for (comptime std.enums.values(Case)) |case| {
                inline for (comptime std.enums.values(Language)) |language| {
                    const known = comptime f(case, language);
                    var running = language;
                    _ = &running;
                    try std.testing.expectEqualStrings(known, f(case, running));
                    try std.testing.expect(std.unicode.utf8ValidateSlice(known));
                    words += 1;
                }
            }
        }
    }
    try std.testing.expect(words > 0);
}

test "each language has English's areas, each a table of the area's type, and no other" {
    inline for (comptime std.enums.values(Language)) |language| {
        const other = in(language).areas;
        try std.testing.expect(comptime sameNames(area_names, declNames(other)));
        inline for (area_names, areas) |area, Area| try std.testing.expect(@TypeOf(@field(other, area)) == Area);
    }
}

/// The longest a reason an action is withheld may be: a tooltip's length
/// (docs/ux/macos-conventions.md).
const max_reason = 75;

// A reason with places, a number or an operation's name, is measured without what is filled in:
// each `{…}` of the format counts nothing. The length is in code points, not in bytes, as German
// has umlauts.
test "no reason an action is withheld is longer than a tooltip may be, in any language" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A line per reason that is too long, so that the failure names them all.
    var long: std.ArrayList(u8) = .empty;
    inline for (comptime std.enums.values(Language)) |language| {
        const reasons = in(language).areas.withheld;
        inline for (@typeInfo(@TypeOf(reasons)).@"struct".field_names) |name| {
            const reason = @field(reasons, name);
            const forms: []const []const u8 = if (@TypeOf(reason) == Plural)
                &.{ reason.one, reason.other }
            else
                &.{reason};
            for (forms) |form| {
                const length = try lengthUnfilled(form);
                if (length > max_reason) {
                    try long.print(a, "{t} {s}: {d} characters\n", .{ language, name, length });
                }
            }
        }
    }
    try std.testing.expectEqualStrings("", long.items);
}

/// The code points of `format` outside its places.
fn lengthUnfilled(format_text: []const u8) !usize {
    var length: usize = 0;
    var rest = format_text;
    while (std.mem.findScalar(u8, rest, '{')) |open| {
        length += try std.unicode.utf8CountCodepoints(rest[0..open]);
        const close = std.mem.findScalarPos(u8, rest, open, '}').?;
        rest = rest[close + 1 ..];
    }
    return length + try std.unicode.utf8CountCodepoints(rest);
}

test "a count is grouped by the language's separator of thousands, and a plural's form picked by its rule" {
    const a = std.testing.allocator;
    const english = say(a, .english, .changed_files, .{ .count = count(1234) });
    defer a.free(english);
    try std.testing.expectEqualStrings("1,234 changed files", english);
    const german = say(a, .german, .changed_files, .{ .count = count(1234) });
    defer a.free(german);
    try std.testing.expectEqualStrings("1.234 geänderte Dateien", german);
    const one = say(a, .german, .changed_files, .{ .count = count(1) });
    defer a.free(one);
    try std.testing.expectEqualStrings("1 geänderte Datei", one);
}

test "each language has English's tables of the cases, and no other" {
    inline for (comptime std.enums.values(Language)) |language| {
        const english = in(.english).types;
        const other = in(language).types;
        try std.testing.expect(comptime sameNames(declNames(english), declNames(other)));
        inline for (comptime declNames(english)) |file| {
            const tables = comptime sameNames(declNames(@field(english, file)), declNames(@field(other, file)));
            try std.testing.expect(tables);
        }
    }
}

/// Whether two lists of names, each without a name twice, name the same.
fn sameNames(comptime a: []const [:0]const u8, comptime b: []const [:0]const u8) bool {
    @setEvalBranchQuota(100 * a.len * b.len + 1000);
    if (a.len != b.len) return false;
    for (a) |name| {
        for (b) |other| {
            if (std.mem.eql(u8, name, other)) break;
        } else return false;
    }
    return true;
}
