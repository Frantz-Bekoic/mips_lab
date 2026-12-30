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
    $readmemh("jmm0.bat",rom);//这一份是修改了默认地址，从0开始才能触发循环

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

module maindec(input  [5:0] op_i,input [5:0] funct_i,output RegWrite,output AluSrcB,output RegDst,output Jump);
    reg [3:0] controls;
    assign {RegWrite,RegDst,AluSrcB,Jump} = controls;

    always@(*) begin
        case(op_i)
            `R_TYPE:begin
                case(funct_i)
                    `ADD,`SUB,`AND,`OR,`XOR,`SLT,`SLTU:controls <= 4'b1100;
                default: controls <=4'b0;
            endcase
        end
        
           `ADDI,`SUBI,`ANDI,`ORI,`XORI,`SLTI: controls <= 4'b1010;
           `J:controls <= 4'b0001;
           default: controls <= 4'b0;
        endcase
    end
   
endmodule

module aludec(input  [5:0] op_i,input [5:0] funct_i,output reg[3:0] aluop);
    always@(*) begin
        case(op_i)
        `R_TYPE:begin
            case(funct_i)
                `ADD:aluop <=`alu_add;
                `SUB:aluop <=`alu_sub;
                `AND:aluop <=`alu_and;
                `OR:aluop <=`alu_or;
                `XOR:aluop <=`alu_xor;
                `SLT:aluop <=`alu_slt;
                `SLTU:aluop <=`alu_sltu;
                default:aluop <= 4'bx;
            endcase
        end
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

module controller(input  [5:0] op_i,input [5:0] funct_i,output regwrite,output alusrcb, output RegDst , output [3:0] aluop,output Jump);
    maindec md(op_i,funct_i,regwrite,alusrcb,RegDst,Jump);
    aludec ad(op_i,funct_i,aluop);
endmodule

module mux2 #(parameter width = 5) (input [width-1:0] a,b,input s, output [width-1:0] y);
    assign y = s ? b:a;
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
            `alu_sltu: begin
                aluresult = (srca_i < srcb_i) ? 32'd1 : 32'd0;
                zero = (aluresult == 32'd0);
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
    wire[31:0] PCNext,PC,Instr,SignImm,SrcA,ALUResult;
    wire[3:0] AluOp;
    wire RegWrite,Zero;

    wire [31:0] R2,SrcB;
    wire AluSrcB,RegDst;
    wire [4:0] RegWrA;

    //J型扩展
    wire [31:0] PCJump,PCplus4;
    wire Jump;

    assign PCJump = {PCplus4[31:28],Instr[25:0],2'b0};

    mux2 #(32) m0(PCplus4,PCJump,Jump,PCNext);

    pc pc1(clk,rst_n,PCNext,PC);
    assign PCplus4 = PC + 32'b100;
    imem im1(PC,Instr);

    controller ctrl(Instr[31:26],Instr[5:0],RegWrite,AluSrcB,RegDst,AluOp,Jump);

    mux2 #(5) m1(Instr[20:16],Instr[15:11],RegDst,RegWrA);

    regfile rf(
        .clk(clk),
        .we(RegWrite),
        .a1(Instr[25:21]),
        .a2(Instr[20:16]),
        .a3(RegWrA),  // addi 写入 rt
        .wd(ALUResult),
        .r1(SrcA),
        .r2(R2)
    );
    signextend ex1(Instr[15:0],SignImm);
    
    mux2 #(32) m2(R2,SignImm,AluSrcB,SrcB);
    alu alu(SrcA,SrcB,AluOp,Zero,ALUResult);

endmodule