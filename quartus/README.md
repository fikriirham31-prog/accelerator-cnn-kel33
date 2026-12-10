# Project Quartus (cnn_accel)

Isi folder:

| File | Fungsi |
|---|---|
| `cnn_accel.qpf` | File project, ini yang dibuka di Quartus |
| `cnn_accel.qsf` | Setting: device, top-level `top_module`, daftar 13 file `../src/*.vhd`, pin (masih dikomentari) |
| `cnn_accel.sdc` | Constraint clock 50 MHz |

> **Device dan pin masih tebakan.** Laporan cuma bilang "Altera Cyclone IV, 50 MHz", jadi `.qsf` pakai `EP4CE6E22C8`.
> Buat RTL Viewer ini gak ngaruh. Sebelum program ke board, ganti device lewat **Assignments > Device** sesuai tulisan di chip,
> dan cocokin pin di bagian bawah `.qsf` sama manual board (baru hapus tanda `#`-nya).

## Langkah: screenshot datapath dari RTL Viewer

1. **Buka project.** Quartus Prime (Lite) > **File > Open Project...** > pilih `quartus/cnn_accel.qpf`.
   Kalau muncul dialog upgrade versi, klik **Yes / OK**.
2. **Cek file.** Di panel *Project Navigator*, ganti tab dropdown ke **Files**. Harus ada 13 file `.vhd`.
   Ganti ke **Hierarchy**, top-level harus `top_module`.
3. **Analysis & Elaboration.** **Processing > Start > Start Analysis & Elaboration** (atau Ctrl+K).
   Tunggu sampai *successful*. Warning boleh, error jangan. Ini cukup buat RTL Viewer, gak perlu full compile.
4. **Buka RTL Viewer.** **Tools > Netlist Viewers > RTL Viewer**.
5. **Tampilan top level.** Yang muncul pertama adalah isi `top_module`: 12 kotak instance yang saling nyambung.
   Nama kotak sesuai label di `top_module.vhd`:

   | Kotak di RTL Viewer | Entity | Peran di datapath |
   |---|---|---|
   | `U_UART` | uart_rx | Terima byte UART dari PC |
   | `U_KREG` | kernel_reg | Simpan 9 bobot kernel |
   | `U_IMG` | image_mem | Simpan 64 piksel citra |
   | `U_AGC` | addr_gen_conv | Alamat piksel/kernel/feature map saat konvolusi |
   | `U_MAC` | mac_unit | Multiply-accumulate 3x3 |
   | `U_RELU` | relu_sat | ReLU + saturasi 0..255 |
   | `U_FM` | fm_mem | Feature map 6x6 |
   | `U_AGP` | addr_gen_pool | Alamat baca FM dan tulis hasil saat pooling |
   | `U_POOL` | pool_unit | Max pooling 2x2 |
   | `U_RES` | result_mem | 9 hasil akhir |
   | `U_DISP` | display_unit | Debounce tombol, scan seven segment, LED RX |
   | `U_FSM` | fsm_global | Unit kendali (bukan datapath, tapi kirim sinyal kontrol) |

6. **Lihat isi satu blok.** Double-click kotak (misal `U_MAC`) buat masuk ke dalamnya (kelihatan multiplier, adder, register).
   Balik ke level atas pakai tombol panah **Back / Up** di toolbar RTL Viewer, atau double-click di area kosong.
   Kotak yang ada tanda **+** juga bisa diklik kanan > **Expand** / **Expand All**... buat dibuka langsung di tempat.
7. **Rapikan sebelum screenshot.**
   - Klik kanan area kosong > **Fit in Window** (atau tombol *Fit in Window* di toolbar).
   - Kalau kabel terlalu rame, pilih beberapa kotak (Ctrl+klik) lalu klik kanan > **Filter > Selected Nodes** buat nampilin cuma jalur itu.
   - Zoom pakai Ctrl+scroll.
8. **Export gambar.** Biar tajam di laporan, pakai **File > Export...** (format `.png`/`.jpg`) dari jendela RTL Viewer,
   atau screenshot biasa (Win+Shift+S) setelah *Fit in Window* dan jendela di-maximize.
   Kalau mau ke PDF: **File > Print** > *Microsoft Print to PDF*.

## Screenshot yang disarankan buat Bab II

1. **Gambar datapath lengkap (wajib):** tampilan top level `top_module` setelah *Fit in Window*, semua 12 instance + pin I/O.
   Caption contoh: *"Gambar 2.x RTL Viewer top_module hasil Analysis & Elaboration Quartus"*.
2. **Jalur konvolusi:** filter `U_IMG`, `U_KREG`, `U_AGC`, `U_MAC`, `U_RELU`, `U_FM` (alur piksel x kernel -> akumulator -> ReLU -> feature map).
3. **Jalur pooling dan tampilan:** filter `U_FM`, `U_AGP`, `U_POOL`, `U_RES`, `U_DISP`.
4. **Isi per modul (opsional, buat tabel/penjelasan tiap blok):** masuk ke `U_MAC`, `U_RELU`, `U_POOL`, `U_AGC` satu per satu.
5. **Diagram state FSM (bonus):** **Tools > Netlist Viewers > State Machine Viewer**, pilih `fsm_global` -> diagram state IDLE, LOAD_KERNEL, LOAD_IMAGE, CONV, POOL, DONE plus tabel transisinya.
   Ini cuma muncul kalau Quartus mengenali FSM-nya; kalau kosong, jalankan full compile (Ctrl+L) dulu.

Catatan: `image_mem`, `fm_mem`, dan `result_mem` di RTL Viewer bisa muncul sebagai blok RAM (`altsyncram`) atau sebagai deretan register,
tergantung cara Quartus menginfer memorinya. Dua-duanya normal.

## Kalau mau compile penuh / program board

1. Pastikan device dan pin di `.qsf` sudah sesuai board.
2. **Processing > Start Compilation** (Ctrl+L).
3. Cek **TimeQuest/Timing Analyzer**: Fmax harus di atas 50 MHz.
4. **Tools > Programmer** > pilih `output_files/cnn_accel.sof` > Start.

File hasil compile (`db/`, `incremental_db/`, `output_files/`, dll.) sudah di-ignore, jangan di-commit.
