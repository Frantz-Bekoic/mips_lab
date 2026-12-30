# ==============================================================================
# MIPS 35-Instruction Comprehensive Self-Checking Test Program (MARS Compatible)
# 覆盖 mips_para.v 中的全部 35 条指令（34 条标准 MIPS + 1 条自定义 SUBI）
# 总计 63 条基础指令（0x0000 ~ 0x00F8），可直接装入 mips.v 的 rom[0:63]
#
# MARS 使用说明：
#   1. Settings -> Memory Configuration -> 选择 "Compact, Text at Address 0"
#      （确保 .text 从 0x00000000 开始，与 mips.v 的 PC 复位值一致）
#   2. Assemble 后，File -> Dump Memory -> Segment: .text -> Format: Hexadecimal Text
#      导出为 mips.bat 放到本目录。
#   3. 关于自定义指令 SUBI (op = 6'h18)：
#      标准 MARS 不认识 subi，下面 [06] 行先用等价的 addi $t5, $t4, 5 占位。
#      导出 mips.bat 后，把第 7 行（索引 [06]，地址 0x18）的 218d0005
#      替换为 618dfffb（即 subi $t5, $t4, -5），即可完整测试全部 35 条指令。
#
# 预期结束状态（到达 done 死循环后）：
#   $s5 ($21) = 0x0000007f  (全部 7 个分支不跳/子程序调用检查点均通过)
#   $s6 ($22) = 0x00000000  (0 个陷阱被触发，所有应跳转的分支/跳转均成功)
#   $ra ($31) = 0x000000dc  (jal 的返回地址 PC+4)
#   $s7 ($23) = 0x000000e4  (jalr 的返回地址 PC+4)
#   ram[1]    = 0x12348001  (addr 0x04)
#   ram[8]    = 0xf8000000  (addr 0x20)
# ==============================================================================

.text
.globl main
main:
    # --- 1. I 型算术 / 逻辑与零扩展/符号扩展测试 ---
    lui   $t0, 0x1234           # [00] 0x00: $t0 = 0x12340000
    ori   $t0, $t0, 0x8001      # [01] 0x04: $t0 = 0x12348001 (验证零扩展)
    andi  $t1, $t0, 0x80ff      # [02] 0x08: $t1 = 0x00008001 (验证零扩展)
    xori  $t2, $t1, 0xffff      # [03] 0x0c: $t2 = 0x00007ffe (验证零扩展)
    addi  $t3, $zero, -1        # [04] 0x10: $t3 = 0xffffffff (验证符号扩展)
    addiu $t4, $zero, -2        # [05] 0x14: $t4 = 0xfffffffe (验证符号扩展)
    addi  $t5, $t4, 5           # [06] 0x18: $t5 = 0x00000003 (MARS占位; 导出后改为 618dfffb 即 subi $t5, $t4, -5)

    # --- 2. R 型算术 / 逻辑测试 ---
    add   $t6, $t3, $t5         # [07] 0x1c: $t6 = -1 + 3 = 0x00000002
    addu  $t7, $t4, $t5         # [08] 0x20: $t7 = -2 + 3 = 0x00000001
    sub   $t8, $t6, $t5         # [09] 0x24: $t8 =  2 - 3 = 0xffffffff
    subu  $t9, $t7, $t5         # [10] 0x28: $t9 =  1 - 3 = 0xfffffffe
    and   $s0, $t0, $t4         # [11] 0x2c: $s0 = 0x12348001 & 0xfffffffe = 0x12348000
    or    $s1, $s0, $t2         # [12] 0x30: $s1 = 0x12348000 | 0x00007ffe = 0x1234fffe
    xor   $s2, $s1, $t0         # [13] 0x34: $s2 = 0x1234fffe ^ 0x12348001 = 0x00007fff
    nor   $s3, $s0, $s2         # [14] 0x38: $s3 = ~(0x12348000 | 0x00007fff) = 0xedcb0000

    # --- 3. 有符号 / 无符号比较测试 ---
    slt   $v0, $t3, $t7         # [15] 0x3c: $v0 = (-1 < 1) signed   = 1
    sltu  $v1, $t3, $t7         # [16] 0x40: $v1 = (0xffffffff < 1) unsigned = 0
    slti  $a0, $t3, 1           # [17] 0x44: $a0 = (-1 < 1) signed   = 1
    sltiu $a1, $t7, -1          # [18] 0x48: $a1 = (1 < 0xffffffff) unsigned = 1

    # --- 4. 固定移位与变长移位测试（含符号位 1 的逻辑/算术右移对比）---
    sll   $a2, $t7, 31          # [19] 0x4c: $a2 = 1 << 31 = 0x80000000
    srl   $a3, $a2, 4           # [20] 0x50: $a3 = 0x08000000 (逻辑右移补 0)
    sra   $s4, $a2, 4           # [21] 0x54: $s4 = 0xf8000000 (算术右移补 1)
    addi  $k0, $zero, 36        # [22] 0x58: $k0 = 36 (0x24, 低 5 位为 4)
    sllv  $k1, $t7, $k0         # [23] 0x5c: $k1 = 1 << 4 = 0x00000010 (验证只取 rs[4:0])
    srlv  $gp, $a2, $k0         # [24] 0x60: $gp = 0x08000000
    srav  $sp, $a2, $k0         # [25] 0x64: $sp = 0xf8000000

    # --- 5. 访存测试（正偏移与负偏移）---
    sw    $t0, 4($zero)         # [26] 0x68: ram[1] = 0x12348001
    sw    $sp, -4($k0)          # [27] 0x6c: addr = 36-4 = 32 -> ram[8] = 0xf8000000
    lw    $fp, 4($zero)         # [28] 0x70: $fp = 0x12348001
    lw    $at, -4($k0)          # [29] 0x74: $at = 0xf8000000

    # --- 6. 条件分支测试（每条均覆盖“跳转”与“不跳转”）---
    addi  $s5, $zero, 0         # [30] 0x78: $s5 = 通过掩码（期望最终为 0x7f）
    addi  $s6, $zero, 0         # [31] 0x7c: $s6 = 错误掩码（期望最终为 0x00）

    beq   $t6, $t7, b_beq1      # [32] 0x80: 2 == 1 -> 不跳
    ori   $s5, $s5, 0x0001      # [33] 0x84: 置位 bit0
