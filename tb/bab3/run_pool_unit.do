# run_pool_unit.do : simulasi bab3_pool_unit (Tabel Bab III modul pool_unit)
# Jalankan setelah do tb/bab3/compile.do. Hasil tiap kasus muncul di transcript:
#   ** Note: K<n> LULUS: ...   (atau ** Error: K<n> GAGAL: ...)
# Saran screenshot: Zoom 0-1010 ns (kasus 1-8).
vsim -t ns -voptargs=+acc work.bab3_pool_unit
configure wave -namecolwidth 180
configure wave -timelineunits ns
add wave -noupdate -label clk sim:/bab3_pool_unit/clk
add wave -noupdate -label rst sim:/bab3_pool_unit/rst
add wave -noupdate -label pool_clr sim:/bab3_pool_unit/pool_clr
add wave -noupdate -label pool_en sim:/bab3_pool_unit/pool_en
add wave -noupdate -radix unsigned -label fm_rdata sim:/bab3_pool_unit/fm_rdata
add wave -noupdate -radix unsigned -label max_val sim:/bab3_pool_unit/max_val
run -all
wave zoom full
