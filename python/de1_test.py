"""Tes akselerator CNN di board DE1: kirim 73 byte lewat RS-232, lalu
tampilkan apa yang HARUS muncul di HEX3..HEX0 untuk tiap tekanan KEY1 (NEXT).

Contoh:
    python de1_test.py --list                    # lihat port serial yang ada
    python de1_test.py --port COM5               # kirim vektor 'example'
    python de1_test.py --port COM5 --case identity
    python de1_test.py --dry-run                 # cek isi tanpa port serial

Gambar baru sendiri (PNG/JPG apa saja, butuh Pillow):
    python de1_test.py --image foto.jpg --dry-run          # cek dulu hasilnya
    python de1_test.py --port COM5 --image foto.jpg        # kirim ke board
    python de1_test.py --port COM5 --image foto.jpg --kernel="1,0,-1,2,0,-2,1,0,-1"
    Gambar diubah ke grayscale, diperkecil ke 8x8, lalu tiap piksel dibagi --skala
    (default 6 -> 0..42) supaya hasil konvolusi tidak mentok 255. Kernel default
    deteksi tepi "0,-1,0,-1,4,-1,0,-1,0". Kalau kernel diawali minus tulis pakai "=".
    Opsi --normal (regangkan kontras), --balik (tukar terang/gelap),
    --pratinjau hasil.png (simpan gambar perbandingan), --simpan NAMA (tulis
    tb/vectors/NAMA_in.txt dan NAMA_res.txt supaya bisa dipakai lagi lewat --case NAMA).
    Prosesnya sama dengan python/make_demo_image.py --png, dan hasil yang diharapkan
    dihitung dengan golden model yang sama (konvolusi 3x3 -> ReLU+saturasi -> max pool 2x2).

Board yang diprogram dengan result_tx mengirim 9 hasil balik ke PC; skrip ini
membacanya dan menampilkan tabel Golden vs Board (COCOK/BEDA).

Vektor diambil dari tb/vectors/<case>_in.txt (73 byte: 9 kernel + 64 piksel)
dan hasil yang diharapkan dari tb/vectors/<case>_res.txt (dibuat golden_model.py,
sama dengan yang dipakai testbench simulasi).

Butuh: py -m pip install pyserial pillow   (pillow cuma untuk --image)
Setting UART: 57600 bps, 8 data bit, tanpa parity, 1 stop bit (8N1).
Baud 57600 dipakai karena kabel USB-RS232 CH340 gagal dibuka di 115200
(WinError 31). Nilai ini HARUS sama dengan BAUD_RATE di src/de1_top.vhd.
Kalau board diprogram dengan .sof lama (115200), pakai --baud 115200.
"""
import argparse
import os
import sys
import time

BAUD = 57600   # Sama dengan BAUD_RATE default di src/de1_top.vhd
VDIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tb", "vectors")


def read_ints(path):
    with open(path) as f:
        return [int(x) for x in f.read().split()]


def dari_gambar(a):
    """Gambar -> 73 byte + 9 hasil golden model. Pakai fungsi make_demo_image.py
    supaya pengolahan gambar dan hitungannya sama persis dengan mode demo."""
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import make_demo_image as m

    if not os.path.isfile(a.image):
        raise SystemExit(f"File gambar tidak ditemukan: {a.image}")
    try:
        k = m.angka(a.kernel)
    except ValueError:
        raise SystemExit(f"--kernel harus 9 angka dipisah koma, dapat {a.kernel!r}")
    if len(k) != 9:
        raise SystemExit(f"--kernel harus 9 angka, dapat {len(k)}")
    ker = [k[0:3], k[3:6], k[6:9]]
    img = m.baca_png(a.image, max(1, a.skala), a.balik, a.normal)
    m.cek(ker, img)
    conv = m.konvolusi(ker, img)
    fm = m.relu(conv)
    res = m.pooling(fm)

    print(f"Gambar  : {a.image}  (skala {max(1, a.skala)}"
          + (", normal" if a.normal else "") + (", balik" if a.balik else "") + ")")
    m.cetak_matriks("Gambar 8x8 yang dikirim (nilai piksel):", img, 3)
    m.cetak_ascii(img)
    m.cetak_matriks("Konvolusi 6x6 (sebelum ReLU):", conv, 5)
    m.cetak_matriks("ReLU + saturasi 0..255:", fm, 3)
    m.cetak_matriks("Max pooling -> 3x3 (yang tampil di HEX):", [res[0:3], res[3:6], res[6:9]], 3)
    if all(v == 0 for v in res):
        print("PERINGATAN: semua hasil 0. Coba --balik, --normal, atau kernel lain.")
    elif all(v == 255 for v in res):
        print("PERINGATAN: semua hasil 255 (jenuh). Coba --skala lebih besar, misal --skala 10.")
    print()

    data = [v & 0xFF for r in ker for v in r] + [v for r in img for v in r]
    if a.pratinjau:
        m.simpan_pratinjau(a.pratinjau, a.image, img, fm, res)
        print(f"Pratinjau disimpan: {a.pratinjau}")
    if a.simpan:
        for akhir, isi in (("_in", data), ("_res", res)):
            path = os.path.join(VDIR, f"{a.simpan}{akhir}.txt")
            with open(path, "w", encoding="utf-8", newline="\n") as f:
                f.write("\n".join(str(v) for v in isi) + "\n")
        print(f"Disimpan: tb/vectors/{a.simpan}_in.txt dan _res.txt (pakai lagi: --case {a.simpan})")
    return data, res


