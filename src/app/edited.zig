//! `Edited(Item)`: a list the settings edit, as a pane or a sheet changed it and it waits to be
//! saved, and the place of the item it selects. The list as saved is not its own: each call that
//! needs it is handed it.

const std = @import("std");
const uim = @import("uim");
const must = uim.must;
const Allocator = std.mem.Allocator;
const Held = @import("held.zig").Held;

/// What a pane or a sheet does to the list it edits: adds an item, removes the one selected, or
/// selects the one at a place.
pub const ListChange = union(enum) { add, remove, select: u32 };

/// A list of `Item` the settings edit: the commit templates, the groups of the repositories, the
/// tools the person added.
pub fn Edited(comptime Item: type) type {
    return struct {
        const List = @This();

        /// The whole list as it was changed and waits to be saved; null while no change waits.
        pending: Held([]const Item) = .{},
        /// The place of the item selected; null while none is.
        place: ?u32 = null,

        /// The list as it is applied: `saved`, with a change that waits to be saved over it.
        pub fn applied(list: *const List, saved: []const Item) []const Item {
            return list.pending.get() orelse saved;
        }

        /// The place selected, where `items` has it; null where none is.
        pub fn placeIn(list: *const List, items: []const Item) ?u32 {
            const place = list.place orelse return null;
            return if (place < items.len) place else null;
        }

        /// The item of `items` at the place selected; null where none is, or `items` has no such
        /// place.
        pub fn itemIn(list: *const List, items: []const Item) ?Item {
            return items[list.placeIn(items) orelse return null];
        }

        /// The first item is selected where none is and `saved` has one, as a list beside the
        /// details of its row does.
        pub fn selectFirst(list: *List, saved: []const Item) void {
            if (list.place == null and saved.len > 0) list.place = 0;
        }

        /// The list applied is `items` from now on: it waits to be saved, unless it is `saved` and
        /// no change waits.
        pub fn apply(list: *List, gpa: Allocator, saved: []const Item, items: []const Item) void {
            if (list.pending.get() == null and uim.typed.eql(items, saved)) return;
            list.pending.set(gpa, items);
        }

        /// The item selected is `item` from now on, where one is.
        pub fn replace(list: *List, gpa: Allocator, saved: []const Item, item: Item) void {
            const items = list.applied(saved);
            const place = list.placeIn(items) orelse return;
            const changed = must(gpa.dupe(Item, items));
            defer gpa.free(changed);
            changed[place] = item;
            list.apply(gpa, saved, changed);
        }

        /// The list takes `change`: an item added ends it and is selected, `new(context, a,
        /// applied)` made in `a`; the item selected removed leaves the one after it selected, else
        /// the one before it, else none; a place selected is, where the list has it. Whether
        /// another item is selected than before.
        pub fn change(
            list: *List,
            comptime new: anytype,
            gpa: Allocator,
            context: anytype,
            saved: []const Item,
            how: ListChange,
        ) bool {
            const items = list.applied(saved);
            switch (how) {
                .add => {
                    var arena: std.heap.ArenaAllocator = .init(gpa);
                    defer arena.deinit();
                    const a = arena.allocator();
                    const added: Item = new(context, a, items);
                    const longer = must(std.mem.concat(a, Item, &.{ items, &.{added} }));
                    list.apply(gpa, saved, longer);
                    list.place = @intCast(longer.len - 1);
                    return true;
                },
                .remove => {
                    const place = list.placeIn(items) orelse return false;
                    var arena: std.heap.ArenaAllocator = .init(gpa);
                    defer arena.deinit();
                    const kept = [_][]const Item{ items[0..place], items[place + 1 ..] };
                    const shorter = must(std.mem.concat(arena.allocator(), Item, &kept));
                    list.apply(gpa, saved, shorter);
                    list.place = if (shorter.len == 0) null else @min(place, shorter.len - 1);
                    return true;
                },
                .select => |place| {
                    if (place >= items.len or list.place == place) return false;
                    list.place = place;
                    return true;
                },
            }
        }

        /// A call wrote `written` as saved: the change that waits is saved, unless another was
        /// applied since.
        pub fn wasSaved(list: *List, written: []const Item) void {
            const waiting = list.pending.get() orelse return;
            if (uim.typed.eql(written, waiting)) list.pending.clear();
        }

        /// A change failed to save: none waits any more, and the place selected is one `saved`
        /// has, its last where it was past it.
        pub fn notSaved(list: *List, saved: []const Item) void {
            list.pending.clear();
            const place = list.place orelse return;
            if (place >= saved.len) list.place = if (saved.len == 0) null else @intCast(saved.len - 1);
        }

        pub fn deinit(list: *List) void {
            list.pending.clear();
        }
    };
}

/// A new name of the tests: "new" and the length of the list.
fn newName(_: void, a: Allocator, items: []const []const u8) []const u8 {
    return must(std.fmt.allocPrint(a, "new {d}", .{items.len}));
}

test "an edited list waits to be saved once it differs, and selects what a change leaves" {
    const gpa = std.testing.allocator;
    const saved: []const []const u8 = &.{ "one", "two" };
    var list: Edited([]const u8) = .{};
    defer list.deinit();
    list.selectFirst(saved);
    try std.testing.expectEqual(0, list.place);
    // A place selected again, or one the list hasn't, selects no other.
    try std.testing.expect(!list.change(newName, gpa, {}, saved, .{ .select = 0 }));
    try std.testing.expect(!list.change(newName, gpa, {}, saved, .{ .select = 2 }));
    // The item replaced by itself waits for nothing.
    list.replace(gpa, saved, "one");
    try std.testing.expectEqual(null, list.pending.get());
    try std.testing.expect(list.change(newName, gpa, {}, saved, .add));
    try std.testing.expectEqualStrings("new 2", list.itemIn(list.applied(saved)).?);
    try std.testing.expect(list.change(newName, gpa, {}, saved, .remove));
    // The last removed leaves the one before it selected, and the list as saved still waits.
    try std.testing.expectEqual(1, list.place);
    try std.testing.expectEqual(2, list.pending.get().?.len);
    list.wasSaved(saved);
    try std.testing.expectEqual(null, list.pending.get());
    _ = list.change(newName, gpa, {}, saved, .add);
    list.notSaved(saved);
    try std.testing.expectEqual(null, list.pending.get());
    try std.testing.expectEqual(1, list.place);
}
