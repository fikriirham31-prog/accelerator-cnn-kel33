# run_relu_sat.do : simulasi bab3_relu_sat (Tabel Bab III modul relu_sat)
# Jalankan setelah do tb/bab3/compile.do. Hasil tiap kasus muncul di transcript:
#   ** Note: K<n> LULUS: ...   (atau ** Error: K<n> GAGAL: ...)
# Saran screenshot: Zoom 0-225 ns (kasus 1-10).
vsim -t ns -voptargs=+acc work.bab3_relu_sat
configure wave -namecolwidth 180
configure wave -timelineunits ns
add wave -noupdate -label clk sim:/bab3_relu_sat/clk
add wave -noupdate -radix decimal -label acc sim:/bab3_relu_sat/acc
add wave -noupdate -radix unsigned -label relu_out sim:/bab3_relu_sat/relu_out
run -all
wave zoom full
