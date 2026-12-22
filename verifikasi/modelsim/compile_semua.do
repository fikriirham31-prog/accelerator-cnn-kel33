# =============================================================================
# compile_semua.do : kompilasi SEMUA desain + SEMUA testbench (VHDL-2008)
# Cara pakai di transcript ModelSim (folder kerja = folder root repo):
#   cd C:/path/ke/accelerator-cnn-kel33
#   do verifikasi/modelsim/compile_semua.do
# =============================================================================
if {[file exists work]} { vdel -lib work -all }
vlib work
vmap work work

# 1. Desain (urutan: modul tanpa ketergantungan dulu)
foreach f {relu_sat mac_unit kernel_reg image_mem uart_rx addr_gen_conv fm_mem \
           addr_gen_pool pool_unit result_mem display_unit fsm_global result_tx \
           top_module de1_top demo_image_pkg de1_top_demo} {
  vcom -2008 -work work src/$f.vhd
}

# 2. Testbench Bab III (satu per modul, kasus = tabel di laporan)
vcom -2008 -work work tb/bab3/bab3_pkg.vhd
foreach f {uart_rx kernel_reg image_mem addr_gen_conv mac_unit relu_sat fm_mem \
           addr_gen_pool pool_unit result_mem display_unit fsm_global top} {
  vcom -2008 -work work tb/bab3/bab3_$f.vhd
}

# 3. Testbench self-checking (kasus batas) + top level + board DE1
foreach f {kernel_reg mac_unit relu_sat pool_unit addr_gen_conv addr_gen_pool uart_rx \
           fsm_global top_module verifikasi de1_top de1_top_demo} {
  vcom -2008 -work work tb/tb_$f.vhd
}
echo "Kompilasi selesai. Lanjut: do verifikasi/modelsim/run_semua_modul.do"