b_beq1:
    beq   $t6, $t6, b_beq2      # [34] 0x88: 2 == 2 -> 跳
    ori   $s6, $s6, 0x0001      # [35] 0x8c: 陷阱（应跳过）
b_beq2:
    bne   $t6, $t6, b_bne1      # [36] 0x90: 2 != 2 -> 不跳
    ori   $s5, $s5, 0x0002      # [37] 0x94: 置位 bit1
b_bne1:
    bne   $t6, $t7, b_bne2      # [38] 0x98: 2 != 1 -> 跳
    ori   $s6, $s6, 0x0002      # [39] 0x9c: 陷阱（应跳过）
b_bne2:
    blez  $t7, b_blez1          # [40] 0xa0:  1 <= 0 -> 不跳
    ori   $s5, $s5, 0x0004      # [41] 0xa4: 置位 bit2
b_blez1:
    blez  $zero, b_blez2        # [42] 0xa8:  0 <= 0 -> 跳
    ori   $s6, $s6, 0x0004      # [43] 0xac: 陷阱（应跳过）
b_blez2:
    blez  $t3, b_blez3          # [44] 0xb0: -1 <= 0 -> 跳
    ori   $s6, $s6, 0x0008      # [45] 0xb4: 陷阱（应跳过）
b_blez3:
    bgtz  $t3, b_bgtz1          # [46] 0xb8: -1 > 0 -> 不跳
    ori   $s5, $s5, 0x0008      # [47] 0xbc: 置位 bit3
b_bgtz1:
    bgtz  $zero, b_bgtz2        # [48] 0xc0:  0 > 0 -> 不跳
    ori   $s5, $s5, 0x0010      # [49] 0xc4: 置位 bit4
b_bgtz2:
    bgtz  $t7, b_bgtz3          # [50] 0xc8:  1 > 0 -> 跳
    ori   $s6, $s6, 0x0010      # [51] 0xcc: 陷阱（应跳过）

    # --- 7. 无条件跳转与链接测试（J / JAL / JR / JALR）---
b_bgtz3:
    j     after_j               # [52] 0xd0: 无条件跳转到 after_j
    ori   $s6, $s6, 0x0020      # [53] 0xd4: 陷阱（应跳过）
after_j:
    jal   sub_jal               # [54] 0xd8: 跳转 sub_jal, $ra = 0x000000dc
    addi  $k0, $zero, 0x00f0    # [55] 0xdc: 加载 sub_jalr 地址 0x00f0 (第 60 条指令)
    jalr  $s7, $k0              # [56] 0xe0: 跳转 sub_jalr, $s7 = 0x000000e4 (非 $ra 链接)
    j     done                  # [57] 0xe4: 跳转结束

sub_jal:
    ori   $s5, $s5, 0x0020      # [58] 0xe8: 置位 bit5
    jr    $ra                   # [59] 0xec: 返回 0x00dc

sub_jalr:
    ori   $s5, $s5, 0x0040      # [60] 0xf0: 置位 bit6
    jr    $s7                   # [61] 0xf4: 返回 0x00e4

done:
    beq   $zero, $zero, done    # [62] 0xf8: 原地死循环停机（同时验证负偏移 -1）
