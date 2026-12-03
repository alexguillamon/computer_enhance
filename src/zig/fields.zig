const std = @import("std");
const byte_slice = @import("byte_slice.zig");

const assert = std.debug.assert;

pub const W = enum(u1) {
    byte = 0b0,
    word = 0b1,
};

pub const Mod = enum(u2) {
    memory = 0b00,
    memory_disp8 = 0b01,
    memory_disp16 = 0b10,
    register = 0b11,
};

pub const SR = enum(u2) {
    es = 0b00,
    cs = 0b01,
    ss = 0b10,
    ds = 0b11,
};

pub const Register = enum(u4) {
    al,
    cl,
    dl,
    bl,
    ah,
    ch,
    dh,
    bh,
    ax,
    cx,
    dx,
    bx,
    sp,
    bp,
    si,
    di,
};

const reg_to_string_table = [16]*const [2]u8{
    "al",
    "cl",
    "dl",
    "bl",
    "ah",
    "ch",
    "dh",
    "bh",
    "ax",
    "cx",
    "dx",
    "bx",
    "sp",
    "bp",
    "si",
    "di",
};

pub const FieldName = enum {
    d,
    w,
    s,
    mod,
    reg,
    extension,
    reserved,
    sr,
    rm,
    v,
    fixed_reg,

    pub fn len(self: FieldName) u8 {
        return switch (self) {
            inline else => |name| @bitSizeOf(@FieldType(Field, @tagName(name))),
        };
    }
    pub fn read(self: FieldName, byte: u8, bit_position: u8) Field {
        const right_shift: u8 = 8 - bit_position - self.len();
        const mask: u8 = (@as(u8, 1) << @intCast(self.len())) - 1;

        const bits: u8 = (byte >> @intCast(right_shift)) & mask;

        return switch (self) {
            inline else => |name| {
                const field = Field.from_bits(@FieldType(Field, @tagName(name)), bits);
                return @unionInit(Field, @tagName(name), field);
            },
        };
    }
};

pub const Field = union(FieldName) {
    d: u1,
    w: W,
    s: u1,
    mod: Mod,
    reg: u3,
    extension: u3,
    reserved: u1,
    sr: SR,
    rm: u3,
    v: u1,
    fixed_reg: Register,
    pub fn from_bits(comptime T: type, bits: u8) T {
        return switch (@typeInfo(T)) {
            .int => @intCast(bits),
            .@"enum" => @fromBackingInt(@intCast(bits)),
            else => @compileError("field can only be an integer or an enum"),
        };
    }
};

pub const FieldRecord = struct {
    d: ?u1 = null,
    w: ?W = null,
    s: ?u1 = null,
    mod: ?Mod = null,
    reg: ?u3 = null,
    extension: ?u3 = null,
    reserved: ?u1 = null,
    sr: ?SR = null,
    rm: ?u3 = null,
    v: ?u1 = null,
    fixed_reg: ?Register = null,

    pub fn store(self: *FieldRecord, field: Field) void {
        switch (field) {
            inline else => |value, name| @field(self, @tagName(name)) = value,
        }
    }
};

comptime {
    const info = @typeInfo(Field).@"union";

    for (info.field_names, info.field_types) |field, T| {
        assert(@hasField(FieldRecord, field));
        assert(@FieldType(FieldRecord, field) == ?T);
    }

    assert(@typeInfo(FieldRecord).@"struct".field_names.len == info.field_names.len);
}

pub const ByteReaderName = enum {
    disp,
    data,
    addr,
    data_8,
    ip_inc_8,
    ip_inc_16,
    far_addr,

    pub fn read(self: ByteReaderName, bytes: []const u8, fields: *const FieldRecord) !struct { ByteReader, u8 } {
        return switch (self) {
            inline else => |name| {
                const reader = try @FieldType(ByteReader, @tagName(name)).read(bytes, fields);
                const bytes_read = reader.bytes_read();
                return .{ @unionInit(ByteReader, @tagName(name), reader), bytes_read };
            },
        };
    }
};

pub const ByteReader = union(ByteReaderName) {
    disp: Disp,
    data: Data,
    addr: Addr,
    data_8: Data8,
    ip_inc_8: IpInc8,
    ip_inc_16: IpInc16,
    far_addr: FarAddr,
};

pub const Data8 = struct {
    value: u8,
    pub const needs = [_]FieldName{};
    pub fn bytes_read(_: Data8) u8 {
        return 1;
    }
    pub fn read(bytes: []const u8, _: *const FieldRecord) !Data8 {
        return .{ .value = try byte_slice.read_unsigned_8(bytes) };
    }
};

