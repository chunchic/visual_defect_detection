`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/24/2026 12:10:51 AM
// Design Name: 
// Module Name: ethernet_tx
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

//                          bytes
// preamble                 7
// start frame delimeter    1
// destination MAC          6
// source MAC               6
// ethernet type            2
// IPv4 header              20
// UDP header               8
// decoded data (50 bits)   7
// parity check             1
// steps                    1
// zero padding             9
// CRC                      4

module ethernet_tx #(
    parameter logic [47:0] fpga_mac = 48'h02_00_00_00_00_01,
    parameter logic [47:0] pc_mac = 48'h02_00_00_00_00_02
    )(
    
    input logic clk, reset,
    input logic [7:0] ip_data,
    input logic ip_valid, ip_last,
    output logic ip_ready,
    
    output logic [1:0] eth_txd,
    output logic eth_tx_en
    
    );
    
    typedef enum logic [2:0] {LOAD, DROP, PREAMBLE, HEADER, PAYLOAD, FCS, GAP} state_t;
    state_t state;
    
    localparam logic [111:0] mac_header = {pc_mac, fpga_mac, 16'h0800}; // destination, source, IPv4 EtherType
    
    logic [7:0] packet [0:1499]; // ipv4 packet storage
    logic [10:0] byte_index;
    logic [10:0] ip_length; // ipv4 packet length before padding
    logic [1:0] pair_index; // two-bit pair within a byte
    logic [31:0] crc; // running ethernet CRC-32
    logic [7:0] current_byte;
    logic [1:0] pair_data; // current two-bit pair
    
    assign ip_ready = (state == LOAD || state == DROP) && (reset == 0);
    
    // ethernet CRC-32 (cyclic redundancy check) to detect transmission errors
    // RMII transmits 2 bits per clk. update CRC using two bits every clk
    // formula: c_new = (c>>1) XOR P if c[0] XOR b == 1
    //          c_new = (c>>1) if c[0] XOR b == 0
    // P = 0xEDB88320
    
    function automatic logic [31:0] crc_next(
        input logic [31:0] value, // previous crc
        input logic [1:0] bits_in // two incoming data bits
    );
    
    logic [31:0] c; // crc
    c = value;
    
    for (int i = 0; i < 2; i++) begin
        c = (c >> 1) ^ ((c[0] ^ bits_in[i]) ? 32'hEDB88320 : 0);
    end
    
    return c;
    
    endfunction
    
    always_comb begin
        current_byte = 8'b0;
        
        case (state)
            
            PREAMBLE: begin // synchronization bytes. defined by ethernet
                current_byte = (byte_index == 7) ? 8'hd5 : 8'h55; 
            end
            
            HEADER: begin
                current_byte = mac_header[111-8*byte_index -: 8];
            end
            
            
            // 0-19 IPv4 header, 20-27 UDP header, 28-36 LDPC results, 37-45 zero padding
            // zero padding to reach 46 bytes
            PAYLOAD: begin
                if (byte_index < ip_length) begin
                    current_byte = packet[byte_index];
                end
            end
        
            default: current_byte = 8'b0;
        endcase
        
        // rmii transmits 2 bits every clk:
        // pair_index 00 - selected bits [1:0]
        // pair_index 01 - selected bits [3:2]
        // pair_index 10 - selected bits [5:4]
        // pair_index 11 - selected bits [7:6]
        
        if (state == FCS) begin
            pair_data = ~crc[1:0];
        end else begin 
            pair_data = current_byte[2*pair_index +: 2];
        end
        
    end
    
    always_ff @(posedge clk) begin
        if (reset) begin
            state <= LOAD;
            byte_index <= 0;
            pair_index <= 0;
            ip_length <= 0; // ip_length stores the length of packet ONLY WHEN LAST BYTE ARRIVES
            crc <= 32'hFFFF_FFFF;
            eth_txd <= 0;
            eth_tx_en <= 0;
        end else begin
            
            eth_tx_en <= (state == PREAMBLE || state == HEADER || state == PAYLOAD || state == FCS);
            eth_txd <= pair_data;
            
            case (state) 
                
                // receive complete IPv4 packet
                LOAD: begin
                    if (ip_valid && ip_ready) begin
                        packet[byte_index] <= ip_data;
                        if (ip_last) begin
                            ip_length <= byte_index + 1;
                            byte_index <= 0;
                            crc <= 32'hFFFF_FFFF;
                            state <= PREAMBLE;
                        end else if (byte_index == 1499) begin
                            byte_index <= 0;
                            state <= DROP;
                        end else begin
                            byte_index <= byte_index + 1;
                        end
                    end
                end
                       
                // discard oversized IPv4 packet
                DROP: begin
                    if (ip_valid && ip_ready && ip_last) begin
                        state <= LOAD;
                    end
                end
                    
                // ethernet frame transmission
                default: begin
//                    if (ip_valid && ip_ready) begin
                        pair_index <= pair_index + 1;
                        
                        if (state == HEADER || state == PAYLOAD) begin
                            crc <= crc_next(crc, pair_data);
                        end else if (state == FCS) begin
                            crc <= crc >> 2;
                        end
                        
                        // finished transimmiting current byte
                        if (pair_index == 3) begin
                            byte_index <= byte_index + 1;
                        
                        
                            case (state)
                                
                                // send seven preamble bytes and one SFD
                                PREAMBLE: begin
                                    if (byte_index == 7) begin
                                        byte_index <= 0;
                                        state <= HEADER;
                                    end
                                end
                                
                                // send 14-byte ethernet header
                                HEADER: begin
                                    if (byte_index == 13) begin
                                        byte_index <= 0;
                                        state <= PAYLOAD;
                                    end
                                end
                                
                                PAYLOAD: begin // ETHERNET PAYLOAD MUST BE AT LEAST 46 bits
                                    if (byte_index >= 45 && byte_index + 1 >= ip_length) begin
                                        byte_index <= 0;
                                        state <= FCS;
                                    end
                                end
                                
                                // send 4 CRC bytes
                                FCS: begin 
                                    if (byte_index == 3) begin
                                        byte_index <= 0;
                                        state <= GAP;
                                    end
                                end
                                
                                // wait 12 byte times before next frame
                                GAP: begin 
                                    if (byte_index == 11) begin
                                        byte_index <= 0;
                                        state <= LOAD;
                                    end
                                end
                                
                                default: state <= LOAD;
                                
                            endcase
                        end
                    end
//                end
                                               
            endcase
            
            
            
        end
    end 
    
    
    
    
    
    
endmodule
