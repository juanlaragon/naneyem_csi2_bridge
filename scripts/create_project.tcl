set proj_name naneyem_csi2_bridge
set proj_dir [file normalize [file join [file dirname [info script]] .. build $proj_name]]
file mkdir $proj_dir

prj_create -name $proj_name -impl impl_1 -dev LIFCL-40 -performance 9_High-Performance_1.0V -synthesis synplify -path $proj_dir
prj_set_impl_opt top naneyem_csi2_top

set root [file normalize [file join [file dirname [info script]] ..]]

foreach f {
    rtl/naneyem_csi2_top.sv
    rtl/naneyem_manchester_rx.sv
    rtl/naneyem_frame_parser.sv
    rtl/csi2_raw10_packetizer.sv
    rtl/csi2_ecc.sv
    rtl/csi2_crc16.sv
    rtl/cdc_async_fifo.sv
    rtl/lattice_csi2_dphy_tx_stub.sv
} {
    prj_add_source [file join $root $f]
}

prj_add_source [file join $root constraints/naneyem_csi2_bridge.pdc]
prj_save

puts "Created $proj_name at $proj_dir"
puts "Generate/attach the Lattice hard D-PHY CSI-2 TX IP as lattice_csi2_dphy_tx before implementation."
