`timescale 1ns/1ps

module controller_main_fsm(
    input logic clk,
    input logic reset,
    input logic [6:0] op,
    output logic Branch,
    output logic PCUpdate,
    output logic RegWrite,
    output logic MemWrite,
    output logic IRWrite,
    output logic [1:0] ResultSrc,
    output logic [1:0] ALUSrcA,
    output logic [1:0] ALUSrcB,
    output logic  AdrSrc,
    output logic [1:0] ALUOp
);

typedef enum logic[3:0] {
    Fetch_S0 = 4'b0000,
    Decode_S1 = 4'b0001,
    MemAdr_S2 = 4'b0010,
    MemRead_S3 = 4'b0011,
    MemWB_S4 = 4'b0100,
    MemWrite_S5 = 4'b0101,
    ExecuteR_S6 = 4'b0110,
    ALUWB_S7 = 4'b0111,
    ExecuteI_S8 = 4'b1000,
    JAL_S9 = 4'b1001,
    BEQ_S10 = 4'b1010
} state_t;

state_t state, next_state;

always_ff @(posedge clk or posedge reset) begin
    if (reset) begin
        state <= Fetch_S0;
    end else begin
        state <= next_state;
    end
end

always_comb begin
    // Default values for control signals
    Branch = 0;
    PCUpdate = 0;
    RegWrite = 0;
    MemWrite = 0;
    IRWrite = 0;
    ResultSrc = 2'b00;
    ALUSrcA = 2'b00;
    ALUSrcB = 2'b00;
    AdrSrc = 0;
    ALUOp = 2'b00;

    case (state)
        Fetch_S0: begin
            AdrSrc   = 0; 
            IRWrite  = 1; 
            ALUSrcA  = 2'b00; 
            ALUSrcB  = 2'b10; // 4
            ALUOp    = 2'b00; // ADD
            ResultSrc = 2'b10; 
            PCUpdate = 1; 
            next_state = Decode_S1;
        end
        Decode_S1: begin
            ALUSrcA = 2'b01; // PC
            ALUSrcB = 2'b01; // Imm
            ALUOp   = 2'b00; // ADD for address calculation
            case (op)
                7'b0000011: next_state = MemAdr_S2; // Load
                7'b0100011: next_state = MemAdr_S2; // Store
                7'b0110011: next_state = ExecuteR_S6; // R-type
                7'b0010011: next_state = ExecuteI_S8; // I-type
                7'b1101111: next_state = JAL_S9; // JAL_S9
                7'b1100011: next_state = BEQ_S10; // BEQ_S10
                default: next_state = Fetch_S0; // Default to Fetch_S0 for unknown opcodes
            endcase
        end
        MemAdr_S2: begin
            ALUSrcA = 2'b10; 
            ALUSrcB = 2'b01; // imm
            ALUOp   = 2'b00; // ADD for address calculation
            next_state = (op == 7'b0000011) ? MemRead_S3 : MemWrite_S5; // Next state based on load/store
        end
        MemRead_S3: begin
            ResultSrc = 2'b00; // Memory data
            AdrSrc = 1; // Use ALU result for address
            next_state = MemWB_S4; // After reading from memory, go to write back
        end
        MemWB_S4: begin
            ResultSrc = 2'b01; 
            RegWrite = 1; // Write back to register
            next_state = Fetch_S0; // After write back, go to fetch_S0 next instruction
        end
        MemWrite_S5: begin
            ResultSrc = 2'b00; // Memory data
            AdrSrc = 1; // Use ALU result for address
            MemWrite = 1; // Write to memory
            next_state = Fetch_S0; // After writing to memory, go to fetch_S0 next instruction
        end
        ExecuteR_S6: begin
            ALUSrcA = 2'b10; 
            ALUSrcB = 2'b00; // rs2
            ALUOp   = 2'b10; // R-type operation
            next_state = ALUWB_S7; // After execution, go to write back
        end
        ALUWB_S7: begin
            ResultSrc = 2'b00; // ALU result
            RegWrite = 1; // Write back to register
            next_state = Fetch_S0; // After write back, go to fetch_S0 next instruction
        end
        ExecuteI_S8: begin
            ALUSrcA = 2'b10; 
            ALUSrcB = 2'b01; // imm
            ALUOp   = 2'b10; // I-type operation
            next_state = ALUWB_S7; // After execution, go to write back
        end
        JAL_S9: begin
            ALUSrcA = 2'b01; // PC
            ALUSrcB = 2'b10; // 4
            ALUOp   = 2'b00; // ADD for PC + 4
            ResultSrc = 2'b00; // PC + 4
            PCUpdate = 1; // Update PC to target address
            next_state = ALUWB_S7; // After execution, go to write back
        end
        BEQ_S10: begin
            ALUSrcA = 2'b10; // rs1
            ALUSrcB = 2'b00; // rs2
            ALUOp   = 2'b01; // SUB for comparison
            ResultSrc = 2'b00; // ALU result
            Branch = 1; // Set branch signal
            next_state = Fetch_S0; // After branch decision, go to fetch_S0 next instruction
        end
        
        default: begin
            Branch = 0;
            PCUpdate = 0;
            RegWrite = 0;
            MemWrite = 0;
            IRWrite = 0;
            ResultSrc = 2'b00;
            ALUSrcA = 2'b00;
            ALUSrcB = 2'b00;
            AdrSrc = 0;
            ALUOp = 2'b00;
            next_state = Fetch_S0; // Default to Fetch_S0 for safety
        end
    endcase
end

endmodule