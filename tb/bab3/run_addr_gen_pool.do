# run_addr_gen_pool.do : simulasi bab3_addr_gen_pool (Tabel Bab III modul addr_gen_pool)
# Jalankan setelah do tb/bab3/compile.do. Hasil tiap kasus muncul di transcript:
#   ** Note: K<n> LULUS: ...   (atau ** Error: K<n> GAGAL: ...)
# Saran screenshot: Zoom 40-1180 ns (9 blok sampai pool_done).
vsim -t ns -voptargs=+acc work.bab3_addr_gen_pool
configure wave -namecolwidth 180
configure wave -timelineunits ns
add wave -noupdate -label clk sim:/bab3_addr_gen_pool/clk
add wave -noupdate -label rst sim:/bab3_addr_gen_pool/rst
add wave -noupdate -label clr_all sim:/bab3_addr_gen_pool/clr_all
add wave -noupdate -label pool_run sim:/bab3_addr_gen_pool/pool_run
add wave -noupdate -radix unsigned -label pool_cnt sim:/bab3_addr_gen_pool/pool_cnt
add wave -noupdate -radix unsigned -label fm_raddr sim:/bab3_addr_gen_pool/fm_raddr
add wave -noupdate -radix unsigned -label res_waddr sim:/bab3_addr_gen_pool/res_waddr
add wave -noupdate -label pool_done sim:/bab3_addr_gen_pool/pool_done
run -all
wave zoom full
