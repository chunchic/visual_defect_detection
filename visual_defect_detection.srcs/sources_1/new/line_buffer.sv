`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/29/2026 03:47:54 AM
// Design Name: 
// Module Name: line_buffer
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

// want to receive a mask 3 x 3 for big analysis. line gives a line of 3 vertically, 3x3 in another module
module line_buffer #(
    parameter int image_width = 256
    )(
    
    input clk, resetn,
    input logic valid_in, pixel_in, // pixel goes in
    
    output logic valid_out,
    output logic pixel_top, pixel_mid, pixel_bot // line of 3 pixels goes out
    );
    
    // buffering 2 last rows
    logic line_1 [0:image_width-1];
    logic line_2 [0:image_width-1];
    logic [$clog2(image_width)-1:0] column; // counter
    always_ff @(posedge clk) begin
        if (resetn && valid_in) begin
            line_1[column] <= pixel_in; // middle line inside line_1
            line_2[column] <= line_1[column]; // line_2 holds the entire top line
        end
    end
    
    logic [1:0] rows_filled; // counter of how many full rows stored in the buffer up to 2
    
    always_ff @(posedge clk) begin
        if (!resetn) begin
            pixel_top <= 0;
            pixel_mid <= 0;
            pixel_bot <= 0;
            valid_out <= 0;
        end else begin
            valid_out <= valid_in && (rows_filled == 2);
            if (valid_in) begin
                pixel_top <= line_2[column]; // 
                pixel_mid <= line_1[column];
                pixel_bot <= pixel_in;
            end
        end
    end
    
    always_ff @(posedge clk) begin
        if (!resetn) begin
            rows_filled <= 0;
            column <= 0;
        end else begin
            if (valid_in) begin
                if (column == image_width - 1) begin
                    column <= 0;
                    if (rows_filled < 2) begin
                        rows_filled <= rows_filled + 1;
                    end
                end else begin
                    column <= column + 1;
                end
            end
        end
    end
    
endmodule
