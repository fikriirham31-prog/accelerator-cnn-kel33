# run_semua.do : jalankan semua testbench Bab III tanpa waveform (cek cepat LULUS/GAGAL)
#   vsim -c -do tb/bab3/run_semua.do        (mode konsol)  atau  do tb/bab3/run_semua.do
do tb/bab3/compile.do
foreach t {uart_rx kernel_reg image_mem addr_gen_conv mac_unit relu_sat fm_mem addr_gen_pool pool_unit result_mem fsm_global} {
  vsim -t ns work.bab3_$t
  run -all
  quit -sim
}
vsim -t ns -gDB=1000 work.bab3_display_unit
run -all
quit -sim
foreach nm {example seed1 kernel0 max_pos neg1 identity} {
  vsim -t ns "-gNAME=$nm" "-gVDIR=tb/vectors" work.tb_top_module
  run -all
  quit -sim
}
vsim -t ns -gMODE=0 "-gNAME=seed1" "-gVDIR=tb/vectors" work.bab3_top
run -all
quit -sim
echo "Selesai. Cari baris GAGAL di transcript; jika tidak ada, semua kasus lulus."
