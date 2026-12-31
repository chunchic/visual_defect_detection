`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/25/2026 03:50:01 AM
// Design Name: 
// Module Name: ethernet_rx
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
// LLR data                 200
// CRC                      4

module ethernet_rx #(
    parameter int N = 50,
    parameter logic [47:0] fpga_mac = 48'h02_00_00_00_00_01,
    parameter logic [47:0] pc_mac = 48'h02_00_00_00_00_02
    )(
    
    input logic clk, reset,
    input logic [1:0] eth_rxd, // incoming rmii data
    input logic eth_crs_dv, // data_valid
    input logic eth_rx_er, // PHY receive error
    
    output logic [7:0] ip_data,
    output logic ip_valid, ip_last,
    input logic ip_ready
    
    );
    
    localparam int ip_bytes = 20 + 8 + 4*N; // 20 for ipv4 header, 8 for udp header 
    localparam int width = $clog2(ip_bytes);
    localparam int frame_bytes = 14 + ((ip_bytes < 46) ? 46 : ip_bytes) + 4;
    localparam logic [111:0] mac_header = {fpga_mac, pc_mac, 16'h0800}; // destination, source, IPv4 EtherType
    
    typedef enum logic [1:0] {SEARCH, RECEIVE, SEND, DROP} state_t;
    state_t state;
    
    logic [7:0] packet [0:ip_bytes-1]; // ipv4 packet storage
    logic [10:0] byte_index;
    logic [1:0] pair_index; // two-bit pair within a byte
    logic [31:0] crc; // running ethernet CRC-32
    logic [7:0] current_byte;
    logic [1:0] pair_data; // delayed two-bit pair
    
    
    logic [5:0] shift; // first three 2-bit pairs
    assign current_byte = {pair_data, shift}; // assemble current byte
    
    assign ip_data = ip_valid ? packet[byte_index] : 8'b0;
    assign ip_valid = (state == SEND) && (reset == 0);
    assign ip_last = (ip_valid == 1) && (byte_index == ip_bytes - 1);
    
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
    
    logic [7:0] sfd; // start frame delimeter
    logic delayed_dv, delayed_err; // need to delay dv because finished transmission
    logic idle;
    assign idle = (delayed_dv == 0) && (eth_crs_dv == 0); // ONLY AFTER TWO CONSECUTIVE dv 1
    always_ff @(posedge clk) begin
        if (reset) begin
            state <= SEARCH;
            byte_index <= 0;
            pair_index <= 0;
            shift <= 0;
            crc <= 32'hFFFF_FFFF;
            delayed_dv <= 0;
            delayed_err <= 0;
            sfd <= 0;
        end else begin
            pair_data <= eth_rxd;
            delayed_dv <= eth_crs_dv;
            delayed_err <= eth_rx_er;
            
            case (state)
                
                // search for start frame delimeter. waiting for 8'hd5. same as preamble state
                SEARCH: begin           
                    // every clk, insert two new bits from the left and shift all to right
                    sfd <= delayed_dv ? {pair_data, sfd[7:2]} : 8'b0;
                    
                    if (delayed_dv && delayed_err) begin
                        state <= DROP;
                    end else if (delayed_dv && {pair_data, sfd[7:2]} == 8'hd5) begin
                        sfd <= 0;
                        byte_index <= 0;
                        pair_index <= 0;
                        crc <= 32'hFFFF_FFFF;
                        state <= RECEIVE;
                    end
                end
                
                // receive ethernet frame
                RECEIVE: begin
                    if (idle) begin // idle is for end of ethernet frame
                        byte_index <= 0;
                        // check length, alignment and CRC
                        if (pair_index == 0 && byte_index == frame_bytes && crc == 32'hdebb20e3) begin
                            state <= SEND;
                        end else begin
                            state <= SEARCH;
                        end
                    // if PHY error or invalid RMII data or oversized frame
                    end else if (delayed_err || (pair_index[0] && !delayed_dv) || byte_index >= frame_bytes) begin
                        state <= DROP;
                    end else begin
                        
                        // update crc with new 2 bits
                        crc <= crc_next(crc, pair_data);
                        // assemble incoming byte
                        shift <= {pair_data, shift[5:2]};
                        pair_index <= pair_index + 1;
                        
                        // if full byte received
                        if (pair_index == 3) begin
                            byte_index <= byte_index + 1;
                            
                            // check ethernet header
                            if (byte_index < 14) begin
                                if (current_byte != mac_header[111-8*byte_index -: 8]) begin
                                    state <= DROP;
                                end
                            // store IPv4 packet without padding or FCS
                            end else if (byte_index < 14 + ip_bytes) begin
                                packet[byte_index - 14] <= current_byte;
                            end
                        end 
                    end
                end
                
                // send this packet to ipv4_rx
                SEND: begin
                    if (ip_valid && ip_ready) begin
                        if (ip_last) begin
                            byte_index <= 0;
                            state <= idle ? SEARCH : DROP;
                        end else begin
                            byte_index <= byte_index + 1;
                        end
                    end 
                end
                
                default: begin
                    if (idle) begin
                        sfd <= 0;
                        state <= SEARCH;
                    end
                end
                
            endcase
        
        
        end
    end
    
    
    
    
endmodule
