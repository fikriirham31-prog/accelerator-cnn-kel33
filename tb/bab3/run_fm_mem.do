# run_fm_mem.do : simulasi bab3_fm_mem (Tabel Bab III modul fm_mem)
# Jalankan setelah do tb/bab3/compile.do. Hasil tiap kasus muncul di transcript:
#   ** Note: K<n> LULUS: ...   (atau ** Error: K<n> GAGAL: ...)
# Saran screenshot: Zoom 0-300 ns (kasus 1-2) dan 2940-3140 ns (kasus 5-6).
vsim -t ns -voptargs=+acc work.bab3_fm_mem
configure wave -namecolwidth 180
configure wave -timelineunits ns
add wave -noupdate -label clk sim:/bab3_fm_mem/clk
add wave -noupdate -label fm_we sim:/bab3_fm_mem/fm_we
add wave -noupdate -radix unsigned -label fm_waddr sim:/bab3_fm_mem/fm_waddr
add wave -noupdate -radix unsigned -label relu_out sim:/bab3_fm_mem/relu_out
add wave -noupdate -radix unsigned -label fm_raddr sim:/bab3_fm_mem/fm_raddr
add wave -noupdate -radix unsigned -label fm_rdata sim:/bab3_fm_mem/fm_rdata
run -all
wave zoom full
