# run_image_mem.do : simulasi bab3_image_mem (Tabel Bab III modul image_mem)
# Jalankan setelah do tb/bab3/compile.do. Hasil tiap kasus muncul di transcript:
#   ** Note: K<n> LULUS: ...   (atau ** Error: K<n> GAGAL: ...)
# Saran screenshot: Zoom 1200-1800 ns (piksel terakhir, img_full, baca ulang, latensi).
vsim -t ns -voptargs=+acc work.bab3_image_mem
configure wave -namecolwidth 180
configure wave -timelineunits ns
add wave -noupdate -label clk sim:/bab3_image_mem/clk
add wave -noupdate -label rst sim:/bab3_image_mem/rst
add wave -noupdate -label img_we sim:/bab3_image_mem/img_we
add wave -noupdate -radix unsigned -label rx_data sim:/bab3_image_mem/rx_data
add wave -noupdate -radix unsigned -label img_cnt sim:/bab3_image_mem/dut/img_cnt
add wave -noupdate -label img_full sim:/bab3_image_mem/img_full
add wave -noupdate -radix unsigned -label pix_addr sim:/bab3_image_mem/pix_addr
add wave -noupdate -radix unsigned -label pix_val sim:/bab3_image_mem/pix_val
run -all
wave zoom full
