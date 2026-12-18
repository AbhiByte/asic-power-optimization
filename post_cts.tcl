puts "LAB post-CTS $::env(FLOW_VARIANT)"
report_units
report_checks -path_delay max -group_path_count 1
report_checks -path_delay min -group_path_count 1
report_power
if {$::env(FLOW_VARIANT) ne "baseline"} {
  source /lab/optimize.tcl
}
