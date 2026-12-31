`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/23/2026 03:46:45 AM
// Design Name: 
// Module Name: UDP_rx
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


module UDP_rx #(
    parameter logic [15:0] fpga_port = 5000
    )(
    
    // udp
    input logic clk, reset,
    input logic [7:0] udp_data,
    input logic udp_valid, udp_last, 
    output logic udp_ready,
    
    // to buffer
    output logic [7:0] rx_data,
    output logic rx_valid, rx_last,
    input logic rx_ready
    );
    
    localparam int payload_bytes = 1025; // packet ID + 1024 pixels
    localparam logic [15:0] udp_length = payload_bytes + 8;
    
    logic [3:0] udp_index; // 0 to 7 is header, 8 is payload
    logic dropping; // if 1, ignore the rest of invalid datagram
    
    // accept header bytes, discarded packets or payload when buffer is ready
    assign udp_ready = (rx_ready == 1 || udp_index < 8 || dropping == 1) && (reset == 0);
    
    assign rx_data = udp_data;
    // only send payload after 8-byte UDP header
    assign rx_valid = (udp_valid == 1) && (udp_index == 8) && (dropping == 0) && (reset == 0); 
    assign rx_last = (rx_valid == 1) && (udp_last == 1);
    
    
    always_ff @(posedge clk) begin
        if (reset) begin
            udp_index <= 0;
            dropping <= 1'b0;
        end else if (udp_valid && udp_ready) begin
            
            if (udp_last) begin
                udp_index <= 0;
                dropping <= 1'b0;
            end else if (dropping == 0 && udp_index < 8) begin // check the udp_data. if bad, set dropping = 1
                udp_index <= udp_index + 1;
            
                case (udp_index) 
                    // ignore 0 and 1, dont care about source and destination port
                    
                    2: begin
                        if (udp_data != fpga_port[15:8]) begin
                            dropping <= 1;
                        end
                    end
                    3: begin
                        if (udp_data != fpga_port[7:0]) begin
                            dropping <= 1;
                        end
                    end
                    4: begin
                        if (udp_data != udp_length[15:8]) begin
                            dropping <= 1;
                        end
                    end
                    5: begin
                        if (udp_data != udp_length[7:0]) begin
                            dropping <= 1;
                        end
                    end
                    // ignore the rest. dont need to check
                    default: dropping <= 0;
                    
                endcase
            end 
            
        end
    end
    
    
endmodule
