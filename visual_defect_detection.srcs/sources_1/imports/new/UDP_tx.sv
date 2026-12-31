`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/23/2026 03:46:58 AM
// Design Name: 
// Module Name: UDP_tx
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


module UDP_tx #(
    parameter int N = 50,
    parameter logic [15:0] fpga_port = 5000,
    parameter logic [15:0] pc_port = 5001
    ) (
    
    input logic clk, reset,
    input logic result_valid, // start tx when results are valid
    output logic tx_done, 
    
    //output buffer
    input logic [7:0] tx_data,
    output logic [7:0] tx_index,
    
    // IPv4
    output logic [7:0] udp_data, // udp byte
    output logic udp_valid, // 
    output logic udp_last,
    input logic udp_ready
    
    );
    
    localparam int byte_size = (N+7)/8; // bytes for decoded bits
    localparam int payload_bytes = byte_size + 2; // + parity_ok + step
    typedef enum logic [1:0] {IDLE, HEADER, PAYLOAD, DONE} state_t;
    state_t state;
    logic [2:0] header_index; // udp header byte index from 0 to 7
    

    
    always_ff @(posedge clk) begin
        if (reset) begin
            state <= IDLE;
            header_index <= 0;
            tx_index <= 0;
        
        end else begin
            
            case (state) 
                IDLE: begin
                    header_index <= 0;
                    tx_index <= 0;
                    if (result_valid) begin
                        state <= HEADER;
                    end
                end
                
                HEADER: begin
                    if (udp_valid && udp_ready) begin
                        if (header_index == 7) begin
                            header_index <= 0;
                            state <= PAYLOAD;
                        end else begin
                            header_index <= header_index + 1;
                        end
                    end
                end
                
                PAYLOAD: begin
                    if (udp_valid && udp_ready) begin
                        if (udp_last) begin
                            tx_index <= 0;
                            state <= DONE;
                        end else begin
                            tx_index <= tx_index + 1;
                        end
                    end
                end
                
                DONE: begin
                    state <= IDLE;
                end
                
                default: begin
                    state <= IDLE;
                end
                
            endcase
        
        end
    end
    
    localparam logic [15:0] udp_length = payload_bytes + 8; // header + payload
    always_comb begin
        udp_data = 8'b0;
        udp_valid = 1'b0;
        udp_last = 1'b0;
        tx_done = 1'b0;
        
        case (state) 
            
            HEADER: begin
                udp_valid = 1'b1;
                
                case (header_index) 
                   
                   0: udp_data = fpga_port[15:8];
                   1: udp_data = fpga_port[7:0];
                   2: udp_data = pc_port[15:8];
                   3: udp_data = pc_port[7:0];
                   4: udp_data = udp_length[15:8];
                   5: udp_data = udp_length[7:0];
                   6: udp_data = 8'h00; // checksum high byte
                   7: udp_data = 8'h00; // checksum low byte
                    
                endcase
                
            end
            
            PAYLOAD: begin
                udp_valid = 1'b1;
                udp_data = tx_data;
                
                if (tx_index == payload_bytes-1) begin
                    udp_last = 1'b1;
                end
            end
            
            DONE: begin
                tx_done = 1'b1;
            end
            
            default: begin
                udp_valid = 1'b0;
            end
            
        endcase
    end
    
endmodule
