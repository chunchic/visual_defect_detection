`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/30/2026 05:09:29 PM
// Design Name: 
// Module Name: output_buffer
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

// store mask in BRAM, send to UDP 8 each clk
module output_buffer(
    
    input logic clk, resetn,
    input logic valid_in, pixel_in,
    
    input logic [9:0] tx_index, // byte index within UDP packet 1024 bits
    input logic tx_done, // pulse at the end of each packet
    output logic [7:0] tx_data, // 8 consecutive pixels
    output logic result_valid // full mask inside bram ready to be sent
    
    );
    
    (*ram_style = "block" *)
    logic [7:0] mask [0:8191]; // 256 x 256 binary image
    
    logic [7:0] x, y; // original image coord
    logic [6:0] bits_saved; // temporary storage for bits that will go into bram, write and clear on 8th cycle
    always_ff @(posedge clk) begin
        if (!resetn) begin
            x <= 2; // 2 due to dilation and erosion
            y <= 2;
            bits_saved <= 0;
        end else begin
            if (valid_in && !result_valid) begin
                if (x == 253) begin
                    x <= 2;
                    bits_saved <= 0;
                    if (y == 253) begin
                        y <= 2;
                    end else begin
                        y <= y + 1;
                    end
                end else begin
                    x <= x + 1;
                    if (x[2:0] == 7) begin // same as x%8 == 7 just cheaper
                        bits_saved <= 0;
                    end else begin
                        bits_saved <= {bits_saved[5:0], pixel_in};
                    end
                end
            end
        end
    end 
    
    // this creates LUTRAM instead of BRAM
//    always_ff @(posedge clk) begin
//        if (valid_in && !result_valid) begin //    row    column
//            if (x == 253) begin // BRAM address = y * 32 + x/8
//                mask[{y, x[7:3]}] <= {bits_saved[4:0], pixel_in, 2'b00}; // padding for the final byte each row cos 252
//            end else if (x[2:0] == 7) begin // complete byte each row
//                mask[{y, x[7:3]}] <= {bits_saved, pixel_in};
//            end
//        end
//    end
    
    logic write_en;
    logic [12:0] write_addr;
    logic [7:0] write_data;
    assign write_en = (valid_in == 1) && (result_valid == 0) && (x[2:0] == 7 || x == 253);
    assign write_addr = {y, x[7:3]};
    assign write_data = (x == 253) ? {bits_saved[4:0], pixel_in, 2'b00} : {bits_saved, pixel_in};
    
    always_ff @(posedge clk) begin
        if (write_en) begin
            mask[write_addr] <= write_data;
        end
    end
    
    logic [2:0] packet_index; // current UDP packet
    always_ff @(posedge clk) begin
        if (!resetn) begin
            result_valid <= 1'b0;
            packet_index <= 0;
        end else begin
            if (!result_valid) begin
                if (valid_in && x == 253 && y == 253) begin
                    result_valid <= 1'b1;
                end
            end else begin
                if (tx_done) begin
                    if (packet_index == 7) begin // each UDP packet is 1024 bytes 
                        packet_index <= 0;
                        result_valid <= 0;
                    end else begin
                        packet_index <= packet_index + 1;
                    end
                end
            end
        end
    end
    
    // need saved data and addr because of BRAM latency
    // ex. BRAM may provide byte 6 but UDP still needs byte 5
    logic [12:0] read_addr, next_addr, saved_addr; // current and next bram byte addr, addr saved of BRAM output
    logic [7:0] read_data, saved_data; // bram output and current byte during UDP stalls
    assign read_addr = {packet_index, tx_index}; // read_addr = packet_index * 1024 + tx_index
    
    always_comb begin
        next_addr = read_addr;
        if (!result_valid) begin
            next_addr = 0;
        end else if (tx_done) begin
            next_addr = {packet_index + 3'd1, 10'b0}; // first byte of each packet
        end else begin
            next_addr = read_addr + 1;
        end
    end
    
    
    always_ff @(posedge clk) begin
        read_data <= mask[next_addr];
        saved_addr <= next_addr;
    end
    
    // hold urrent byte when UDP stalls
    always_ff @(posedge clk) begin
        if (!resetn) begin
            saved_data <= 0;
        end else begin
            if (saved_addr == read_addr) begin
                saved_data <= read_data;
            end
        end
    end
    
    // restore top and bottom boundaries
    always_comb begin
        if (read_addr[12:5] < 2 || read_addr[12:5] > 253) begin
            tx_data = 0;
        end else if (saved_addr == read_addr) begin
            tx_data = read_data;
        end else begin
            tx_data = saved_data;
        end
    end
    
    
endmodule
