const fields = @import("fields.zig");
const Opcode = @import("opcodes.zig").Opcode;
const Mnemonic = @import("opcodes.zig").Mnemonic;
const pattern = @import("opcodes.zig").pattern;

pub const opcodes_declaration = [_]Opcode{
    .{
        .mnemonic = .{ .fixed = .mov },
        .pattern = pattern("100010", "mov_reg_mem_to_from_reg"),
        .sequence = &.{ .d, .w, .mod, .reg, .rm },
        .readers = &.{.disp},
        .implied = &.{},
    },
    .{
        .mnemonic = .{ .by_extension = .{ .{ .mnemonic = .mov }, null, null, null, null, null, null, null } },
        .pattern = pattern("1100011", "mov_imm_to_reg_mem"),
        .sequence = &.{ .w, .mod, .extension, .rm },
        .readers = &.{ .disp, .data },
        .implied = &.{.{ .s = 0 }},
    },
    .{
        .mnemonic = .{ .fixed = .mov },
        .pattern = pattern("1011", "mov_imm_to_reg"),
        .sequence = &.{ .w, .reg },
        .readers = &.{.data},
        .implied = &.{ .{ .d = 1 }, .{ .s = 0 } },
    },
    .{
        .mnemonic = .{ .fixed = .mov },
        .pattern = pattern("1010000", "mov_mem_to_acc"),
        .sequence = &.{.w},
        .readers = &.{.addr},
        .implied = &.{ .{ .d = 1 }, .{ .reg = 0b000 } },
    },
    .{
        .mnemonic = .{ .fixed = .mov },
        .pattern = pattern("1010001", "mov_acc_to_mem"),
        .sequence = &.{.w},
        .readers = &.{.addr},
        .implied = &.{ .{ .d = 0 }, .{ .reg = 0b000 } },
    },
    .{
        .mnemonic = .{ .fixed = .mov },
        .pattern = pattern("10001110", "mov_reg_mem_to_sr"),
        .sequence = &.{ .mod, .reserved, .sr, .rm },
        .readers = &.{.disp},
        .implied = &.{ .{ .d = 1 }, .{ .w = .word } },
    },
    .{
        .mnemonic = .{ .fixed = .mov },
        .pattern = pattern("10001100", "mov_sr_to_reg_mem"),
        .sequence = &.{ .mod, .reserved, .sr, .rm },
        .readers = &.{.disp},
        .implied = &.{ .{ .d = 0 }, .{ .w = .word } },
    },
    .{
        .mnemonic = .{ .by_extension = .{ .{ .mnemonic = .pop }, null, null, null, null, null, null, null } },
        .pattern = pattern("10001111", "pop_reg_mem"),
        .sequence = &.{ .mod, .extension, .rm },
        .readers = &.{.disp},
        .implied = &.{.{ .w = .word }},
    },
    .{
        .mnemonic = .{ .fixed = .push },
        .pattern = pattern("01010", "push_reg"),
        .sequence = &.{.reg},
        .implied = &.{.{ .w = .word }},
    },
    .{
        .mnemonic = .{ .fixed = .pop },
        .pattern = pattern("01011", "pop_reg"),
        .sequence = &.{.reg},
        .implied = &.{.{ .w = .word }},
    },
    .{
        .mnemonic = .{ .fixed = .xchg },
        .pattern = pattern("1000011", "xchg_reg_mem_with_reg"),
        .sequence = &.{ .w, .mod, .reg, .rm },
        .readers = &.{.disp},
        .implied = &.{.{ .d = 1 }},
    },
    .{
        .mnemonic = .{ .fixed = .xchg },
        .pattern = pattern("10010", "xchg_reg_with_acc"),
        .sequence = &.{.reg},
        .implied = &.{ .{ .d = 1 }, .{ .w = .word }, .{ .fixed_reg = .ax } },
    },
    .{
        .mnemonic = .{ .fixed = .in },
        .pattern = pattern("1110010", "in_fixed_port"),
        .sequence = &.{.w},
        .readers = &.{.data_8},
        .implied = &.{ .{ .d = 1 }, .{ .reg = 0b000 } },
    },
    .{
        .mnemonic = .{ .fixed = .in },
        .pattern = pattern("1110110", "in_variable_port"),
        .sequence = &.{.w},
        .implied = &.{ .{ .d = 1 }, .{ .reg = 0b000 }, .{ .fixed_reg = .dx } },
    },
    .{
        .mnemonic = .{ .fixed = .out },
        .pattern = pattern("1110011", "out_fixed_port"),
        .sequence = &.{.w},
        .readers = &.{.data_8},
        .implied = &.{ .{ .d = 0 }, .{ .reg = 0b000 } },
    },
    .{
        .mnemonic = .{ .fixed = .out },
        .pattern = pattern("1110111", "out_variable_port"),
        .sequence = &.{.w},
        .implied = &.{ .{ .d = 0 }, .{ .reg = 0b000 }, .{ .fixed_reg = .dx } },
    },
    .{
        .mnemonic = .{ .fixed = .lea },
        .pattern = pattern("10001101", "lea"),
        .sequence = &.{ .mod, .reg, .rm },
        .readers = &.{.disp},
        .implied = &.{ .{ .d = 1 }, .{ .w = .word } },
    },
    .{
        .mnemonic = .{ .fixed = .lds },
        .pattern = pattern("11000101", "lds"),
        .sequence = &.{ .mod, .reg, .rm },
        .readers = &.{.disp},
        .implied = &.{ .{ .d = 1 }, .{ .w = .word } },
    },
    .{
        .mnemonic = .{ .fixed = .les },
        .pattern = pattern("11000100", "les"),
        .sequence = &.{ .mod, .reg, .rm },
        .readers = &.{.disp},
        .implied = &.{ .{ .d = 1 }, .{ .w = .word } },
    },
    .{
        .mnemonic = .{ .by_extension = .{
            .{ .mnemonic = .add },
            .{ .mnemonic = .@"or" },
            .{ .mnemonic = .adc },
            .{ .mnemonic = .sbb },
            .{ .mnemonic = .@"and" },
            .{ .mnemonic = .sub },
            .{ .mnemonic = .xor },
            .{ .mnemonic = .cmp },
        } },
        .pattern = pattern("100000", "arithmetic_imm_to_reg_mem"),
        .sequence = &.{ .s, .w, .mod, .extension, .rm },
        .readers = &.{ .disp, .data },
    },
    .{
        .mnemonic = .{ .fixed = .inc },
        .pattern = pattern("01000", "inc_reg"),
        .sequence = &.{.reg},
        .implied = &.{.{ .w = .word }},
    },
    .{
        .mnemonic = .{ .fixed = .dec },
        .pattern = pattern("01001", "dec_reg"),
        .sequence = &.{.reg},
        .implied = &.{.{ .w = .word }},
    },
    .{
        .mnemonic = .{ .by_extension = .{ .{ .mnemonic = .inc }, .{ .mnemonic = .dec }, null, null, null, null, null, null } },
        .pattern = pattern("11111110", "inc_dec_reg_mem_byte"),
        .sequence = &.{ .mod, .extension, .rm },
        .readers = &.{.disp},
        .implied = &.{.{ .w = .byte }},
    },
    .{
        .mnemonic = .{ .by_extension = .{
            .{ .mnemonic = .inc },
            .{ .mnemonic = .dec },
            .{ .mnemonic = .call },
            .{ .mnemonic = .@"call far" },
            .{ .mnemonic = .jmp },
            .{ .mnemonic = .@"jmp far" },
            .{ .mnemonic = .push },
            null,
        } },
        .pattern = pattern("11111111", "reg_mem_word_group"),
        .sequence = &.{ .mod, .extension, .rm },
        .readers = &.{.disp},
        .implied = &.{.{ .w = .word }},
    },
    .{
        .mnemonic = .{ .by_extension = .{
            .{ .mnemonic = .@"test", .readers = &.{.data} },
            null,
            .{ .mnemonic = .not },
            .{ .mnemonic = .neg },
            .{ .mnemonic = .mul },
            .{ .mnemonic = .imul },
            .{ .mnemonic = .div },
            .{ .mnemonic = .idiv },
        } },
        .pattern = pattern("1111011", "unary_reg_mem_group"),
        .sequence = &.{ .w, .mod, .extension, .rm },
        .readers = &.{.disp},
        .implied = &.{.{ .s = 0 }},
    },
    .{
        .mnemonic = .{ .by_extension = .{
            .{ .mnemonic = .rol },
            .{ .mnemonic = .ror },
            .{ .mnemonic = .rcl },
            .{ .mnemonic = .rcr },
            .{ .mnemonic = .shl },
            .{ .mnemonic = .shr },
            null,
            .{ .mnemonic = .sar },
        } },
        .pattern = pattern("110100", "shift_rotate_group"),
        .sequence = &.{ .v, .w, .mod, .extension, .rm },
        .readers = &.{.disp},
    },
    .{
        .mnemonic = .{ .fixed = .@"test" },
        .pattern = pattern("1000010", "test_reg_mem_with_reg"),
        .sequence = &.{ .w, .mod, .reg, .rm },
        .readers = &.{.disp},
        .implied = &.{.{ .d = 0 }},
    },
    .{
        .mnemonic = .{ .fixed = .@"test" },
        .pattern = pattern("1010100", "test_imm_with_acc"),
        .sequence = &.{.w},
        .readers = &.{.data},
        .implied = &.{ .{ .d = 1 }, .{ .reg = 0b000 }, .{ .s = 0 } },
    },
    .{
        .mnemonic = .{ .fixed = .aam },
        .pattern = pattern("11010100", "aam"),
        .readers = &.{.data_8},
    },
    .{
        .mnemonic = .{ .fixed = .aad },
        .pattern = pattern("11010101", "aad"),
        .readers = &.{.data_8},
    },
    .{
        .mnemonic = .{ .fixed = .int },
        .pattern = pattern("11001101", "int"),
        .readers = &.{.data_8},
    },
    .{
        .mnemonic = .{ .fixed = .ret },
        .pattern = pattern("11000010", "ret_imm"),
        .readers = &.{.data},
        .implied = &.{ .{ .w = .word }, .{ .s = 0 } },
    },
    .{
        .mnemonic = .{ .fixed = .retf },
        .pattern = pattern("11001010", "retf_imm"),
        .readers = &.{.data},
        .implied = &.{ .{ .w = .word }, .{ .s = 0 } },
    },
    .{
        .mnemonic = .{ .fixed = .call },
        .pattern = pattern("11101000", "call_near"),
        .readers = &.{.ip_inc_16},
    },
    .{
        .mnemonic = .{ .fixed = .jmp },
        .pattern = pattern("11101001", "jmp_near"),
        .readers = &.{.ip_inc_16},
    },
    .{
        .mnemonic = .{ .fixed = .call },
        .pattern = pattern("10011010", "call_far"),
        .readers = &.{.far_addr},
    },
    .{
        .mnemonic = .{ .fixed = .jmp },
        .pattern = pattern("11101010", "jmp_far"),
        .readers = &.{.far_addr},
    },
    sized("1010010", .movs),
    sized("1010011", .cmps),
    sized("1010111", .scas),
    sized("1010110", .lods),
    sized("1010101", .stos),
    short_jump("11101011", .jmp),
    short_jump("01110000", .jo),
    short_jump("01110001", .jno),
    short_jump("01110010", .jb),
    short_jump("01110011", .jnb),
    short_jump("01110100", .je),
    short_jump("01110101", .jne),
    short_jump("01110110", .jbe),
    short_jump("01110111", .ja),
    short_jump("01111000", .js),
    short_jump("01111001", .jns),
    short_jump("01111010", .jp),
    short_jump("01111011", .jnp),
    short_jump("01111100", .jl),
    short_jump("01111101", .jnl),
    short_jump("01111110", .jle),
    short_jump("01111111", .jg),
    short_jump("11100010", .loop),
    short_jump("11100001", .loopz),
    short_jump("11100000", .loopnz),
    short_jump("11100011", .jcxz),
    single("11010111", .xlat),
    single("10011111", .lahf),
    single("10011110", .sahf),
    single("10011100", .pushf),
    single("10011101", .popf),
    single("00110111", .aaa),
    single("00100111", .daa),
    single("00111111", .aas),
    single("00101111", .das),
    single("10011000", .cbw),
    single("10011001", .cwd),
    single("11000011", .ret),
    single("11001011", .retf),
    single("11001100", .int3),
    single("11001110", .into),
    single("11001111", .iret),
    single("11111000", .clc),
    single("11110101", .cmc),
    single("11111001", .stc),
    single("11111100", .cld),
    single("11111101", .std),
    single("11111010", .cli),
    single("11111011", .sti),
    single("11110100", .hlt),
    single("10011011", .wait),
    single("11110000", .lock),
    single("11110011", .rep),
    single("11110010", .repne),
} ++ arithmetic("000", .add) ++
    arithmetic("001", .@"or") ++
    arithmetic("010", .adc) ++
    arithmetic("011", .sbb) ++
    arithmetic("100", .@"and") ++
    arithmetic("101", .sub) ++
    arithmetic("110", .xor) ++
    arithmetic("111", .cmp) ++
    per_sr("000", "110", .push) ++
    per_sr("000", "111", .pop) ++
    per_sr("001", "110", .segment);

