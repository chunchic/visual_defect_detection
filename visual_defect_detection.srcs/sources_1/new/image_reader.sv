`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/30/2026 04:31:30 PM
// Design Name: 
// Module Name: image_reader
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

// BRAM addresses
// 1 CLOCK CYCLE LATENCY DUE TO BRAM
module image_reader #( // read images from BRAM
    parameter int image_width = 256,
    parameter int image_height = 256,
    parameter int total_pixels = image_width * image_height
    )(
    input logic clk, resetn, bram_start,
    
    output logic bram_en, valid_out,
    output logic [$clog2(total_pixels)-1:0] bram_addr
    );
        
    always_ff @(posedge clk) begin
        if (!resetn) begin
            bram_addr <= 0;
            bram_en <= 1'b0;
        end else begin
            if (bram_start) begin
                bram_addr <= 0;
                bram_en <= 1'b1;
            end else if (bram_en) begin
                if (bram_addr == total_pixels - 1) begin
                    bram_addr <= 0;
                    bram_en <= 1'b0;
                end else begin
                    bram_addr <= bram_addr + 1;                
                end
            end
        end
    end
    
    // 1 cycle latency
    always_ff @(posedge clk) begin
        if (!resetn) begin
            valid_out <= 1'b0;
        end else begin
            valid_out <= bram_en;
        end
    end
    
endmodule
