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
    $readmemh("exr.bat",rom);//这一份是修改了默认地址，从0开始才能触发循环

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

module maindec(input  [5:0] op_i,input [5:0] funct_i,output RegWrite,output AluSrcB,output RegDst,output Jump,output AluSrcA,output Jr,output Link);
    reg [6:0] controls;
    assign {RegWrite,RegDst,AluSrcB,Jump,AluSrcA,Jr,Link} = controls;

    always@(*) begin
        case(op_i)
            `R_TYPE:begin
                case(funct_i)
                    `ADD,`ADDU,`SUB,`SUBU,`AND,`OR,`XOR,`NOR,`SLT,`SLTU,`SLLV,`SRLV,`SRAV:controls = 7'b1100000;
                    `SLL,`SRL,`SRA:controls = 7'b1100100;
                    `JR:controls = 7'b0000010;
                    `JALR:controls = 7'b1100011;
                default: controls = 7'b0000000;
            endcase
        end
        
           `ADDI,`SUBI,`ANDI,`ORI,`XORI,`SLTI: controls = 7'b1010000;
           `J:controls = 7'b0001000;
           default: controls = 7'b0000000;
        endcase
    end
   
endmodule

module aludec(input  [5:0] op_i,input [5:0] funct_i,output reg[3:0] aluop);
    always@(*) begin
        case(op_i)
        `R_TYPE:begin
            case(funct_i)
                `ADD,`ADDU:aluop =`alu_add;
                `SUB,`SUBU:aluop =`alu_sub;
                `AND:aluop =`alu_and;
                `OR:aluop =`alu_or;
                `XOR:aluop =`alu_xor;
                `NOR:aluop = `alu_nor;
                `SLT:aluop =`alu_slt;
                `SLTU:aluop =`alu_sltu;
                `SLL,`SLLV:aluop = `alu_shl;
                `SRL,`SRLV:aluop = `alu_shr;
                `SRA,`SRAV:aluop = `alu_sar;
                default:aluop = 4'bx;
            endcase
        end
           `ADDI: aluop = `alu_add;
           `SUBI: aluop = `alu_sub;
           `ANDI: aluop = `alu_and;
           `ORI: aluop = `alu_or;
           `XORI: aluop = `alu_xor;
           `SLTI: aluop = `alu_slt;
           default: aluop = 4'bx;
        endcase
    end
   
endmodule

module controller(input  [5:0] op_i,input [5:0] funct_i,output regwrite,output alusrcb, output RegDst , output [3:0] aluop,output Jump,output AluSrcA,output Jr,output Link);
    maindec md(op_i,funct_i,regwrite,alusrcb,RegDst,Jump, AluSrcA, Jr, Link);
    aludec ad(op_i,funct_i,aluop);
endmodule

module mux2 #(parameter width = 5) (input [width-1:0] a,b,input s, output [width-1:0] y);
    assign y = s ? b:a;
endmodule

module alu(input[31:0] srca_i,input [31:0] srcb_i,input [3:0] aluop_i,output reg zero,output reg [31:0] aluresult);
    always@(srca_i, srcb_i, aluop_i) begin
        case(aluop_i)
            `alu_shl:begin
                aluresult = srcb_i << srca_i[4:0];
                zero = (aluresult == 32'b0)? 1'b1:1'b0; 
            end
            `alu_shr:begin
                aluresult = srcb_i >> srca_i[4:0];
                zero = (aluresult == 32'b0)? 1'b1:1'b0; 
            end
            `alu_sar:begin
                aluresult = $signed(srcb_i) >>> srca_i[4:0];
                zero = (aluresult == 32'b0)? 1'b1:1'b0; 
            end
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
            `alu_nor: begin
                aluresult = ~(srca_i | srcb_i);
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
    wire [31:0] PCNext,PCNext_j,PC,Instr,SignImm,ALUResult;
    wire [31:0] R1,R2,SrcA,SrcB,ShamtExt,RegWrD;
    wire [31:0] PCJump,PCplus4;
    wire [3:0] AluOp;
    wire [4:0] RegWrA;
    wire RegWrite,Zero,AluSrcA,AluSrcB,RegDst,Jump,Jr,Link;

    assign PCplus4 = PC + 32'b100;
    assign PCJump = {PCplus4[31:28],Instr[25:0],2'b00};
    assign ShamtExt = {27'b0,Instr[10:6]};

    
    mux2 #(32) m0(PCplus4,PCJump,Jump,PCNext_j);
    mux2 #(32) m_jr(PCNext_j,R1,Jr,PCNext);
    
    
    pc pc1(clk,rst_n,PCNext,PC);
    
    imem im1(PC,Instr);

    controller ctrl(Instr[31:26],Instr[5:0],RegWrite,AluSrcB,RegDst,AluOp,Jump,AluSrcA, Jr, Link);

    mux2 #(5) m1(Instr[20:16],Instr[15:11],RegDst,RegWrA);
    mux2 #(32) m_wd(ALUResult,PCplus4,Link,RegWrD);

    regfile rf(
        .clk(clk),
        .we(RegWrite),
        .a1(Instr[25:21]),
        .a2(Instr[20:16]),
        .a3(RegWrA),  // addi 写入 rt
        .wd(RegWrD),
        .r1(R1),
        .r2(R2)
    );
    signextend ex1(Instr[15:0],SignImm);
    
    mux2 #(32) m_srca(R1,ShamtExt,AluSrcA,SrcA);
    mux2 #(32) m2(R2,SignImm,AluSrcB,SrcB);

    alu alu(SrcA,SrcB,AluOp,Zero,ALUResult);

endmodule