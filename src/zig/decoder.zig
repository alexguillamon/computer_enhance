const std = @import("std");
const opcodes = @import("opcodes.zig");
const fields = @import("fields.zig");
const byte_slice = @import("byte_slice.zig");
const instruction = @import("instruction.zig");
const Instruction = instruction.Instruction;

const assert = std.debug.assert;

pub fn decoder(bytes: []const u8) !void {
    var position: u32 = 0;
    var prefix: instruction.Prefix = .{};

    while (position < bytes.len) {
        if (opcodes.opcode_map[bytes[position]]) |opcode| {
            const parsed = try opcodes.Opcode.parse(bytes[position..], opcode);
            position += parsed.byte_count;

            if (prefix.absorb(&parsed)) continue;

            const decoded = Instruction.from_parsed(&parsed, prefix);
            std.debug.print("{f}\n", .{decoded});
            prefix = .{};
        } else {
            return opcodes.OpcodeError.Unknown;
        }
    }

    if (!prefix.is_empty()) return opcodes.OpcodeError.DanglingPrefix;
}
