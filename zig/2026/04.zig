const std = @import("std");
const utils = @import("utils.zig");

pub fn main(init: std.process.Init) !void {
    utils.io.setup(init);
    const file = try utils.io.readFileFromArg();
    var buf: [512 * 1024]u8 = undefined;
    var reader = file.reader(init.io, &buf);
    const lines = try utils.io.Lines.read(init.gpa, &reader.interface);
    defer lines.deinit();
    const result = try processBuf(init.gpa, lines);
    try utils.io.printStdOutUnsafe("{f}", .{result});
}

fn processBuf(alloc: std.mem.Allocator, lines: utils.io.Lines) !utils.Result {
    var pool = try BufPool.init(alloc, 20000);
    defer pool.deinit();

    // part 1
    var acc: usize = 0;
    for (lines.lines) |line| {
        acc += try findMinRepeatingLen(line, &pool);
    }

    // part 2
    const full = try std.mem.concat(alloc, u8, lines.lines);
    defer alloc.free(full);
    const part2 = try findMinRepeatingLen(full, &pool);

    return .{ .part1 = acc, .part2 = part2 };
}

const BufPool = struct {
    alloc: std.mem.Allocator,
    buf: []u8,

    fn init(alloc: std.mem.Allocator, max: usize) !BufPool {
        return .{
            .alloc = alloc,
            .buf = try alloc.alloc(u8, max),
        };
    }
    fn deinit(self: *BufPool) void {
        self.alloc.free(self.buf);
    }
    fn get(self: *BufPool, size: usize) ![]u8 {
        if (size > self.buf.len) {
            return error.TooLarge;
        }
        return self.buf[0..size];
    }
    fn getCleared(self: *BufPool, size: usize, clearWith: u8) ![]u8 {
        const buf = try self.get(size);
        @memset(buf, clearWith);
        return buf;
    }
};

fn checkConflicts(data: []u8, len: usize, buf: []u8) bool {
    for (0..data.len) |i| {
        const idx = i % len;
        if (buf[idx] == data[i]) continue;
        if (buf[idx] != '?' and data[i] != '?') return false;
        if (data[i] != '?') buf[idx] = data[i];
    }
    return true;
}

fn findMinRepeatingLen(data: []u8, pool: *BufPool) !usize {
    for (1..data.len) |len| {
        const buf = try pool.getCleared(len, '?');
        if (checkConflicts(data, len, buf)) {
            return len;
        }
    }
    return data.len;
}

test "sample" {
    const sample =
        \\rgbrgbrgbr
        \\?rv
        \\o??v???y
        \\??bg?v??
        \\??b?????
        \\???
    ;
    var reader: std.Io.Reader = .fixed(sample);
    const lines = try utils.io.Lines.read(std.testing.allocator, &reader);
    defer lines.deinit();
    const result = try processBuf(std.testing.allocator, lines);
    try std.testing.expectEqual(16, result.part1);
}

test "sample2" {
    const sample =
        \\rro??
        \\?g
        \\?g???
        \\??r?????
        \\??g?
        \\??
        \\yy?v?o
        \\???v
        \\b?g??
        \\?y??v?or
        \\????r?o
        \\??
        \\?????
        \\?r??v?r
    ;
    var reader: std.Io.Reader = .fixed(sample);
    const lines = try utils.io.Lines.read(std.testing.allocator, &reader);
    defer lines.deinit();
    const result = try processBuf(std.testing.allocator, lines);
    try std.testing.expectEqual(16, result.part2);
}
