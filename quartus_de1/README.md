# Program akselerator CNN ke board DE1

Folder ini project Quartus khusus board **Altera/Terasic DE1** (chip **Cyclone II EP2C20F484C7**, clock 50 MHz).
Project `quartus/` yang lama tetap dipakai buat RTL Viewer / gambar laporan, jangan dihapus.

> **Gak punya kabel USB-RS232?** Pakai varian demo di [`../quartus_de1_demo/`](../quartus_de1_demo/README.md): gambar ditanam di FPGA, tanpa UART dari PC, compile + program lewat command line.

| File | Isi |
|---|---|
| `cnn_accel_de1.qpf` | File project, ini yang dibuka |
| `cnn_accel_de1.qsf` | Device EP2C20F484C7, top-level `de1_top`, 14 file VHDL, 53 pin |
| `cnn_accel_de1.sdc` | Clock 50 MHz + false path untuk tombol/LED/UART |
| `../src/de1_top.vhd` | Wrapper board. `top_module` dan 12 modul lain **tidak diubah**. Baud UART diatur di sini (`BAUD_RATE`, default **57600**) |

> **Baud rate sekarang 57600** (dulu 115200). Kabel USB-RS232 CH340 yang kami pakai gagal dibuka di 115200
> (`PermissionError ... WinError 31`), tapi lancar di 57600. Kalau board masih berisi `.sof` lama (115200),
> **compile ulang dan program ulang** dulu (bagian 2 dan 3), atau sementara pakai `--baud 115200`.

## Pemetaan I/O di board

| Fungsi | Komponen DE1 | Pin FPGA | Polaritas |
|---|---|---|---|
| Clock 50 MHz | CLOCK_50 | L1 | - |
| RESET | KEY0 (tombol paling kanan) | R22 | ditekan = 0 |
| NEXT | KEY1 | R21 | ditekan = 0 |
| LED RX | LEDG0 | U22 | 1 = nyala |
| LED DONE | LEDG1 | U21 | 1 = nyala |
| Indeks hasil (0-8) | HEX3 (digit paling kiri) | F4 D5 D6 J4 L8 F3 D4 | segmen 0 = nyala |
| Ratusan / puluhan / satuan | HEX2 / HEX1 / HEX0 | lihat `.qsf` | segmen 0 = nyala |
| Data dari PC | UART_RXD (port RS-232 DB9) | F14 | idle 1 |
| (tidak dipakai, idle 1) | UART_TXD | G12 | |

Sumber pin dan polaritas: *DE1 User Manual v1.0.17* (Terasic), Tabel 4.2 KEY, 4.3 LED, 4.4 HEX, 4.5 clock, 4.9 RS-232.

### Kenapa butuh wrapper `de1_top`?
- `display_unit` keluarin `an` + `seg` (7-seg **multiplex**, satu digit nyala gantian ~1 kHz).
  DE1 **gak punya** pin anode: tiap digit HEX0-HEX3 punya 7 pin segmen sendiri.
  Wrapper nyimpen pola `seg` ke register digit yang lagi aktif (`an(i) = 0`), jadi tampilan HEX statis.
- `led_rx` di kode aktif rendah (`LED_ACTIVE_LOW = true`), LEDG DE1 aktif tinggi, jadi dibalik di wrapper.
- KEY DE1 aktif rendah, sama dengan `rst_btn`/`next_btn`, jadi langsung disambung.
- Segmen HEX DE1 aktif rendah dengan urutan bit 0 = a ... bit 6 = g, sama dengan LUT `display_unit`.

Simulasi wrapper ada di `tb/tb_de1_top.vhd` (ikut `tb/run_all.sh`): kirim vektor `example` lewat UART_RXD
di **57600 bps** (dan `identity` di 115200 untuk cek generic), cek LEDG0/LEDG1, cek HEX statis untuk kesembilan hasil pakai KEY1, lalu KEY0 reset. **LULUS**.

---

## 1. Install Quartus II 13.0sp1 Web Edition

Quartus Prime 24.1 (yang dipakai buat RTL Viewer) **gak bisa** compile Cyclone II. Versi terakhir yang dukung
Cyclone II adalah **Quartus II 13.0 Service Pack 1** (gratis, Web Edition). Bisa diinstal berdampingan dengan 24.1.

1. Buka situs download Altera/Intel FPGA, cari **"Quartus II Web Edition 13.0sp1 Windows"**.
2. Tab **Individual Files**, download:
   - `QuartusSetupWeb-13.0.1.232.exe` (software)
   - `cyclone_web-13.0.1.232.qdz` (device support **Cyclone II**, III, IV)
   - (opsional) `ModelSimSetup-13.0.1.232.exe` kalau mau ModelSim-Altera lama, gak wajib.
