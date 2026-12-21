# =============================================================================
# compile.do : kompilasi seluruh src/ dan testbench (VHDL-2008) di ModelSim/Questa
# Cara pakai (transcript ModelSim, direktori kerja = folder root repo):
#   cd C:/path/ke/accelerator-cnn-kel33
#   do tb/bab3/compile.do
# =============================================================================
if {[file exists work]} { vdel -lib work -all }
vlib work
vmap work work

# Modul desain: tanpa ketergantungan dulu, top_module terakhir
foreach f {relu_sat mac_unit kernel_reg image_mem uart_rx addr_gen_conv fm_mem \
           addr_gen_pool pool_unit result_mem display_unit fsm_global result_tx top_module} {
  vcom -2008 -work work src/$f.vhd
}

# Testbench Bab III (satu per modul, kasus sama dengan tabel di laporan)
vcom -2008 -work work tb/bab3/bab3_pkg.vhd
foreach f {uart_rx kernel_reg image_mem addr_gen_conv mac_unit relu_sat fm_mem \
           addr_gen_pool pool_unit result_mem display_unit fsm_global top} {
  vcom -2008 -work work tb/bab3/bab3_$f.vhd
}

# Testbench top level lama (dipakai untuk kasus 1-6 dan 9 top level)
vcom -2008 -work work tb/tb_top_module.vhd
echo "Kompilasi selesai. Jalankan misalnya: do tb/bab3/run_uart_rx.do"
