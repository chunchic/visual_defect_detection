`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/28/2026 11:57:01 PM
// Design Name: 
// Module Name: pixel_difference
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


module pixel_difference #(
    parameter int threshold = 20,
    parameter int pixel_width = 8   // only grey from 0 to 255 
   ) (
    
    input logic clk, resetn,
    
    input logic valid_in,
    input logic [pixel_width-1:0] ref_pixel, test_pixel,
    
    output logic valid_out,
    output logic bin_pixel
    
    );
    
    logic [pixel_width-1:0] diff;
    
    assign diff = (ref_pixel >= test_pixel) ? (ref_pixel - test_pixel) : (test_pixel - ref_pixel);
    
    always_ff @(posedge clk) begin
        if (!resetn) begin
            valid_out <= 1'b0;
            bin_pixel <= 1'b0;
        end else begin
            valid_out <= valid_in;
            if (valid_in) begin
                bin_pixel <= diff > threshold;
            end 
        end
    end
    
    
endmodule
