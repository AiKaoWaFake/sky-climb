# Sky Climb - one-step Vivado project setup.
# In Vivado: Tools > Run Tcl Script... > pick scripts/build.tcl (creates the project in ./project)
set root [file normalize [file join [file dirname [info script]] ..]]
if {[catch {current_project}] == 0} { close_project }
create_project sky_climb $root/project -part xc7a100tcsg324-1 -force
add_files -norecurse [glob $root/src/*.v]
add_files -norecurse [glob $root/mem/*.mem]
set_property file_type {Memory Initialization Files} [get_files *.mem]
add_files -fileset constrs_1 -norecurse $root/constraints/nexys_a7_100t.xdc
add_files -fileset sim_1 -norecurse [glob $root/sim/*.v]
set_property top top [get_filesets sources_1]
set_property top tb_directed [get_filesets sim_1]
set_property -name {xsim.simulate.runtime} -value {all} -objects [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "Sky Climb project ready: $root/project/sky_climb.xpr  ->  click Generate Bitstream"
