`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/29/2026 09:46:34 PM
// Design Name: 
// Module Name: controller
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module controller(
    input logic clk, resetn,
    input logic start, defect_done, // from defect_counter module
    
    output logic pipeline_resetn, // just to reset the controller if work on multiple images
    output logic bram_start, // start processing images from bram
    output logic busy, done
    );
    
    typedef enum logic [1:0] {IDLE, INIT, PROCESS, FINISH} state_t;
    state_t state, next_state;
    
    always_ff @(posedge clk) begin
        if (!resetn) begin
            state <= IDLE;
        end else begin
            state <= next_state;
        end
    end
    
    always_comb begin
        next_state = state;
        
        case(state)
            
            IDLE: begin
                if (start) begin
                    next_state = INIT;
                end
            end
            
            INIT: begin
                next_state = PROCESS;
            end
            
            PROCESS: begin
                if (defect_done) begin
                    next_state = FINISH;
                end
            end
            
            FINISH: begin
                next_state = IDLE;
            end
            
            default: begin
                next_state = IDLE;
            end
            
        endcase
    end
    
    assign pipeline_resetn = (state == INIT) ? 1'b0 : resetn;
    
    always_comb begin
        bram_start = 1'b0;
        busy = 1'b0;
        done = 1'b0;
        
        case(state)
            
            IDLE: begin
                busy = 1'b0;
            end
            
            INIT: begin
                bram_start = resetn;
                busy = 1'b1;
            end
            
            PROCESS: begin
                busy = 1'b1;
            end
            
            FINISH: begin
                done = 1'b1;
            end
            
            default: begin
            end
            
        endcase
    end
    
    
endmodule
