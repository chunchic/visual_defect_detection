`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/29/2026 12:16:51 PM
// Design Name: 
// Module Name: bounding_box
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

// box to cover entire defect
// go from top left to bottom right
module bounding_box #(
    parameter int image_width = 252, // after removing the boundaries
    parameter int image_height = 252
    )(
    
    input logic clk, resetn,
    input logic valid_in, pixel_in,
    
    output logic [7:0] x_min, x_max, y_min, y_max
    );
    
    logic [$clog2(image_width)-1:0] column; // column counter
    logic [$clog2(image_height)-1:0] row; // row counter
    logic defect_found;
    
    always_ff @(posedge clk) begin
        if (!resetn) begin
            column <= 0;
            row <= 0;
        end else begin
            if (valid_in) begin
                if (column == image_width - 1) begin
                    column <= 0;
                    if (row == image_height - 1) begin
                        row <= 0;
                    end else begin
                        row <= row + 1;
                    end
                end else begin
                    column <= column + 1;
                end
            end 
        end
    end
    
    always_ff @(posedge clk) begin
        if (!resetn) begin
            x_min <= 0;
            x_max <= 0;
            y_min <= 0;
            y_max <= 0;
            defect_found <= 1'b0;
        end else begin
            if (valid_in) begin
                if (column == 0 && row == 0) begin // checking first pixel in the corner
                    defect_found <= pixel_in; // putting 0 to new images (but first pixel could be corrupted)
                    x_min <= pixel_in ? 2 : 0; 
                    x_max <= pixel_in ? 2 : 0;
                    y_min <= pixel_in ? 2 : 0;
                    y_max <= pixel_in ? 2 : 0;
                end else begin 
                    if (pixel_in) begin
                        // checking if this is first defective pixel or not
                        if (!defect_found) begin
                            x_min <= column + 2;
                            x_max <= column + 2;
                            y_min <= row + 2;
                            y_max <= row + 2;
                            defect_found <= 1'b1;
                        end else begin 
                        // if not the first defective pixel, expand the bounding box
                            if (column + 2 < x_min) begin
                                x_min <= column + 2;
                            end
                            if (column + 2 > x_max) begin
                                x_max <= column + 2;
                            end
                            if (row + 2 < y_min) begin
                                x_min <= row + 2;
                            end
                            if (row + 2 > y_max) begin
                                x_max <= row + 2;
                            end
                        end
                    end
                end
                
            end
        end
    end 
    
    
endmodule
