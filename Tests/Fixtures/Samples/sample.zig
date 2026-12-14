// A small Zig file, enough of the language to colour.
const std = @import("std");

const limit: usize = 3;

/// Counts how often each word appears.
fn countWords(allocator: std.mem.Allocator, text: []const u8) !usize {
    var counts = std.StringHashMap(usize).init(allocator);
    defer counts.deinit();

    var it = std.mem.tokenizeScalar(u8, text, ' ');
    while (it.next()) |word| {
        const entry = try counts.getOrPut(word);
        if (!entry.found_existing) entry.value_ptr.* = 0;
        entry.value_ptr.* += 1;
    }
    return counts.count();
}

pub fn main() !void {
    std.debug.print("{d}\n", .{try countWords(std.heap.page_allocator, "quick brown fox")});
}
