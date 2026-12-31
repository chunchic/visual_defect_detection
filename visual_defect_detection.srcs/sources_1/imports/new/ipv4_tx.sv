`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/24/2026 01:06:15 AM
// Design Name: 
// Module Name: ipv4_tx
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


module ipv4_tx #(
    parameter int N = 50,
    parameter int fpga_ip = 32'hC0A8010A, // 192.168.1.10
    parameter int pc_ip = 32'hC0A80114  // 192.168.1.20
    )(
    
    input logic clk, reset,
    input logic [7:0] udp_data,
    input logic udp_valid, udp_last,
    output logic udp_ready,
    
    output logic [7:0] ip_data,
    output logic ip_valid, ip_last,
    input logic ip_ready
    
    );
    
    localparam int byte_size = (N+7)/8;
    localparam int payload_bytes = byte_size + 2; // + parity_ok + step
    localparam logic [15:0] ip_length = 20 + 8 + payload_bytes; // 20 for ipv4 header, 8 for udp header
    
    // ipv4 checksum algorithm:
    // zero it first
    // split into 16 bit words
    // sum with end-around carry (keep adding the carry to the sum until no carry is left)
    // take one's complement
    
    function automatic logic [15:0] checksum (
        input logic [159:0] header // complete 20 byte header
    );
    
        logic [19:0] sum;
        sum = 0; // zero
        
        for (int i = 0; i < 10; i++) begin
            sum = sum + header[16*i +: 16]; // adding 16 bit words
        end
        sum = sum[15:0] + sum[19:16]; // adding carry
        sum = sum[15:0] + sum[19:16]; // first add can make another carry. second addition cannot
        
        return ~sum[15:0];
    
    endfunction
    
    localparam logic [159:0] header_0 = {
        16'h4500, // 4 - IPv4, 5 - header length, 00 - default service type
        ip_length, // total ipv4 packet length,
        16'h0, // identification
        16'h4000, // dont fragment, offset = 0
        8'd64, // time to live
        8'd17, // udp protocol
        16'h0000, // checksum placeholder
        fpga_ip,
        pc_ip 
    };
    
    localparam logic [159:0] ip_header = {
        header_0[159:80],
        checksum(header_0),
        header_0[63:0]
    };
    
    typedef enum {IDLE, HEADER, PAYLOAD} state_t;
    state_t state;
    logic [4:0] ip_index; // ipv4 header byte index, count from 0 to 19
    
    assign udp_ready = (state == PAYLOAD) && (ip_ready == 1) && (reset == 0);
    assign ip_valid = (state == HEADER) || (state == PAYLOAD && udp_valid == 1) && (reset == 0);
    assign ip_last = (state == PAYLOAD) && (ip_valid == 1) && (udp_last == 1); // last ip byte == last udp byte == step
    assign ip_data = (state == HEADER) ? ip_header[159-8*ip_index -: 8] : udp_data;
    
    always_ff @(posedge clk) begin
        if (reset) begin
            state <= IDLE;
            ip_index <= 0;
        end else begin
            case (state)
            
            IDLE: begin
                if (udp_valid) begin
                    state <= HEADER;
                end
            end
            
            HEADER: begin
                if (ip_valid && ip_ready) begin
                    if (ip_index == 19) begin
                        ip_index <= 0;
                        state <= PAYLOAD;
                    end else begin
                        ip_index <= ip_index + 1;
                    end
                end
            end
            
            PAYLOAD: begin
                if (ip_last && ip_ready) begin
                    state <= IDLE;
                end
            end
            
            default: begin
                state <= IDLE;
                ip_index <= 0;
            end
            
            endcase
        end
    end
    
    
endmodule
