# Single-corner ASAP7 GCD experiment. Timing in ps, power in watts.
# Replay's rollback test deliberately raises the setup floor.
if {![info exists setup_floor]} { set setup_floor 20 }
set hold_floor 10
set candidate_floor 50

# OpenSTA returns internal, switching, leakage and total for the design first.
proc vt_metrics {} {
  set power [sta::design_power [sta::cmd_scene]]
  return [list [lindex $power 2] [lindex $power 3] \
      [sta::worst_slack -max] [sta::worst_slack -min]]
}

# Only consider single-output data gates from the pinned ASAP7 library.
# Change the threshold suffix alone, keeping the logic and drive strength.
proc vt_candidates {} {
  set candidates {}
  foreach cell [get_cells *] {
    set old [get_property $cell ref_name]
    if {![regexp {^(INV|AND|OR|XOR|XNOR|NAND|NOR|AO|OA)[0-9I]*x[0-9]+_ASAP7_75t_L$} $old]} continue
    set name [get_full_name $cell]
    set inst [[ord::get_db_block] findInst $name]
    if {[$inst isFixed] || [$inst isDoNotTouch]} continue

    set new [regsub {_L$} $old _R]
    set liberty [get_lib_cells -quiet */$new]
    if {[llength $liberty] != 1 || [get_property $liberty dont_use]} continue
    set master [[ord::get_db] findMaster $new]
    if {$master eq "NULL" || [$master getWidth] != [[$inst getMaster] getWidth]
        || [$master getHeight] != [[$inst getMaster] getHeight]} continue

    set outputs {}
    set clock 0
    foreach pin [get_pins -of_objects $cell] {
      if {[get_property $pin is_clock]} { set clock 1 }
      if {[get_property $pin direction] eq "output"} { lappend outputs $pin }
    }
    if {$clock || [llength $outputs] != 1} continue
    set pin [lindex $outputs 0]
    set slack [get_property $pin slack_max]
    if {![string is double -strict $slack] || abs($slack) >= 1e20} continue
    lappend candidates [list $slack $name $old $new [get_full_name $pin]]
  }
  return [lsort -real -decreasing -index 0 $candidates]
}

proc vt_swap {name master} {
  replace_cell $name $master
  estimate_parasitics -placement
  if {[get_property [get_cells $name] ref_name] ne $master} {
    error "Failed to set $name to $master"
  }
}

proc vt_optimize {candidate_floor setup_floor hold_floor} {
  set kept 0
  set reverted 0
  set skipped 0
  set baseline [vt_metrics]
  foreach candidate [vt_candidates] {
    lassign $candidate initial name old new pin
    # Earlier swaps may have changed a shared path.
    set local [get_property [get_pins $pin] slack_max]
    if {$local < $candidate_floor || abs($local) >= 1e20} {
      puts "VT SKIP $name slack=$local"
      incr skipped
      continue
    }
    set before [vt_metrics]
    lassign $before leak total setup hold
    vt_swap $name $new
    lassign [vt_metrics] next_leak next_total next_setup next_hold
    set next_local [get_property [get_pins $pin] slack_max]

    set reasons {}
    if {$next_leak >= $leak} { lappend reasons leakage }
    if {$next_total > $total} { lappend reasons total_power }
    if {$next_setup < $setup_floor} { lappend reasons setup }
    if {$next_hold < $hold_floor} { lappend reasons hold }
    if {[sta::max_slew_check_slack] < 0} { lappend reasons slew }
    if {[sta::max_capacitance_check_slack] < 0} { lappend reasons capacitance }

    if {[llength $reasons]} {
      vt_swap $name $old
      foreach a $before b [vt_metrics] {
        if {abs($a - $b) > 1e-6 * max(abs($a), 1e-9)} {
          error "Rollback failed for $name ($a vs $b)"
        }
      }
      incr reverted
      set decision "REVERT([join $reasons ,])"
    } else {
      incr kept
      set decision KEEP
    }
    puts [format {VT %s %s %s -> %s | local %.3f->%.3f setup %.3f->%.3f hold %.3f->%.3f ps | leakage %.5f->%.5f nW total %.6f->%.6f uW} \
        $decision $name $old $new $local $next_local $setup $next_setup $hold $next_hold \
        [expr {$leak*1e9}] [expr {$next_leak*1e9}] [expr {$total*1e6}] [expr {$next_total*1e6}]]
  }
  check_placement -verbose
  lassign $baseline start_leak start_total
  lassign [vt_metrics] end_leak end_total
  puts [format {VT SUMMARY kept=%d reverted=%d skipped=%d leakage_saved=%.3f%% total_saved=%.4f%%} \
      $kept $reverted $skipped [expr {100*(1-$end_leak/$start_leak)}] [expr {100*(1-$end_total/$start_total)}]]
}

puts "Before Vt optimization"
report_power -digits 6
vt_optimize $candidate_floor $setup_floor $hold_floor
report_worst_slack -max
report_worst_slack -min
report_power -digits 6
