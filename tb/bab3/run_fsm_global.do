# run_fsm_global.do : simulasi bab3_fsm_global (Tabel Bab III modul fsm_global)
# Jalankan setelah do tb/bab3/compile.do. Hasil tiap kasus muncul di transcript:
#   ** Note: K<n> LULUS: ...   (atau ** Error: K<n> GAGAL: ...)
# Saran screenshot: Zoom 0-400 ns (IDLE sampai awal CONV), 8040-8240 ns (CONV ke POOL), 9100-9200 ns (POOL ke DONE),
# 0-9200 ns (seluruh urutan state).
vsim -t ns -voptargs=+acc work.bab3_fsm_global
configure wave -namecolwidth 180
configure wave -timelineunits ns
add wave -noupdate -label clk sim:/bab3_fsm_global/clk
add wave -noupdate -label rst sim:/bab3_fsm_global/rst
add wave -noupdate -label rx_ready sim:/bab3_fsm_global/rx_ready
add wave -noupdate -label k_full sim:/bab3_fsm_global/k_full
add wave -noupdate -label img_full sim:/bab3_fsm_global/img_full
add wave -noupdate -label conv_done sim:/bab3_fsm_global/conv_done
add wave -noupdate -label pool_done sim:/bab3_fsm_global/pool_done
add wave -noupdate -label state sim:/bab3_fsm_global/dut/state
add wave -noupdate -radix unsigned -label mac_cnt sim:/bab3_fsm_global/mac_cnt
add wave -noupdate -radix unsigned -label pool_cnt sim:/bab3_fsm_global/pool_cnt
add wave -noupdate -label clr_all sim:/bab3_fsm_global/clr_all
add wave -noupdate -label k_we sim:/bab3_fsm_global/k_we
add wave -noupdate -label img_we sim:/bab3_fsm_global/img_we
add wave -noupdate -label acc_clr sim:/bab3_fsm_global/acc_clr
add wave -noupdate -label acc_en sim:/bab3_fsm_global/acc_en
add wave -noupdate -label fm_we sim:/bab3_fsm_global/fm_we
add wave -noupdate -label pool_clr sim:/bab3_fsm_global/pool_clr
add wave -noupdate -label pool_en sim:/bab3_fsm_global/pool_en
add wave -noupdate -label res_we sim:/bab3_fsm_global/res_we
add wave -noupdate -label conv_run sim:/bab3_fsm_global/conv_run
add wave -noupdate -label pool_run sim:/bab3_fsm_global/pool_run
add wave -noupdate -label led_done sim:/bab3_fsm_global/led_done
run -all
wave zoom full
