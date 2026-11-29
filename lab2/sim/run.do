# ============================================================
# lab2 tb4 仿真脚本
# 用法：在 QuestaSim 里先 cd 到本目录，再输入  do run.do
# ============================================================

# ---- 第 1 步：建库（work 库用来存放编译结果）----
if {[file exists work]} { vdel -lib work -all }
vlib work
vmap work work

# ---- 第 2 步：编译（先编 DUT，再编 TB）----
vlog -sv ../../mcdt_rtl/slave_fifo.sv ../../mcdt_rtl/arbiter.sv ../../mcdt_rtl/mcdt.sv
vlog -sv ../tb4_ref.sv

# ---- 第 3 步：加载仿真 ----
#   -voptargs=+acc : 保留所有信号，否则优化后波形里看不到内部信号
#   -onfinish stop : 遇到 $finish 时停住，不弹窗退出
vsim -voptargs=+acc -onfinish stop work.tb4_ref

# ---- 第 4 步：加波形并运行 ----
#   log -r /* : 记录所有信号的历史，之后再往 Wave 里拖信号也能看到完整波形
log -r /*
do wave.do
run -all
wave zoom full
