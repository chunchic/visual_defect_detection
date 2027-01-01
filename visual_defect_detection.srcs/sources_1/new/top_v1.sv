`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/28/2026 11:07:45 PM
// Design Name: 
// Module Name: top_v1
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


module top_v1#(
    parameter int threshold = 20,
    parameter int defect_threshold = 10,
    parameter int pixel_width = 8,
    parameter int image_width = 256,
    parameter int image_height = 256,
    parameter logic [47:0] fpga_mac = 48'h02_00_00_00_00_01,
    parameter logic [47:0] pc_mac = 48'hFC_9D_05_4C_C9_7D,
    parameter int fpga_ip = 32'hC0A8010A, // 192.168.1.10
    parameter int pc_ip = 32'hC0A80114,  // 192.168.1.20
    parameter logic [15:0] fpga_port = 5000,
    parameter logic [15:0] pc_port = 5001
    )(
    
    input logic clk, resetn,
    input logic [1:0] eth_rxd,
    input logic eth_crs_dv, eth_rx_er,
    
    output logic [10:0] LED, // to find errors
    
    output logic [1:0] eth_txd,
    output logic eth_tx_en,
    output logic eth_refclk, eth_rstn
    );
  
    logic [7:0] ip_rx_data;
    logic ip_rx_valid, ip_rx_last, ip_rx_ready;
    
    logic [7:0] udp_rx_data;
    logic udp_rx_valid, udp_rx_last, udp_rx_ready;
    
    logic [7:0] rx_data;
    logic rx_valid, rx_last, rx_ready;    
        
    logic start, busy, done;
    logic result_valid, tx_done;
    
    logic [9:0] tx_index;
    logic [7:0] tx_data;
    
    logic [7:0] udp_tx_data;
    logic udp_tx_valid, udp_tx_last, udp_tx_ready;
    
    logic [7:0] ip_tx_data;
    logic ip_tx_valid, ip_tx_last, ip_tx_ready;
    
/////////////////////////////////////////////////////////////////////////////////////    

    logic clk50, clk50_45; // normal and 45 phase shift for external PHY (check nexys a7 manual)
    logic locked; // clock stable

   clk_wiz_0 instance_name
   (
    // Clock out ports
    .clk_out1(clk50),     // output clk_out1
    .clk_out2(clk50_45),     // output clk_out2
    // Status and control signals
    .resetn(resetn), // input resetn
    .locked(locked),       // output locked
   // Clock in ports
    .clk_in1(clk)      // input clk_in1
);
    assign eth_refclk = clk50_45;

    // keep reset for minimum 100 us according to LAN8720A Ethernet PHY
    logic reset; // active-high for all modules
    logic reset_req; // reset requested, clock unstable
    logic [15:0] reset_counter; // PHY reset delay counter
    
    (*ASYNC_REG = "TRUE"*)
    logic [1:0] sync_reset; // two-stage reset synchronizer (double flop)

    // assert reset if reset button pressed or clocking wizard not stabilized    
    assign reset_req = (resetn == 0) || (locked == 0); 
    
    // double flop
    always_ff @(posedge clk50 or posedge reset_req) begin
        if (reset_req) begin
            sync_reset <= 2'b11;
        end else begin
            sync_reset <= sync_reset << 1;
        end
    end 
    
    // keep reset for 655 us
    always_ff @(posedge clk50 or posedge sync_reset[1]) begin
        if (sync_reset[1]) begin
            reset_counter <= 0;
        end else if (!reset_counter[15]) begin
            reset_counter <= reset_counter + 1;
        end
    end
    
    assign eth_rstn = reset_counter[15]; // active-low for Ethernet PHY
    assign reset = !eth_rstn; // active-high for modules
    
////////////////////////////////////////////////////////////////////////////////////
    
    logic write_en; // writing pixels into BRAM
    logic image_select; // 0 reference, 1 test
    logic [15:0] write_addr; // incoming pixel BRAM addr
    logic [7:0] pixel_in; // incoming grayscale pixel
    
    logic bram_start, bram_en; // start reading both images from bram 
    logic [15:0] bram_addr; // reading addr
    logic read_valid;
    
    logic [7:0] ref_pixel, test_pixel;
    
    logic pipeline_resetn; // reset for consecutive images
    logic mask_valid, mask_pixel;
    
    logic defect_detected;
    logic [31:0] defects;
    logic defect_done;
    
//    ethernet_rx #(
//        .fpga_mac(fpga_mac),
//        .pc_mac(pc_mac)
//    ) eth_rx (
//        .clk(clk50),
//        .reset(reset),
//        .eth_rxd(eth_rxd),
//        .eth_crs_dv(eth_crs_dv),
//        .eth_rx_er(eth_rx_er),
        
//        .ip_data(ip_rx_data),
//        .ip_valid(ip_rx_valid),
//        .ip_last(ip_rx_last),
//        .ip_ready(ip_rx_ready)
//    );
    
    ethernet_rx_pingpong #(
        .fpga_mac(fpga_mac),
        .pc_mac(pc_mac)
    ) eth_rx (
        .clk(clk50),
        .reset(reset),
        .eth_rxd(eth_rxd),
        .eth_crs_dv(eth_crs_dv),
        .eth_rx_er(eth_rx_er),
        
        .ip_data(ip_rx_data),
        .ip_valid(ip_rx_valid),
        .ip_last(ip_rx_last),
        .ip_ready(ip_rx_ready)
    );
    
    ipv4_rx #(
        .fpga_ip(fpga_ip),
        .pc_ip(pc_ip)
    ) ip_rx (
        .clk(clk50),
        .reset(reset),
        .ip_data(ip_rx_data),
        .ip_valid(ip_rx_valid),
        .ip_last(ip_rx_last),
        .ip_ready(ip_rx_ready),
        
        .udp_data(udp_rx_data),
        .udp_valid(udp_rx_valid),
        .udp_last(udp_rx_last),
        .udp_ready(udp_rx_ready)
    );
    
    UDP_rx #(
        .fpga_port(fpga_port)
//        .pc_port(pc_port)
    ) udp_rx_module (
        .clk(clk50),
        .reset(reset),
        .udp_data(udp_rx_data),
        .udp_valid(udp_rx_valid),
        .udp_last(udp_rx_last),
        .udp_ready(udp_rx_ready),
        
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .rx_last(rx_last),
        .rx_ready(rx_ready)
    );
    
    image_writer image_writer_module(
        .clk(clk50),
        .resetn(eth_rstn),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .rx_last(rx_last),
        .rx_ready(rx_ready),
        
        .write_en(write_en),
        .image_select(image_select),
        .write_addr(write_addr),
        .pixel_in(pixel_in),
        .busy(busy || result_valid),
        .start(start)
    );
    
    input_buffer input_buffer_module (
        .clk(clk50),
        .resetn(eth_rstn),
        .write_en(write_en),
        .image_select(image_select),
        .write_addr(write_addr),
        .pixel_in(pixel_in),
        
        .read_en(bram_en),
        .read_addr(bram_addr),
        .ref_pixel(ref_pixel),
        .test_pixel(test_pixel)
    );
    
    image_reader #(
        .image_width(image_width),
        .image_height(image_height)
    ) image_reader_module (
        .clk(clk50),
        .resetn(eth_rstn),
        .bram_start(bram_start),
        .bram_en(bram_en),
        .bram_addr(bram_addr),
        .valid_out(read_valid)
    );
    
    controller controller_module (
        .clk(clk50),
        .resetn(eth_rstn),
        
        .start(start),
        .defect_done(defect_done),
        .pipeline_resetn(pipeline_resetn),
        .bram_start(bram_start),
        .busy(busy),
        .done(done)
    );
    

    image_processing #(
        .threshold(threshold),
        .defect_threshold(defect_threshold),
        .pixel_width(pixel_width),
        .image_width(image_width),
        .image_height(image_height)
    ) image_processing_module (
        .clk(clk50),
        .resetn(pipeline_resetn),
        .valid_in(read_valid),
        .ref_pixel(ref_pixel),
        .test_pixel(test_pixel),
        .valid_out(mask_valid),
        .pixel_out(mask_pixel),
        .defect_detected(defect_detected),
        .defects(defects),
        .done(defect_done)
    );
    
    output_buffer output_buffer_module (
        .clk(clk50),
        .resetn(eth_rstn),
        .valid_in(mask_valid),
        .pixel_in(mask_pixel),
        
        .tx_index(tx_index),
        .tx_done(tx_done),
        .tx_data(tx_data),
        .result_valid(result_valid)
    );

    UDP_tx #(
        .fpga_port(fpga_port),
        .pc_port(pc_port)
    ) udp_tx_module (
        .clk(clk50),
        .reset(reset),
        .udp_data(udp_tx_data),
        .udp_valid(udp_tx_valid),
        .udp_last(udp_tx_last),
        .udp_ready(udp_tx_ready),
        
        .tx_data(tx_data),
        .result_valid(result_valid),
        .tx_done(tx_done),
        .tx_index(tx_index)
    );
    
    ipv4_tx #(
        .fpga_ip(fpga_ip),
        .pc_ip(pc_ip)
    ) ip_tx (
        .clk(clk50),
        .reset(reset),
        .ip_data(ip_tx_data),
        .ip_valid(ip_tx_valid),
        .ip_last(ip_tx_last),
        .ip_ready(ip_tx_ready),
        
        .udp_data(udp_tx_data),
        .udp_valid(udp_tx_valid),
        .udp_last(udp_tx_last),
        .udp_ready(udp_tx_ready)
    );
    
    // for debug
    logic [1:0] eth_txd_internal;
    logic eth_tx_en_internal;
    ethernet_tx #(
        .fpga_mac(fpga_mac),
        .pc_mac(pc_mac)
    ) eth_tx (
        .clk(clk50),
        .reset(reset),
        .eth_txd(eth_txd_internal),
        .eth_tx_en(eth_tx_en_internal),
        
        .ip_data(ip_tx_data),
        .ip_valid(ip_tx_valid),
        .ip_last(ip_tx_last),
        .ip_ready(ip_tx_ready)
    );
    
    // Register RMII TX outputs on the falling edge
// to improve setup time at the Ethernet PHY

always_ff @(negedge clk50) begin
    if (reset) begin
        eth_txd <= 2'b00;
        eth_tx_en <= 1'b0;
    end else begin
        eth_txd <= eth_txd_internal;
        eth_tx_en <= eth_tx_en_internal;
    end
end
    
    
    // DEBUG
    always_ff @(posedge clk50) begin
    if (reset) begin
        LED <= '0;
    end else begin

        // Ethernet activity detected by PHY
        if (eth_crs_dv)
            LED[0] <= 1'b1;

        // Ethernet receiver accepted a frame
        if (ip_rx_valid && ip_rx_ready)
            LED[1] <= 1'b1;

        // IPv4 receiver accepted the IP header
        if (udp_rx_valid && udp_rx_ready)
            LED[2] <= 1'b1;

        // UDP receiver accepted the UDP header
        if (rx_valid && rx_ready)
            LED[3] <= 1'b1;

        // At least one pixel written into input BRAM
        if (write_en)
            LED[4] <= 1'b1;

        // All 128 packets received successfully in order
        if (start)
            LED[5] <= 1'b1;

        // Controller started reading images from BRAM
        if (bram_start)
            LED[6] <= 1'b1;

        // First valid mask pixel generated
        if (mask_valid)
            LED[7] <= 1'b1;

        // Entire mask stored in output BRAM
        if (result_valid)
            LED[8] <= 1'b1;

        // Ethernet transmission started
        if (eth_tx_en)
            LED[9] <= 1'b1;

        // At least one UDP packet completed
        if (tx_done)
            LED[10] <= 1'b1;

    end
end
    
    
endmodule
