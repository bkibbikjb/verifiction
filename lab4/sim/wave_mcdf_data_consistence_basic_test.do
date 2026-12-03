onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate -expand -group tb /tb/clk
add wave -noupdate -expand -group tb /tb/rstn
add wave -noupdate -expand -group reg_if -radix binary /tb/reg_if/cmd
add wave -noupdate -expand -group reg_if /tb/reg_if/cmd_addr
add wave -noupdate -expand -group reg_if -radix hexadecimal /tb/reg_if/cmd_data_s2m
add wave -noupdate -expand -group reg_if -radix hexadecimal /tb/reg_if/cmd_data_m2s
add wave -noupdate -expand -group chnl0_if -radix hexadecimal /tb/chnl0_if/ch_data
add wave -noupdate -expand -group chnl0_if /tb/chnl0_if/ch_valid
add wave -noupdate -expand -group chnl0_if /tb/chnl0_if/ch_ready
add wave -noupdate -expand -group fmt_if /tb/fmt_if/fmt_grant
add wave -noupdate -expand -group fmt_if -radix unsigned /tb/fmt_if/fmt_chid
add wave -noupdate -expand -group fmt_if /tb/fmt_if/fmt_req
add wave -noupdate -expand -group fmt_if -radix unsigned /tb/fmt_if/fmt_length
add wave -noupdate -expand -group fmt_if /tb/fmt_if/fmt_data
add wave -noupdate -expand -group fmt_if /tb/fmt_if/fmt_start
add wave -noupdate -expand -group fmt_if /tb/fmt_if/fmt_end
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 1} {105000 ps} 0} {{Cursor 2} {227387 ps} 0}
quietly wave cursor active 2
configure wave -namecolwidth 232
configure wave -valuecolwidth 100
configure wave -justifyvalue left
configure wave -signalnamewidth 0
configure wave -snapdistance 10
configure wave -datasetprefix 0
configure wave -rowmargin 4
configure wave -childrowmargin 2
configure wave -gridoffset 0
configure wave -gridperiod 1
configure wave -griddelta 40
configure wave -timeline 0
configure wave -timelineunits ps
update
WaveRestoreZoom {0 ps} {606156 ps}
