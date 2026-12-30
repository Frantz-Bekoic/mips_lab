# MIPS 35 条指令波形验证与判断指南

本文档对应当前目录下的 [mips.v](mips.v)、[mips_para.v](mips_para.v) 和 [test_all35.asm](test_all35.asm)，给出 **全部 35 条指令** 在 GTKWave 波形中的逐条判定方法与预期信号值。

---

## 一、仿真与看波形前的准备

### 1. 运行命令
确保 `mips.bat` 已由 MARS 导出（`Compact, Text at Address 0`）并将第 7 行 `218d0005` 替换为 `618dfffb`（自定义 `SUBI`），且 `tb_mips.v` 的仿真时长不少于 `#700`：

```bash
iverilog -o sim.out mips.v tb_mips.v
vvp sim.out
gtkwave exi.vcd &
```

### 2. GTKWave 必加信号（位于 `mips_test -> m1`）
- **取指与跳转**：`clk`, `rst_n`, `PC`, `Instr`, `PCNext`（Hex）
- **控制信号**：`RegWrite`, `AluOp`(Hex), `ExtOp`, `AluSrcA`, `AluSrcB`, `RegDst`, `MemWrite`, `MemtoReg`, `PCSrc`, `Jump`, `Jr`, `Link`
- **数据通路**：`SrcA`, `SrcB`, `ALUResult`, `Zero`, `RegWrA`(Unsigned Decimal), `RegWrD`(Hex)
- **访存数据**：`R2`(sw 写数据), `ReadData`(lw 读数据)

### 3. 时序观察原则
- 在每个周期（`clk` 上升沿到来之前），`PC`、`Instr`、控制信号、`SrcA/SrcB`、`ALUResult`、`RegWrD`、`PCNext` 均已稳定。
- 在该周期结束的 **`clk` 上升沿**，CPU 将 `PC` 更新为 `PCNext`，并在 `RegWrite=1` 时将 `RegWrD` 写入 `rf[RegWrA]`，在 `MemWrite=1` 时将 `R2` 写入 `dmem[ALUResult[7:2]]`。
- **判断方法**：把光标放在对应 `PC` 的周期内（上升沿前）核对组合信号，再看上升沿后的下一拍 `PC` 是否正确跳转。

### 4. `AluOp` 编码速查（`mips_para.v`）
| `AluOp` | `0` | `1` | `2` | `3` | `4` | `5` | `6` | `7` | `8` | `9` | `a` | `b` |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 运算 | `shl` | `shr` | `sar` | `add` | `sub` | `and` | `or` | `xor` | `nor` | `slt` | `sltu` | `lui` |

---

## 二、全部 35 条指令逐条判断方法

### 1. I 型算术 / 逻辑与立即数扩展（7 条）

| # | 指令 | `PC` & 测试语句 | 关键控制信号 | 波形预期值（Hex，除 `RegWrA` 为十进制） | 判断要点 / 常见错误 |
| :-: | :--- | :--- | :--- | :--- | :--- |
| 1 | **`LUI`** | `0x00`<br>`lui $t0, 0x1234` | `RegWrite=1`, `AluSrcB=1`, `AluOp=b` | `SrcB=00001234`<br>`ALUResult=12340000`<br>`RegWrA=8`, `RegWrD=12340000` | 低 16 位必须补 0，高 16 位等于立即数。 |
| 2 | **`ORI`** | `0x04`<br>`ori $t0, $t0, 0x8001` | `RegWrite=1`, `AluSrcB=1`, `ExtOp=1`, `AluOp=6` | `SrcA=12340000`, `SrcB=00008001`<br>`ALUResult=12348001`<br>`RegWrA=8`, `RegWrD=12348001` | **测零扩展**：若 `ExtOp` 误为 `0`，`SrcB` 会变成 `ffff8001`，结果错成 `ffff8001`。 |
| 3 | **`ANDI`** | `0x08`<br>`andi $t1, $t0, 0x80ff` | `RegWrite=1`, `AluSrcB=1`, `ExtOp=1`, `AluOp=5` | `SrcA=12348001`, `SrcB=000080ff`<br>`ALUResult=00008001`<br>`RegWrA=9`, `RegWrD=00008001` | **测零扩展**：若做成符号扩展，`ALUResult` 高 16 位会保留 `1234` 而非清零。 |
| 4 | **`XORI`** | `0x0c`<br>`xori $t2, $t1, 0xffff` | `RegWrite=1`, `AluSrcB=1`, `ExtOp=1`, `AluOp=7` | `SrcA=00008001`, `SrcB=0000ffff`<br>`ALUResult=00007ffe`<br>`RegWrA=10`, `RegWrD=00007ffe` | **测零扩展**：高 16 位必须保持 `0000`，低 16 位按位取反。 |
| 5 | **`ADDI`** | `0x10`<br>`addi $t3, $zero, -1` | `RegWrite=1`, `AluSrcB=1`, `ExtOp=0`, `AluOp=3` | `SrcA=00000000`, `SrcB=ffffffff`<br>`ALUResult=ffffffff`<br>`RegWrA=11`, `RegWrD=ffffffff` | **测符号扩展**：`SrcB` 必须是 `ffffffff`，而非 `0000ffff`。 |
| 6 | **`ADDIU`** | `0x14`<br>`addiu $t4, $zero, -2` | `RegWrite=1`, `AluSrcB=1`, `ExtOp=0`, `AluOp=3` | `SrcA=00000000`, `SrcB=fffffffe`<br>`ALUResult=fffffffe`<br>`RegWrA=12`, `RegWrD=fffffffe` | MIPS 中 `ADDIU` 的立即数同样做**符号扩展**，`SrcB=fffffffe`。 |
| 7 | **`SUBI`** | `0x18`<br>`subi $t5, $t4, -5`<br>(`618dfffb`) | `RegWrite=1`, `AluSrcB=1`, `ExtOp=0`, `AluOp=4` | `SrcA=fffffffe`, `SrcB=fffffffb`<br>`ALUResult=00000003`<br>`RegWrA=13`, `RegWrD=00000003` | 自定义指令（`op=6'h18`）：确认 `AluOp=4`（减法）且 `(-2)-(-5)=3`。 |