3. Taruh `.exe` dan `.qdz` di **folder yang sama**, jalankan `.exe`. Di layar pemilihan device,
   pastikan **Cyclone II** tercentang. Install ke misalnya `C:\altera\13.0sp1`.
4. Driver USB-Blaster: colok kabel USB board (port **USB Blaster** di DE1), nyalain board (tombol merah POWER).
   Kalau di Device Manager muncul *USB-Blaster* tanpa driver: klik kanan > Update driver >
   Browse > `C:\altera\13.0sp1\quartus\drivers\usb-blaster`.

## 2. Buka project dan compile

1. Quartus II 13.0sp1 > **File > Open Project** > `quartus_de1/cnn_accel_de1.qpf`.
2. Cek **Assignments > Device**: Family *Cyclone II*, device *EP2C20F484C7*.
3. Project Navigator tab **Files**: harus ada 14 file `.vhd` (13 modul + `de1_top.vhd`). Hierarchy: top = `de1_top`.
4. **Processing > Start Compilation** (Ctrl+L). Tunggu sampai *Full Compilation was successful*.
5. Cek hasil:
   - **Compilation Report > Fitter > Resource Section**: jumlah LE, register, memory bits (catat buat laporan).
   - **TimeQuest Timing Analyzer > Slow Model > Fmax Summary**: Fmax `CLOCK_50` harus **> 50 MHz**
     dan *Setup slack* positif (tidak merah).
   - **Assignments > Pin Planner**: pin harus sesuai tabel di atas.
6. File hasil: `quartus_de1/output_files/cnn_accel_de1.sof`.

## 3. Program ke board (JTAG)

1. Switch **RUN/PROG** di sisi kiri board ke **RUN**. (PROG cuma buat mode AS / simpan permanen ke EPCS.)
2. **Tools > Programmer**. *Hardware Setup* > pilih **USB-Blaster [USB-0]**. Mode: **JTAG**.
3. Kalau `.sof` belum ada di daftar: **Add File** > `output_files/cnn_accel_de1.sof`.
4. Centang **Program/Configure**, klik **Start**. Progress harus 100% (Successful).
5. Program JTAG hilang kalau board dimatikan. Tinggal program ulang.

Setelah diprogram: HEX3..HEX0 menampilkan `0000`, LEDG0 dan LEDG1 mati.

## 4. Sambung UART ke PC

- Port **RS-232** DE1 itu konektor DB9. Laptop biasanya gak punya port serial, jadi pakai **kabel USB-to-RS232**.
  Colok ke DB9 DE1, cek nomor COM di Device Manager > *Ports (COM & LPT)*.
- Kalau LEDG0 gak nyala sama sekali setelah kirim data, kemungkinan kabelnya butuh **null-modem** (TX-RX disilang)
  atau sebaliknya. Coba tambah/lepas adapter null-modem.
- Setting: **57600 bps, 8 data bit, no parity, 1 stop bit (8N1)**, tanpa flow control.

### Ganti baud rate (kalau perlu)

Buka `src/de1_top.vhd`, cari baris ini di bagian `generic`:

```vhdl
BAUD_RATE   : integer := 57600       -- Pilihan: 9600, 57600, 115200 (harus sama dengan PC)
```

Ganti angkanya (misal `9600` atau `115200`), simpan, lalu **compile ulang dan program ulang** (bagian 2 dan 3).
Pembagi clock dihitung otomatis dari clock 50 MHz:

| BAUD_RATE | Siklus clock per bit | Galat |
|---|---|---|
| 9600 | 5208 | 0,01% |
| 57600 (default) | 868 | 0,01% |
| 115200 | 434 | 0,01% |

Angka `--baud` di script Python **harus sama** dengan `BAUD_RATE` yang di-compile.

## 5. Checklist tes di board

Install `pyserial` dulu: `pip install pyserial`. Dari folder repo:

```
python python/de1_test.py --list                 # cari nama port, misal COM5
python python/de1_test.py --port COM5            # kirim vektor 'example' di 57600 (default)
python python/de1_test.py --port COM5 --baud 57600   # sama, baud ditulis jelas
```

Script ngirim 73 byte (9 kernel + 64 piksel) dari `tb/vectors/example_in.txt` lalu nampilin tabel yang harus muncul.
Untuk vektor `example` (kernel `[0,0,2,0,-1,0,2,-1,0]`):

