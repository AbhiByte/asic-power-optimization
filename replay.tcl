source platforms/asap7/liberty_suppressions.tcl
set dir /lab/runs/results/asap7/gcd/baseline
foreach vt {L R} {
  foreach file [lsort [glob platforms/asap7/lib/NLDM/asap7sc7p5t_*_${vt}VT_FF_nldm_*.lib*]] {
    read_liberty $file
  }
}
read_db $dir/4_1_cts.odb
read_sdc $dir/3_place.sdc
set_propagated_clock [get_clocks core_clock]
source platforms/asap7/setRC.tcl
estimate_parasitics -placement
source /lab/optimize.tcl
if {[info exists ::env(EXAMPLE)] && $::env(EXAMPLE) eq "example"} {
  # One manual experiment, specific to the supplied baseline.
  replace_cell u10 AO21x1_ASAP7_75t_R
  estimate_parasitics -placement
  report_worst_slack -max
  report_worst_slack -min
  report_power -digits 6
}
