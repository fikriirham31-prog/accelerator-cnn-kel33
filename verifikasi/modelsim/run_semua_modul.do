# =============================================================================
# run_semua_modul.do : verifikasi RTL SEMUA modul sekaligus (tanpa waveform)
#   do verifikasi/modelsim/run_semua_modul.do
#   atau dari Command Prompt:  vsim -c -do verifikasi/modelsim/run_semua_modul.do
# Setiap testbench memeriksa dirinya sendiri (self-checking) dan mencetak
#   "** Note: ... LULUS"  atau  "** Error: ... GAGAL"
# Di akhir dicetak RINGKASAN (jumlah baris GAGAL per testbench harus 0).
# Lama: sekitar 1-3 menit tergantung laptop.
# =============================================================================
do verifikasi/modelsim/compile_semua.do
set ringkasan {}
proc jalan {label args} {
  global ringkasan
  eval vsim -t ns -quiet $args
  run -all
  quit -sim
  lappend ringkasan $label
}

# A. Testbench Bab III per modul (K1, K2, ... sesuai tabel laporan)
foreach t {uart_rx kernel_reg image_mem addr_gen_conv mac_unit relu_sat fm_mem \
           addr_gen_pool pool_unit result_mem fsm_global} {
  jalan bab3_$t work.bab3_$t
}
jalan bab3_display_unit -gDB=1000 work.bab3_display_unit

# B. Testbench self-checking kasus batas (sheet "Kasus Uji")
jalan tb_kernel_reg work.kernel_reg_tb
foreach t {mac_unit relu_sat pool_unit addr_gen_conv addr_gen_pool uart_rx fsm_global} {
  jalan tb_$t work.tb_$t
}

# C. Top level lewat UART 115200 (baud asli) untuk beberapa test vector lama
foreach nm {example seed1 kernel0 max_pos neg1 identity anak_ayam} {
  jalan top_$nm "-gNAME=$nm" "-gVDIR=tb/vectors" work.tb_top_module
}

# D. SEMUA 118 test vector (d2l.ai, Wikipedia, UCI digits, batas, acak) di RTL lengkap,
#    termasuk 9 byte yang dikirim balik ke laptop lewat tx_serial (result_tx)
jalan tb_verifikasi work.tb_verifikasi

echo "=================================================================="
echo "SELESAI: [llength $ringkasan] testbench dijalankan."
echo "Cari kata GAGAL di transcript (Ctrl+F). Kalau tidak ada = SEMUA LULUS."
echo "Hasil 118 kasus per baris: verifikasi/hasil_sim_rtl.txt"
echo "=================================================================="
