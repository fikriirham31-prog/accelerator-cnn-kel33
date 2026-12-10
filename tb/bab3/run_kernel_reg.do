# run_kernel_reg.do : simulasi bab3_kernel_reg (Tabel Bab III modul kernel_reg)
# Jalankan setelah do tb/bab3/compile.do. Hasil tiap kasus muncul di transcript:
#   ** Note: K<n> LULUS: ...   (atau ** Error: K<n> GAGAL: ...)
# Saran screenshot: Zoom 0-700 ns (kasus 1-5) dan 680-940 ns (kasus 6-9).
vsim -t ns -voptargs=+acc work.bab3_kernel_reg
configure wave -namecolwidth 180
configure wave -timelineunits ns
add wave -noupdate -label clk sim:/bab3_kernel_reg/clk
add wave -noupdate -label rst sim:/bab3_kernel_reg/rst
add wave -noupdate -label k_we sim:/bab3_kernel_reg/k_we
add wave -noupdate -radix decimal -label rx_data sim:/bab3_kernel_reg/rx_data
add wave -noupdate -radix unsigned -label k_cnt sim:/bab3_kernel_reg/dut/k_cnt
add wave -noupdate -label k_full sim:/bab3_kernel_reg/k_full
add wave -noupdate -radix unsigned -label k_addr sim:/bab3_kernel_reg/k_addr
add wave -noupdate -radix decimal -label k_val sim:/bab3_kernel_reg/k_val
run -all
wave zoom full
