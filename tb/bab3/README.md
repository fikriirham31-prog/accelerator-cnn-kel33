# Testbench Bab III (ModelSim / Questa)

Satu testbench per modul, kasusnya sama persis dengan tabel test vector di Bab III laporan
(Tabel 3.2 sampai 3.15). Setiap kasus mencetak satu baris di transcript:

```
# ** Note: K3 LULUS: rx_data = 0xA3 (163)
# ** Error: K3 GAGAL: ...
```

Isi kolom "Hasil simulasi" di laporan dengan nilai pada baris K<n> tersebut.

## Cara menjalankan

Buka ModelSim, lalu di transcript (direktori kerja = folder root repo):

```
cd C:/path/ke/accelerator-cnn-kel33
do tb/bab3/compile.do              # kompilasi src/ dan semua testbench (vcom -2008)
do tb/bab3/run_uart_rx.do          # satu modul + sinyal penting di jendela wave
do tb/bab3/run_top.do example      # top level dengan test vector tb/vectors/example_*.txt
do tb/bab3/run_top_waktu_reset.do 0   # top level kasus 7 (waktu proses)
do tb/bab3/run_top_waktu_reset.do 1   # top level kasus 8 (RESET di tengah penerimaan)
do tb/bab3/run_semua.do            # semua testbench tanpa wave, cek cepat
```

Setiap `run_<modul>.do` memuat saran rentang waktu untuk screenshot waveform di baris komentar paling atas.

| Modul | Testbench | Skrip |
|---|---|---|
| uart_rx | bab3_uart_rx.vhd (CLKS_PER_BIT = 434 asli) | run_uart_rx.do |
| kernel_reg | bab3_kernel_reg.vhd | run_kernel_reg.do |
| image_mem | bab3_image_mem.vhd | run_image_mem.do |
| addr_gen_conv | bab3_addr_gen_conv.vhd | run_addr_gen_conv.do |
| mac_unit | bab3_mac_unit.vhd | run_mac_unit.do |
| relu_sat | bab3_relu_sat.vhd | run_relu_sat.do |
| fm_mem | bab3_fm_mem.vhd | run_fm_mem.do |
| addr_gen_pool | bab3_addr_gen_pool.vhd | run_addr_gen_pool.do |
| pool_unit | bab3_pool_unit.vhd | run_pool_unit.do |
| result_mem | bab3_result_mem.vhd | run_result_mem.do |
| display_unit | bab3_display_unit.vhd (generic DB) | run_display_unit.do |
| fsm_global | bab3_fsm_global.vhd (+ addr_gen_conv, addr_gen_pool asli) | run_fsm_global.do |
| top_module | tb/tb_top_module.vhd (kasus 1-6, 9), bab3_top.vhd (kasus 7, 8) | run_top.do, run_top_waktu_reset.do |

## Catatan

- Semua file VHDL-2008 (`vcom -2008`). `bab3_top.vhd` dan `tb/tb_top_module.vhd` memakai external name VHDL-2008 untuk membaca sinyal internal top_module.
- `run_display_unit.do` memakai `-gDB=1000` (debounce 20 us) supaya getaran tombol terlihat di wave. Nilai asli 20 ms: ganti ke `-gDB=1000000` (simulasi sekitar 440 ms, lama).
- Jika ModelSim menolak generic string (`-gNAME=example`), coba bentuk dengan tanda kutip: `vsim {-gNAME="example"} ...`.
- Sebelum dikirim, semua testbench ini sudah dicoba di GHDL 4.1 (`--std=08`) dan semua kasus lulus, tetapi belum dicoba di ModelSim.
