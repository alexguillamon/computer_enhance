const std = @import("std");
const Io = std.Io;
const Dir = std.Io.Dir;
const decoder = @import("decoder.zig").decoder;

const ZigError = error{
    ProgramNameNotSkipped,
};

const ArgError = error{
    NotProvided,
};

const PathError = error{
    TooLong,
};

const PATH_LIMIT = std.fs.max_path_bytes;

fn check_path_limit(path: []const u8) !void {
    if (path.len > PATH_LIMIT) return PathError.TooLong;
}

var file_buffer: [1024 * 1024]u8 = undefined;

pub fn main(init: std.process.Init) !void {
    var args = init.minimal.args.iterate();
    if (!args.skip()) return ZigError.ProgramNameNotSkipped;

    const file_path = args.next() orelse return ArgError.NotProvided;

    try check_path_limit(file_path);

    const content = try std.Io.Dir.readFile(Dir.cwd(), init.io, file_path, &file_buffer);

    try decoder(content);
}
