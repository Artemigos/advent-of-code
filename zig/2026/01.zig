const std = @import("std");
const utils = @import("utils.zig");

pub fn main(init: std.process.Init) !void {
    utils.io.setup(init);
    const file = try utils.io.readFileFromArg();
    defer file.close(init.io);
    var file_buffer: [4096]u8 = undefined;
    var file_reader = file.reader(init.io, &file_buffer);
    const result = try processBuf(&file_reader.interface, init.gpa);
    try utils.io.printStdOutUnsafe("{f}", .{result});
}

fn processBuf(reader: *std.Io.Reader, alloc: std.mem.Allocator) !utils.Result {
    var counters = std.AutoHashMap(u32, u32).init(alloc);
    defer counters.deinit();
    while (try reader.takeDelimiter('\n')) |line| {
        const val = try std.fmt.parseInt(u32, line, 10);
        if (counters.getEntry(val)) |entry| {
            entry.value_ptr.* += 1;
        } else {
            try counters.put(val, 1);
        }
    }
    var it = counters.iterator();
    const l = 3;
    var maxes: [l]struct { u32, u32 } = @splat(.{ 0, 0 });
    var mins: [l]struct { u32, u32 } = @splat(.{ std.math.maxInt(u32), std.math.maxInt(u32) });
    while (it.next()) |entry| {
        for (0..l) |i| {
            if (entry.value_ptr.* > maxes[i].@"1") {
                var j: isize = l - 2;
                while (j >= i) : (j -= 1) {
                    maxes[@intCast(j + 1)] = maxes[@intCast(j)];
                }
                maxes[i] = .{ entry.key_ptr.*, entry.value_ptr.* };
                break;
            }
            if (entry.value_ptr.* < mins[i].@"1") {
                var j: isize = l - 2;
                while (j >= i) : (j -= 1) {
                    mins[@intCast(j + 1)] = mins[@intCast(j)];
                }
                mins[i] = .{ entry.key_ptr.*, entry.value_ptr.* };
                break;
            }
        }
    }
    return .{
        .part1 = maxes[0].@"0" * maxes[1].@"0" * maxes[2].@"0",
        .part2 = mins[0].@"0" * mins[1].@"0" * mins[2].@"0",
    };
}

test "sample" {
    const sample =
        \\57
        \\57
        \\55
        \\57
        \\76
        \\78
        \\57
        \\45
        \\43
        \\78
        \\43
        \\76
        \\43
        \\78
        \\57
        \\45
        \\57
        \\76
        \\43
        \\43
        \\76
    ;
    var reader = std.Io.Reader.fixed(sample);
    const result = try processBuf(&reader, std.testing.allocator);
    try std.testing.expectEqual(186276, result.part1);
    try std.testing.expectEqual(193050, result.part2);
}
