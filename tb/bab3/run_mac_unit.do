# run_mac_unit.do : simulasi bab3_mac_unit (Tabel Bab III modul mac_unit)
# Jalankan setelah do tb/bab3/compile.do. Hasil tiap kasus muncul di transcript:
#   ** Note: K<n> LULUS: ...   (atau ** Error: K<n> GAGAL: ...)
# Saran screenshot: Zoom 0-300 ns (kasus 1-7) dan 280-680 ns (kasus 8-9).
vsim -t ns -voptargs=+acc work.bab3_mac_unit
configure wave -namecolwidth 180
configure wave -timelineunits ns
add wave -noupdate -label clk sim:/bab3_mac_unit/clk
add wave -noupdate -label rst sim:/bab3_mac_unit/rst
add wave -noupdate -label acc_clr sim:/bab3_mac_unit/acc_clr
add wave -noupdate -label acc_en sim:/bab3_mac_unit/acc_en
add wave -noupdate -radix unsigned -label pix_val sim:/bab3_mac_unit/pix_val
add wave -noupdate -radix decimal -label k_val sim:/bab3_mac_unit/k_val
add wave -noupdate -radix decimal -label prod sim:/bab3_mac_unit/dut/prod
add wave -noupdate -radix decimal -label acc sim:/bab3_mac_unit/acc
run -all
wave zoom full