pub const IpInc8 = struct {
    value: i8,
    pub const needs = [_]FieldName{};
    pub fn bytes_read(_: IpInc8) u8 {
        return 1;
    }
    pub fn read(bytes: []const u8, _: *const FieldRecord) !IpInc8 {
        return .{ .value = try byte_slice.read_signed_8(bytes) };
    }
};

pub const IpInc16 = struct {
    value: i16,
    pub const needs = [_]FieldName{};
    pub fn bytes_read(_: IpInc16) u8 {
        return 2;
    }
    pub fn read(bytes: []const u8, _: *const FieldRecord) !IpInc16 {
        return .{ .value = @bitCast(try byte_slice.read_unsigned_16(bytes)) };
    }
};

pub const FarAddr = struct {
    ip: u16,
    cs: u16,
    pub const needs = [_]FieldName{};
    pub fn bytes_read(_: FarAddr) u8 {
        return 4;
    }
    pub fn read(bytes: []const u8, _: *const FieldRecord) !FarAddr {
        const ip = try byte_slice.read_unsigned_16(bytes);
        return .{ .ip = ip, .cs = try byte_slice.read_unsigned_16(bytes[2..]) };
    }
};

pub const Addr = struct {
    value: u16,
    pub const needs = [_]FieldName{};
    pub fn bytes_read(_: Addr) u8 {
        return 2;
    }
    pub fn read(bytes: []const u8, fields: *const FieldRecord) !Addr {
        inline for (needs) |name| {
            assert(@field(fields, @tagName(name)) != null);
        }
        return .{ .value = try byte_slice.read_unsigned_16(bytes) };
    }
};

pub const Data = union(enum) {
    unsigned_8: u8,
    unsigned_16: u16,
    signed_16: i16,
    pub const needs = [_]FieldName{ .w, .s };
    pub fn bytes_read(self: Data) u8 {
        return switch (self) {
            .unsigned_8 => 1,
            .unsigned_16 => 2,
            .signed_16 => 1,
        };
    }
    pub fn read(bytes: []const u8, fields: *const FieldRecord) !Data {
        inline for (needs) |name| {
            assert(@field(fields, @tagName(name)) != null);
        }
        return switch (fields.w.?) {
            .byte => .{ .unsigned_8 = try byte_slice.read_unsigned_8(bytes) },
            .word => switch (fields.s.?) {
                0 => .{ .unsigned_16 = try byte_slice.read_unsigned_16(bytes) },
                1 => .{ .signed_16 = @as(i16, try byte_slice.read_signed_8(bytes)) },
            },
        };
    }
};

pub const Disp = union(enum) {
    none,
    byte: i8,
    word: u16,
    pub fn bytes_read(self: Disp) u8 {
        return switch (self) {
            .none => 0,
            .byte => 1,
            .word => 2,
        };
    }
    pub const needs = [_]FieldName{ .mod, .rm };
    pub fn read(bytes: []const u8, fields: *const FieldRecord) !Disp {
        inline for (needs) |name| {
            assert(@field(fields, @tagName(name)) != null);
        }
        return switch (fields.mod.?) {
            .register => .none,
            .memory => switch (fields.rm.?) {
                0b110 => .{ .word = try byte_slice.read_unsigned_16(bytes) },
                else => .none,
            },
            .memory_disp8 => .{ .byte = try byte_slice.read_signed_8(bytes) },
            .memory_disp16 => .{ .word = try byte_slice.read_unsigned_16(bytes) },
        };
    }
};

pub const ByteReaderRecord = struct {
    disp: ?Disp = null,
    data: ?Data = null,
    addr: ?Addr = null,
    data_8: ?Data8 = null,
    ip_inc_8: ?IpInc8 = null,
    ip_inc_16: ?IpInc16 = null,
    far_addr: ?FarAddr = null,

    pub fn store(self: *ByteReaderRecord, reader: ByteReader) void {
        switch (reader) {
            inline else => |value, name| @field(self, @tagName(name)) = value,
        }
    }
};

comptime {
    const info = @typeInfo(ByteReader).@"union";

    for (info.field_names, info.field_types) |field, T| {
        assert(@hasField(ByteReaderRecord, field));
        assert(@FieldType(ByteReaderRecord, field) == ?T);
    }

    assert(@typeInfo(ByteReaderRecord).@"struct".field_names.len == info.field_names.len);
}

pub fn reg_to_string(reg: u3, w: W) *const [2]u8 {
    switch (w) {
        .byte => return reg_to_string_table[reg],
        .word => {
            const idx = @as(u4, 1) << 3 | @as(u4, reg);
            return reg_to_string_table[idx];
        },
    }
}
