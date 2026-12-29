`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/29/2026 05:25:21 AM
// Design Name: 
// Module Name: window_3x3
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

// check if window 3x3 of bits has a white bit
// perform dilation (enhance defects) -> erosion (contract defects) to remove noise
module window_3x3 #(
    parameter logic erosion = 1, // 1 erosion, 0 dilation
    parameter int image_width = 256
    ) (
    input logic clk, resetn,
    input logic valid_in,
    input logic pixel_top, pixel_mid, pixel_bot,
    
    output logic valid_out,
    output logic pixel_out
    );
    
    logic [8:0] window; // contains the bits in the 3x3 window
    
    always_ff @(posedge clk) begin
        if (!resetn) begin
            window <= 0;
        end else begin
            if (valid_in) begin
                window[8:6] <= {window[7:6], pixel_top};
                window[5:3] <= {window[4:3], pixel_mid};
                window[2:0] <= {window[1:0], pixel_bot};
            end
        end 
    end
    
    logic [$clog2(image_width)-1:0] column; // current column
    always_ff @(posedge clk) begin
        if (!resetn) begin
            column <= 0;
        end else begin
            if (valid_in) begin
                if (column == image_width - 1) begin
                    column <= 0;
                end else begin
                    column <= column + 1;
                end
            end
        end
    end
    
    always_ff @(posedge clk) begin
        if (!resetn) begin
            valid_out <= 1'b0;
        end else begin
            valid_out <= valid_in && (column >= 2);
        end
    end
    
    assign pixel_out = erosion ? (&window) : (|window);
    
endmodule