---

### 2. R 型算术 / 逻辑指令（8 条）

共同特征：`RegWrite=1`, `RegDst=1`, `AluSrcA=0`, `AluSrcB=0`, `MemWrite=0`, `MemtoReg=0`。

| # | 指令 | `PC` & 测试语句 | `AluOp` | 波形预期值 | 判断要点 |
| :-: | :--- | :--- | :-: | :--- | :--- |
| 8 | **`ADD`** | `0x1c`<br>`add $t6, $t3, $t5` | `3` | `SrcA=ffffffff`, `SrcB=00000003`<br>`RegWrA=14`, `RegWrD=00000002` | 验证负数加正数（回绕正确）。 |
| 9 | **`ADDU`** | `0x20`<br>`addu $t7, $t4, $t5` | `3` | `SrcA=fffffffe`, `SrcB=00000003`<br>`RegWrA=15`, `RegWrD=00000001` | 验证 `ADDU` 译码与加法通路正确。 |
| 10 | **`SUB`** | `0x24`<br>`sub $t8, $t6, $t5` | `4` | `SrcA=00000002`, `SrcB=00000003`<br>`RegWrA=24`, `RegWrD=ffffffff` | 验证小数减大数得补码 `-1`。 |
| 11 | **`SUBU`** | `0x28`<br>`subu $t9, $t7, $t5` | `4` | `SrcA=00000001`, `SrcB=00000003`<br>`RegWrA=25`, `RegWrD=fffffffe` | 验证 `SUBU` 译码与减法通路正确。 |
| 12 | **`AND`** | `0x2c`<br>`and $s0, $t0, $t4` | `5` | `SrcA=12348001`, `SrcB=fffffffe`<br>`RegWrA=16`, `RegWrD=12348000` | 最低位被清零，其余位保留。 |
| 13 | **`OR`** | `0x30`<br>`or $s1, $s0, $t2` | `6` | `SrcA=12348000`, `SrcB=00007ffe`<br>`RegWrA=17`, `RegWrD=1234fffe` | 按位或合成 `1234fffe`。 |
| 14 | **`XOR`** | `0x34`<br>`xor $s2, $s1, $t0` | `7` | `SrcA=1234fffe`, `SrcB=12348001`<br>`RegWrA=18`, `RegWrD=00007fff` | 高 16 位相同抵消为 `0000`，低 16 位异或得 `7fff`。 |
| 15 | **`NOR`** | `0x38`<br>`nor $s3, $s0, $s2` | `8` | `SrcA=12348000`, `SrcB=00007fff`<br>`RegWrA=19`, `RegWrD=edcb0000` | `~(1234ffff) = edcb0000`，验证取反逻辑。 |

---

### 3. 有符号 / 无符号比较指令（4 条）

