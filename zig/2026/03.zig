const std = @import("std");
const utils = @import("utils.zig");

pub fn main(init: std.process.Init) !void {
    utils.io.setup(init);
    const file = try utils.io.readFileFromArg();
    var buf: [512 * 1024]u8 = undefined;
    var reader = file.reader(init.io, &buf);
    const lines = try utils.io.Lines.read(init.gpa, &reader.interface);
    defer lines.deinit();
    const result = try processBuf(lines);
    try utils.io.printStdOutUnsafe("{f}", .{result});
}

fn processBuf(lines: utils.io.Lines) !utils.Result {
    const h = lines.lines.len;
    const w = lines.lines[0].len;

    // part 1
    var acc: usize = 0;
    // pick top-left point
    for (0..h - 1) |y| {
        const maxH = h - 1 - y;
        for (0..w - 1) |x| {
            if (lines.lines[y][x] != '#') continue;
            const maxW = w - 1 - x;
            const maxSize = @min(maxH, maxW);
            // look for second point to the right
            for (x + 1..x + maxSize + 1) |x2| {
                // check the rest of the square
                const size = x2 - x;
                if (lines.lines[y][x2] == '#' and
                    lines.lines[y + size][x] == '#' and
                    lines.lines[y + size][x2] == '#')
                {
                    acc += 1;
                }
            }
        }
    }

    // part 2
    var acc2: usize = 0;
    // pick top-left point
    for (0..h - 1) |y| {
        for (0..w - 1) |x| {
            if (lines.lines[y][x] != '#') continue;
            // pick second point from the section to the right and below the first
            for (y + 1..h) |y2| {
                for (x + 1..w) |x2| {
                    if (lines.lines[y2][x2] != '#') continue;
                    // check the rest of the square
                    const dx = x2 - x;
                    const dy = y2 - y;
                    if (dy > x or y + dy + dx >= h) continue;
                    if (lines.lines[y + dx][x - dy] == '#' and lines.lines[y + dy + dx][x + dx - dy] == '#') {
                        acc2 += 1;
                    }
                }
            }
        }
    }

    return .{ .part1 = acc, .part2 = acc + acc2 };
}
