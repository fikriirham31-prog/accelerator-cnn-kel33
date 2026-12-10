# Demo DE1 tanpa kabel UART

Varian project buat board **DE1 (Cyclone II EP2C20F484C7)** kalau **gak punya kabel USB-RS232**.
Gambar + kernel (73 byte) **ditanam di dalam FPGA**, terus dikirim otomatis ke akselerator setelah board diprogram.
Project `quartus_de1/` yang pakai UART tetap ada dan gak diubah.

## Cara kerjanya

```
 demo_image_pkg.vhd (ROM 73 byte)
          |
   loader (FSM kecil) --serial 8N1 115200--> de1_top --> top_module (uart_rx, kernel_reg, image_mem, ...)
                                              (tidak diubah)        (tidak diubah)
```

- `src/de1_top_demo.vhd` isinya `de1_top` yang asli, plus FSM kecil ("loader") yang ngirim isi ROM
  sebagai sinyal UART, persis kayak yang dikirim PC. Jalurnya **di dalam chip**, bukan lewat port DB9.
- Jadi 13 modul inti **gak ada yang diubah**, dan `uart_rx` tetap ikut kepake di board.
  Yang gak teruji cuma bagian luar: konektor DB9, chip MAX232, dan kabel.
- Loader ngirim 60 ms setelah board diprogram, dan **ngirim ulang tiap KEY0 (RESET) dilepas**
  (nunggu 60 ms biar inti udah keluar dari reset yang di-debounce 20 ms).

## I/O di board

Sama persis dengan `quartus_de1`, plus dua LED merah buat loader:

| Fungsi | Komponen | Keterangan |
|---|---|---|
| RESET | KEY0 | Reset inti + kirim ulang gambar demo |
| NEXT | KEY1 | Indeks hasil berikutnya (0..8, balik ke 0) |
| LED RX | LEDG0 | Nyala tetap setelah 73 byte diterima |
| LED DONE | LEDG1 | Konvolusi + pooling selesai |
| Loader kirim | LEDR0 | Nyala ~7 ms, kemungkinan gak kelihatan |
| Loader selesai | LEDR1 | Nyala tetap setelah 73 byte terkirim |
| Indeks | HEX3 | 0..8 |
| Nilai | HEX2 HEX1 HEX0 | Ratusan, puluhan, satuan |
| UART_RXD / TXD | DB9 | Gak dipakai (RXD diabaikan, TXD idle 1) |

## 1. Ganti gambar (opsional)

Gambar bawaan = vektor uji `example`. Mau pakai gambar sendiri:

1. Edit `demo/gambar_demo.txt`: bagian `KERNEL` (3x3, angka -128..127) dan `GAMBAR` (8x8, angka 0..255).
2. Dari folder repo jalanin:
   ```
   python python/make_demo_image.py
   ```
   Skrip nulis ulang `src/demo_image_pkg.vhd` dan `demo/hasil_diharapkan.txt`,
   terus nampilin 9 angka yang harus muncul di HEX. Gak butuh numpy.
3. Compile ulang (langkah 2). Tiap ganti gambar **wajib compile ulang**, karena gambarnya bagian dari hardware.

Sumber lain:
```
python python/make_demo_image.py --vektor tb/vectors/identity_in.txt          # salah satu vektor uji
```

### Pakai gambar PNG/JPG sendiri

Contoh siap pakai ada di `demo/contoh/` (tanda plus, smiley, anak ayam), lengkap sama HEX yang diharapkan.

1. Sekali aja: `pip install pillow`
2. Taruh gambar lu di `demo/contoh/`, misal `demo/contoh/gambarku.png`.
3. Cek dulu tanpa ngubah apa-apa (`--cek`), plus simpan pratinjau biar kelihatan jadi 8x8-nya kayak apa:
   ```
   python python/make_demo_image.py --png demo/contoh/gambarku.png --cek --pratinjau demo/contoh/gambarku_pratinjau.png
   ```
   Skrip nampilin gambar 8x8, konvolusi 6x6, ReLU, pooling 3x3, dan 9 angka HEX.
   Buka file pratinjau-nya: gambar asli | 8x8 yang dikirim | ReLU 6x6 | hasil 3x3.
4. Kalau hasilnya oke, jalanin lagi **tanpa** `--cek` biar `src/demo_image_pkg.vhd` dan `demo/hasil_diharapkan.txt` ditulis:
   ```
   python python/make_demo_image.py --png demo/contoh/gambarku.png
   ```
5. Compile + program: `compile_dan_program.bat` (langkah 2 dan 3 di bawah).
6. Di board: tiap tekan KEY1, HEX3 = indeks 0..8, HEX2..0 harus sama dengan baris
   `KEY1 Nx -> N nilai` di output skrip (juga ada di `demo/hasil_diharapkan.txt`, satu angka per baris, urut indeks 0..8).

Opsi buat `--png` (semuanya opsional):

