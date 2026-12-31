`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/31/2026 06:21:12 AM
// Design Name: 
// Module Name: image_writer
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


module image_writer(
    
    input logic clk, resetn,   //   HEADER                                                        PIXELS
    input logic [7:0] rx_data, // {1'b0, image_select, packet_index} - first byte of each packet, {data} - other bytes
    input logic rx_valid, rx_last, // these are per packet
    output logic rx_ready,
    
    output logic write_en, image_select,
    output logic [15:0] write_addr,
    output logic [7:0] pixel_in,
    
    input logic busy,
    output logic start
    
    );
    
    logic [5:0] packet_index; // packet number within image
    logic [9:0] pixel_index; // pixel number within packet 0 - 1023
    logic [6:0] expected_packet; // for the check if packet is good. if incomplete packet or bad image, nothing ever starts
    // expected_packet twice the size of packet index - sending 2 images
    
    typedef enum logic [1:0] {HEADER, PIXELS, DROP} state_t;
    state_t state;
    
    assign rx_ready = (start == 0) && (busy == 0) && (resetn == 1);
    assign write_en = (state == PIXELS) && (rx_valid == 1) && (rx_ready == 1);
    assign write_addr = {packet_index, pixel_index};
    assign pixel_in = rx_data; 
    
    
    always_ff @(posedge clk) begin
        if (!resetn) begin
            state <= HEADER;
            packet_index <= 0;
            pixel_index <= 0;
            image_select <= 1'b0;
            expected_packet <= 0;
            start <= 1'b0;
        end else begin
            start <= 1'b0;
            if (rx_valid && rx_ready) begin
                case(state)
                
                    HEADER: begin
                        pixel_index <= 0;
                        if (!rx_last) begin //          down here is for restart on pc if packets lost
                            if (rx_data == {1'b0, expected_packet} || rx_data == 0) begin
                                image_select <= rx_data[6];
                                packet_index <= rx_data[5:0];
                                
                                if (rx_data == 0) begin
                                    expected_packet <= 0;
                                end
                                state <= PIXELS;
                            end else begin
                                state <= DROP;
                            end
                        end
                    end
                
                    PIXELS: begin
                        if (rx_last) begin
                            state <= HEADER;
                            pixel_index <= 0;
                            if (pixel_index == 1023) begin
                                if (expected_packet == 127) begin
                                    expected_packet <= 0;
                                    start <= 1'b1;
                                end else begin
                                    expected_packet <= expected_packet + 1;
                                end
                            end
                        end else if (pixel_index == 1023) begin
                            state <= DROP;
                        end else begin
                            pixel_index <= pixel_index + 1;
                        end
                    end
                
                    DROP: begin
                        if (rx_last) begin
                            state <= HEADER;
                        end
                    end
                 
                    default: begin
                        state <= HEADER;
                    end
                    
                endcase  
            end
        end
    end
    
    
endmodule
