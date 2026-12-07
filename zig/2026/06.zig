const std = @import("std");
const utils = @import("utils.zig");

pub fn main(init: std.process.Init) !void {
    utils.io.setup(init);
    const file = try utils.io.readFileFromArg();
    defer file.close(init.io);
    var buf: [512 * 1024]u8 = undefined;
    var reader = file.reader(init.io, &buf);
    const lines = try utils.io.Lines.read(init.gpa, &reader.interface);
    defer lines.deinit();
    const result = try processLines(init.gpa, lines);
    try utils.io.printStdOutUnsafe("{d}\n{d},{d}\n", .{ result.part1, result.part2.@"0", result.part2.@"1" });
}

const Result = struct {
    part1: u64,
    part2: struct { usize, usize },
};

const Graph = struct {
    alloc: std.mem.Allocator,
    edges: std.AutoHashMap(u16, std.AutoHashMap(u16, void)),
    nodes: std.AutoHashMap(u16, void),
    fn init(alloc: std.mem.Allocator) Graph {
        return .{
            .alloc = alloc,
            .edges = .init(alloc),
            .nodes = .init(alloc),
        };
    }
    fn deinit(self: *Graph) void {
        var it = self.edges.valueIterator();
        while (it.next()) |edge| {
            edge.deinit();
        }
        self.edges.deinit();
        self.nodes.deinit();
    }
    fn _setEdge(self: *Graph, from: u16, to: u16) !void {
        var val = try self.edges.getOrPut(from);
        if (!val.found_existing) {
            val.value_ptr.* = .init(self.alloc);
        }
        try val.value_ptr.put(to, {});
    }
    fn addEdge(self: *Graph, from: u16, to: u16) !void {
        try self._setEdge(from, to);
        try self._setEdge(to, from);
        try self.nodes.put(from, {});
        try self.nodes.put(to, {});
    }
    fn distField(self: *Graph, alloc: std.mem.Allocator, start: u16) !std.AutoHashMap(u16, usize) {
        var result = std.AutoHashMap(u16, usize).init(alloc);
        var q = std.Deque(struct { u16, usize }).empty;
        defer q.deinit(alloc);
        try q.pushBack(alloc, .{ start, 0 });
        while (q.popFront()) |item| {
            const node, const dist = item;
            const r = try result.getOrPut(node);
            if (!r.found_existing) {
                r.value_ptr.* = dist;
                const edges = self.edges.get(node).?;
                var it = edges.keyIterator();
                while (it.next()) |next| {
                    try q.pushBack(alloc, .{ next.*, dist + 1 });
                }
            }
        }
        return result;
    }
};

fn triangulate(df1: std.AutoHashMap(u16, usize), df2: std.AutoHashMap(u16, usize), side: usize, node: u16) struct { usize, usize } {
    // Equation 1:
    // x + y == d1
    // => y = d1 - x
    // Equation 2:
    // side - x + y == d2
    // => side - x + d1 - x == d2
    // => -2x == d2 - d1 - side
    // => x == (side + d1 - d2)/2
    const d1 = df1.get(node).?;
    const d2 = df2.get(node).?;
    const x = @divExact(side + d1 - d2, 2);
    const y = d1 - x;
    return .{ x, y };
}

