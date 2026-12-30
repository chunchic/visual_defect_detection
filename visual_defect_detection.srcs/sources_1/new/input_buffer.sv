`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/30/2026 05:09:15 PM
// Design Name: 
// Module Name: input_buffer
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


module input_buffer #(
    parameter int image_width = 256,
    parameter int image_height = 256,
    parameter int pixel_width = 8, // 0 to 255 grayscale
    parameter int total_pixels_width = $clog2(image_width*image_height)
    )(
    
    input logic clk, resetn, 
    input logic write_en, // writing incoming pixel
    input logic image_select, // 0 reference, 1 test
    input logic [total_pixels_width-1:0] write_addr, read_addr, // pixel addr
    input logic read_en, // reading both images
    input logic [pixel_width-1:0] pixel_in, 
    
    output logic [total_pixels_width-1:0] ref_pixel, test_pixel
    
    );
    
    localparam int total_pixels = image_width * image_height;
    
    (*ram_style = "block" *)
    logic [pixel_width-1:0] ref_mem [0:total_pixels-1];
    
    (*ram_style = "block" *)
    logic [pixel_width-1:0] test_mem [0:total_pixels-1];
    
    always_ff @(posedge clk) begin
        if (write_en && !image_select) begin
            ref_mem[write_addr] <= pixel_in;
        end
        if (write_en && image_select) begin
            test_mem[write_addr] <= pixel_in;
        end
        
        if (read_en) begin
            ref_pixel <= ref_mem[read_addr];
            test_pixel <= test_mem[read_addr];
        end
    end
   
   
    
    
endmodule
