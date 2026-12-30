# MIPS Lab | 32 位单周期处理器

用 Verilog 从程序计数器、指令存储器和 ALU 开始，逐步搭建一颗 32 位单周期 MIPS 处理器。各阶段的设计和测试台保留在 `lab2/` 至 `lab8/`。

## 版本说明

- **自做版：[lab8/mips.v](lab8/mips.v)**。处理器结构由我自行设计，与实验指导书中的结构有所不同。
- **实验指导书版：[meta/mips_meta.v](meta/mips_meta.v)**。这个版本的处理器结构与实验指导书完全一致。对照指导书学习数据通路时，请以此版本为准。

下文的自动验证和 34 条指令集说明均针对 `meta` 版。

## 快速验证

需要 Python 3.10 或更高版本，以及 Icarus Verilog（`iverilog` 和 `vvp`）。验证脚本只用 Python 标准库，可直接读取仓库中的机器码，无需重新汇编。

在仓库根目录运行：

```bash
python3 verification/run.py 101   # 查看一组程序的反汇编和逐拍执行过程
python3 verification/run.py       # 验证编号 101 至 160 的全部程序
```

全套测试的预期输出末行：

```text
meta: 60/60 PASS, 3972 cycles
```

[验证脚本](verification/run.py) 用 Python 参考模型计算预期执行轨迹，再与 [Verilog 测试台](verification/tb_source.v) 的仿真结果逐拍比较。除了 PC、指令、分支、跳转和寄存器写回，还会核对最终的 32 个寄存器和数据存储器。

这 60 份输入覆盖 12 条指令：`addi`、`add`、`and`、`or`、`xor`、`nor`、`slt`、`sll`、`srl`、`beq`、`bne`、`j`。访存、函数调用等指令不在这批测试的覆盖范围内。

## 跟踪一次循环

[101 号程序](test_source/101/IMM_mips_101.txt) 只有 6 条指令，却执行了 14 个周期。它让 `$s2` 从 0 递增到 5，再把结果写入 `$s7`。运行单例后，可以对照 `meta_results/101/trace.csv` 查看最后三拍：

| 周期 | PC | 指令 | 上升沿后的变化 |
| ---: | --- | --- | --- |
| 12 | `0x0c` | `addi $s2,$s2,1` | `$s2` 从 4 变为 5 |
| 13 | `0x10` | `bne $s1,$s2,0x0c` | 两个寄存器相等，PC 不再回跳，进入 `0x14` |
| 14 | `0x14` | `add $s7,$s2,$zero` | `$s7` 写入 5，PC 到达 `0x18` |

安装 GTKWave 后，运行 `gtkwave meta_results/101/wave.vcd`。对照 `PC`、`Branch` 和 `PCNext`，可以看到同一条 `bne` 前四次跳转、第五次顺序执行。若测试失败，先找 `trace.csv` 中 `errors` 列第一次非空的周期，再对照波形排查。全部用例的结果汇总在 `meta_results/summary.csv`。

## 实验路线

| 目录 | 内容 |
| --- | --- |
| [lab2](lab2/) | 程序计数器、指令存储器和 ALU |
| [lab3](lab3/) · [lab4](lab4/) · [lab5](lab5/) | 依次引入 I 型、R 型和 J 型指令 |
| [lab6](lab6/) · [lab7](lab7/) | 扩展寄存器运算和立即数运算 |
| [lab8](lab8/) | 自做版单周期处理器、汇编示例和波形判读 |
| [meta](meta/) | 实验指导书版单周期处理器、指令编码和独立仿真测试台 |
| [test_source](test_source/) · [verification](verification/) | 十六进制机器码、参考模型和自动验证测试台 |
| [assets](assets/) | 数据通路图和各阶段指令示意图 |

**自做版（`lab8`）数据通路图**

![Lab 8 单周期 MIPS 数据通路](assets/lab8_mips_datapath.svg)

## 实验指导书版（`meta`）指令集

| 类别 | 指令 |
| --- | --- |
| 算术与比较 | `add addu sub subu slt sltu addi addiu slti sltiu` |
| 逻辑与高位加载 | `and or xor nor andi ori xori lui` |
| 移位 | `sll srl sra sllv srlv srav` |
| 访存 | `lw sw` |
| 条件分支 | `beq bne blez bgtz` |
| 跳转与链接 | `j jal jr jalr` |

`mips_meta` 默认从地址 `0x00000000` 取指，指令 ROM 为 64 个字，数据 RAM 为 256 个字。地址以字节计，`lw` 和 `sw` 要求字对齐。跳转没有延迟槽，`jal` 和 `jalr` 写回 `PC + 4`。加减运算保留低 32 位，不触发溢出异常。

`meta/test_meta.bat` 是供 `$readmemh` 读取的十六进制机器码文件，不是批处理脚本。自动验证在临时目录中装载每个用例，不会改写这份文件。
