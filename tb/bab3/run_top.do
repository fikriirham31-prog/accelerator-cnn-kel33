# run_top.do : simulasi tb_top_module dengan satu test vector dari tb/vectors
# Pemakaian (setelah compile.do):
#   do tb/bab3/run_top.do example     -> kasus 1 (TV1)
#   do tb/bab3/run_top.do seed1       -> kasus 2 (TV2)
#   do tb/bab3/run_top.do kernel0     -> kasus 3
#   do tb/bab3/run_top.do max_pos     -> kasus 4
#   do tb/bab3/run_top.do neg1        -> kasus 5
#   do tb/bab3/run_top.do identity    -> kasus 6
# Kasus 9 (data baru saat DONE) dijalankan otomatis di akhir setiap kasus di atas.
# Argumen kedua "all" menekan NEXT 9 kali dan mengecek kesembilan tampilan (simulasi ~430 ms,
# bisa beberapa menit):  do tb/bab3/run_top.do example all
# Saran screenshot: zoom 0-7,1 ms (penerimaan 73 byte sampai led_done), lalu zoom 6,96-6,98 ms
# (CONV dan POOL), dan untuk mode "all" zoom 7-430 ms (idx, res_val, an, seg).
set nm example
if {$argc >= 1} { set nm $1 }
set all false
if {$argc >= 2} { if {$2 == "all"} { set all true } }
vsim -t ns -voptargs=+acc "-gNAME=$nm" "-gVDIR=tb/vectors" -gCHECK_ALL_DISP=$all work.tb_top_module
configure wave -namecolwidth 180
add wave -noupdate -label rst_btn    sim:/tb_top_module/rst_btn
add wave -noupdate -label next_btn   sim:/tb_top_module/next_btn
add wave -noupdate -label rx_serial  sim:/tb_top_module/rx
add wave -noupdate -label rx_ready   sim:/tb_top_module/dut/rx_ready
add wave -noupdate -radix unsigned -label rx_data sim:/tb_top_module/dut/rx_data
add wave -noupdate -label state      sim:/tb_top_module/dut/U_FSM/state
add wave -noupdate -label k_full     sim:/tb_top_module/dut/k_full
add wave -noupdate -label img_full   sim:/tb_top_module/dut/img_full
add wave -noupdate -radix unsigned -label mac_cnt  sim:/tb_top_module/dut/mac_cnt
add wave -noupdate -radix decimal  -label acc      sim:/tb_top_module/dut/acc
add wave -noupdate -radix unsigned -label relu_out sim:/tb_top_module/dut/relu_out
add wave -noupdate -label fm_we      sim:/tb_top_module/dut/fm_we
add wave -noupdate -label conv_done  sim:/tb_top_module/dut/conv_done
add wave -noupdate -radix unsigned -label max_val  sim:/tb_top_module/dut/max_val
add wave -noupdate -label res_we     sim:/tb_top_module/dut/res_we
add wave -noupdate -label pool_done  sim:/tb_top_module/dut/pool_done
add wave -noupdate -label led_done   sim:/tb_top_module/led_done
add wave -noupdate -label led_rx     sim:/tb_top_module/led_rx
add wave -noupdate -radix unsigned -label idx      sim:/tb_top_module/dut/idx
add wave -noupdate -radix unsigned -label res_val  sim:/tb_top_module/dut/res_val
add wave -noupdate -label an         sim:/tb_top_module/an
add wave -noupdate -label seg        sim:/tb_top_module/seg
run -all
wave zoom full
