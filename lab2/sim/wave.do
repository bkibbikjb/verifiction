# ============================================================
# 波形分组：按"激励 -> FIFO -> 仲裁 -> 输出"的数据流顺序排列
# ============================================================
onerror {resume}
quietly WaveActivateNextPane {} 0

# ---- 时钟复位 ----
add wave -noupdate -divider {clk / rst}
add wave -noupdate /tb4_ref/clk
add wave -noupdate /tb4_ref/rstn

# ---- 通道 0 输入：TB 驱动 valid/data，DUT 返回 ready/margin ----
add wave -noupdate -divider {ch0 input}
add wave -noupdate -radix hexadecimal /tb4_ref/chnl0_if/ch_data
add wave -noupdate /tb4_ref/chnl0_if/ch_valid
add wave -noupdate /tb4_ref/chnl0_if/ch_ready
add wave -noupdate -radix unsigned /tb4_ref/chnl0_if/ch_margin

# ---- FIFO 0 内部：指针、空满、与仲裁器的握手 ----
add wave -noupdate -divider {fifo0 inside}
add wave -noupdate -radix unsigned /tb4_ref/dut/inst_slva_fifo_0/wr_pointer_r
add wave -noupdate -radix unsigned /tb4_ref/dut/inst_slva_fifo_0/rd_pointer_r
add wave -noupdate /tb4_ref/dut/inst_slva_fifo_0/full_s
add wave -noupdate /tb4_ref/dut/inst_slva_fifo_0/empty_s
add wave -noupdate /tb4_ref/dut/inst_slva_fifo_0/slvx_req_o
add wave -noupdate /tb4_ref/dut/inst_slva_fifo_0/a2sx_ack_i

# ---- 仲裁器：当前状态 + 三路请求 ----
add wave -noupdate -divider {arbiter}
add wave -noupdate -radix binary /tb4_ref/dut/inst_arbiter/c_state
add wave -noupdate /tb4_ref/dut/inst_arbiter/slv0_req_i
add wave -noupdate /tb4_ref/dut/inst_arbiter/slv1_req_i
add wave -noupdate /tb4_ref/dut/inst_arbiter/slv2_req_i

# ---- DUT 输出 ----
add wave -noupdate -divider {mcdt output}
add wave -noupdate /tb4_ref/mcdt_val
add wave -noupdate -radix unsigned /tb4_ref/mcdt_id
add wave -noupdate -radix hexadecimal /tb4_ref/mcdt_data

TreeUpdate [SetDefaultTree]
configure wave -namecolwidth 260
configure wave -valuecolwidth 90
configure wave -timelineunits ns
update
