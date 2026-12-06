# Usage (Vivado Tcl console or batch):  vivado -mode batch -source scripts/create_project.tcl
set root [file normalize [file join [file dirname [info script]] ..]]
create_project sky_climb $root/vivado -part xc7a100tcsg324-1 -force
add_files [glob $root/src/*.v]
add_files [glob $root/mem/*.mem]   ;# sprite ROM contents (read by $readmemh)
set_property file_type {Memory Initialization Files} [get_files *.mem]
add_files -fileset constrs_1 $root/constraints/nexys_a7_100t.xdc
set_property top top [current_fileset]
launch_runs synth_1 -jobs 4
wait_on_run synth_1
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
puts "Bitstream: $root/vivado/sky_climb.runs/impl_1/top.bit"
