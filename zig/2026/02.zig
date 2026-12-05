const std = @import("std");
const utils = @import("utils.zig");

pub fn main(init: std.process.Init) !void {
    utils.io.setup(init);
    const file = try utils.io.readFileFromArg();
    var buf: [512 * 1024]u8 = undefined;
    const len = try file.readPositionalAll(init.io, &buf, 0);
    const result = try processBuf(buf[0..len]);
    try utils.io.printStdOutUnsafe("{f}", .{result});
}

fn processBuf(data: []const u8) !utils.Result {
    const order = "roygbv";

    // part 1
    var at: u8 = 'r';
    var acc: usize = 0;
    for (data) |c| {
        if (c == 10 or c == 13) continue;
        const at_pos = std.mem.indexOfScalar(u8, order, at).?;
        const c_pos = std.mem.indexOfScalar(u8, order, c).?;
        var diff = (c_pos + order.len - at_pos) % order.len;
        if (diff == 0) diff = order.len;
        acc += diff;
        at = c;
    }

    // part 2
    var r: usize = 0;
    var o: usize = 0;
    var y: usize = 0;
    var g: usize = 0;
    var b: usize = 0;
    var v: usize = 0;
    for (data) |c| {
        switch (c) {
            'r' => r += 1,
            'o' => o += 1,
            'y' => y += 1,
            'g' => g += 1,
            'b' => b += 1,
            'v' => v += 1,
            else => {},
        }
    }

    const cost_r = r * 6;
    var first_cost: usize = 5;
    const cost_v, first_cost = nextItem(v, first_cost);
    const cost_b, first_cost = nextItem(b, first_cost);
    const cost_g, first_cost = nextItem(g, first_cost);
    const cost_y, first_cost = nextItem(y, first_cost);
    const cost_o, first_cost = nextItem(o, first_cost);

    return .{
        .part1 = acc,
        .part2 = cost_r + cost_o + cost_y + cost_g + cost_b + cost_v,
    };
}

fn nextItem(count: usize, firstCost: usize) struct { usize, usize } {
    if (count > 0) {
        return .{ firstCost + (count - 1) * 6, 5 };
    }
    return .{ 0, firstCost - 1 };
}

test "sample" {
    const sample = "obbvb";
    const result = try processBuf(sample);
    try std.testing.expectEqual(16, result.part1);
    try std.testing.expectEqual(25, result.part2);
}
