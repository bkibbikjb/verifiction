//------------------------------------------------------------------------------------------------------------------------//
//change log 2017-08-20 Arbiter complete package length select and keep Not in Formater
// Need to update to configurable round robin arbiter ----- @@ZS
//------------------------------------------------------------------------------------------------------------------------//
module arbiter(
  input clk_i,
  input rstn_i,
  //connect with registers
  input [1:0] slv0_prio_i,
  input [1:0] slv1_prio_i,
  input [1:0] slv2_prio_i,
  input [2:0] slv0_pkglen_i,
  input [2:0] slv1_pkglen_i,
  input [2:0] slv2_pkglen_i,
  //connect with slave port
  input [31:0] slv0_data_i,
  input [31:0] slv1_data_i,
  input [31:0] slv2_data_i,
  input slv0_req_i,
  input slv1_req_i,
  input slv2_req_i,
  input slv0_val_i,
  input slv1_val_i,
  input slv2_val_i,
  output a2s0_ack_o,
  output a2s1_ack_o,
  output a2s2_ack_o,
  //connect with formater
  input f2a_id_req_i, // request next channel id, if 1: restart arbiter, else 0: keep current id; 
  input f2a_ack_i,
  output a2f_val_o,
  output [1:0] a2f_id_o,
  output [31:0] a2f_data_o,
  output [2:0] a2f_pkglen_sel_o // select
);

  //////////////////////////////////////////////////////////////////////////////////////////////////
  reg a2f_val_r;
  reg [1:0] a2f_id_r;
  reg [31:0] a2f_data_r;
  reg [1:0] id_sel_r;
  reg [1:0] last_id_r;
  reg [1:0] next_id;
  reg [2:0] next_pkglen;
  reg [2:0] a2f_pkglen_sel_r;

  wire [2:0] eff_prio0 = slv0_req_i ? {1'b0, slv0_prio_i}: 3'd4;
  wire [2:0] eff_prio1 = slv1_req_i ? {1'b0, slv1_prio_i}: 3'd4;
  wire [2:0] eff_prio2 = slv2_req_i ? {1'b0, slv2_prio_i}: 3'd4;

  // To choose the min_prio, compare one by one.
  wire [2:0] min_01 = (eff_prio0 <= eff_prio1) ? eff_prio0 : eff_prio1;
  wire [2:0] min_prio = (min_01 <= eff_prio2) ? min_01 : eff_prio2;
  // To choose every channel candidata.
  wire cand0 = slv0_req_i &&  (eff_prio0 == min_prio);
  wire cand1 = slv1_req_i &&  (eff_prio1 == min_prio);
  wire cand2 = slv2_req_i &&  (eff_prio2 == min_prio);

  always @ (*) begin
    next_id = 2'b11;
    next_pkglen = 3'b111;
    case(last_id_r)
        2'b00: begin
            if(cand1) begin
                next_id = 2'b01;
                next_pkglen = slv1_pkglen_i;
            end
            else if(cand2)begin
                next_id = 2'b10;
                next_pkglen = slv2_pkglen_i;
            end
            else if(cand0) begin
                next_id = 2'b00;
                next_pkglen = slv0_pkglen_i;
            end
        end
        2'b01: begin
            if(cand2) begin
                next_id = 2'b10;
                next_pkglen = slv2_pkglen_i;
            end
            else if(cand0) begin
                next_id = 2'b00;
                next_pkglen = slv0_pkglen_i;
            end
            else if(cand1) begin
                next_id = 2'b01;
                next_pkglen = slv1_pkglen_i;
            end
        end
        default:begin
            if(cand0)begin
                next_id = 2'b00;
                next_pkglen = slv0_pkglen_i;
            end
            else if(cand1)begin
                next_id = 2'b01;
                next_pkglen = slv1_pkglen_i;
            end
            else if(cand2)begin
                next_id = 2'b10;
                next_pkglen = slv2_pkglen_i;
            end
        end
    endcase
  end

  always @ (posedge clk_i or negedge rstn_i)
    begin: channel_select_polling
        if(!rstn_i)begin
            id_sel_r <= 2'b11;
            a2f_pkglen_sel_r <= 3'b111;
            last_id_r <= 2'b10;
        end
        else if(f2a_id_req_i)begin
            id_sel_r <= next_id;
            a2f_pkglen_sel_r <= next_pkglen;
            if(next_id != 2'b11)
                last_id_r <= next_id;
        end
    end

  //////////////////////////////////////////////////////////////////////////////////////////////////
  always @(id_sel_r or slv0_data_i or slv1_data_i or slv2_data_i or slv0_val_i or slv1_val_i or slv2_val_i)
  begin
    case (id_sel_r)
      2'b00: begin
        a2f_id_r = 2'b00;
        a2f_data_r = slv0_data_i;
        a2f_val_r = slv0_val_i;
      end
      2'b01: begin
        a2f_id_r = 2'b01;
        a2f_data_r = slv1_data_i;
        a2f_val_r = slv1_val_i;
      end
      2'b10: begin
        a2f_id_r = 2'b10;
        a2f_data_r = slv2_data_i;
        a2f_val_r = slv2_val_i;
      end
      default: begin
        a2f_id_r = 2'b11;
        a2f_data_r = 32'hffff_ffff;
        a2f_val_r = 1'b0;
      end
    endcase
  end

  assign a2s0_ack_o = (id_sel_r == 2'b00) ? f2a_ack_i : 1'b0;
  assign a2s1_ack_o = (id_sel_r == 2'b01) ? f2a_ack_i : 1'b0;
  assign a2s2_ack_o = (id_sel_r == 2'b10) ? f2a_ack_i : 1'b0;

  //////////////////////////////////////////////////////////////////////////////////////////////////
  assign a2f_val_o = a2f_val_r;
  assign a2f_id_o = a2f_id_r;
  assign a2f_data_o = a2f_data_r;
  assign a2f_pkglen_sel_o = a2f_pkglen_sel_r;

endmodule
