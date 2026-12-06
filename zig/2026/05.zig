const std = @import("std");
const utils = @import("utils.zig");

const Button = union(enum) {
    append: usize,
    mul: usize,
    div: usize,
    convertDigit: struct { usize, usize },
    oct,
    bksp,

    fn apply(self: Button, val: usize) usize {
        return switch (self) {
            .append => |x| val * 10 + x,
            .mul => |x| val * x,
            .div => |x| @divTrunc(val, x),
            .convertDigit => |x| o: {
                var buf: [1024]u8 = undefined;
                var strRepr = std.fmt.bufPrint(&buf, "{d}", .{val}) catch @panic("");
                const from: u8 = @intCast(48 + x.@"0");
                const to: u8 = @intCast(48 + x.@"1");
                for (0..strRepr.len) |i| {
                    if (strRepr[i] == from) {
                        strRepr[i] = to;
                    }
                }
                break :o std.fmt.parseInt(usize, strRepr, 10) catch @panic("");
            },
            .oct => o: {
                var buf: [1024]u8 = undefined;
                const octal = std.fmt.bufPrint(&buf, "{o}", .{val}) catch @panic("");
                break :o std.fmt.parseInt(usize, octal, 10) catch @panic("");
            },
            .bksp => @divTrunc(val, 10),
        };
    }

    fn parse(spec: []const u8) !Button {
        std.debug.assert(spec.len > 2);
        std.debug.assert(spec[0] == '[');
        std.debug.assert(spec[spec.len - 1] == ']');
        const inner = spec[1 .. spec.len - 1];
        if (std.mem.eql(u8, inner, "oct")) return .oct;
        if (std.mem.eql(u8, inner, "bksp")) return .bksp;
        if (inner[0] == '*') {
            const val = try std.fmt.parseInt(usize, inner[1..], 10);
            return .{ .mul = val };
        }
        if (inner[0] == '/') {
            const val = try std.fmt.parseInt(usize, inner[1..], 10);
            return .{ .div = val };
        }
        if (std.mem.indexOfScalar(u8, inner, '-')) |arrowStart| {
            const val1 = try std.fmt.parseInt(usize, inner[0..arrowStart], 10);
            const val2 = try std.fmt.parseInt(usize, inner[arrowStart + 2 ..], 10);
            return .{ .convertDigit = .{ val1, val2 } };
        }
        const val = try std.fmt.parseInt(usize, inner, 10);
        return .{ .append = val };
    }
};

pub fn main(init: std.process.Init) !void {
    utils.io.setup(init);
    const file = try utils.io.readFileFromArg();
    var buf: [512 * 1024]u8 = undefined;
    var reader = file.reader(init.io, &buf);
    const result = try processBuf(init.gpa, &reader.interface);
    try utils.io.printStdOutUnsafe("{f}", .{result});
}

fn processBuf(alloc: std.mem.Allocator, reader: *std.Io.Reader) !utils.Result {
    var btn = std.ArrayList(Button).empty;
    defer btn.deinit(alloc);
    while (try reader.takeDelimiter(' ')) |btnSpec| {
        const spec = std.mem.trimEnd(u8, btnSpec, &.{'\n'});
        const button = try Button.parse(spec);
        try btn.append(alloc, button);
    }
    const buttons = btn.items;

    // part 1
    var values = std.AutoHashMap(usize, void).init(alloc);
    defer values.deinit();
    for (buttons) |b1| {
        const v1 = b1.apply(0);
        try values.put(v1, {});
        for (buttons) |b2| {
            const v2 = b2.apply(v1);
            try values.put(v2, {});
            for (buttons) |b3| {
                const v3 = b3.apply(v2);
                try values.put(v3, {});
            }
        }
    }
    var acc: usize = 0;
    var it = values.keyIterator();
    while (it.next()) |val| {
        acc += val.*;
    }

    // part 2
    var values2 = std.AutoHashMap(usize, void).init(alloc);
    defer values2.deinit();
    var q = std.Deque(usize).empty;
    defer q.deinit(alloc);
    try q.pushBack(alloc, 0);
    while (q.popFront()) |val| {
        if (val > 9999) continue;
        if (values2.contains(val)) continue;
        try values2.put(val, {});
        for (buttons) |b| {
            try q.pushBack(alloc, b.apply(val));
        }
    }
    var acc2: usize = 0;
    var it2 = values2.keyIterator();
    while (it2.next()) |val| {
        acc2 += val.*;
    }

    return .{ .part1 = acc, .part2 = acc2 };
}

test "sample" {
    const sample = "[9] [*9] [/2] [1->9] [oct] [bksp]";
    var reader: std.Io.Reader = .fixed(sample);
    const result = try processBuf(std.testing.allocator, &reader);
    try std.testing.expectEqual(4268, result.part1);
    try std.testing.expectEqual(35332647, result.part2);
}
