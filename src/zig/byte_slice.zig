pub const ByteSliceError = error{
    IndexOutOfRange,
};

pub fn idx_from_bit_position(bit_idx: u8) u8 {
    return bit_idx / 8;
}

pub fn wrap_bit_idx(bit_idx: u8) u8 {
    return bit_idx % 8;
}

pub fn is_idx_out_of_bounds(idx: u8, range: []const u8) !void {
    if (idx >= range.len) return ByteSliceError.IndexOutOfRange;
}

pub fn read_signed_8(bytes: []const u8) !i8 {
    if (bytes.len >= 1) {
        return @bitCast(bytes[0]);
    } else {
        return ByteSliceError.IndexOutOfRange;
    }
}

pub fn read_unsigned_8(bytes: []const u8) !u8 {
    if (bytes.len >= 1) {
        return @bitCast(bytes[0]);
    } else {
        return ByteSliceError.IndexOutOfRange;
    }
}

pub fn read_unsigned_16(bytes: []const u8) !u16 {
    if (bytes.len >= 2) {
        return @as(u16, bytes[0]) | @as(u16, bytes[1]) << 8;
    } else {
        return ByteSliceError.IndexOutOfRange;
    }
}
