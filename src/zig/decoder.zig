const std = @import("std");
const opcodes = @import("opcodes.zig");
const fields = @import("fields.zig");
const byte_slice = @import("byte_slice.zig");
const Instruction = @import("instruction.zig").Instruction;

const assert = std.debug.assert;

pub fn decoder(bytes: []const u8) !void {
    var position: u32 = 0;

    while (position < bytes.len) {
        if (opcodes.opcode_map[bytes[position]]) |opcode| {
            const parsed = try opcodes.Opcode.parse(bytes[position..], opcode);
            const instruction = Instruction.from_parsed(&parsed);
            std.debug.print("{f}\n", .{instruction});

            position += parsed.byte_count;
        } else {
            return opcodes.OpcodeError.Unknown;
        }
    }
}