| # | 指令 | `PC` & 测试语句 | 关键控制信号 | 波形预期值 | 判断要点 / 常见错误 |
| :-: | :--- | :--- | :--- | :--- | :--- |
| 16 | **`SLT`** | `0x3c`<br>`slt $v0, $t3, $t7` | `RegWrite=1`, `RegDst=1`, `AluSrcB=0`, `AluOp=9` | `SrcA=ffffffff`, `SrcB=00000001`<br>`RegWrA=2`, `RegWrD=00000001` | **有符号比较**：`-1 < 1` 为真，输出 `1`。若误做无符号比较会错输出 `0`。 |
| 17 | **`SLTU`** | `0x40`<br>`sltu $v1, $t3, $t7` | `RegWrite=1`, `RegDst=1`, `AluSrcB=0`, `AluOp=a` | `SrcA=ffffffff`, `SrcB=00000001`<br>`RegWrA=3`, `RegWrD=00000000` | **无符号比较**：`0xffffffff < 1` 为假，输出 `0`。与上一条对比可确认有/无符号已区分。 |
| 18 | **`SLTI`** | `0x44`<br>`slti $a0, $t3, 1` | `RegWrite=1`, `RegDst=0`, `AluSrcB=1`, `ExtOp=0`, `AluOp=9` | `SrcA=ffffffff`, `SrcB=00000001`<br>`RegWrA=4`, `RegWrD=00000001` | 有符号立即数比较：`-1 < 1` 输出 `1`。 |
| 19 | **`SLTIU`** | `0x48`<br>`sltiu $a1, $t7, -1` | `RegWrite=1`, `RegDst=0`, `AluSrcB=1`, `ExtOp=0`, `AluOp=a` | `SrcA=00000001`, `SrcB=ffffffff`<br>`RegWrA=5`, `RegWrD=00000001` | **高频坑点**：立即数 `-1` 必须先符号扩展为 `ffffffff`，再做无符号比较 `1 < ffffffff` 得 `1`。 |

---

### 4. 固定移位与变长移位指令（6 条）

> 注意：`mips.v` 中 `SrcA` 接移位量（`ShamtExt` 或 `R1`），`SrcB` 接被移位操作数 `R2`（`rt`）。

| # | 指令 | `PC` & 测试语句 | 关键控制信号 | 波形预期值 | 判断要点 / 常见错误 |
| :-: | :--- | :--- | :--- | :--- | :--- |
| 20 | **`SLL`** | `0x4c`<br>`sll $a2, $t7, 31` | `RegWrite=1`, `RegDst=1`, `AluSrcA=1`, `AluOp=0` | `SrcA=0000001f`, `SrcB=00000001`<br>`RegWrA=6`, `RegWrD=80000000` | `AluSrcA=1` 选 `ShamtExt=31`，移位后最高位为 1。 |
| 21 | **`SRL`** | `0x50`<br>`srl $a3, $a2, 4` | `RegWrite=1`, `RegDst=1`, `AluSrcA=1`, `AluOp=1` | `SrcA=00000004`, `SrcB=80000000`<br>`RegWrA=7`, `RegWrD=08000000` | **逻辑右移**：高位必须补 `0`（`08000000`）。 |
| 22 | **`SRA`** | `0x54`<br>`sra $s4, $a2, 4` | `RegWrite=1`, `RegDst=1`, `AluSrcA=1`, `AluOp=2` | `SrcA=00000004`, `SrcB=80000000`<br>`RegWrA=20`, `RegWrD=f8000000` | **算术右移**：高位必须补符号位 `1`（`f8000000`）。若 Verilog 漏写 `$signed()` 会错成 `08000000`。 |
| 23 | **`SLLV`** | `0x5c`<br>`sllv $k1, $t7, $k0` | `RegWrite=1`, `RegDst=1`, `AluSrcA=0`, `AluOp=0` | `SrcA=00000024`(36), `SrcB=00000001`<br>`RegWrA=27`, `RegWrD=00000010` | `AluSrcA=0` 选寄存器 `$k0=36`，低 5 位为 `4`，`1 << 4 = 0x10`。若未截断低 5 位会错成 `0`。 |
| 24 | **`SRLV`** | `0x60`<br>`srlv $gp, $a2, $k0` | `RegWrite=1`, `RegDst=1`, `AluSrcA=0`, `AluOp=1` | `SrcA=00000024`, `SrcB=80000000`<br>`RegWrA=28`, `RegWrD=08000000` | 变长逻辑右移 4 位，高位补 `0`。 |
| 25 | **`SRAV`** | `0x64`<br>`srav $sp, $a2, $k0` | `RegWrite=1`, `RegDst=1`, `AluSrcA=0`, `AluOp=2` | `SrcA=00000024`, `SrcB=80000000`<br>`RegWrA=29`, `RegWrD=f8000000` | 变长算术右移 4 位，高位补 `1`。 |

