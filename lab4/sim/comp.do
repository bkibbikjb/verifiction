# ==========================================================
# One-click compile script for MCDF Lab4 (RTL + Testbench)
# Usage in QuestaSim Transcript:
#   do comp.do
# ==========================================================

if {![file exists work]} {
  vlib work
}

# 1. Compile MCDF RTL
vlog +incdir+../../mcdf_rtl \
  ../../mcdf_rtl/reg.v \
  ../../mcdf_rtl/slave_fifo.v \
  ../../mcdf_rtl/arbiter.v \
  ../../mcdf_rtl/formater.v \
  ../../mcdf_rtl/mcdf.v

# 2. Compile Lab4 Testbench
vlog -sv +incdir+../../mcdf_rtl \
  ../rpt_pkg.sv \
  ../chnl_pkg.sv \
  ../reg_pkg.sv \
  ../arb_pkg.sv \
  ../fmt_pkg.sv \
  ../mcdf_pkg.sv \
  ../tb.sv

echo "=== comp.do: RTL & TB compile finished! ==="
