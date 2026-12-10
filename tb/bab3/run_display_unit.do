# run_display_unit.do : simulasi bab3_display_unit (Tabel Bab III modul display_unit)
# Jalankan setelah do tb/bab3/compile.do. Hasil tiap kasus muncul di transcript:
#   ** Note: K<n> LULUS: ...   (atau ** Error: K<n> GAGAL: ...)
# Saran screenshot: Zoom 0-2,1 ms (scanning an/seg), 2,0-2,1 ms (NEXT bergetar lalu stabil), 6,5-6,73 ms (RESET).
# DB = 1000 siklus (20 us) supaya debounce terlihat. Untuk nilai asli 20 ms ganti -gDB=1000000 (lama).
vsim -t ns -voptargs=+acc -gDB=1000 work.bab3_display_unit
configure wave -namecolwidth 180
configure wave -timelineunits ns
add wave -noupdate -label next_btn sim:/bab3_display_unit/next_btn
add wave -noupdate -label nxt_db sim:/bab3_display_unit/dut/nxt_db
add wave -noupdate -label rst_btn sim:/bab3_display_unit/rst_btn
add wave -noupdate -label rst sim:/bab3_display_unit/rst
add wave -noupdate -radix unsigned -label idx sim:/bab3_display_unit/idx
add wave -noupdate -radix unsigned -label res_val sim:/bab3_display_unit/res_val
add wave -noupdate -label an sim:/bab3_display_unit/an
add wave -noupdate -label seg sim:/bab3_display_unit/seg
add wave -noupdate -label rx_ready sim:/bab3_display_unit/rx_ready
add wave -noupdate -label img_full sim:/bab3_display_unit/img_full
add wave -noupdate -label led_rx sim:/bab3_display_unit/led_rx
run -all
wave zoom full