---

### 5. 访存指令（2 条）

| # | 指令 | `PC` & 测试语句 | 关键控制信号 | 波形预期值 | 判断要点 / 常见错误 |
| :-: | :--- | :--- | :--- | :--- | :--- |
| 26 | **`SW`** | `0x68`: `sw $t0, 4($zero)`<br>`0x6c`: `sw $sp, -4($k0)` | `MemWrite=1`, `RegWrite=0`, `AluSrcB=1`, `ExtOp=0`, `AluOp=3` | `0x68`: `ALUResult=00000004`, `R2=12348001`<br>`0x6c`: `ALUResult=00000020`, `R2=f8000000` | 分别验证正偏移（`0+4=4`）和负偏移（`36-4=32=0x20`）地址计算，且不写寄存器堆。 |
| 27 | **`LW`** | `0x70`: `lw $fp, 4($zero)`<br>`0x74`: `lw $at, -4($k0)` | `RegWrite=1`, `MemtoReg=1`, `MemWrite=0`, `AluSrcB=1`, `ExtOp=0`, `AluOp=3` | `0x70`: `ALUResult=00000004`, `ReadData=12348001`, `RegWrA=30`, `RegWrD=12348001`<br>`0x74`: `ALUResult=00000020`, `ReadData=f8000000`, `RegWrA=1`, `RegWrD=f8000000` | 验证 `MemtoReg=1` 选中 `ReadData` 而非 `ALUResult`，且读出值与前面 `SW` 写入完全一致。 |

---

### 6. 条件分支指令（4 条，每条均验证跳与不跳）

共同特征：`RegWrite=0`, `MemWrite=0`, `AluSrcB=0`, `ExtOp=0`, `AluOp=4`（减法）。

| # | 指令 | `PC` & 测试场景 | 控制/状态信号 | 下一拍 `PC`（`PCNext`） | 判断要点 |
| :-: | :--- | :--- | :--- | :--- | :--- |
| 28 | **`BEQ`** | `0x80`（不跳，`2==1`）<br>`0x88`（跳转，`2==2`）<br>`0xf8`（负偏移停机，`0==0`） | `0x80`: `Zero=0`, `PCSrc=0`<br>`0x88`: `Zero=1`, `PCSrc=1`<br>`0xf8`: `Zero=1`, `PCSrc=1` | `0x80 -> 0x84`（执行 `$s5\|=1`）<br>`0x88 -> 0x90`（跳过 `0x8c` 陷阱）<br>`0xf8 -> 0xf8`（原地停机） | 验证不跳顺序走、跳转越过陷阱、负偏移 `-1` 回跳。 |
| 29 | **`BNE`** | `0x90`（不跳，`2!=2`）<br>`0x98`（跳转，`2!=1`） | `0x90`: `Zero=1`, `PCSrc=0`<br>`0x98`: `Zero=0`, `PCSrc=1` | `0x90 -> 0x94`（执行 `$s5\|=2`）<br>`0x98 -> 0xa0`（跳过 `0x9c` 陷阱） | 与 `BEQ` 条件相反，`Zero=0` 时才置位 `PCSrc=1`。 |
| 30 | **`BLEZ`** | `0xa0`（不跳，`1<=0`）<br>`0xa8`（跳转，`0<=0`）<br>`0xb0`（跳转，`-1<=0`） | `0xa0`: `ALUResult=00000001`, `PCSrc=0`<br>`0xa8`: `ALUResult=00000000`, `Zero=1`, `PCSrc=1`<br>`0xb0`: `ALUResult=ffffffff`, `PCSrc=1` | `0xa0 -> 0xa4`（执行 `$s5\|=4`）<br>`0xa8 -> 0xb0`（跳过 `0xac` 陷阱）<br>`0xb0 -> 0xb8`（跳过 `0xb4` 陷阱） | 完整测了 `>0`、`==0`、`<0` 三种边界，验证 `ALUResult[31] \| Zero`。 |
| 31 | **`BGTZ`** | `0xb8`（不跳，`-1>0`）<br>`0xc0`（不跳，`0>0`）<br>`0xc8`（跳转，`1>0`） | `0xb8`: `ALUResult=ffffffff`, `PCSrc=0`<br>`0xc0`: `ALUResult=00000000`, `Zero=1`, `PCSrc=0`<br>`0xc8`: `ALUResult=00000001`, `PCSrc=1` | `0xb8 -> 0xbc`（执行 `$s5\|=8`）<br>`0xc0 -> 0xc4`（执行 `$s5\|=10`）<br>`0xc8 -> 0xd0`（跳过 `0xcc` 陷阱） | 完整测了 `<0`、`==0`、`>0` 三种边界，验证 `~ALUResult[31] & ~Zero`。 |

