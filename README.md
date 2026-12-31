# MIPS Lab | BUAA_DigitalCircuit for 2

用 Verilog 从程序计数器、指令存储器和 ALU 开始，逐步搭建一颗 32 位单周期 MIPS 处理器。各阶段的设计和测试台保留在 `lab2/` 至 `lab8/`。

## 版本说明

- **自做版：[lab8/mips.v](lab8/mips.v)**。处理器结构由我自行设计，与实验指导书中的结构有所不同。
- **实验指导书版：[meta/mips_meta.v](meta/mips_meta.v)**。这个版本的处理器结构与实验指导书完全一致。对照指导书学习数据通路时，请以此版本为准。

lab2-8为按照实验指导书逐个完成，如果为了应付实验检查可以直接看最终版的meta_mips.v。
下文的自动验证和 34 条指令集说明均针对 `meta` 版。

## 快速验证
test_source目录下为2026-2027学年秋季学期构造的60组检查案例，已为机器码无需反汇编。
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

这 60 份输入覆盖 12 条指令：`addi`、`add`、`and`、`or`、`xor`、`nor`、`slt`、`sll`、`srl`、`beq`、`bne`、`j`。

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

subi在lab中已有实现，但是实际mars仿真中用标准mips库拆成两条实现了。

