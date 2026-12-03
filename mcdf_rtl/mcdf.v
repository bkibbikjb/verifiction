//------------------------------------------------------------------------------------------------------------------------//
// MCDF top-level RTL module
// Connects ctrl_regs, 3x slave_fifo, arbiter, and formater
//------------------------------------------------------------------------------------------------------------------------//
`include "param_def.v"

module mcdf(
  input clk_i,
  input rstn_i,

  input [1:0]  cmd_i,
  input [`ADDR_WIDTH-1:0] cmd_addr_i,
  input [`CMD_DATA_WIDTH-1:0] cmd_data_i,
  output [`CMD_DATA_WIDTH-1:0] cmd_data_o,

  input [31:0] ch0_data_i,
  input  ch0_vld_i,
  output ch0_ready_o,

  input [31:0] ch1_data_i,
  input  ch1_vld_i,
  output ch1_ready_o,

  input [31:0] ch2_data_i,
  input  ch2_vld_i,
  output ch2_ready_o,

  input  fmt_grant_i,
  output [1:0]  fmt_chid_o,
  output fmt_req_o,
  output [5:0]  fmt_length_o,
  output [31:0] fmt_data_o,
  output fmt_start_o,
  output fmt_end_o
);

  //-------------- register to slave_fifo / arbiter --------------//
  wire [`PAC_LEN_WIDTH-1:0] slv0_pkglen_s; // signal
  wire [`PAC_LEN_WIDTH-1:0] slv1_pkglen_s;
  wire [`PAC_LEN_WIDTH-1:0] slv2_pkglen_s;

  wire [`PRIO_WIDTH-1:0] slv0_prio_s;
  wire [`PRIO_WIDTH-1:0] slv1_prio_s;
  wire [`PRIO_WIDTH-1:0] slv2_prio_s;

  wire [5:0] slv0_margin_s;
  wire [5:0] slv1_margin_s;
  wire [5:0] slv2_margin_s;

  wire slv0_en_s;
  wire slv1_en_s;
  wire slv2_en_s;

  //-------------- slave_fifo to arbiter --------------//
  wire [31:0] slv0_data_s;
  wire [31:0] slv1_data_s;
  wire [31:0] slv2_data_s;

  wire slv0_req_s;
  wire slv1_req_s;
  wire slv2_req_s;

  wire slv0_val_s;
  wire slv1_val_s;
  wire slv2_val_s;

  wire a2s0_ack_s;
  wire a2s1_ack_s;
  wire a2s2_ack_s;

  //-------------- arbiter to formater --------------//
  wire f2a_ack_s;
  wire f2a_id_req_s;
  wire a2f_val_s;
  wire [1:0] a2f_id_s;
  wire [31:0] a2f_data_s;
  wire [2:0] a2f_pkglen_sel_s;

  ctrl_regs ctrl_regs_inst(
    .clk_i         (clk_i),
    .rstn_i        (rstn_i),
    .cmd_i         (cmd_i),
    .cmd_addr_i    (cmd_addr_i),
    .cmd_data_i    (cmd_data_i),
    .cmd_data_o    (cmd_data_o),
    .slv0_pkglen_o (slv0_pkglen_s),
    .slv1_pkglen_o (slv1_pkglen_s),
    .slv2_pkglen_o (slv2_pkglen_s),
    .slv0_prio_o   (slv0_prio_s),
    .slv1_prio_o   (slv1_prio_s),
    .slv2_prio_o   (slv2_prio_s),
    .slv0_margin_i ({2'b0, slv0_margin_s}),
    .slv1_margin_i ({2'b0, slv1_margin_s}),
    .slv2_margin_i ({2'b0, slv2_margin_s}),
    .slv0_en_o     (slv0_en_s),
    .slv1_en_o     (slv1_en_s),
    .slv2_en_o     (slv2_en_s)
  );

  slave_fifo slv0_inst(
    .clk_i       (clk_i),
    .rstn_i      (rstn_i),
    .chx_data_i  (ch0_data_i),
    .a2sx_ack_i  (a2s0_ack_s),
    .slvx_en_i   (slv0_en_s),
    .chx_valid_i (ch0_vld_i),
    .slvx_data_o (slv0_data_s),
    .margin_o    (slv0_margin_s),
    .chx_ready_o (ch0_ready_o),
    .slvx_val_o  (slv0_val_s),
    .slvx_req_o  (slv0_req_s)
  );

  slave_fifo slv1_inst(
    .clk_i       (clk_i),
    .rstn_i      (rstn_i),
    .chx_data_i  (ch1_data_i),
    .a2sx_ack_i  (a2s1_ack_s),
    .slvx_en_i   (slv1_en_s),
    .chx_valid_i (ch1_vld_i),
    .slvx_data_o (slv1_data_s),
    .margin_o    (slv1_margin_s),
    .chx_ready_o (ch1_ready_o),
    .slvx_val_o  (slv1_val_s),
    .slvx_req_o  (slv1_req_s)
  );

  slave_fifo slv2_inst(
    .clk_i       (clk_i),
    .rstn_i      (rstn_i),
    .chx_data_i  (ch2_data_i),
    .a2sx_ack_i  (a2s2_ack_s),
    .slvx_en_i   (slv2_en_s),
    .chx_valid_i (ch2_vld_i),
    .slvx_data_o (slv2_data_s),
    .margin_o    (slv2_margin_s),
    .chx_ready_o (ch2_ready_o),
    .slvx_val_o  (slv2_val_s),
    .slvx_req_o  (slv2_req_s)
  );

  arbiter arbiter_inst(
    .clk_i            (clk_i),
    .rstn_i           (rstn_i),
    .slv0_prio_i      (slv0_prio_s),
    .slv1_prio_i      (slv1_prio_s),
    .slv2_prio_i      (slv2_prio_s),
    .slv0_pkglen_i    (slv0_pkglen_s),
    .slv1_pkglen_i    (slv1_pkglen_s),
    .slv2_pkglen_i    (slv2_pkglen_s),
    .slv0_data_i      (slv0_data_s),
    .slv1_data_i      (slv1_data_s),
    .slv2_data_i      (slv2_data_s),
    .slv0_req_i       (slv0_req_s),
    .slv1_req_i       (slv1_req_s),
    .slv2_req_i       (slv2_req_s),
    .slv0_val_i       (slv0_val_s),
    .slv1_val_i       (slv1_val_s),
    .slv2_val_i       (slv2_val_s),
    .a2s0_ack_o       (a2s0_ack_s),
    .a2s1_ack_o       (a2s1_ack_s),
    .a2s2_ack_o       (a2s2_ack_s),
    .f2a_id_req_i     (f2a_id_req_s),
    .f2a_ack_i        (f2a_ack_s),
    .a2f_val_o        (a2f_val_s),
    .a2f_id_o         (a2f_id_s),
    .a2f_data_o       (a2f_data_s),
    .a2f_pkglen_sel_o (a2f_pkglen_sel_s)
  );

  formater formater_inst(
    .clk_i        (clk_i),
    .rstn_i       (rstn_i),
    .f2a_ack_o    (f2a_ack_s),
    .fmt_id_req_o (f2a_id_req_s),
    .a2f_val_i    (a2f_val_s),
    .a2f_id_i     (a2f_id_s),
    .a2f_data_i   (a2f_data_s),
    .pkglen_sel_i (a2f_pkglen_sel_s),
    .fmt_grant_i  (fmt_grant_i),
    .fmt_chid_o   (fmt_chid_o),
    .fmt_length_o (fmt_length_o),
    .fmt_req_o    (fmt_req_o),
    .fmt_data_o   (fmt_data_o),
    .fmt_start_o  (fmt_start_o),
    .fmt_end_o    (fmt_end_o)
  );

endmodule
