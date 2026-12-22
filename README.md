# Akselerator Konvolusi 2D + ReLU + Max Pooling di FPGA (Kelompok 33)

Tugas besar EL2002 Sistem Digital, Teknik Elektro, STEI ITB.
Satu lapisan CNN kecil: citra 8x8 (8-bit) -> konvolusi 3x3 -> ReLU + saturasi 0..255 -> max pooling 2x2 -> peta fitur 3x3, ditampilkan di seven segment. Data dikirim dari PC lewat UART (8N1, 73 byte: 9 kernel + 64 piksel). Di board DE1 (`de1_top`) baud default **57600** (generic `BAUD_RATE`, bisa diganti), di `top_module` 115200. Target awal: Altera Cyclone IV; implementasi akhir di board DE1 (Cyclone II EP2C20F484C7), clock 50 MHz.

## Anggota

| NIM | Nama | Kode |
|---|---|---|
| 13225085 | Nicholas A. H. Hutapea | A |
| 13225091 | Irham Fikri | C |
| 13225097 | Alexander Abie Kuntara | B |

## Struktur folder

```
src/       desain VHDL (satu file = satu entity = satu pemilik)
tb/        testbench (tb_<modul>.vhd), mulai dari tb_template.vhd
python/    golden_model.py (acuan hasil) dan send_uart.py (pengirim 73 byte)
quartus/   file project Quartus (.qpf, .qsf), hanya diedit anggota C
quartus_de1/ project board DE1 (Cyclone II, Quartus II 13.0sp1), lihat quartus_de1/README.md
docs/      draft laporan, gambar, spreadsheet pembagian tugas
```

## Pemilik modul

| Modul | Pemilik | Kontrak port (Bab II) |
|---|---|---|
| uart_rx, kernel_reg, image_mem, addr_gen_conv, mac_unit, relu_sat | A | Tabel 2.4 - 2.9 |
| fm_mem, addr_gen_pool, pool_unit, result_mem, display_unit | B | Tabel 2.10 - 2.14 |
| fsm_global, top_module, tb top level, python/, quartus/ | C | Tabel 2.3, 2.15 - 2.18 |

Detail bobot, status, dan kasus uji ada di `docs/Pembagian_Tugas_VHDL_Kelompok33.xlsx`.

## Konvensi

- Reset aktif rendah (`rst = '0'`), satu clock 50 MHz untuk semua modul.
- Port mengikuti tabel I/O Bab II. Jangan ubah nama, lebar, atau tipe port tanpa kesepakatan seluruh anggota.
- Nama file = nama entity. Komentar bahasa Indonesia.
- Tiap modul punya testbench dengan kasus batas (bukan hanya kondisi ideal).

## Cara kerja dengan Git

```
git pull
git checkout -b feat/<modul>
git add src/<modul>.vhd tb/tb_<modul>.vhd
git commit -m "<modul>: deskripsi singkat"
git push -u origin feat/<modul>
```

Buka Pull Request ke `main` dan minta satu anggota lain mereview. Jangan edit file orang lain tanpa memberi tahu grup. Jangan commit hasil kompilasi (sudah diatur `.gitignore`).

## Menjalankan Python

```
pip install numpy pyserial
python python/golden_model.py --seed 1    # tulis python/out/test_vector.txt dan expected.txt
python python/send_uart.py --dry-run      # cek isi 73 byte tanpa port serial
python python/send_uart.py --port COM3    # kirim ke FPGA
```

Bandingkan 9 angka di seven segment (indeks + nilai) dengan `python/out/expected.txt`. Hasil harus sama persis.

Untuk board DE1 dan gambar sendiri (PNG/JPG), pakai `python/de1_test.py --image foto.jpg` (butuh `py -m pip install pillow pyserial`). Langkahnya ada di [`quartus_de1/README.md`](quartus_de1/README.md) bagian 6.

## Catatan kontrak yang perlu disinkronkan dengan Bab II

Skeleton mengikuti tabel I/O Bab II dengan tiga penyesuaian yang perlu dicatat di laporan:

1. `conv_run` dan `pool_run` adalah keluaran `fsm_global` (masukan Tabel 2.7 dan 2.11), tetapi belum tercantum di Tabel 2.3.
2. `mac_cnt` dan `pool_cnt` adalah masukan `fsm_global` untuk penjadwalan siklus (dijelaskan di teks FSM, belum di Tabel 2.3).
3. `kernel_reg` dan `image_mem` tidak punya masukan `clr_all` (sesuai Tabel 2.5 dan 2.6). Counter tulisnya dibersihkan oleh `rst`, yang berasal dari tombol RESET.

## Cek di laptop (untuk dosen/penguji)

| Perintah | Fungsi |
|---|---|
| `py python\cek_referensi.py` | Golden model dibandingkan dengan rumus manual, SciPy `signal.correlate2d`, dan PyTorch `conv2d`/`max_pool2d` (jika terinstal) pada semua vektor `tb/vectors`, kernel standar Wikipedia, dan 1000 data acak. |
| `py python\uji_dosen.py` | Masukkan kernel 3x3 dan citra 8x8 sendiri (atau `--acak`, `--gambar foto.png`). Menampilkan konvolusi 6x6, ReLU, dan hasil 3x3. |
| `py python\uji_dosen.py --acak --sim modelsim` | Sama, lalu menjalankan testbench top level di ModelSim (`vsim` di PATH) dan menampilkan hasil RTL di laptop (`--sim ghdl` untuk GHDL). |
| `py python\uji_dosen.py --port COM5` | Kirim ke board DE1 dan baca balik 9 hasil lewat UART TX (tekan KEY0 dulu). |

Hasil di board juga dikirim balik ke PC: modul `src/result_tx.vhd` (di dalam `top_module`) mengintip penulisan `result_mem`, lalu saat DONE mengirim 9 byte hasil (indeks 0..8) lewat `UART_TXD` (8N1, baud sama dengan RX). Jadwal FSM dan modul lain tidak berubah. `python/de1_test.py` juga otomatis membaca balasan ini. Board harus diprogram ulang dengan `quartus_de1` versi ini agar fitur ini aktif.

## Paket verifikasi untuk dosen

Folder [`verifikasi/`](verifikasi/README.md): aplikasi jendela `uji_fpga.py` (input di laptop, kirim ke FPGA, hasil balik dibandingkan otomatis), 118 test vector dari sumber publik (d2l.ai, Wikipedia, dataset UCI) dengan output acuan yang dicek silang 3 cara, testbench `tb/tb_verifikasi.vhd` yang menjalankan semua test vector di RTL lengkap, dan skrip ModelSim untuk semua modul.

## Simulasi

Semua testbench (per modul dan top level vs golden model) bisa dijalankan sekaligus dengan `./tb/run_all.sh` (butuh GHDL dan Python + NumPy). Detail ada di [`tb/README.md`](tb/README.md).

## Status

Seluruh 13 modul di `src/` sudah terimplementasi dan lulus simulasi GHDL: testbench per modul untuk 23 kasus batas di sheet "Kasus Uji" dan simulasi top level end-to-end lewat UART yang cocok dengan `golden_model.py` pada 13 test vector. Belum dicek di Quartus.