fn processLines(alloc: std.mem.Allocator, lines: utils.io.Lines) !Result {
    var graph = Graph.init(alloc);
    defer graph.deinit();

    // parse
    for (lines.lines) |line| {
        const sep = std.mem.indexOfScalar(u8, line, '-').?;
        const left = try std.fmt.parseInt(u16, line[0..sep], 10);
        var at = sep + 1;
        while (std.mem.findScalarPos(u8, line, at, ',')) |i| {
            const num = try std.fmt.parseInt(u16, line[at..i], 10);
            try graph.addEdge(left, num);
            at = i + 1;
        }
        const num = try std.fmt.parseInt(u16, line[at..], 10);
        try graph.addEdge(left, num);
    }

    // part 1
    var cornersBuf: [4]u16 = undefined;
    var corners = std.ArrayList(u16).initBuffer(&cornersBuf);

    var nodesIt = graph.nodes.keyIterator();
    while (nodesIt.next()) |node| {
        const edges = graph.edges.get(node.*).?;
        if (edges.unmanaged.size == 2) {
            corners.appendAssumeCapacity(node.*);
        }
    }
    std.debug.assert(corners.items.len == 4);

    var distFields: [4]std.AutoHashMap(u16, usize) = undefined;
    for (0..cornersBuf.len) |i| {
        distFields[i] = try graph.distField(alloc, cornersBuf[i]);
    }
    defer {
        for (0..distFields.len) |i| {
            distFields[i].deinit();
        }
    }

    nodesIt = graph.nodes.keyIterator();
    var part1: u16 = 0;
    while (nodesIt.next()) |node| {
        const d0 = distFields[0].get(node.*).?;
        const d1 = distFields[1].get(node.*).?;
        const d2 = distFields[2].get(node.*).?;
        const d3 = distFields[3].get(node.*).?;
        if (d0 == d1 and d0 == d2 and d0 == d3) {
            part1 = node.*;
            break;
        }
    }
    std.debug.assert(part1 != 0);

    // part 2

    // sort opposite corners together
    const df0 = distFields[0];
    if (df0.get(cornersBuf[2]).? > df0.get(cornersBuf[1]).? or df0.get(cornersBuf[3]).? > df0.get(cornersBuf[1]).?) {
        const i: usize = if (df0.get(cornersBuf[2]).? > df0.get(cornersBuf[3]).?) 2 else 3;
        const tmpC = cornersBuf[1];
        cornersBuf[1] = cornersBuf[i];
        cornersBuf[i] = tmpC;
        const tmpDf = distFields[1];
        distFields[1] = distFields[i];
        distFields[i] = tmpDf;
    }

    // solve
    const side = df0.get(cornersBuf[2]).?;
    const part2: struct { usize, usize } = o: for ([_]struct { usize, usize }{
        .{ 0, 2 },
        .{ 0, 3 },
        .{ 1, 2 },
        .{ 1, 3 },
        .{ 2, 0 },
        .{ 2, 1 },
        .{ 3, 0 },
        .{ 3, 1 },
    }) |pair| {
        const df1 = distFields[pair.@"0"];
        const df2 = distFields[pair.@"1"];
        const d1 = triangulate(df1, df2, side, 1);
        const d2 = triangulate(df1, df2, side, 2);
        const d3 = triangulate(df1, df2, side, 3);
        if (d1.@"0" > d2.@"0" and d1.@"0" - d2.@"0" == 18 and d3.@"0" > d1.@"0" and d3.@"0" - d1.@"0" == 9 and d2.@"1" > d1.@"1" and d2.@"1" - d1.@"1" == 29 and d3.@"1" > d1.@"1" and d3.@"1" - d1.@"1" == 5) {
            const dx: usize = 47 - d1.@"0";
            const dy: usize = 30 - d1.@"1";
            const d2026 = triangulate(df1, df2, side, 2026);
            break :o .{ d2026.@"0" + dx, d2026.@"1" + dy };
        }
    } else .{ 0, 0 };

    return .{ .part1 = part1, .part2 = part2 };
}

test "sample" {
    const sample =
        \\7-8
        \\6-9,8
        \\1-4,6
        \\5-7,6,2
        \\9-2,4
        \\3-1
        \\8-3
    ;
    var reader = std.Io.Reader.fixed(sample);
    const lines = try utils.io.Lines.read(std.testing.allocator, &reader);
    defer lines.deinit();
    const result = try processLines(std.testing.allocator, lines);
    try std.testing.expectEqual(6, result.part1);
}
