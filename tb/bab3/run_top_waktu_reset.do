# run_top_waktu_reset.do : top level kasus 7 (waktu proses) dan kasus 8 (RESET di tengah penerimaan)
#   do tb/bab3/run_top_waktu_reset.do 0   -> kasus 7: hitung siklus dari byte ke-73 sampai led_done
#   do tb/bab3/run_top_waktu_reset.do 1   -> kasus 8: 30 byte, RESET 20 ms, lalu 73 byte (simulasi ~48 ms)
# Saran screenshot kasus 7: zoom 6,955-6,975 ms (rx_ready terakhir, state CONV-POOL-DONE, led_done).
# Saran screenshot kasus 8: zoom penuh (rx_ready, rst_btn, sys_rst, state, led_done).
set md 0
if {$argc >= 1} { set md $1 }
vsim -t ns -voptargs=+acc -gMODE=$md "-gNAME=seed1" "-gVDIR=tb/vectors" work.bab3_top
configure wave -namecolwidth 180
add wave -noupdate -label rst_btn   sim:/bab3_top/rst_btn
add wave -noupdate -label sys_rst   sim:/bab3_top/dut/sys_rst
add wave -noupdate -label rx_serial sim:/bab3_top/rx
add wave -noupdate -label rx_ready  sim:/bab3_top/dut/rx_ready
add wave -noupdate -radix unsigned -label n_rx sim:/bab3_top/n_rx
add wave -noupdate -label state     sim:/bab3_top/dut/U_FSM/state
add wave -noupdate -radix unsigned -label mac_cnt  sim:/bab3_top/dut/mac_cnt
add wave -noupdate -radix unsigned -label pool_cnt sim:/bab3_top/dut/pool_cnt
add wave -noupdate -label led_done  sim:/bab3_top/led_done
run -all
wave zoom full