| Opsi | Default | Fungsi |
|---|---|---|
| `--kernel="k0,...,k8"` | `0,-1,0,-1,4,-1,0,-1,0` (deteksi tepi) | 9 bobot -128..127, baris demi baris. Kalau diawali minus **wajib pakai `=`** |
| `--skala N` | 6 | Bagi nilai piksel (0..255 jadi 0..42). Kecilin kalau hasil banyak 000, gedein kalau banyak 255 |
| `--normal` | mati | Regangkan kontras (piksel tergelap 0, terang 255). Buat gambar pucat |
| `--balik` | mati | Tukar terang/gelap. Buat gambar gelap di latar terang |
| `--cek` | mati | Cuma hitung, gak nulis ke `src/` |
| `--pratinjau F.png` | - | Simpan gambar perbandingan |

Ingat: gambar diperkecil jadi 8x8, jadi detail kecil pasti hilang. Bagian transparan dianggap hitam.

**Balik ke gambar bawaan** (`086 086 075 064 084 111 064 111 097`): `python python/make_demo_image.py` tanpa argumen, terus compile ulang.

## 2. Compile lewat command line

GUI Quartus II 13 sering crash, jadi pakai CLI aja. Buka **Command Prompt** (bukan PowerShell juga bisa):

```
cd C:\Users\user\accelerator-cnn-kel33\quartus_de1_demo
compile_dan_program.bat compile
```

Atau manual (sesuaikan folder instal Quartus, `bin64` untuk Windows 64-bit, kalau gak ada pakai `bin`):

```
set QBIN=C:\altera\13.0sp1\quartus\bin64
"%QBIN%\quartus_sh" --flow compile cnn_accel_de1_demo
type output_files\cnn_accel_de1_demo.fit.summary
type output_files\cnn_accel_de1_demo.sta.summary
```

- Harus ada `Quartus II Full Compilation was successful. 0 errors`.
- `fit.summary`: jumlah logic element, register, memory bit (buat laporan).
- `sta.summary`: slack **Setup** harus positif. Kalau mau lihat Fmax:
  `"%QBIN%\quartus_sta" cnn_accel_de1_demo` lalu cek `output_files\cnn_accel_de1_demo.sta.rpt` bagian *Fmax Summary*.
- Warning soal `UART_RXD` gak dipakai itu normal.
- Hasil: `output_files\cnn_accel_de1_demo.sof`.

## 3. Program ke board

1. Colok USB-Blaster, nyalain board, switch **RUN/PROG** di **RUN**.
2. ```
   compile_dan_program.bat program
   ```
   atau manual:
   ```
   "%QBIN%\quartus_pgm" -l
   "%QBIN%\quartus_pgm" -c USB-Blaster -m JTAG -o "p;output_files\cnn_accel_de1_demo.sof"
   ```
   `-l` nampilin nama kabel. Kalau namanya beda (misal `USB-Blaster [USB-0]`), pakai nama itu di `-c "..."`.
3. `compile_dan_program.bat` tanpa argumen = compile terus langsung program.

## 4. Checklist di board (gambar bawaan `example`)

| Langkah | HEX3 | HEX2 HEX1 HEX0 | Lulus? |
|---|---|---|---|
| Habis diprogram: LEDR1, LEDG0, LEDG1 nyala | 0 | 0 8 6 | ☐ |
| KEY1 1x | 1 | 0 8 6 | ☐ |
| KEY1 2x | 2 | 0 7 5 | ☐ |
| KEY1 3x | 3 | 0 6 4 | ☐ |
| KEY1 4x | 4 | 0 8 4 | ☐ |
| KEY1 5x | 5 | 1 1 1 | ☐ |
| KEY1 6x | 6 | 0 6 4 | ☐ |
| KEY1 7x | 7 | 1 1 1 | ☐ |
| KEY1 8x | 8 | 0 9 7 | ☐ |
| KEY1 9x (balik ke awal) | 0 | 0 8 6 | ☐ |
| Tahan KEY0: LEDG0, LEDG1, LEDR1 mati | | | ☐ |
| Lepas KEY0: semua nyala lagi, hasil sama | 0 | 0 8 6 | ☐ |

Kalau gambar diganti, angka yang benar ada di `demo/hasil_diharapkan.txt` (dan di output skrip).

Kalau ada masalah:
- LEDR1 gak nyala: FPGA belum ke-program / clock gak jalan. Program ulang.
- LEDR1 nyala tapi LEDG1 (DONE) gak nyala: inti gak nerima data. Tekan-lepas KEY0 sekali.
- Angka beda dari tabel: pastiin `src/demo_image_pkg.vhd` sesuai gambar yang lu mau, terus compile ulang.

## Simulasi

`tb/tb_de1_top_demo.vhd` (ikut `./tb/run_all.sh`): power-up tanpa input, loader ngisi inti sendiri,
cek 9 hasil di HEX vs `demo/hasil_diharapkan.txt` pakai KEY1, terus KEY0 dan cek kirim ulang otomatis. **LULUS**.

## Buat laporan

Tulis aja jujur: pengujian di board pakai gambar yang ditanam di ROM karena gak ada kabel USB-RS232.
Data tetap masuk lewat `uart_rx` (serial 8N1 115200 dari loader internal), jadi seluruh datapath
dan kontrol teruji di hardware; yang cuma teruji lewat simulasi adalah jalur fisik dari PC (DB9/MAX232).
