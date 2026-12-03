const std = @import("std");
const fields = @import("fields.zig");
const opcodes = @import("opcodes.zig");

pub const Operand = union(enum) {
    register: struct { reg: u3, w: fields.W },
    sr: fields.SR,
    memory: struct { rm: u3, disp: fields.Disp },
    direct_address: u16,
    immediate: fields.Data,

    pub fn format(self: Operand, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        switch (self) {
            .register => |register| try writer.writeAll(fields.reg_to_string(register.reg, register.w)),
            .sr => |sr| try writer.writeAll(@tagName(sr)),
            .memory => |memory| {
                try writer.print("[{s}", .{memory_base_table[memory.rm]});
                const disp: i16 = switch (memory.disp) {
                    .none => 0,
                    .byte => |byte| byte,
                    .word => |word| @bitCast(word),
                };
                if (disp > 0) try writer.print(" + {d}", .{disp});
                if (disp < 0) try writer.print(" - {d}", .{-@as(i32, disp)});
                try writer.writeAll("]");
            },
            .direct_address => |address| try writer.print("[{d}]", .{address}),
            .immediate => |data| switch (data) {
                inline else => |value| try writer.print("{d}", .{value}),
            },
        }
    }
};

const memory_base_table = [8][]const u8{
    "bx + si",
    "bx + di",
    "bp + si",
    "bp + di",
    "si",
    "di",
    "bp",
    "bx",
};

pub const Instruction = struct {
    mnemonic: opcodes.Mnemonic,
    destination: Operand,
    source: Operand,

    pub fn from_parsed(parsed: *const opcodes.ParsedOpcode) Instruction {
        const mnemonic = parsed.mnemonic;
        const reg_operand = operand_from_reg(&parsed.fields) orelse operand_from_sr(&parsed.fields);
        const rm_operand = operand_from_rm(&parsed.fields, &parsed.readers);
        const data_operand = operand_from_data(&parsed.readers);
        const addr_operand = operand_from_addr(&parsed.readers);

        if (reg_operand) |reg| {
            const other = rm_operand orelse data_operand orelse addr_operand.?;
            return switch (parsed.fields.d.?) {
                1 => .{ .mnemonic = mnemonic, .destination = reg, .source = other },
                0 => .{ .mnemonic = mnemonic, .destination = other, .source = reg },
            };
        } else {
            return .{ .mnemonic = mnemonic, .destination = rm_operand.?, .source = data_operand.? };
        }
    }

    pub fn format(self: Instruction, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        try writer.print("{s} {f}, ", .{ @tagName(self.mnemonic), self.destination });
        if (self.destination == .memory or self.destination == .direct_address) {
            switch (self.source) {
                .immediate => |data| try writer.writeAll(if (data == .unsigned_8) "byte " else "word "),
                else => {},
            }
        }
        try writer.print("{f}", .{self.source});
    }
};

fn operand_from_reg(record: *const fields.FieldRecord) ?Operand {
    const reg = record.reg orelse return null;
    return .{ .register = .{ .reg = reg, .w = record.w.? } };
}

fn operand_from_sr(record: *const fields.FieldRecord) ?Operand {
    const sr = record.sr orelse return null;
    return .{ .sr = sr };
}

fn operand_from_rm(record: *const fields.FieldRecord, readers: *const fields.ByteReaderRecord) ?Operand {
    const mod = record.mod orelse return null;
    const rm = record.rm.?;
    const disp = readers.disp.?;

    return switch (mod) {
        .register => .{ .register = .{ .reg = rm, .w = record.w.? } },
        .memory => if (rm == 0b110)
            .{ .direct_address = disp.word }
        else
            .{ .memory = .{ .rm = rm, .disp = disp } },
        .memory_disp8, .memory_disp16 => .{ .memory = .{ .rm = rm, .disp = disp } },
    };
}

fn operand_from_data(readers: *const fields.ByteReaderRecord) ?Operand {
    const data = readers.data orelse return null;
    return .{ .immediate = data };
}

fn operand_from_addr(readers: *const fields.ByteReaderRecord) ?Operand {
    const addr = readers.addr orelse return null;
    return .{ .direct_address = addr.value };
}
