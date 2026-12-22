# =============================================================================
# run_verifikasi.do : RTL lengkap (top_module) diuji dengan SEMUA 118 test vector
#   do verifikasi/modelsim/compile_semua.do      (sekali saja)
#   do verifikasi/modelsim/run_verifikasi.do
# Transcript: satu baris per kasus "Kasus #n LULUS hasil RTL = ..." + ringkasan.
# File hasil: verifikasi/hasil_sim_rtl.txt  (bisa dicek: python verifikasi/uji_fpga.py --cek-sim)
# Semua kasus disimulasikan PARALEL (satu salinan top_module per kasus, for-generate),
# total ~0,27 ms waktu simulasi. Wave menampilkan salinan kasus #1: UART masuk ->
# LOAD -> CONV -> POOL -> DONE -> tx_serial mengirim 9 hasil ke laptop.
# UART dipercepat (CPB=16) supaya cepat. Baud asli 115200: tambah -gCPB=434 di baris vsim.
# =============================================================================
vsim -t ns -voptargs=+acc -gVFILE=verifikasi/vectors_all.txt -gOUTFILE=verifikasi/hasil_sim_rtl.txt work.tb_verifikasi
configure wave -namecolwidth 170
add wave -noupdate -divider "Kasus 1 (salinan top_module pertama)"
add wave -noupdate -label rx_serial sim:/tb_verifikasi/g_kasus(1)/rx
add wave -noupdate -label rx_ready  sim:/tb_verifikasi/g_kasus(1)/dut/rx_ready
add wave -noupdate -radix unsigned -label rx_data sim:/tb_verifikasi/g_kasus(1)/dut/rx_data
add wave -noupdate -label state     sim:/tb_verifikasi/g_kasus(1)/dut/U_FSM/state
add wave -noupdate -radix unsigned -label mac_cnt  sim:/tb_verifikasi/g_kasus(1)/dut/mac_cnt
add wave -noupdate -radix unsigned -label pix_addr sim:/tb_verifikasi/g_kasus(1)/dut/pix_addr
add wave -noupdate -radix decimal  -label k_val    sim:/tb_verifikasi/g_kasus(1)/dut/k_val
add wave -noupdate -radix unsigned -label pix_val  sim:/tb_verifikasi/g_kasus(1)/dut/pix_val
add wave -noupdate -radix decimal  -label acc      sim:/tb_verifikasi/g_kasus(1)/dut/acc
add wave -noupdate -label fm_we     sim:/tb_verifikasi/g_kasus(1)/dut/fm_we
add wave -noupdate -radix unsigned -label fm_waddr sim:/tb_verifikasi/g_kasus(1)/dut/fm_waddr
add wave -noupdate -radix unsigned -label relu_out sim:/tb_verifikasi/g_kasus(1)/dut/relu_out
add wave -noupdate -radix unsigned -label pool_cnt sim:/tb_verifikasi/g_kasus(1)/dut/pool_cnt
add wave -noupdate -label res_we    sim:/tb_verifikasi/g_kasus(1)/dut/res_we
add wave -noupdate -radix unsigned -label max_val  sim:/tb_verifikasi/g_kasus(1)/dut/max_val
add wave -noupdate -label led_done  sim:/tb_verifikasi/g_kasus(1)/led_done
add wave -noupdate -label tx_serial sim:/tb_verifikasi/g_kasus(1)/tx
add wave -noupdate -divider "Hasil semua kasus"
add wave -noupdate -label selesai sim:/tb_verifikasi/selesai
run -all
wave zoom full
