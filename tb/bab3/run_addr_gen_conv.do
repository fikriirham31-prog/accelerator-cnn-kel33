# run_addr_gen_conv.do : simulasi bab3_addr_gen_conv (Tabel Bab III modul addr_gen_conv)
# Jalankan setelah do tb/bab3/compile.do. Hasil tiap kasus muncul di transcript:
#   ** Note: K<n> LULUS: ...   (atau ** Error: K<n> GAGAL: ...)
# Saran screenshot: Zoom 40-520 ns (posisi (0,0) dan (0,1)) dan 7680-8080 ns (posisi (5,5) dan conv_done).
vsim -t ns -voptargs=+acc work.bab3_addr_gen_conv
configure wave -namecolwidth 180
configure wave -timelineunits ns
add wave -noupdate -label clk sim:/bab3_addr_gen_conv/clk
add wave -noupdate -label rst sim:/bab3_addr_gen_conv/rst
add wave -noupdate -label clr_all sim:/bab3_addr_gen_conv/clr_all
add wave -noupdate -label conv_run sim:/bab3_addr_gen_conv/conv_run
add wave -noupdate -radix unsigned -label mac_cnt sim:/bab3_addr_gen_conv/mac_cnt
add wave -noupdate -radix unsigned -label k_addr sim:/bab3_addr_gen_conv/k_addr
add wave -noupdate -radix unsigned -label pix_addr sim:/bab3_addr_gen_conv/pix_addr
add wave -noupdate -radix unsigned -label fm_waddr sim:/bab3_addr_gen_conv/fm_waddr
add wave -noupdate -label conv_done sim:/bab3_addr_gen_conv/conv_done
run -all
wave zoom full
