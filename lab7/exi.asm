.text
main:
    # 1. 测试 lui（含最高位为 1 的情况）及 ori 零扩展拼接
    lui  $t0, 0x1234          # $t0 = 0x12340000
    ori  $t0, $t0, 0x5678     # $t0 = 0x12345678
    lui  $t1, 0xabcd          # $t1 = 0xabcd0000
    ori  $t1, $t1, 0x8001     # $t1 = 0xabcd8001

    # 2. 测试 sw / lw（零偏移、正偏移、负偏移）
    addi $t4, $zero, 0x2000   # 基址 = 0x2000 -> ram[0]
    sw   $t0, 0($t4)          # ram[0] = 0x12345678
    sw   $t1, 4($t4)          # ram[1] = 0xabcd8001
    addi $t2, $t4, 8          # $t2 = 0x2008 -> ram[2]
    lw   $s0, 0($t4)          # $s0 = 0x12345678
    lw   $s1, -4($t2)         # addr = 0x2004 -> $s1 = 0xabcd8001
    sw   $s0, 4($t2)          # addr = 0x200c -> ram[3] = 0x12345678
    lw   $s2, 12($t4)         # $s2 = 0x12345678

    # 错误计数器 $s6（全通过应保持为 0）
    addi $s6, $zero, 0

    # 3. 测试 beq：不跳转
    beq  $s0, $s1, err_beq1   # 不等 -> 顺序执行
    addi $s3, $zero, 1        # $s3 = 1

    # 4. 测试 beq：前向跳转
    beq  $s0, $s2, ok_beq2    # 相等 -> 跳过 err_beq1
err_beq1:
    addi $s6, $s6, 1          # 应被跳过

ok_beq2:
    # 5. 测试 bne：不跳转
    bne  $s0, $s2, err_bne1   # 相等 -> 顺序执行
    addi $s4, $zero, 2        # $s4 = 2

    # 6. 测试 bne：前向跳转
    bne  $s0, $s1, ok_bne2    # 不等 -> 跳过 err_bne1
err_bne1:
    addi $s6, $s6, 10         # 应被跳过

ok_bne2:
    # 7. 测试 bne：后向跳转（负偏移循环，计算 3+2+1=6）
    addi $t3, $zero, 3        # 循环计数
    addi $s5, $zero, 0        # 累加和
loop:
    add  $s5, $s5, $t3        # 3 -> 5 -> 6
    addi $t3, $t3, -1         # 2 -> 1 -> 0
    bne  $t3, $zero, loop     # $t3 != 0 跳回 loop

    sw   $s5, 0($t2)          # ram[2] = 0x00000006
    addi $s7, $zero, 1        # $s7 = 1（执行完成标志）

done:
    j    done                 # 停机循环