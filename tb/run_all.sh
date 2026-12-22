#!/usr/bin/env bash
# Jalankan seluruh testbench di GHDL (VHDL-2008).
#   ./tb/run_all.sh           semua tes, termasuk tes tampilan 9 hasil + RESET (~2 menit)
#   ./tb/run_all.sh --quick   lewati tes tampilan penuh (~30 detik)
# Log tiap tes ada di sim_build/<tes>.log. Keluar dengan kode 1 jika ada yang gagal.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$ROOT/sim_build"
QUICK=0; [ "${1:-}" = "--quick" ] && QUICK=1
GHDL="ghdl"; STD="--std=08"
mkdir -p "$BUILD"; cd "$BUILD"; rm -f work-obj08.cf

# Urutan kompilasi: modul tanpa ketergantungan dulu, top_module terakhir
SRC="relu_sat mac_unit kernel_reg image_mem uart_rx addr_gen_conv fm_mem addr_gen_pool pool_unit result_mem display_unit fsm_global result_tx top_module de1_top demo_image_pkg de1_top_demo"
UNIT="kernel_reg mac_unit relu_sat pool_unit addr_gen_conv addr_gen_pool uart_rx fsm_global"

for f in $SRC; do $GHDL -a $STD "$ROOT/src/$f.vhd" || { echo "KOMPILASI GAGAL: src/$f.vhd"; exit 1; }; done
for f in $UNIT top_module verifikasi de1_top de1_top_demo; do $GHDL -a $STD "$ROOT/tb/tb_$f.vhd" || { echo "KOMPILASI GAGAL: tb/tb_$f.vhd"; exit 1; }; done

# Test vector dari golden model
python3 "$ROOT/python/gen_tb_vectors.py" > /dev/null || { echo "gen_tb_vectors.py gagal"; exit 1; }

pass=0; fail=0
jalan() {  # $1 = nama log, $2 = entity, sisanya = argumen tambahan
  local nm="$1" ent="$2"; local log="$BUILD/$1.log"; shift 2
  (cd "$ROOT" && $GHDL -e $STD --workdir="$BUILD" "$ent") > /dev/null 2>&1 || { echo "ELABORASI GAGAL: $ent"; fail=$((fail+1)); return; }
  $GHDL -r $STD "$ent" --ieee-asserts=disable-at-0 "$@" > "$log" 2>&1
  if grep -q "SEMUA TES .* LULUS" "$log" && ! grep -qE "GAGAL|error" "$log"; then
    printf "  LULUS  %s\n" "$nm"; pass=$((pass+1))
  else
    printf "  GAGAL  %s  (lihat sim_build/%s.log)\n" "$nm" "$nm"; fail=$((fail+1))
    grep -E "GAGAL|error" "$log" | head -5 | sed 's|.*/tb/|      |'
  fi
}

echo "== Testbench per modul"
# Testbench lama tb_kernel_reg.vhd memakai nama entity kernel_reg_tb
jalan tb_kernel_reg kernel_reg_tb
for f in mac_unit relu_sat pool_unit addr_gen_conv addr_gen_pool uart_rx fsm_global; do jalan "tb_$f" "tb_$f"; done

echo "== Testbench top level (UART 115200, dibandingkan dengan golden_model.py)"
for v in "$ROOT"/tb/vectors/*_in.txt; do
  n="$(basename "$v" _in.txt)"
  jalan "top_$n" tb_top_module -gVDIR="$ROOT/tb/vectors" -gNAME="$n"
done
echo "== Set test vector lengkap verifikasi/vectors_all.txt (d2l.ai, kernel Wikipedia, UCI digits, batas, acak)"
jalan tb_verifikasi tb_verifikasi -gVFILE="$ROOT/verifikasi/vectors_all.txt" -gOUTFILE="$ROOT/verifikasi/hasil_sim_rtl.txt"
if [ $QUICK = 0 ]; then
  echo "== Top level: tampilan 9 hasil (NEXT) + RESET lalu kasus kedua"
  jalan top_display_reset tb_top_module -gVDIR="$ROOT/tb/vectors" -gNAME=small11 -gNAME2=identity -gCHECK_ALL_DISP=true
  echo "== Wrapper board DE1 (UART 57600 default + 115200, HEX0-3 statis, LEDG aktif tinggi, KEY0 RESET, KEY1 NEXT)"
  jalan de1_top_example tb_de1_top -gVDIR="$ROOT/tb/vectors" -gNAME=example
  jalan de1_top_115200 tb_de1_top -gVDIR="$ROOT/tb/vectors" -gNAME=identity -gBAUD=115200
  echo "== Demo DE1 tanpa UART (gambar tertanam src/demo_image_pkg.vhd, loader internal)"
  jalan de1_top_demo tb_de1_top_demo -gRES_FILE="$ROOT/demo/hasil_diharapkan.txt"
fi

echo "== Ringkasan: $pass lulus, $fail gagal"
[ $fail = 0 ]
