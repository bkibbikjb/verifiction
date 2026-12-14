# ==========================================================
# One-click GUI simulation script for MCDF Lab4
# Usage in QuestaSim Transcript:
#   do sim.do                          (default: t1)
#   do sim.do t5                       (shorthand t1..t7)
#   do sim.do mcdf_arbiter_priority_test
# ==========================================================

set testname "mcdf_data_consistence_basic_test"
if {$argc >= 1} {
  switch -exact -- $1 {
    t1 { set testname "mcdf_data_consistence_basic_test" }
    t2 { set testname "mcdf_reg_write_read_test" }
    t3 { set testname "mcdf_reg_illegal_access_test" }
    t4 { set testname "mcdf_channel_disable_test" }
    t5 { set testname "mcdf_arbiter_priority_test" }
    t6 { set testname "mcdf_formatter_length_test" }
    t7 { set testname "mcdf_formatter_grant_test" }
    default { set testname $1 }
  }
}

echo "=== sim.do: Running test: $testname ==="

catch {quit -sim}
vsim -novopt -onfinish stop -sv_seed 0 +TESTNAME=$testname work.tb
log -r /*
if {[file exists wave.do]} {
  do wave.do
}
run -all
catch {wave zoom full}
