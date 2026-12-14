# ==========================================================
# One-click batch compile & regression script for MCDF Lab4
# Usage in PowerShell / VS Code terminal:
#   .\regress.ps1                 # Compile & run all 7 tests
#   .\regress.ps1 t5              # Compile & run only t5
#   .\regress.ps1 -NoCompile      # Skip compile, run all 7 tests
# ==========================================================
param(
  [string]$Test = "all",
  [switch]$NoCompile
)

$ErrorActionPreference = "Stop"

# Ensure QuestaSim tools are on PATH
$questaBin = "E:\software\questasim\win64"
if ((Test-Path $questaBin) -and ($env:PATH -notlike "*$questaBin*")) {
  $env:PATH = "$questaBin;$env:PATH"
}

Push-Location $PSScriptRoot
try {
  $testMap = [ordered]@{
    "t1" = "mcdf_data_consistence_basic_test"
    "t2" = "mcdf_reg_write_read_test"
    "t3" = "mcdf_reg_illegal_access_test"
    "t4" = "mcdf_channel_disable_test"
    "t5" = "mcdf_arbiter_priority_test"
    "t6" = "mcdf_formatter_length_test"
    "t7" = "mcdf_formatter_grant_test"
  }

  # 1. Compile
  if (-not $NoCompile) {
    if (-not (Test-Path "work")) {
      vlib work | Out-Null
    }
    Write-Host "=== Compiling MCDF RTL ===" -ForegroundColor Cyan
    vlog +incdir+../../mcdf_rtl `
      ../../mcdf_rtl/reg.v `
      ../../mcdf_rtl/slave_fifo.v `
      ../../mcdf_rtl/arbiter.v `
      ../../mcdf_rtl/formater.v `
      ../../mcdf_rtl/mcdf.v
    if ($LASTEXITCODE -ne 0) { throw "RTL compile failed!" }

    Write-Host "=== Compiling Lab4 TB ===" -ForegroundColor Cyan
    vlog -sv +incdir+../../mcdf_rtl `
      ../rpt_pkg.sv `
      ../chnl_pkg.sv `
      ../reg_pkg.sv `
      ../arb_pkg.sv `
      ../fmt_pkg.sv `
      ../mcdf_pkg.sv `
      ../tb.sv
    if ($LASTEXITCODE -ne 0) { throw "TB compile failed!" }
  }

  # 2. Select tests to run
  if ($Test -eq "all") {
    $runList = $testMap.GetEnumerator() | ForEach-Object { @{ Key = $_.Key; Name = $_.Value } }
  }
  elseif ($testMap.Contains($Test)) {
    $runList = @(@{ Key = $Test; Name = $testMap[$Test] })
  }
  else {
    $runList = @(@{ Key = "--"; Name = $Test })
  }

  # 3. Run batch simulation
  Write-Host "`n=== Running Regression ===" -ForegroundColor Cyan
  $allPassed = $true
  foreach ($item in $runList) {
    $k = $item.Key
    $t = $item.Name
    $simLog = "${t}_sim.log"
    $chkLog = "${t}_check.log"

    vsim -batch -novopt -solvefaildebug -sv_seed 0 "+TESTNAME=$t" -l $simLog work.tb -do "run -all; quit -f" | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $chkLog)) {
      Write-Host ("[{0}] {1,-34} | FAIL (sim/log error)" -f $k, $t) -ForegroundColor Red
      $allPassed = $false
      continue
    }

    $cmpLine = (Select-String -Path $chkLog -Pattern "total comparison count:\s*(\d+)" | Select-Object -Last 1)
    $chkErrLine = (Select-String -Path $chkLog -Pattern "total error count:\s*(\d+)" | Select-Object -Last 1)
    $rptErrLine = (Select-String -Path $chkLog -Pattern "^error count:\s*(\d+)" | Select-Object -Last 1)
    $fatErrLine = (Select-String -Path $chkLog -Pattern "^fatal count:\s*(\d+)" | Select-Object -Last 1)

    $cmp = if ($cmpLine) { [int]$cmpLine.Matches[0].Groups[1].Value } else { -1 }
    $chkErr = if ($chkErrLine) { [int]$chkErrLine.Matches[0].Groups[1].Value } else { -1 }
    $rptErr = if ($rptErrLine) { [int]$rptErrLine.Matches[0].Groups[1].Value } else { -1 }
    $fatErr = if ($fatErrLine) { [int]$fatErrLine.Matches[0].Groups[1].Value } else { -1 }

    $passed = ($chkErr -eq 0) -and ($rptErr -eq 0) -and ($fatErr -eq 0)
    if ($passed) {
      Write-Host ("[{0}] {1,-34} | cmp={2,3} | err={3} | PASS" -f $k, $t, $cmp, $rptErr) -ForegroundColor Green
    }
    else {
      Write-Host ("[{0}] {1,-34} | cmp={2,3} | chk_err={3} rpt_err={4} | FAIL" -f $k, $t, $cmp, $chkErr, $rptErr) -ForegroundColor Red
      $allPassed = $false
    }
  }

  if ($allPassed) {
    Write-Host "`nALL TESTS PASSED!" -ForegroundColor Green
  }
  else {
    Write-Host "`nSOME TESTS FAILED! Check *_check.log for details." -ForegroundColor Red
    exit 1
  }
}
finally {
  Pop-Location
}
