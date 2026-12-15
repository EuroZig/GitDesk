//! The spike of dvui on Zig 0.17.1 (docs/adr/0314-the-debug-tools-list-the-machine-once-and-follow-the-log.md,
//! step S): one window that scrolls a list of ten thousand rows and draws only those in view.
//! `zig build dvui-spike` runs it. Its header says how many rows the last frame drew.

const std = @import("std");
const dvui = @import("dvui");

pub const dvui_app: dvui.App = .{
    .config = .{ .options = .{
        .size = .{ .w = 640, .h = 480 },
        .title = "GitDesk dvui spike",
        .app = "gitdesk-dvui-spike",
        .org = "org.gitdesk",
    } },
    .frameFn = frame,
};
pub const main = dvui.App.main;
pub const panic = dvui.App.panic;
pub const std_options: std.Options = .{ .logFn = dvui.App.logFn };

const row_count = 10_000;

/// What a frame keeps for the next: where the list is scrolled to, the height of a row as the
/// first drawn measured it, and what the last frame drew.
var scroll_info: dvui.ScrollInfo = .{ .vertical = .given };
var row_height: f32 = 20;
var drawn: usize = 0;
var first_drawn: usize = 0;

fn frame() !dvui.App.Result {
    var outer = dvui.box(@src(), .{}, .{ .expand = .both, .background = true, .style = .window });
    defer outer.deinit();

    dvui.label(@src(), "{d} rows, {d} drawn, the first row {d}", .{ row_count, drawn, first_drawn }, .{
        .expand = .horizontal,
        .font = .theme(.heading),
    });

    scroll_info.virtual_size.h = row_height * row_count;
    var scroll = dvui.scrollArea(@src(), .{ .scroll_info = &scroll_info }, .{ .expand = .both });
    defer scroll.deinit();

    const view = scroll.si.viewport;
    const first: usize = @intFromFloat(@max(0, @floor(view.y / row_height)));
    const last: usize = @min(row_count, @as(usize, @intFromFloat(@ceil((view.y + view.h) / row_height))) + 1);
    drawn = 0;
    first_drawn = first;
    for (first..last) |i| {
        const y = @as(f32, @floatFromInt(i)) * row_height;
        var row = dvui.box(@src(), .{ .dir = .horizontal }, .{
            .id_extra = i,
            .expand = .horizontal,
            .rect = .{ .x = 0, .y = y, .w = 0, .h = row_height },
            .background = i % 2 == 1,
            .style = .content,
        });
        dvui.label(@src(), "Row {d}", .{i}, .{ .gravity_y = 0.5 });
        const id = row.data().id;
        row.deinit();
        if (dvui.minSizeGet(id)) |size| row_height = size.h;
        drawn += 1;
    }
    return .ok;
}
