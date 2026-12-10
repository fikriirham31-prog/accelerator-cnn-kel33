# run_uart_rx.do : simulasi bab3_uart_rx (Tabel Bab III modul uart_rx)
# Jalankan setelah do tb/bab3/compile.do. Hasil tiap kasus muncul di transcript:
#   ** Note: K<n> LULUS: ...   (atau ** Error: K<n> GAGAL: ...)
# Saran screenshot: Zoom 100-292 us (kasus 2 dan 3) dan 470-870 us (kasus 6 dan 7).
vsim -t ns -voptargs=+acc work.bab3_uart_rx
configure wave -namecolwidth 180
configure wave -timelineunits ns
add wave -noupdate -label clk sim:/bab3_uart_rx/clk
add wave -noupdate -label rst sim:/bab3_uart_rx/rst
add wave -noupdate -label rx_serial sim:/bab3_uart_rx/rx_serial
add wave -noupdate -label state sim:/bab3_uart_rx/dut/state
add wave -noupdate -radix unsigned -label bit_index sim:/bab3_uart_rx/dut/bit_index
add wave -noupdate -radix hex -label shift_reg sim:/bab3_uart_rx/dut/shift_reg
add wave -noupdate -radix hex -label rx_data sim:/bab3_uart_rx/rx_data
add wave -noupdate -label rx_ready sim:/bab3_uart_rx/rx_ready
run -all
wave zoom full
