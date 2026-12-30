`timescale 1ns/1ns

`include "mips_para.v"

module pc(input clk, input rst_n, input [31:0] pcnext, output reg [31:0] pc);
    always @(negedge rst_n, posedge clk) begin
        if (!rst_n)
            pc <= 32'b0;
        else
            pc <= pcnext;
    end
endmodule

module imem(input [31:0] addr_i, output reg [31:0] instr);
    reg [31:0] rom [0:63];
    initial
        $readmemh("mips.bat", rom); // 修改了默认地址，从 0 开始才能触发循环

    always @(*) begin
        instr = rom[addr_i[31:2]];
    end
endmodule

// 新增：数据存储器（支持 lw 组合读 / sw 同步写）
module dmem(
    input         clk,
    input         we,
    input  [31:0] addr_i,
    input  [31:0] wd,
    output [31:0] rd
);
    reg [31:0] ram [0:63];
    integer i;

    initial begin
        for (i = 0; i < 64; i = i + 1)
            ram[i] = 32'b0;
    end

    always @(posedge clk) begin
        if (we)
            ram[addr_i[7:2]] <= wd; // 取 [7:2] 兼容 0x00002000 等基址
    end

    assign rd = ram[addr_i[7:2]];
endmodule

module regfile(
    input         clk,
    input         we,
    input  [4:0]  a1, a2, a3,
    input  [31:0] wd,
    output [31:0] r1, r2
);
    reg [31:0] rf [0:31];

    always @(posedge clk) begin
        if (we && a3 != 5'b0) // 防止误写 $0 内部单元
            rf[a3] <= wd;
    end

    assign r1 = (a1 != 5'b0) ? rf[a1] : 32'b0;
    assign r2 = (a2 != 5'b0) ? rf[a2] : 32'b0;
endmodule

module maindec(
    input  [5:0] op_i,
    input  [5:0] funct_i,
    output       RegWrite,
    output       AluSrcB,
    output       RegDst,
    output       MemWrite,
    output       MemtoReg,
    output       BranchEq,
    output       BranchNe,
    output       BranchLez,
    output       BranchGtz,
    output       Jump,
    output       AluSrcA,
    output       Jr,
    output       Link,
    output       ExtOp
);
    reg [13:0] controls;
    assign {RegWrite, RegDst, AluSrcB, MemWrite, MemtoReg,
            BranchEq, BranchNe, BranchLez, BranchGtz,
            Jump, AluSrcA, Jr, Link, ExtOp} = controls;

    always @(*) begin
        case (op_i)
            `R_TYPE: begin
                case (funct_i)
                    `ADD, `ADDU, `SUB, `SUBU, `AND, `OR, `XOR, `NOR,
                    `SLT, `SLTU, `SLLV, `SRLV, `SRAV:
                        controls = 14'b1_1_0_0_0_0_0_0_0_0_0_0_0_0;
                    `SLL, `SRL, `SRA:
                        controls = 14'b1_1_0_0_0_0_0_0_0_0_1_0_0_0;
                    `JR:
                        controls = 14'b0_0_0_0_0_0_0_0_0_0_0_1_0_0;
                    `JALR:
                        controls = 14'b1_1_0_0_0_0_0_0_0_0_0_1_1_0;
                    default:
                        controls = 14'b0_0_0_0_0_0_0_0_0_0_0_0_0_0;
                endcase
            end
            `ADDI, `ADDIU, `SUBI, `SLTI, `SLTIU, `LUI:
                                       controls = 14'b1_0_1_0_0_0_0_0_0_0_0_0_0_0;
            `ANDI, `ORI, `XORI:        controls = 14'b1_0_1_0_0_0_0_0_0_0_0_0_0_1;
            `LW:                       controls = 14'b1_0_1_0_1_0_0_0_0_0_0_0_0_0;
            `SW:                       controls = 14'b0_0_1_1_0_0_0_0_0_0_0_0_0_0;
            `BEQ:                      controls = 14'b0_0_0_0_0_1_0_0_0_0_0_0_0_0;
            `BNE:                      controls = 14'b0_0_0_0_0_0_1_0_0_0_0_0_0_0;
            `BLEZ:                     controls = 14'b0_0_0_0_0_0_0_1_0_0_0_0_0_0; 
            `BGTZ:                     controls = 14'b0_0_0_0_0_0_0_0_1_0_0_0_0_0; 
            `J:                        controls = 14'b0_0_0_0_0_0_0_0_0_1_0_0_0_0;
            `JAL:                      controls = 14'b1_0_0_0_0_0_0_0_0_1_0_0_1_0;
            default:                   controls = 14'b0_0_0_0_0_0_0_0_0_0_0_0_0_0;
        endcase
    end
endmodule

module aludec(input [5:0] op_i, input [5:0] funct_i, output reg [3:0] aluop);
    always @(*) begin
        case (op_i)
            `R_TYPE: begin
                case (funct_i)
                    `ADD, `ADDU: aluop = `alu_add;
                    `SUB, `SUBU: aluop = `alu_sub;
                    `AND:        aluop = `alu_and;
                    `OR:         aluop = `alu_or;
                    `XOR:        aluop = `alu_xor;
                    `NOR:        aluop = `alu_nor;
                    `SLT:        aluop = `alu_slt;
                    `SLTU:       aluop = `alu_sltu;
                    `SLL, `SLLV: aluop = `alu_shl;
                    `SRL, `SRLV: aluop = `alu_shr;
                    `SRA, `SRAV: aluop = `alu_sar;
                    default:     aluop = 4'bx;
                endcase
            end
            `ADDI,`ADDIU, `LW, `SW: aluop = `alu_add;
            `SUBI, `BEQ, `BNE, `BLEZ, `BGTZ: aluop = `alu_sub;
            `ANDI:           aluop = `alu_and;
            `ORI:            aluop = `alu_or;
            `XORI:           aluop = `alu_xor;
            `SLTI:           aluop = `alu_slt;
            `SLTIU:           aluop = `alu_sltu;
            `LUI:            aluop = `alu_lui;
            default:         aluop = 4'bx;
        endcase
    end
endmodule

module controller(
    input  [5:0] op_i,
    input  [5:0] funct_i,
    output       regwrite,
    output       alusrcb,
    output       RegDst,
    output       MemWrite,
    output       MemtoReg,
    output       BranchEq,
    output       BranchNe,
    output       BranchLez,
    output       BranchGtz,
    output [3:0] aluop,
    output       Jump,
    output       AluSrcA,
    output       Jr,
    output       Link,
    output       ExtOp
);
    maindec md(
        .op_i(op_i), .funct_i(funct_i),
        .RegWrite(regwrite), .AluSrcB(alusrcb), .RegDst(RegDst),
        .MemWrite(MemWrite), .MemtoReg(MemtoReg),
        .BranchEq(BranchEq), .BranchNe(BranchNe),
        .BranchLez(BranchLez), .BranchGtz(BranchGtz),
        .Jump(Jump), .AluSrcA(AluSrcA), .Jr(Jr), .Link(Link), .ExtOp(ExtOp)
    );
    aludec ad(op_i, funct_i, aluop);
endmodule

module mux2 #(parameter width = 5) (
    input  [width-1:0] a, b,
    input              s,
    output [width-1:0] y
);
    assign y = s ? b : a;
endmodule

module alu(
    input      [31:0] srca_i,
    input      [31:0] srcb_i,
    input      [3:0]  aluop_i,
    output reg        zero,
    output reg [31:0] aluresult
);
    always @(srca_i, srcb_i, aluop_i) begin
        case (aluop_i)
            `alu_shl:  aluresult = srcb_i << srca_i[4:0];
            `alu_shr:  aluresult = srcb_i >> srca_i[4:0];
            `alu_sar:  aluresult = $signed(srcb_i) >>> srca_i[4:0];
            `alu_add:  aluresult = srca_i + srcb_i;
            `alu_sub:  aluresult = srca_i - srcb_i;
            `alu_and:  aluresult = srca_i & srcb_i;
            `alu_or:   aluresult = srca_i | srcb_i;
            `alu_xor:  aluresult = srca_i ^ srcb_i;
            `alu_nor:  aluresult = ~(srca_i | srcb_i);
            `alu_slt:  aluresult = ($signed(srca_i) < $signed(srcb_i)) ? 32'd1 : 32'd0;
            `alu_sltu: aluresult = (srca_i < srcb_i) ? 32'd1 : 32'd0;
            `alu_lui:  aluresult = {srcb_i[15:0], 16'b0}; // 新增：lui
            default:   aluresult = 32'b0;
        endcase
        zero = (aluresult == 32'b0) ? 1'b1 : 1'b0;
    end
endmodule

// 升级：extop=0 符号扩展，extop=1 零扩展
module extender(input [15:0] imm, input extop, output [31:0] immext);
    assign immext = extop ? {16'b0, imm} : {{16{imm[15]}}, imm};
endmodule

module mips(input clk, input rst_n);
    wire [31:0] PCNext, PCNext_br, PCNext_j, PC, Instr, ImmExt, ALUResult, ReadData, Result;
    wire [31:0] R1, R2, SrcA, SrcB, ShamtExt, RegWrD;
    wire [31:0] PCJump, PCBranch, PCplus4;
    wire [3:0]  AluOp;
    wire [4:0]  RegWrA, RegWrA_rt_rd;
    wire RegWrite, Zero, AluSrcA, AluSrcB, RegDst, MemWrite, MemtoReg;
    wire BranchEq, BranchNe, BranchLez, BranchGtz, PCSrc, Jump, Jr, Link, ExtOp;

    assign PCplus4  = PC + 32'd4;
    assign PCBranch = PCplus4 + {ImmExt[29:0], 2'b00}; // beq/bne 时 ExtOp=0，ImmExt 为符号扩展
    assign PCJump   = {PCplus4[31:28], Instr[25:0], 2'b00};
    assign ShamtExt = {27'b0, Instr[10:6]};
    assign PCSrc = (BranchEq  & Zero) | (BranchNe  & ~Zero) | (BranchLez & (ALUResult[31] | Zero)) | (BranchGtz & (~ALUResult[31] & ~Zero));

    // PC 更新通路：顺序 -> 分支 -> J -> JR/JALR
    mux2 #(32) m_br(PCplus4, PCBranch, PCSrc, PCNext_br);
    mux2 #(32) m0(PCNext_br, PCJump, Jump, PCNext_j);
    mux2 #(32) m_jr(PCNext_j, R1, Jr, PCNext);

    pc pc1(clk, rst_n, PCNext, PC);
    imem im1(PC, Instr);

    controller ctrl(
        .op_i(Instr[31:26]), .funct_i(Instr[5:0]),
        .regwrite(RegWrite), .alusrcb(AluSrcB), .RegDst(RegDst),
        .MemWrite(MemWrite), .MemtoReg(MemtoReg),
        .BranchEq(BranchEq), .BranchNe(BranchNe),
        .BranchLez(BranchLez), .BranchGtz(BranchGtz),
        .aluop(AluOp), .Jump(Jump), .AluSrcA(AluSrcA),
        .Jr(Jr), .Link(Link), .ExtOp(ExtOp)
    );

    // 写回通路：ALU/DMem -> Link(PC+4)
    mux2 #(5)  m1(Instr[20:16], Instr[15:11], RegDst, RegWrA_rt_rd);
    mux2 #(5)  m_ra(RegWrA_rt_rd, 5'd31, Jump & Link, RegWrA);
    mux2 #(32) m_res(ALUResult, ReadData, MemtoReg, Result);
    mux2 #(32) m_wd(Result, PCplus4, Link, RegWrD);

    regfile rf(
        .clk(clk),
        .we(RegWrite),
        .a1(Instr[25:21]),
        .a2(Instr[20:16]),
        .a3(RegWrA),
        .wd(RegWrD),
        .r1(R1),
        .r2(R2)
    );

    extender ex1(Instr[15:0], ExtOp, ImmExt);

    mux2 #(32) m_srca(R1, ShamtExt, AluSrcA, SrcA);
    mux2 #(32) m2(R2, ImmExt, AluSrcB, SrcB);

    alu alu1(SrcA, SrcB, AluOp, Zero, ALUResult);

    dmem dmem1(
        .clk(clk),
        .we(MemWrite),
        .addr_i(ALUResult),
        .wd(R2),
        .rd(ReadData)
    );
endmodule