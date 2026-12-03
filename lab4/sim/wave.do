onerror {resume}
quietly WaveActivateNextPane {} 0

add wave -noupdate -expand -group tb /tb/clk
add wave -noupdate -expand -group tb /tb/rstn

add wave -noupdate -expand -group reg_if -radix binary /tb/reg_if/cmd
add wave -noupdate -expand -group reg_if -radix hexadecimal /tb/reg_if/cmd_addr
add wave -noupdate -expand -group reg_if -radix hexadecimal /tb/reg_if/cmd_data_m2s
add wave -noupdate -expand -group reg_if -radix hexadecimal /tb/reg_if/cmd_data_s2m

add wave -noupdate -expand -group chnl0_if -radix hexadecimal /tb/chnl0_if/ch_data
add wave -noupdate -expand -group chnl0_if /tb/chnl0_if/ch_valid
add wave -noupdate -expand -group chnl0_if /tb/chnl0_if/ch_ready

add wave -noupdate -group chnl1_if -radix hexadecimal /tb/chnl1_if/ch_data
add wave -noupdate -group chnl1_if /tb/chnl1_if/ch_valid
add wave -noupdate -group chnl1_if /tb/chnl1_if/ch_ready

add wave -noupdate -group chnl2_if -radix hexadecimal /tb/chnl2_if/ch_data
add wave -noupdate -group chnl2_if /tb/chnl2_if/ch_valid
add wave -noupdate -group chnl2_if /tb/chnl2_if/ch_ready

add wave -noupdate -expand -group fmt_if /tb/fmt_if/fmt_req
add wave -noupdate -expand -group fmt_if /tb/fmt_if/fmt_grant
add wave -noupdate -expand -group fmt_if /tb/fmt_if/fmt_start
add wave -noupdate -expand -group fmt_if /tb/fmt_if/fmt_end
add wave -noupdate -expand -group fmt_if -radix unsigned /tb/fmt_if/fmt_chid
add wave -noupdate -expand -group fmt_if -radix unsigned /tb/fmt_if/fmt_length
add wave -noupdate -expand -group fmt_if -radix hexadecimal /tb/fmt_if/fmt_data

TreeUpdate [SetDefaultTree]
configure wave -namecolwidth 230
configure wave -valuecolwidth 90
configure wave -timelineunits ns
update