| Langkah | HEX3 | HEX2 HEX1 HEX0 | Lulus? |
|---|---|---|---|
| Setelah kirim, LEDG0 (RX) nyala tetap | | | ☐ |
| LEDG1 (DONE) nyala | | | ☐ |
| Awal | 0 | 0 8 6 | ☐ |
| KEY1 1x | 1 | 0 8 6 | ☐ |
| KEY1 2x | 2 | 0 7 5 | ☐ |
| KEY1 3x | 3 | 0 6 4 | ☐ |
| KEY1 4x | 4 | 0 8 4 | ☐ |
| KEY1 5x | 5 | 1 1 1 | ☐ |
| KEY1 6x | 6 | 0 6 4 | ☐ |
| KEY1 7x | 7 | 1 1 1 | ☐ |
| KEY1 8x | 8 | 0 9 7 | ☐ |
| KEY1 9x (balik ke awal) | 0 | 0 8 6 | ☐ |
| Kirim data lagi saat DONE: tampilan gak berubah | 0 | 0 8 6 | ☐ |
| KEY0 (RESET): LEDG0 dan LEDG1 mati, HEX3 = 0 | 0 | | ☐ |
| Setelah RESET, kirim `--case identity`: hasil sesuai tabel script | | | ☐ |

Catatan:
- Kirim 73 byte cuma ~13 ms (di 57600), jadi kedip LEDG0 (100 ms) gak sempat kelihatan, langsung nyala tetap.
  Kedipnya kelihatan kalau data datang pelan/sebagian (misal kirim manual byte per byte dari terminal).
- Kalau DONE nyala tapi angka salah: cek urutan byte (kernel dulu, baru piksel) dan baud rate.
- Kalau muncul `PermissionError(13, 'A device attached to the system is not functioning.', None, 31)`:
  kabel USB-RS232 gak sanggup di baud itu. Pakai 57600 (default), jangan `--baud 115200`.
- Kalau gak ada respon sama sekali: cek nomor COM, kabel (null-modem), switch RUN, dan program ulang `.sof`.
- Vektor lain yang tersedia: `anak_ayam` (gambar PNG demo/contoh/anak_ayam.png, hasil 139 032 011 090 119 029 167 038 135), `identity`, `mixed`, `seed1`, `seed2`, `seed3`, `max_pos`, `max_neg`, dll (lihat `tb/vectors/`).
  Sebelum ganti vektor, tekan **KEY0 (RESET)** dulu.

## 6. Coba gambar baru sendiri (PNG/JPG)

Selain vektor di `tb/vectors/`, kamu bisa kirim gambar apa saja (foto HP, gambar dari internet).
Script mengubahnya jadi grayscale, memperkecil ke 8x8, membagi tiap piksel dengan `--skala`
(default 6, jadi nilainya 0..42 supaya hasil tidak mentok 255), lalu mengirim 73 byte
(9 kernel + 64 piksel). Hasil yang harus muncul di HEX dihitung dengan golden model yang sama
(konvolusi 3x3 -> ReLU + saturasi -> max pooling 2x2).

Langkah di Windows PowerShell, dari folder repo:

```
py -m pip install pillow pyserial
py python/de1_test.py --image C:\Users\kamu\Pictures\foto.jpg --dry-run    # cek dulu, belum kirim
py python/de1_test.py --list                                                # cari nomor COM
py python/de1_test.py --port COM5 --image C:\Users\kamu\Pictures\foto.jpg   # kirim ke board
```

Tips:
- Tekan **KEY0 (RESET)** di board sebelum kirim gambar baru.
- Path ada spasi? Pakai tanda kutip: `--image "C:\Users\kamu\Pictures\foto saya.jpg"`.
- Ganti kernel (9 angka, baris demi baris, -128..127). Kalau diawali minus, pakai `=` dan tanda kutip:
  `--kernel="-1,-1,-1,-1,8,-1,-1,-1,-1"`. Default `0,-1,0,-1,4,-1,0,-1,0` (deteksi tepi).
- Semua hasil 0? Coba `--balik` (objek gelap di latar putih) atau `--normal` (gambar pucat).
- Semua hasil 255? Naikkan `--skala`, misal `--skala 10`.
- `--pratinjau hasil.png` menyimpan gambar perbandingan asli | 8x8 | ReLU | hasil 3x3.
- `--simpan nama_saya` menulis `tb/vectors/nama_saya_in.txt` dan `_res.txt`, jadi lain kali cukup `--case nama_saya`.

Contoh yang sudah dicek cocok dengan `demo/contoh/anak_ayam_hasil.txt`:

```
py python/de1_test.py --image demo/contoh/anak_ayam.png --kernel="-1,-1,-1,-1,8,-1,-1,-1,-1" --skala 4 --normal --balik --dry-run
```

Hasilnya 139 032 011 090 119 029 167 038 135 (HEX2..0 untuk indeks 0..8).
