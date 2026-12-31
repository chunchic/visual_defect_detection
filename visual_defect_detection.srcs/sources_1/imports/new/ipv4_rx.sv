`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/24/2026 12:54:51 PM
// Design Name: 
// Module Name: ipv4_rx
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


module ipv4_rx #(
    parameter int N = 50,
    parameter int fpga_ip = 32'hC0A8010A, // 192.168.1.10
    parameter int pc_ip = 32'hC0A80114  // 192.168.1.20
    )(
    
    input logic clk, reset,
    output logic [7:0] udp_data,
    output logic udp_valid, udp_last,
    input logic udp_ready,
    
    input logic [7:0] ip_data,
    input logic ip_valid, ip_last,
    output logic ip_ready
    
    );
    
    localparam int payload_bytes = 4*N; // 50 Ls, each 32 bit
    localparam logic [15:0] ip_length = 20 + 8 + 4*N; // 20 for ipv4 header, 8 for udp header 
    logic [4:0] ip_index; // 0 to 19 is header, 20 is payload
    logic dropping; // if 1, ignore the rest of invalid packet
    logic [15:0] sum; // accumulates checksum
    logic [7:0] high_byte; // first byte of each 16-bit word
    
    assign ip_ready = (ip_index < 20 || udp_ready == 1 || dropping == 1) && (reset == 0);
    assign udp_data = ip_data; // if dropping is 0, make sure bytes never reach udp_rx 
    assign udp_valid = (ip_valid == 1) && (dropping == 0) && (ip_index == 20) && (reset == 0);
    assign udp_last = (udp_valid == 1) && (ip_last == 1); // udp_last and ip_last are same
    

    // receive 1 byte at a time, but checksum is 16 bits
    logic [16:0] word_sum;
    logic [15:0] folded_sum; // ads its own carry to word_sum
    assign word_sum = sum + {high_byte, ip_data};
    assign folded_sum = word_sum[15:0] + word_sum[16];

    always_ff @(posedge clk) begin
        if (reset) begin
            ip_index <= 0;
            dropping <= 1'b0;
            high_byte <= 0;
            sum <= 0;
        end else if (ip_valid && ip_ready && ip_last) begin
            ip_index <= 0;
            dropping <= 1'b0;
            high_byte <= 0;
            sum <= 0;
        end else if (ip_valid && ip_ready && !dropping && ip_index < 20) begin
            ip_index <= ip_index + 1;
            
            // checks the last bit of ip_index to see if it is even or odd
            // even index stores first byte
            // odd index completes the 16-bit word
            if (ip_index[0]) begin
                sum <= folded_sum;
            end else begin
                high_byte <= ip_data;
            end
            
            case (ip_index)
            
            // dont care about service, not checking 0
            1: dropping <= high_byte != 8'h45;
            3: dropping <= {high_byte, ip_data} != ip_length;
            7: dropping <= (({high_byte, ip_data} & 16'hbfff) != 16'b0); // dont fragment, offset zero
            9: dropping <= high_byte == 0 || ip_data != 8'd17; // check time to live and UDP protocol
            // 11 completes checksum
            13: dropping <= {high_byte, ip_data} != pc_ip[31:16];
            15: dropping <= {high_byte, ip_data} != pc_ip[15:0];
            17: dropping <= {high_byte, ip_data} != fpga_ip[31:16];
            19: dropping <= ({high_byte, ip_data} != fpga_ip[15:0]) || (folded_sum != 16'hffff);
            // when adding all ipv4 words + checksum = 16'hFFFF
            
            default: dropping <= 1'b0;
            
            endcase
            
            
            
        end
    end
    
    
endmodule
