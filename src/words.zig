//! The core's words in each language, by area: a type per area, in `words/en/`, with a field per
//! text and its English, and the table of a language picked by the language
//! (docs/adr/0312-each-language-is-a-table-of-the-cores-words.md).
//!
//! The machine's words are its `texts`, which the header exports, `Machine`. The app core's are
//! `Words`, the areas of its texts together, a field per text, which is the text's id: a text with
//! values is a format of the language with named places, which `say` formats.

const std = @import("std");
const Allocator = std.mem.Allocator;
const must = @import("uim").must;

pub const Language = @import("words/language.zig").Language;

/// The machine's words: its `texts`, which the header exports.
pub const Machine = @import("words/en/machine.zig");

/// The areas of the app core's texts, each the type of its words with their English, `en`.
const areas = [_]type{
    @import("words/en/words.zig"),
    @import("words/en/changes.zig"),
    @import("words/en/conflicts.zig"),
    @import("words/en/confirmations.zig"),
    @import("words/en/questions.zig"),
    @import("words/en/form_dialogs.zig"),
    @import("words/en/withheld.zig"),
    @import("words/en/forms.zig"),
    @import("words/en/calls.zig"),
    @import("words/en/history.zig"),
    @import("words/en/times.zig"),
    @import("words/en/authors.zig"),
    @import("words/en/issues.zig"),
    @import("words/en/log.zig"),
    @import("words/en/remote.zig"),
    @import("words/en/files.zig"),
    @import("words/en/completion.zig"),
    @import("words/en/outside.zig"),
    @import("words/en/repositories.zig"),
    @import("words/en/app_windows.zig"),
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
pub const Id = std.meta.FieldEnum(Words);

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
        inline else => |in| {
            const text = comptime textOf(in, id);
            if (@TypeOf(text) == Plural) return switch (category(in, values.count.value)) {
                inline else => |form| format(a, in, @field(text, @tagName(form)), values),
            };
            return format(a, in, text, values);
        },
    }
}

/// A text of the app core with no values, by its field of `Words`: a text of no number whose
/// English has no place.
pub const PlainId = plain_ids: {
    @setEvalBranchQuota(100_000);
    var names: []const [:0]const u8 = &.{};
    for (areas) |Area| {
        const info = @typeInfo(Area).@"struct";
        for (info.field_names, info.field_types) |name, T| {
            if (T != []const u8 or std.mem.findScalar(u8, @field(Area.en, name), '{') != null) continue;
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
        inline else => |in| switch (id) {
            inline else => |known| return comptime std.fmt.comptimePrint(
                textOf(in, @field(Id, @tagName(known))),
                .{},
            ),
        },
    }
}

/// The text `id` in `language`, from the area that declares it.
fn textOf(comptime language: Language, comptime id: Id) @FieldType(Words, @tagName(id)) {
    for (areas) |Area| if (@hasField(Area, @tagName(id))) {
        const table: Area = switch (language) {
            .english => Area.en,
        };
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
