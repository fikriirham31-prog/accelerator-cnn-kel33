#!/usr/bin/env bash
# Jalankan daftar testbench yang SAMA dengan verifikasi/modelsim/run_semua_modul.do,
# tetapi memakai GHDL (gratis). Dipakai untuk membuktikan skrip ModelSim-nya benar.
#   bash verifikasi/cek_ghdl.sh
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; B="$ROOT/sim_build_verif"
mkdir -p "$B"; cd "$B"; rm -f work-obj08.cf
G="ghdl"; S="--std=08"
for f in relu_sat mac_unit kernel_reg image_mem uart_rx addr_gen_conv fm_mem addr_gen_pool pool_unit \
         result_mem display_unit fsm_global result_tx top_module de1_top demo_image_pkg de1_top_demo; do
  $G -a $S "$ROOT/src/$f.vhd" || exit 1; done
$G -a $S "$ROOT/tb/bab3/bab3_pkg.vhd"
for f in uart_rx kernel_reg image_mem addr_gen_conv mac_unit relu_sat fm_mem addr_gen_pool pool_unit \
         result_mem display_unit fsm_global top; do $G -a $S "$ROOT/tb/bab3/bab3_$f.vhd" || exit 1; done
for f in kernel_reg mac_unit relu_sat pool_unit addr_gen_conv addr_gen_pool uart_rx fsm_global \
         top_module verifikasi de1_top de1_top_demo; do $G -a $S "$ROOT/tb/tb_$f.vhd" || exit 1; done
lulus=0; gagal=0
jalan() { local nm="$1" ent="$2"; shift 2
  (cd "$ROOT" && $G -e $S --workdir="$B" "$ent") >/dev/null 2>&1 || { echo "ELABORASI GAGAL $ent"; gagal=$((gagal+1)); return; }
  (cd "$ROOT" && $G -r $S --workdir="$B" "$ent" --ieee-asserts=disable-at-0 "$@") > "$B/$nm.log" 2>&1
  if grep -qE "GAGAL|error" "$B/$nm.log"; then echo "  GAGAL  $nm"; gagal=$((gagal+1))
  else echo "  LULUS  $nm  ($(grep -cE 'LULUS' "$B/$nm.log") baris LULUS)"; lulus=$((lulus+1)); fi; }
for t in uart_rx kernel_reg image_mem addr_gen_conv mac_unit relu_sat fm_mem addr_gen_pool pool_unit result_mem fsm_global; do
  jalan bab3_$t bab3_$t; done
jalan bab3_display_unit bab3_display_unit -gDB=1000
jalan tb_kernel_reg kernel_reg_tb
for t in mac_unit relu_sat pool_unit addr_gen_conv addr_gen_pool uart_rx fsm_global; do jalan tb_$t tb_$t; done
for nm in example seed1 kernel0 max_pos neg1 identity anak_ayam; do
  jalan top_$nm tb_top_module -gNAME=$nm -gVDIR=tb/vectors; done
jalan tb_verifikasi tb_verifikasi
echo "RINGKASAN: $lulus testbench lulus, $gagal gagal"
