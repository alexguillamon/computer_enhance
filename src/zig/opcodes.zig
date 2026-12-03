const std = @import("std");
const fields = @import("fields.zig");
const byte_slice = @import("byte_slice.zig");
const opcodes_declaration = @import("opcode_table.zig").opcodes_declaration;

const assert = std.debug.assert;

pub const OpcodeError = error{
    Unknown,
    InvalidExtension,
    DanglingPrefix,
};

pub const Mnemonic = enum {
    mov,
    push,
    pop,
    xchg,
    in,
    out,
    xlat,
    lea,
    lds,
    les,
    lahf,
    sahf,
    pushf,
    popf,
    add,
    adc,
    inc,
    aaa,
    daa,
    sub,
    sbb,
    dec,
    neg,
    cmp,
    aas,
    das,
    mul,
    imul,
    aam,
    div,
    idiv,
    aad,
    cbw,
    cwd,
    not,
    shl,
    shr,
    sar,
    rol,
    ror,
    rcl,
    rcr,
    @"and",
    @"test",
    @"or",
    xor,
    movs,
    cmps,
    scas,
    lods,
    stos,
    call,
    @"call far",
    jmp,
    @"jmp far",
    ret,
    retf,
    je,
    jl,
    jle,
    jb,
    jbe,
    jp,
    jo,
    js,
    jne,
    jnl,
    jg,
    jnb,
    ja,
    jnp,
    jno,
    jns,
    loop,
    loopz,
    loopnz,
    jcxz,
    int,
    int3,
    into,
    iret,
    clc,
    cmc,
    stc,
    cld,
    std,
    cli,
    sti,
    hlt,
    wait,
    lock,
    rep,
    repne,
    segment,
};

pub const Operation = struct {
    mnemonic: Mnemonic,
    readers: []const fields.ByteReaderName = &.{},
};

const MnemonicSource = union(enum) {
    fixed: Mnemonic,
    by_extension: [8]?Operation,

    fn resolve(self: MnemonicSource, extension: ?u3) OpcodeError!Operation {
        return switch (self) {
            .fixed => |mnemonic| .{ .mnemonic = mnemonic },
            .by_extension => |table| table[extension.?] orelse OpcodeError.InvalidExtension,
        };
    }
};

const Pattern = struct {
    bits: u8,
    len: u8,
    description: []const u8,
};

pub fn pattern(comptime code: []const u8, comptime description: []const u8) Pattern {
    if (code.len > 8) @compileError("pattern should be at most 8 characters");
    if (description.len > 128) @compileError("description should be at most 128 characters");
    var bits: u8 = 0;
    for (code) |c| {
        bits = bits << 1 | switch (c) {
            '1' => 1,
            '0' => 0,
            else => @compileError("a pattern can only contain 0 and 1 as characters"),
        };
    }
    return .{ .bits = bits, .len = code.len, .description = description };
}

pub const ParsedOpcode = struct {
    mnemonic: Mnemonic,
    fields: fields.FieldRecord,
    readers: fields.ByteReaderRecord,
    byte_count: u8,
};

pub const Opcode = struct {
    mnemonic: MnemonicSource,
    pattern: Pattern,
    sequence: []const fields.FieldName = &.{},
    readers: []const fields.ByteReaderName = &.{},
    implied: []const fields.Field = &.{},

    pub fn parse(
        bytes: []const u8,
        opcode: *const Opcode,
    ) !ParsedOpcode {
        var bit_idx: u8 = 0;
        var field_record: fields.FieldRecord = .{};
        var byte_reader_record: fields.ByteReaderRecord = .{};

        bit_idx += opcode.pattern.len;

        for (opcode.implied) |field| {
            field_record.store(field);
        }

        for (opcode.sequence) |field_name| {
            const byte_idx = byte_slice.idx_from_bit_position(bit_idx);
            try byte_slice.is_idx_out_of_bounds(byte_idx, bytes);
            const field = field_name.read(bytes[byte_idx], byte_slice.wrap_bit_idx(bit_idx));
            field_record.store(field);
            bit_idx += field_name.len();
        }

        const operation = try opcode.mnemonic.resolve(field_record.extension);

        for ([_][]const fields.ByteReaderName{ opcode.readers, operation.readers }) |reader_names| {
            for (reader_names) |reader_name| {
                const byte_idx = byte_slice.idx_from_bit_position(bit_idx);
                const reader, const bytes_read_count = try reader_name.read(bytes[byte_idx..], &field_record);
                byte_reader_record.store(reader);
                bit_idx += bytes_read_count * 8;
            }
        }

        assert(byte_slice.wrap_bit_idx(bit_idx) == 0);
        const byte_read_count = byte_slice.idx_from_bit_position(bit_idx);
        assert(byte_read_count <= 6);

        return .{
            .mnemonic = operation.mnemonic,
            .fields = field_record,
            .readers = byte_reader_record,
            .byte_count = byte_read_count,
        };
    }
};

comptime {
    @setEvalBranchQuota(100_000);
    for (opcodes_declaration) |op| {
        var has_extension = false;
        for (op.sequence) |field_name| {
            if (field_name == .extension) has_extension = true;
        }
        assert(has_extension == (op.mnemonic == .by_extension));

        var has_mod = false;
        for (op.sequence) |field_name| {
            if (field_name == .mod) has_mod = true;
        }
        var has_disp = false;
        for (op.readers) |reader| {
            if (reader == .disp) has_disp = true;
        }
        assert(has_mod == has_disp);

        var reader_names: []const fields.ByteReaderName = op.readers;
        switch (op.mnemonic) {
            .fixed => {},
            .by_extension => |table| for (table) |entry| {
                if (entry) |operation| reader_names = reader_names ++ operation.readers;
            },
        }

        for (reader_names) |reader| {
            const Reader = @FieldType(fields.ByteReader, @tagName(reader));
            for (Reader.needs) |need| {
                var exist = false;
                for (op.sequence) |field_name| {
                    if (field_name == need) {
                        assert(!exist);
                        exist = true;
                    }
                }

                for (op.implied) |implied| {
                    if (@as(fields.FieldName, implied) == need) {
                        assert(!exist);
                        exist = true;
                    }
                }
                assert(exist);
            }
        }
    }
}

fn build_opcode_map() [256]?*const Opcode {
    @setEvalBranchQuota(100_000);
    var table: [256]?*const Opcode = @splat(null);

    for (&opcodes_declaration) |*opcode| {
        assert(opcode.pattern.len >= 1);
        assert(opcode.pattern.len <= 8);

        const free_bits = 8 - opcode.pattern.len;
        const first = @as(u16, opcode.pattern.bits) << free_bits;
        const count = @as(u16, 1) << free_bits;

        const end = first + count;
        assert(end <= 256);

        for (first..end) |byte| {
            if (table[byte] != null) @compileError("more than one opcode matches the same byte index");
            table[byte] = opcode;
        }
    }
    return table;
}

pub const opcode_map = build_opcode_map();
