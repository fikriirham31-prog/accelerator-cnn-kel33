# Testbench

Semua testbench memakai VHDL-2008 dan sudah dijalankan dengan GHDL 4.1. Satu perintah untuk semuanya:

```
./tb/run_all.sh           # semua tes (~2 menit), termasuk cek 9 tampilan seven segment + RESET
./tb/run_all.sh --quick   # tanpa tes tampilan penuh (~30 detik)
```

Skrip mengompilasi `src/`, membangkitkan test vector dari `python/golden_model.py`, menjalankan tiap testbench, lalu mencetak LULUS/GAGAL. Log lengkap ada di `sim_build/<tes>.log`. Setiap kasus mencetak baris `KUxx LULUS: ...` berisi nilai yang didapat, jadi bisa langsung disalin ke tabel test vector di Bab III.

## Daftar testbench

| File | Modul | Kasus Uji (sheet "Kasus Uji") | Tambahan |
|---|---|---|---|
| `tb_top_module.vhd` | top_module | KU23 (level sistem), KU22 (RESET level sistem) | 73 byte lewat UART 115200, 36 nilai fm_mem dan 9 hasil dibandingkan golden model, tiap alamat ditulis tepat 1 kali, LED, seven segment |
| `tb_kernel_reg.vhd` | kernel_reg | - | tulis 9 byte, k_full, baca sinkron, tulis berlebih, alamat di luar jangkauan |
| `tb_mac_unit.vhd` | mac_unit | KU01-KU04 | hold, 9 pasangan campuran tanda, reset asinkron |
| `tb_relu_sat.vhd` | relu_sat | KU05-KU09 | batas 20 bit, sapuan -2000..2000 |
| `tb_pool_unit.vhd` | pool_unit | KU10-KU12 | 255, prioritas pool_clr, hold |
| `tb_addr_gen_conv.vhd` | addr_gen_conv | KU13-KU15 | 396 siklus dibandingkan model, clr_all, conv_run = 0 |
| `tb_addr_gen_pool.vhd` | addr_gen_pool | KU16-KU18 | 54 siklus dibandingkan model, clr_all, pool_run = 0 |
| `tb_uart_rx.vhd` | uart_rx | KU19-KU21 | byte berurutan, baud meleset +-2%, reset di tengah byte, lebar rx_ready |
| `tb_fsm_global.vhd` | fsm_global | KU22-KU23 | urutan state, jadwal CONV 11 siklus dan POOL 6 siklus |

Nomor KU mengikuti urutan baris sheet "Kasus Uji": KU01 = baris pertama (mac_unit 255 x -128) sampai KU23 = baris terakhir (fsm_global, data UART saat DONE).

## Test vector top level

`python/gen_tb_vectors.py` menulis tiga file per kasus ke `tb/vectors/`: `<nama>_in.txt` (73 byte, format sama dengan `send_uart.py --file`), `<nama>_fm.txt` (36 nilai peta fitur), dan `<nama>_res.txt` (9 hasil). Kasus: `example`, `seed1-3` (acak penuh), `small11-13` (bobot kecil, hasil bervariasi), `max_neg`, `max_pos`, `zeros`, `identity`, `sat_edge` (tepat 256 -> 255), `mixed` (bobot -128 dan 127).

Menjalankan satu kasus secara manual:

```
ghdl -r --std=08 tb_top_module -gVDIR=tb/vectors -gNAME=seed1
ghdl -r --std=08 tb_top_module -gNAME=small11 -gNAME2=identity -gCHECK_ALL_DISP=true   # + NEXT 9x dan RESET
```

Generic `CPB` (default 434) bisa diperkecil, misalnya `-gCPB=16`, supaya simulasi lebih cepat. Untuk ModelSim/Questa, kompilasi dengan `vcom -2008`; `tb_top_module` memakai external name VHDL-2008 untuk membaca sinyal internal.

## Catatan

- Tombol RESET dan NEXT di top level lewat debounce 20 ms (1.000.000 siklus), jadi tes tampilan penuh + RESET mensimulasikan sekitar 430 ms dan butuh sekitar 1,5 menit.
- Testbench sudah diuji balik dengan memasukkan bug sengaja ke modul (misalnya prioritas acc_clr dibalik, alamat pooling salah, titik sampling UART digeser, FSM keluar dari DONE). Setiap bug tertangkap sebagai GAGAL.