fn single(comptime code: []const u8, comptime mnemonic: Mnemonic) Opcode {
    return .{
        .mnemonic = .{ .fixed = mnemonic },
        .pattern = pattern(code, @tagName(mnemonic)),
    };
}

fn sized(comptime code: []const u8, comptime mnemonic: Mnemonic) Opcode {
    return .{
        .mnemonic = .{ .fixed = mnemonic },
        .pattern = pattern(code, @tagName(mnemonic)),
        .sequence = &.{.w},
    };
}

fn short_jump(comptime code: []const u8, comptime mnemonic: Mnemonic) Opcode {
    return .{
        .mnemonic = .{ .fixed = mnemonic },
        .pattern = pattern(code, @tagName(mnemonic) ++ "_short"),
        .readers = &.{.ip_inc_8},
    };
}

fn arithmetic(comptime code: []const u8, comptime mnemonic: Mnemonic) [2]Opcode {
    return .{
        .{
            .mnemonic = .{ .fixed = mnemonic },
            .pattern = pattern("00" ++ code ++ "0", @tagName(mnemonic) ++ "_reg_mem_with_reg"),
            .sequence = &.{ .d, .w, .mod, .reg, .rm },
            .readers = &.{.disp},
        },
        .{
            .mnemonic = .{ .fixed = mnemonic },
            .pattern = pattern("00" ++ code ++ "10", @tagName(mnemonic) ++ "_imm_to_acc"),
            .sequence = &.{.w},
            .readers = &.{.data},
            .implied = &.{ .{ .d = 1 }, .{ .reg = 0b000 }, .{ .s = 0 } },
        },
    };
}

fn per_sr(comptime prefix: []const u8, comptime suffix: []const u8, comptime mnemonic: Mnemonic) [4]Opcode {
    @setEvalBranchQuota(10_000);
    var opcodes: [4]Opcode = undefined;
    for (&opcodes, [_][]const u8{ "00", "01", "10", "11" }, [_]fields.SR{ .es, .cs, .ss, .ds }) |*opcode, code, sr| {
        opcode.* = .{
            .mnemonic = .{ .fixed = mnemonic },
            .pattern = pattern(prefix ++ code ++ suffix, @tagName(mnemonic) ++ "_" ++ @tagName(sr)),
            .implied = &.{.{ .sr = sr }},
        };
    }
    return opcodes;
}
