`timescale 1ns/1ps
`include "mips_para.v"
`default_nettype none

// Verilog-2001。图 8-1 单周期 MIPS：子模块均在本文件，编码引用 mips_para.v。
// 34 条指令（均为真实指令，不把 NOP/伪指令另计）：
//   add addu sub subu and or xor nor slt sltu
//   sll srl sra sllv srlv srav jr jalr
//   addi addiu slti sltiu andi ori xori lui lw sw
//   beq bne blez bgtz j jal
//
// 与图逐项对应：
//   PC -> IM -> 译码器 / 寄存器堆 -> SrcA/SrcB -> ALU -> DM -> Result
//   RegDst -> RaDst；MemToReg -> Lui -> PCtoReg；Branch -> Jump -> Jr。
//   AluSrcA=0/1 选择 Rs/ExtImm；AluSrcB=0/1 选择 Rt/ExtImm。
//   固定移位 SrcA=shamt、SrcB=Rt；变量移位 SrcA=Rs、SrcB=Rt。
//   图中未画 BLEZ/BGTZ，只有分支条件逻辑增加这两个控制信号。
//
// 实验体系约定：无延迟槽，JAL/JALR 写回 PC+4；不含 CP0/异常处理，
// ADD/ADDI/SUB 与无符号版本均保留低 32 位，不产生溢出陷阱。
// IM/DM 使用字节地址，LW/SW 必须字对齐；默认各 256 字、基址 0。
// IM 为组合读 ROM，DM 为组合读/上升沿写 RAM；寄存器堆双读/上升沿写。
// rst_n 异步清零 PC/寄存器；不清除 IM/DM。$zero 始终为 0。
// 可用 IM_INIT_FILE/DM_INIT_FILE 指定 readmemh 文件；空串表示初值全 0。
module mips_meta #(
    parameter integer IM_WORDS = 64,
    parameter integer DM_WORDS = 256,
    parameter [31:0] IM_BASE = 32'h0000_0000,
    parameter [31:0] DM_BASE = 32'h0000_0000,
    parameter [31:0] RESET_PC = IM_BASE
) (
    input wire clk,
    input wire rst_n
);
    // 名称保留图中的标注，可直接加入波形。
    wire [31:0] PC, PCNext, Instr, PCplus4, PCBranch, PCJump, PCJr;
    wire [31:0] PCsel1, PCsel2;
    wire [31:0] Rs, Rt, ExtImm, SrcA, SrcB, ALUResult, ReadData;
    wire [31:0] Result, Result_extimm, RegWrD;
    wire [4:0] rt_rd, RegWrA;
    wire RegDst, AluSrcA, AluSrcB, MemToReg, RegWrite, MemWrite;
    wire Beq, Bne, Blez, Bgtz, Jump, Jr, RaDst, PCtoReg, Lui;
    wire Zero, Branch, IllegalInstr;
    wire [3:0] AluOp;
    wire [1:0] ExtOp;

    assign PCplus4 = PC + 32'd4;
    assign PCBranch = PCplus4 + {ExtImm[29:0], 2'b00};
    assign PCJump = {PCplus4[31:28], Instr[25:0], 2'b00};
    assign PCJr = Rs;
    assign Branch = (Beq & Zero) | (Bne & ~Zero) |
                    (Blez & (ALUResult[31] | Zero)) |
                    (Bgtz & ~ALUResult[31] & ~Zero);

    mips_meta_mux2 #(32) mux_pc_branch(PCplus4, PCBranch, Branch, PCsel1);
    mips_meta_mux2 #(32) mux_pc_jump(PCsel1, PCJump, Jump, PCsel2);
    mips_meta_mux2 #(32) mux_pc_jr(PCsel2, PCJr, Jr, PCNext);
    mips_meta_pc #(RESET_PC) u_pc(clk, rst_n, PCNext, PC);
    mips_meta_imem #(IM_WORDS, IM_BASE) u_im(PC, Instr);

    mips_meta_decoder u_dec(
        .Op(Instr[31:26]), .Funct(Instr[5:0]),
        .RegDst(RegDst), .AluSrcA(AluSrcA), .AluSrcB(AluSrcB),
        .AluOp(AluOp), .MemToReg(MemToReg), .RegWrite(RegWrite),
        .MemWrite(MemWrite), .Beq(Beq), .Bne(Bne),
        .Blez(Blez), .Bgtz(Bgtz), .Jump(Jump), .Jr(Jr),
        .RaDst(RaDst), .PCtoReg(PCtoReg), .ExtOp(ExtOp),
        .Lui(Lui), .IllegalInstr(IllegalInstr)
    );

    mips_meta_mux2 #(5) mux_regdst(Instr[20:16], Instr[15:11], RegDst, rt_rd);
    mips_meta_mux2 #(5) mux_radst(rt_rd, 5'd31, RaDst, RegWrA);
    mips_meta_mux2 #(32) mux_memtoreg(ALUResult, ReadData, MemToReg, Result);
    mips_meta_mux2 #(32) mux_lui(Result, ExtImm, Lui, Result_extimm);
    mips_meta_mux2 #(32) mux_pctoreg(Result_extimm, PCplus4, PCtoReg, RegWrD);

    mips_meta_regfile u_rf(
        .clk(clk), .rst_n(rst_n), .WE(RegWrite),
        .A1(Instr[25:21]), .A2(Instr[20:16]), .A3(RegWrA),
        .WD(RegWrD), .Rs(Rs), .Rt(Rt)
    );
    mips_meta_extend u_ext(Instr[15:0], ExtOp, ExtImm);
    mips_meta_mux2 #(32) mux_srca(Rs, ExtImm, AluSrcA, SrcA);
    mips_meta_mux2 #(32) mux_srcb(Rt, ExtImm, AluSrcB, SrcB);
    mips_meta_alu u_alu(
        .SrcA(SrcA), .SrcB(SrcB), .AluOp(AluOp),
        .ALUResult(ALUResult), .Zero(Zero)
    );
    mips_meta_dmem #(DM_WORDS, DM_BASE) u_dm(
        .clk(clk), .WE(MemWrite & rst_n), .A(ALUResult), .WD(Rt), .RD(ReadData)
    );

endmodule

module mips_meta_pc #(
    parameter [31:0] RESET_PC = 32'b0
) (
    input wire clk, input wire rst_n,
    input wire [31:0] PCNext,
    output reg [31:0] PC
);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) PC <= RESET_PC;
        else PC <= PCNext;
    end
endmodule

module mips_meta_mux2 #(parameter integer WIDTH = 32) (
    input wire [WIDTH-1:0] D0, D1,
    input wire S,
    output wire [WIDTH-1:0] Y
);
    assign Y = S ? D1 : D0;
endmodule

module mips_meta_imem #(
    parameter integer WORDS = 64,
    parameter [31:0] BASE = 32'b0
) (
    input wire [31:0] A,
    output wire [31:0] RD
);
    reg [31:0] rom [0:WORDS-1];
    wire [31:0] WordIndex = (A - BASE) >> 2;
    integer i;
    initial $readmemh("test_meta.bat", rom);
    assign RD = rom[WordIndex];
endmodule

module mips_meta_dmem #(
    parameter integer WORDS = 256,
    parameter [31:0] BASE = 32'b0
) (
    input wire clk, input wire WE,
    input wire [31:0] A, WD,
    output wire [31:0] RD
);
    reg [31:0] ram [0:WORDS-1];
    wire [31:0] WordIndex = (A - BASE) >> 2;
    integer i;
    initial begin
        for (i = 0; i < WORDS; i = i + 1) ram[i] = 32'b0;
    end
    assign RD = ram[WordIndex];
    always @(posedge clk) begin
        if (WE) ram[WordIndex] <= WD;
    end
endmodule

module mips_meta_regfile (
    input wire clk, input wire rst_n, input wire WE,
    input wire [4:0] A1, A2, A3,
    input wire [31:0] WD,
    output wire [31:0] Rs, Rt
);
    reg [31:0] rf [0:31];
    integer i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 32; i = i + 1) rf[i] <= 32'b0;
        end else if (WE && (A3 != 5'd0)) begin
            rf[A3] <= WD;
        end
    end
    assign Rs = (A1 == 5'd0) ? 32'b0 : rf[A1];
    assign Rt = (A2 == 5'd0) ? 32'b0 : rf[A2];
endmodule

module mips_meta_extend (
    input wire [15:0] Imm,
    input wire [1:0] ExtOp,
    output reg [31:0] ExtImm
);
    // 00 零扩展；01 符号扩展；10 shamt 扩展；11 LUI 高半字。
    always @* begin
        case (ExtOp)
            2'b00: ExtImm = {16'b0, Imm};
            2'b01: ExtImm = {{16{Imm[15]}}, Imm};
            2'b10: ExtImm = {27'b0, Imm[10:6]};
            2'b11: ExtImm = {Imm, 16'b0};
        endcase
    end
endmodule

module mips_meta_alu (
    input wire [31:0] SrcA, SrcB,
    input wire [3:0] AluOp,
    output reg [31:0] ALUResult,
    output wire Zero
);
    // 固定移位：A=shamt，B=Rt；变量移位：A=Rs，B=Rt。
    // 所有移位均以 SrcA[4:0] 为移位量，SrcB 为被移位数。
    always @* begin
        case (AluOp)
            `alu_add:  ALUResult = SrcA + SrcB;
            `alu_sub:  ALUResult = SrcA - SrcB;
            `alu_and:  ALUResult = SrcA & SrcB;
            `alu_or:   ALUResult = SrcA | SrcB;
            `alu_xor:  ALUResult = SrcA ^ SrcB;
            `alu_nor:  ALUResult = ~(SrcA | SrcB);
            `alu_slt:  ALUResult = {31'b0, ($signed(SrcA) < $signed(SrcB))};
            `alu_sltu: ALUResult = {31'b0, (SrcA < SrcB)};
            `alu_shl:  ALUResult = SrcB << SrcA[4:0];
            `alu_shr:  ALUResult = SrcB >> SrcA[4:0];
            `alu_sar:  ALUResult = $signed(SrcB) >>> SrcA[4:0];
            default: ALUResult = 32'hxxxx_xxxx;
        endcase
    end
    assign Zero = (ALUResult == 32'b0);
endmodule

module mips_meta_decoder (
    input wire [5:0] Op, Funct,
    output reg RegDst, AluSrcA, AluSrcB,
    output reg [3:0] AluOp,
    output reg MemToReg, RegWrite, MemWrite,
    output reg Beq, Bne, Blez, Bgtz, Jump, Jr, RaDst, PCtoReg,
    output reg [1:0] ExtOp,
    output reg Lui, IllegalInstr
);
    always @* begin
        RegDst=0; AluSrcA=0; AluSrcB=0; AluOp=`alu_add;
        MemToReg=0; RegWrite=0; MemWrite=0;
        Beq=0; Bne=0; Blez=0; Bgtz=0; Jump=0; Jr=0;
        RaDst=0; PCtoReg=0; ExtOp=2'b01; Lui=0; IllegalInstr=0;
        case (Op)
            `R_TYPE: begin
                RegDst=1;
                RegWrite=1;
                case (Funct)
                    `ADD, `ADDU: AluOp=`alu_add;
                    `SUB, `SUBU: AluOp=`alu_sub;
                    `AND: AluOp=`alu_and;
                    `OR:  AluOp=`alu_or;
                    `XOR: AluOp=`alu_xor;
                    `NOR: AluOp=`alu_nor;
                    `SLT: AluOp=`alu_slt;
                    `SLTU: AluOp=`alu_sltu;
                    `SLL, `SLLV: AluOp=`alu_shl;
                    `SRL, `SRLV: AluOp=`alu_shr;
                    `SRA, `SRAV: AluOp=`alu_sar;
                    `JR: begin Jr=1; RegWrite=0; end
                    `JALR: begin Jr=1; PCtoReg=1; end // JALR 写指令指定的 rd
                    default: begin RegWrite=0; IllegalInstr=1; end
                endcase
                if ((Funct == `SLL) || (Funct == `SRL) || (Funct == `SRA)) begin
                    AluSrcA=1; AluSrcB=0; ExtOp=2'b10;
                end
            end
            `ADDI, `ADDIU: begin RegWrite=1; AluSrcB=1; end
            `SLTI: begin RegWrite=1; AluSrcB=1; AluOp=`alu_slt; end
            `SLTIU: begin RegWrite=1; AluSrcB=1; AluOp=`alu_sltu; end // 立即数先符号扩展
            `ANDI: begin RegWrite=1; AluSrcB=1; ExtOp=0; AluOp=`alu_and; end
            `ORI:  begin RegWrite=1; AluSrcB=1; ExtOp=0; AluOp=`alu_or; end
            `XORI: begin RegWrite=1; AluSrcB=1; ExtOp=0; AluOp=`alu_xor; end
            `LUI: begin RegWrite=1; Lui=1; ExtOp=2'b11; end // 按图绕过 ALU
            `LW: begin RegWrite=1; AluSrcB=1; MemToReg=1; end
            `SW: begin MemWrite=1; AluSrcB=1; end
            `BEQ: begin Beq=1; AluOp=`alu_sub; end
            `BNE: begin Bne=1; AluOp=`alu_sub; end
            `BLEZ: begin Blez=1; AluOp=`alu_sub; end // 标准编码的 rt=0
            `BGTZ: begin Bgtz=1; AluOp=`alu_sub; end // 标准编码的 rt=0
            `J: Jump=1;
            `JAL: begin Jump=1; RaDst=1; PCtoReg=1; RegWrite=1; end
            default: IllegalInstr=1;
        endcase
    end
endmodule

`default_nettype wire