def tampil_balikan(balik, res):
    """Bandingkan 9 byte yang dikirim balik board dengan golden model."""
    print()
    if not balik:
        print("Tidak ada balasan dari board (bitstream lama tanpa result_tx, kabel TX tidak")
        print("tersambung, atau board belum di-RESET sehingga data diabaikan). Cek di HEX.")
        return
    print("Hasil yang DIKIRIM BALIK board lewat UART (dibaca di laptop):")
    print("  Indeks  Golden  Board  Status")
    cocok = 0
    for i, e in enumerate(res):
        b = balik[i] if i < len(balik) else None
        ok = b == e
        cocok += ok
        print(f"    {i}      {e:3d}    {'---' if b is None else f'{b:3d}'}   {'COCOK' if ok else 'BEDA'}")
    print(f"  {cocok}/9 cocok" + ("  -> BENAR (error 0)" if cocok == 9 else ""))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", help="contoh: COM5 (Windows) atau /dev/ttyUSB0 (Linux)")
    ap.add_argument("--case", default="example", help="nama vektor di tb/vectors (default: example)")
    ap.add_argument("--baud", type=int, default=BAUD,
                    help=f"baud rate, harus sama dengan BAUD_RATE di de1_top.vhd (default: {BAUD})")
    ap.add_argument("--list", action="store_true", help="tampilkan daftar port serial")
    ap.add_argument("--dry-run", action="store_true", help="hitung dan tampilkan saja, tidak kirim")
    g = ap.add_argument_group("gambar baru (--image)")
    g.add_argument("--image", metavar="FILE", help="PNG/JPG apa saja, dipakai sebagai ganti --case")
    g.add_argument("--kernel", default="0,-1,0,-1,4,-1,0,-1,0",
                   help='9 bobot -128..127 (default deteksi tepi). Diawali minus: --kernel="-1,..."')
    g.add_argument("--skala", type=int, default=6,
                   help="pembagi piksel (default 6 -> 0..42; 1 = 0..255 apa adanya)")
    g.add_argument("--normal", action="store_true", help="regangkan kontras ke 0..255 dulu")
    g.add_argument("--balik", action="store_true", help="balik terang/gelap (objek gelap di latar putih)")
    g.add_argument("--pratinjau", metavar="FILE.png", help="simpan gambar asli | 8x8 | ReLU | hasil 3x3")
    g.add_argument("--simpan", metavar="NAMA", help="tulis tb/vectors/NAMA_in.txt dan NAMA_res.txt")
    a = ap.parse_args()

    if a.list:
        from serial.tools import list_ports
        for p in list_ports.comports():
            print(f"{p.device:12s} {p.description}")
        return

    if a.image:
        data, res = dari_gambar(a)
        nama = os.path.basename(a.image)
    else:
        data = read_ints(os.path.join(VDIR, f"{a.case}_in.txt"))
        res = read_ints(os.path.join(VDIR, f"{a.case}_res.txt"))
        nama = a.case
    if len(data) != 73 or any(not 0 <= b <= 255 for b in data):
        raise SystemExit(f"{nama}: harus 73 bilangan 0-255, ditemukan {len(data)}")
    if len(res) != 9:
        raise SystemExit(f"{nama}: hasil harus 9 nilai")

    kernel = [b - 256 if b > 127 else b for b in data[:9]]
    print(f"Kasus   : {nama}")
    print(f"Kernel  : {kernel}  (byte ke-1..9, signed)")
    print(f"Piksel  : 64 byte (byte ke-10..73)")

    if not a.dry_run:
        if not a.port:
            raise SystemExit("Isi --port (lihat --list), atau pakai --dry-run.")
        import serial  # pyserial
        with serial.Serial(a.port, a.baud, bytesize=8, parity="N", stopbits=1, timeout=2) as s:
            s.reset_input_buffer()
            s.write(bytes(data))
            s.flush()
            print(f"Terkirim 73 byte ke {a.port} @ {a.baud} 8N1.")
            # Board (bitstream dengan result_tx) mengirim balik 9 hasil lewat UART_TXD saat DONE
            balik = list(s.read(9))
        tampil_balikan(balik, res)
    else:
        print("Dry run: tidak ada yang dikirim.")

    print()
    print("Yang harus terlihat di board:")
    print("  LEDG0 (RX)   : NYALA TETAP (73 byte cuma ~13 ms di 57600, kedipnya gak sempat kelihatan)")
    print("  LEDG1 (DONE) : NYALA")
    print()
    print("  Tekan KEY1   HEX3 HEX2 HEX1 HEX0")
    for i, v in enumerate(res):
        tekan = "awal" if i == 0 else f"{i}x"
        d = f"{v:03d}"
        print(f"  {tekan:9s}    {i}    {d[0]}    {d[1]}    {d[2]}")
    print(f"  9x           0    (kembali ke awal)")
    print()
    print("Tekan KEY0 (RESET): LEDG0 dan LEDG1 mati, siap terima 73 byte baru.")


if __name__ == "__main__":
    main()
