`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/29/2026 08:04:32 AM
// Design Name: 
// Module Name: defect_counter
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

// due to 3x3 discard the borders
// ideal - 0, defect - 1
module defect_counter #(
    parameter int image_width = 252,
    parameter int image_height = 252,
    parameter int defect_threshold = 10
    )(
    
    input logic clk, resetn,
    input logic valid_in, pixel_in,
    output logic defect_detected, // whether passed defect threshold or not
    output logic done,
    output logic [31:0] defects // total amount of defects
    
    );
    
    localparam int total_pixels = image_width * image_height;
    logic [31:0] defect_counter, pixel_counter;
    
    
    always_ff @(posedge clk) begin
        if (!resetn) begin
            defect_counter <= 0;
            pixel_counter <= 0;
            done <= 0;
            defects <= 0;
        end else begin
            done <= 0;
            if (valid_in) begin
                if (pixel_counter == total_pixels - 1) begin
                    defects <= defect_counter + pixel_in;
                    defect_counter <= 0;
                    pixel_counter <= 0;
                    done <= 1;
                end else begin
                    pixel_counter <= pixel_counter + 1;
                    defect_counter <= defect_counter + pixel_in;
                end
            end
        end
    end 
    
    assign defect_detected = (defects > defect_threshold);
    
endmodule
