`timescale 1ns/1ns

`include "mips_para.v"
module pc(input clk,input rst_n,input [31:0] pcnext, output reg [31:0] pc);

always@(negedge rst_n, posedge clk) begin
	if(! rst_n)
		pc<=32'b0;
	else
		pc<=pcnext;
end

endmodule

module imem(input [31:0] addr_i, output reg [31:0] instr);
reg[31:0] rom [0:63];
initial 
    $readmemh("imm.bat",rom);

    always @(*) begin
        instr = rom[addr_i[31:2]];
    end
endmodule

module regfile(input clk,input we, input [4:0] a1,a2,a3,input [31:0] wd,output [31:0] r1,r2);
    reg [31:0] rf[0:31];

    always @(posedge clk) begin
        if(we)
         rf[a3] <= wd;
    end

    assign r1 = (a1 != 5'b0) ? rf[a1] : 32'b0;
    assign r2 = (a2 != 5'b0) ? rf[a2] : 32'b0;  

endmodule

module fetch_instr_datapath(input clk, input rst_n,output [31:0] instr);

    wire [31:0] pc,pcnext; 
    pc p1(clk,  rst_n,pcnext,pc);
    imem m1(pc,instr);
    assign pcnext = pc + 4;

endmodule

module maindec(input  [5:0] op_i,input [5:0] funct_i,output reg RegWrite);
    always@(op_i) begin
        case(op_i)
           `ADDI,`SUBI,`ANDI,`ORI,`XORI,`SLTI: RegWrite <= 1'b1;
           default: RegWrite <= 1'b0;
        endcase
    end
   
endmodule

module aludec(input  [5:0] op_i,input [5:0] funct_i,output reg[3:0] aluop);
    always@(op_i) begin
        case(op_i)
           `ADDI: aluop <= `alu_add;
           `SUBI: aluop <= `alu_sub;
           `ANDI: aluop <= `alu_and;
           `ORI: aluop <= `alu_or;
           `XORI: aluop <= `alu_xor;
           `SLTI: aluop <= `alu_slt;
           default: aluop <= 4'bx;
        endcase
    end
   
endmodule

module controller(input  [5:0] op_i,input [5:0] funct_i,output regwrite,output [3:0] aluop);
    maindec md(op_i,funct_i,regwrite);
    aludec ad(op_i,funct_i,aluop);
endmodule

module alu(input[31:0] srca_i,input [31:0] srcb_i,input [3:0] aluop_i,output reg zero,output reg [31:0] aluresult);
    always@(srca_i, srcb_i, aluop_i) begin
        case(aluop_i)
            `alu_add: begin
                aluresult = srca_i + srcb_i;
                zero = (aluresult == 32'b0)? 1'b1:1'b0; 
            end
            `alu_sub: begin
                aluresult = srca_i - srcb_i;
                zero = (aluresult == 32'b0)? 1'b1:1'b0; 
            end
            `alu_and: begin
                aluresult = srca_i & srcb_i;
                zero = (aluresult == 32'b0)? 1'b1:1'b0; 
            end
            `alu_or: begin
                aluresult = srca_i | srcb_i;
                zero = (aluresult == 32'b0)? 1'b1:1'b0; 
            end
            `alu_xor: begin
                aluresult = srca_i ^ srcb_i;
                zero = (aluresult == 32'b0)? 1'b1:1'b0; 
            end
            `alu_slt: begin
                aluresult = ($signed(srca_i) < $signed(srcb_i)) ? 32'd1 : 32'd0;
                zero = (aluresult == 32'b0)? 1'b1:1'b0; 
            end
            default: begin
                aluresult = 32'b0; 
                zero = 1'b0; 
            end
        endcase
    end
endmodule

module signextend(input [15:0] imm, output [31:0] signImm);
    assign signImm={{16{imm[15]}},imm};
endmodule


module mips(input clk, input rst_n);
    wire[31:0] PCNext,PC,Instr,SignImm,SrcA,SrcB,ALUResult;
    wire[3:0] AluOp;
    wire RegWrite,Zero;

    pc pc1(clk,rst_n,PCNext,PC);
    assign PCNext = PC + 32'b100;
    imem im1(PC,Instr);

    controller ctrl(Instr[31:26],Instr[5:0],RegWrite,AluOp);
    regfile rf(
        .clk(clk),
        .we(RegWrite),
        .a1(Instr[25:21]),
        .a2(Instr[20:16]),
        .a3(Instr[20:16]),  // addi 写入 rt
        .wd(ALUResult),
        .r1(SrcA),
        .r2(SrcB)
    );
    signextend ex1(Instr[15:0],SignImm);
    alu alu(SrcA,SignImm,AluOp,Zero,ALUResult);

endmodule