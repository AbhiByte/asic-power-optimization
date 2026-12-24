report_worst_slack -max
report_worst_slack -min
report_power -digits 6
foreach cell [get_cells *] {
  set master [get_property $cell ref_name]
  if {![regexp {^(INV|AND|OR|XOR|XNOR|NAND|NOR|AO|OA).*_ASAP7_75t_L$} $master]} continue
  foreach pin [get_pins -of_objects $cell] {
    if {[get_property $pin direction] ne "output"} continue
    puts "CANDIDATE [get_full_name $cell] $master [get_full_name $pin] [get_property $pin slack_max]"
  }
}
replace_cell u22 INVx1_ASAP7_75t_R
estimate_parasitics -placement
report_worst_slack -max
report_worst_slack -min
report_power -digits 6
puts "Updated u22 slack: [get_property [get_pins u22/Y] slack_max] ps"
