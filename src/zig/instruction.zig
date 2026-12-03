const std = @import("std");
const fields = @import("fields.zig");
const opcodes = @import("opcodes.zig");

const assert = std.debug.assert;

pub const Address = union(enum) {
    based: struct { rm: u3, disp: fields.Disp },
    direct: u16,
};

pub const Operand = union(enum) {
    register: struct { reg: u3, w: fields.W },
    fixed_register: fields.Register,
    sr: fields.SR,
    memory: struct { address: Address, size: ?fields.W, segment: ?fields.SR },
    immediate: fields.Data,
    relative: struct { offset: i32, near: bool },
    far: fields.FarAddr,

    pub fn format(self: Operand, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        switch (self) {
            .register => |register| try writer.writeAll(fields.reg_to_string(register.reg, register.w)),
            .fixed_register => |register| try writer.writeAll(@tagName(register)),
            .sr => |sr| try writer.writeAll(@tagName(sr)),
            .memory => |memory| {
                if (memory.size) |size| try writer.print("{s} ", .{@tagName(size)});
                try writer.writeAll("[");
                if (memory.segment) |segment| try writer.print("{s}:", .{@tagName(segment)});
                switch (memory.address) {
                    .based => |based| {
                        try writer.writeAll(memory_base_table[based.rm]);
                        const disp: i16 = switch (based.disp) {
                            .none => 0,
                            .byte => |byte| byte,
                            .word => |word| @bitCast(word),
                        };
                        if (disp > 0) try writer.print(" + {d}", .{disp});
                        if (disp < 0) try writer.print(" - {d}", .{-@as(i32, disp)});
                    },
                    .direct => |address| try writer.print("{d}", .{address}),
                }
                try writer.writeAll("]");
            },
            .immediate => |data| switch (data) {
                inline else => |value| try writer.print("{d}", .{value}),
            },
            .relative => |relative| {
                if (relative.near) try writer.writeAll("near ");
                try writer.writeAll(if (relative.offset < 0) "$" else "$+");
                try writer.print("{d}", .{relative.offset});
            },
            .far => |far| try writer.print("{d}:{d}", .{ far.cs, far.ip }),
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

pub const Prefix = struct {
    lock: bool = false,
    rep: ?opcodes.Mnemonic = null,
    segment: ?fields.SR = null,
    split: bool = false,

    pub fn absorb(self: *Prefix, parsed: *const opcodes.ParsedOpcode) bool {
        switch (parsed.mnemonic) {
            .lock => self.lock = true,
            .rep, .repne => self.rep = parsed.mnemonic,
            .segment => {
                self.segment = parsed.fields.sr.?;
                self.split = self.lock or self.rep != null;
            },
            else => return false,
        }
        return true;
    }

    pub fn is_empty(self: Prefix) bool {
        return !self.lock and self.rep == null and self.segment == null;
    }
};

pub const Instruction = struct {
    prefix: Prefix,
    mnemonic: opcodes.Mnemonic,
    suffix: ?fields.W,
    destination: ?Operand,
    source: ?Operand,

    pub fn from_parsed(parsed: *const opcodes.ParsedOpcode, prefix: Prefix) Instruction {
        const record = &parsed.fields;
        const readers = &parsed.readers;
        const memory_size = if (record.reg == null and record.sr == null) record.w else null;

        const candidates = [_]?Operand{
            operand_from_reg(record) orelse operand_from_sr(record),
            operand_from_rm(record, readers, memory_size, prefix.segment),
            operand_from_data(readers) orelse
                operand_from_addr(readers, prefix.segment) orelse
                operand_from_data_8(readers) orelse
                operand_from_fixed_reg(record) orelse
                operand_from_v(record) orelse
                operand_from_ip_inc(readers, parsed.byte_count) orelse
                operand_from_far_addr(readers),
        };

        var operands: [2]?Operand = .{ null, null };
        var count: usize = 0;
        for (candidates) |candidate| {
            if (candidate) |operand| {
                assert(count < operands.len);
                operands[count] = operand;
                count += 1;
            }
        }
        if ((record.d orelse 1) == 0) std.mem.swap(?Operand, &operands[0], &operands[1]);

        return .{
            .prefix = prefix,
            .mnemonic = parsed.mnemonic,
            .suffix = if (count == 0) record.w else null,
            .destination = operands[0],
            .source = operands[1],
        };
    }

    pub fn format(self: Instruction, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        const separator = if (self.prefix.split) "\n" else " ";
        if (self.prefix.lock) try writer.print("lock{s}", .{separator});
        if (self.prefix.rep) |rep| try writer.print("{s}{s}", .{ @tagName(rep), separator });
        if (self.prefix.segment) |segment| {
            if (!is_memory(self.destination) and !is_memory(self.source)) try writer.print("{s} ", .{@tagName(segment)});
        }
        try writer.writeAll(@tagName(self.mnemonic));
        if (self.suffix) |w| try writer.writeAll(if (w == .byte) "b" else "w");
        if (self.destination) |destination| try writer.print(" {f}", .{destination});
        if (self.source) |source| try writer.print(", {f}", .{source});
    }
};

fn is_memory(operand: ?Operand) bool {
    const value = operand orelse return false;
    return value == .memory;
}

fn operand_from_reg(record: *const fields.FieldRecord) ?Operand {
    const reg = record.reg orelse return null;
    return .{ .register = .{ .reg = reg, .w = record.w.? } };
}

fn operand_from_sr(record: *const fields.FieldRecord) ?Operand {
    const sr = record.sr orelse return null;
    return .{ .sr = sr };
}

fn operand_from_rm(
    record: *const fields.FieldRecord,
    readers: *const fields.ByteReaderRecord,
    size: ?fields.W,
    segment: ?fields.SR,
) ?Operand {
    const mod = record.mod orelse return null;
    const rm = record.rm.?;
    if (mod == .register) return .{ .register = .{ .reg = rm, .w = record.w.? } };

    const disp = readers.disp.?;
    const address: Address = if (mod == .memory and rm == 0b110)
        .{ .direct = disp.word }
    else
        .{ .based = .{ .rm = rm, .disp = disp } };
    return .{ .memory = .{ .address = address, .size = size, .segment = segment } };
}

fn operand_from_data(readers: *const fields.ByteReaderRecord) ?Operand {
    const data = readers.data orelse return null;
    return .{ .immediate = data };
}

fn operand_from_addr(readers: *const fields.ByteReaderRecord, segment: ?fields.SR) ?Operand {
    const addr = readers.addr orelse return null;
    return .{ .memory = .{ .address = .{ .direct = addr.value }, .size = null, .segment = segment } };
}

fn operand_from_data_8(readers: *const fields.ByteReaderRecord) ?Operand {
    const data_8 = readers.data_8 orelse return null;
    return .{ .immediate = .{ .unsigned_8 = data_8.value } };
}

fn operand_from_fixed_reg(record: *const fields.FieldRecord) ?Operand {
    const register = record.fixed_reg orelse return null;
    return .{ .fixed_register = register };
}

fn operand_from_v(record: *const fields.FieldRecord) ?Operand {
    const v = record.v orelse return null;
    return switch (v) {
        0 => .{ .immediate = .{ .unsigned_8 = 1 } },
        1 => .{ .fixed_register = .cl },
    };
}

fn operand_from_ip_inc(readers: *const fields.ByteReaderRecord, byte_count: u8) ?Operand {
    if (readers.ip_inc_8) |ip_inc| {
        return .{ .relative = .{ .offset = @as(i32, ip_inc.value) + byte_count, .near = false } };
    }
    if (readers.ip_inc_16) |ip_inc| {
        return .{ .relative = .{ .offset = @as(i32, ip_inc.value) + byte_count, .near = true } };
    }
    return null;
}

fn operand_from_far_addr(readers: *const fields.ByteReaderRecord) ?Operand {
    const far_addr = readers.far_addr orelse return null;
    return .{ .far = far_addr };
}
