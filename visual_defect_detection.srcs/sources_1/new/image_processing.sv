`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/31/2026 09:24:51 AM
// Design Name: 
// Module Name: image_processing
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


module image_processing #(
    parameter int threshold = 20,
    parameter int defect_threshold = 10,
    parameter int pixel_width = 8,
    parameter int image_width = 256,
    parameter int image_height = 256
    )(
    input logic clk, resetn, valid_in,
    input logic [pixel_width-1:0] ref_pixel, test_pixel,
    output logic valid_out, pixel_out,
    output logic defect_detected, done,
    output logic [31:0] defects
    );
    
    logic diff_valid, bin_pixel;
    pixel_difference #(
        .pixel_width(pixel_width),
        .threshold(threshold)
    ) pixel_difference_module (
        .clk(clk),
        .resetn(resetn),
        .valid_in(valid_in),
        .ref_pixel(ref_pixel),
        .test_pixel(test_pixel),
        .valid_out(diff_valid),
        .bin_pixel(bin_pixel)
    );
    
    logic line1_valid, line1_top, line1_mid, line1_bot;
    line_buffer #(
        .image_width(image_width)
    ) line_buffer_module_1 (
        .clk(clk),
        .resetn(resetn),
        .valid_in(diff_valid),
        .pixel_in(bin_pixel),
        .valid_out(line1_valid),
        .pixel_top(line1_top),
        .pixel_mid(line1_mid),
        .pixel_bot(line1_bot)
    );
    
    logic erosion_valid, erosion_pixel;
    window_3x3 #(
        .erosion(1'b1),
        .image_width(image_width)
    ) window_3x3_module_1 (
        .clk(clk),
        .resetn(resetn),
        .valid_in(line1_valid),
        .pixel_top(line1_top),
        .pixel_mid(line1_mid),
        .pixel_bot(line1_bot),
        
        .valid_out(erosion_valid),
        .pixel_out(erosion_pixel)
    );
    
    logic line2_valid, line2_top, line2_mid, line2_bot;
    line_buffer #(
        .image_width(image_width - 2)
    ) line_buffer_module_2 (
        .clk(clk),
        .resetn(resetn),
        .valid_in(erosion_valid),
        .pixel_in(erosion_pixel),
        .valid_out(line2_valid),
        .pixel_top(line2_top),
        .pixel_mid(line2_mid),
        .pixel_bot(line2_bot)
    );
    
    window_3x3 #(
        .erosion(1'b0),
        .image_width(image_width - 2)
    ) window_3x3_module_2 (
        .clk(clk),
        .resetn(resetn),
        .valid_in(line2_valid),
        .pixel_top(line2_top),
        .pixel_mid(line2_mid),
        .pixel_bot(line2_bot),
        
        .valid_out(valid_out),
        .pixel_out(pixel_out)
    );
    
    defect_counter #(
        .image_width(image_width - 4),
        .image_height(image_height - 4),
        .defect_threshold(defect_threshold)
    ) defect_counter_module (
        .clk(clk),
        .resetn(resetn),
        .valid_in(valid_out),
        .pixel_in(pixel_out),
        .defect_detected(defect_detected),
        .defects(defects),
        .done(done)
    );
    
endmodule
