# run_result_mem.do : simulasi bab3_result_mem (Tabel Bab III modul result_mem)
# Jalankan setelah do tb/bab3/compile.do. Hasil tiap kasus muncul di transcript:
#   ** Note: K<n> LULUS: ...   (atau ** Error: K<n> GAGAL: ...)
# Saran screenshot: Zoom 0-300 ns (kasus 1-2) dan 500-690 ns (kasus 4-5).
vsim -t ns -voptargs=+acc work.bab3_result_mem
configure wave -namecolwidth 180
configure wave -timelineunits ns
add wave -noupdate -label clk sim:/bab3_result_mem/clk
add wave -noupdate -label res_we sim:/bab3_result_mem/res_we
add wave -noupdate -radix unsigned -label res_waddr sim:/bab3_result_mem/res_waddr
add wave -noupdate -radix unsigned -label max_val sim:/bab3_result_mem/max_val
add wave -noupdate -radix unsigned -label idx sim:/bab3_result_mem/idx
add wave -noupdate -radix unsigned -label res_val sim:/bab3_result_mem/res_val
run -all
wave zoom full