---

### 7. 无条件跳转与链接指令（4 条）

| # | 指令 | `PC` & 测试语句 | 关键控制信号 | 波形预期值与下一拍 `PC` | 判断要点 / 常见错误 |
| :-: | :--- | :--- | :--- | :--- | :--- |
| 32 | **`J`** | `0xd0`: `j after_j`<br>`0xe4`: `j done` | `Jump=1`, `RegWrite=0`, `Link=0`, `Jr=0` | `0xd0`: `PCNext=000000d8`（跳过 `0xd4` 陷阱）<br>`0xe4`: `PCNext=000000f8` | 验证 26 位目标地址拼接 `{PCplus4[31:28], Instr[25:0], 2'b00}` 正确。 |
| 33 | **`JAL`** | `0xd8`<br>`jal sub_jal` | `Jump=1`, `Link=1`, `RegWrite=1`, `Jr=0` | `RegWrA=31` (`$ra`), `RegWrD=000000dc`<br>`PCNext=000000e8` | 必须同时满足：跳转到 `sub_jal`（`0xe8`）且把返回地址 `PC+4`（`0xdc`）写入 `$31`。 |
| 34 | **`JR`** | `0xec`: `jr $ra`<br>`0xf4`: `jr $s7` | `Jr=1`, `RegWrite=0`, `Link=0`, `Jump=0` | `0xec`: `R1=000000dc`, `PCNext=000000dc`<br>`0xf4`: `R1=000000e4`, `PCNext=000000e4` | 验证从子程序正确返回调用点下一条指令，且不修改寄存器堆。 |
| 35 | **`JALR`** | `0xe0`<br>`jalr $s7, $k0` | `Jr=1`, `Link=1`, `RegWrite=1`, `RegDst=1`, `Jump=0` | `R1=000000f0`, `PCNext=000000f0`<br>`RegWrA=23` (`$s7`), `RegWrD=000000e4` | **高频坑点**：`RegWrA` 必须是指令指定的 `rd`（`23`），**不能**写成 `31`（因为 `Jump=0`，`Jump & Link = 0`）。 |

---

## 三、最终整体验收表（停在 `PC = 0x000000f8` 后）

若仿真运行到 `PC = 000000f8` 后，以下寄存器与内存全部一致，则说明 **35 条指令全部通过**：

| 寄存器 | 编号 | 预期值（Hex） | 寄存器 | 编号 | 预期值（Hex） |
| :--- | :-: | :--- | :--- | :-: | :--- |
| `$zero` | 0 | `00000000` | `$s0` | 16 | `12348000` |
| `$at` | 1 | `f8000000` | `$s1` | 17 | `1234fffe` |
| `$v0` | 2 | `00000001` | `$s2` | 18 | `00007fff` |
| `$v1` | 3 | `00000000` | `$s3` | 19 | `edcb0000` |
| `$a0` | 4 | `00000001` | `$s4` | 20 | `f8000000` |
| `$a1` | 5 | `00000001` | **`$s5`** | 21 | **`0000007f`**（7 个检查点全过） |
| `$a2` | 6 | `80000000` | **`$s6`** | 22 | **`00000000`**（0 个陷阱触发） |
| `$a3` | 7 | `08000000` | `$s7` | 23 | `000000e4` |
| `$t0` | 8 | `12348001` | `$t8` | 24 | `ffffffff` |
| `$t1` | 9 | `00008001` | `$t9` | 25 | `fffffffe` |
| `$t2` | 10 | `00007ffe` | `$k0` | 26 | `000000f0` |
| `$t3` | 11 | `ffffffff` | `$k1` | 27 | `00000010` |
| `$t4` | 12 | `fffffffe` | `$gp` | 28 | `08000000` |
| `$t5` | 13 | `00000003` | `$sp` | 29 | `f8000000` |
| `$t6` | 14 | `00000002` | `$fp` | 30 | `12348001` |
| `$t7` | 15 | `00000001` | `$ra` | 31 | `000000dc` |

**数据存储器预期值**：
- `ram[1]`（地址 `0x04`）= `12348001`
- `ram[8]`（地址 `0x20`）= `f8000000`
