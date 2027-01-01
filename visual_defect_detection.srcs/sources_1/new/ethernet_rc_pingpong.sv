`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01/01/2027 12:44:44 AM
// Design Name: 
// Module Name: ethernet_rc_pingpong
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

// due to PC to FPGA speed faster than packet processing inside FPGA, need double buffering

module ethernet_rx_pingpong #(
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
    
    localparam int ip_bytes = 20 + 8 + 1025; // 20 for ipv4 header, 8 for udp header + packet ID + pixels
    localparam int width = $clog2(ip_bytes);
    localparam int frame_bytes = 14 + ((ip_bytes < 46) ? 46 : ip_bytes) + 4;
    localparam logic [111:0] mac_header = {fpga_mac, pc_mac, 16'h0800}; // destination, source, IPv4 EtherType
    
    typedef enum logic [1:0] {SEARCH, RECEIVE, SEND, DROP} state_t;
    state_t state;
    
    logic [10:0] byte_index;
    logic [1:0] pair_index; // two-bit pair within a byte
    logic [31:0] crc; // running ethernet CRC-32
    logic [7:0] current_byte;
    logic [1:0] pair_data; // delayed two-bit pair
    logic [5:0] shift; // first three 2-bit pairs
    assign current_byte = {pair_data,shift};
    
    (* ram_style = "block" *)
    logic [7:0] packet [0:4095]; // 0:2047 bram1, 2048:4095: bram2. just change left byte
    
    logic wr_bank, rd_bank; // wr for incoming eth packets, rd for IPv4
    logic [1:0] full; // which bank has valid packets
    logic [width-1:0] rd_index; // next byte to read from BRAM
    logic commit_frame; // received and verified packet
    logic release_frame; // final byte accepted by IPv4
    logic fetch; // enable synch BRAM read
    
    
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
    logic idle; // two consecutive cycles without carrier indication
    // idle == 1 means end of ethernet frame. eth requires valid to be 0 two cycles to be the end
    // usually eth_crs_dv cycles between 0 -> 1 -> 0 -> 1
    
    assign idle = (delayed_dv == 0) && (eth_crs_dv == 0); // ONLY AFTER TWO CONSECUTIVE dv 1
    // accept packet only after checking alignment, length, crc
    assign commit_frame = (state == RECEIVE) && (pair_index == 0) && (byte_index == frame_bytes) && (idle == 1) && (crc == 32'hdebb20e3);
    // release buffer after ipv4 accepts final byte
    assign release_frame = (ip_valid == 1) && (ip_last == 1) && (ip_ready == 1);
    // read next byte
    // check if selected bank is ready or not
    assign fetch = full[rd_bank] && (ip_ready == 1 || ip_valid == 0) && (release_frame == 0);
    
    // commit -> fetch -> release
    
    always_ff @(posedge clk) begin
        if (reset) begin
            wr_bank <= 1'b0;
            rd_bank <= 1'b0;
            full <= 0;
        end else begin
            
            // finished receiving ethernet packet
            if (commit_frame) begin
                full[wr_bank] <= 1'b1;
                wr_bank <= ~wr_bank;
            end
            
            // finished forwarding to ipv4
            if (release_frame) begin
                full[rd_bank] <= 1'b0;
                rd_bank <= ~rd_bank;
            end
            
        end
    end
    
    
    // send packet to ipv4
    always_ff @(posedge clk) begin
        if (reset) begin
            rd_index <= 0;
            ip_valid <= 1'b0;
            ip_last <= 1'b0;
        end else begin
            if (release_frame) begin // final byte
                rd_index <= 0;
                ip_valid <= 1'b0;
                ip_last <= 1'b0;
            end else if (fetch) begin // reading bytes
                ip_valid <= 1'b1;
                ip_last <= (rd_index == ip_bytes - 1);
                rd_index <= rd_index + 1;
            end
        end
    end
    
    // each packet left bit is #bank and the rest for index
    always_ff @(posedge clk) begin
        if (fetch) begin
            ip_data <= packet[{rd_bank, rd_index}];
        end
    end
    
    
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
            
            case(state)
                
                // search for start frame delimeter. waiting for 8'hd5. same as preamble state
                SEARCH: begin 
                    // every clk, insert two new bits from the left and shift all to right
                    sfd <= delayed_dv ? {pair_data, sfd[7:2]} : 8'b0;
                    
                    if (delayed_dv && delayed_err) begin
                        state <= DROP;
                    end else if (delayed_dv && {pair_data, sfd[7:2]} == 8'hd5) begin // found sfd
                        
                        sfd <= 0;
                        byte_index <= 0;
                        pair_index <= 0;
                        crc <= 32'hFFFF_FFFF;
                        
                        // if no buffer available, discard frame
                        if (full[wr_bank] && !release_frame) begin
                            state <= DROP;
                        end else begin
                            state <= RECEIVE;
                        end
                        
                    end
                    
                end
                
                RECEIVE: begin
                    if (idle) begin // end of eth frame
                        byte_index <= 0;
                        state <= SEARCH;
                    end else if (delayed_err || (pair_index[0] && !delayed_dv) || byte_index >= frame_bytes) begin
                        // if PHY error or invalid data or oversized frame
                        state <= DROP;    
                    end else begin
                        crc <= crc_next(crc, pair_data);
                        shift <= {pair_data, shift[5:2]}; // assemble eth byte
                        pair_index <= pair_index + 1;
                        
                        if (pair_index == 3) begin // if 1 byte (4 pairs)
                            byte_index <= byte_index + 1;
                            
                            if (byte_index < 14) begin // verification of eth header (size 14)
                                if (current_byte != mac_header[111-8*byte_index -: 8]) begin
                                    state <= DROP;
                                end     
                                
                            end else if (byte_index < ip_bytes + 14) begin // store ipv4 packet in correct bank
                                packet[{wr_bank, (byte_index - 11'd14)}] <= current_byte;
                            end
                        end 
                        
                    end
                end
                
                DROP: begin
                    if (idle) begin
                        sfd <= 0;
                        state <= SEARCH;
                    end
                end
                
                default: begin
                    state <= SEARCH;
                end
                
            endcase
            
        end
    end
    
    
endmodule
