"""Tes akselerator CNN di board DE1: kirim 73 byte lewat RS-232, lalu
tampilkan apa yang HARUS muncul di HEX3..HEX0 untuk tiap tekanan KEY1 (NEXT).

Contoh:
    python de1_test.py --list                    # lihat port serial yang ada
    python de1_test.py --port COM5               # kirim vektor 'example'
    python de1_test.py --port COM5 --case identity
    python de1_test.py --dry-run                 # cek isi tanpa port serial

Vektor diambil dari tb/vectors/<case>_in.txt (73 byte: 9 kernel + 64 piksel)
dan hasil yang diharapkan dari tb/vectors/<case>_res.txt (dibuat golden_model.py,
sama dengan yang dipakai testbench simulasi).

Butuh: pip install pyserial
Setting UART: 57600 bps, 8 data bit, tanpa parity, 1 stop bit (8N1).
Baud 57600 dipakai karena kabel USB-RS232 CH340 gagal dibuka di 115200
(WinError 31). Nilai ini HARUS sama dengan BAUD_RATE di src/de1_top.vhd.
Kalau board diprogram dengan .sof lama (115200), pakai --baud 115200.
"""
import argparse
import os
import time

BAUD = 57600   # Sama dengan BAUD_RATE default di src/de1_top.vhd
VDIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tb", "vectors")


def read_ints(path):
    with open(path) as f:
        return [int(x) for x in f.read().split()]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", help="contoh: COM5 (Windows) atau /dev/ttyUSB0 (Linux)")
    ap.add_argument("--case", default="example", help="nama vektor di tb/vectors (default: example)")
    ap.add_argument("--baud", type=int, default=BAUD,
                    help=f"baud rate, harus sama dengan BAUD_RATE di de1_top.vhd (default: {BAUD})")
    ap.add_argument("--list", action="store_true", help="tampilkan daftar port serial")
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()

    if a.list:
        from serial.tools import list_ports
        for p in list_ports.comports():
            print(f"{p.device:12s} {p.description}")
        return

    data = read_ints(os.path.join(VDIR, f"{a.case}_in.txt"))
    res = read_ints(os.path.join(VDIR, f"{a.case}_res.txt"))
    if len(data) != 73 or any(not 0 <= b <= 255 for b in data):
        raise SystemExit(f"{a.case}_in.txt harus 73 bilangan 0-255, ditemukan {len(data)}")
    if len(res) != 9:
        raise SystemExit(f"{a.case}_res.txt harus 9 nilai")

    kernel = [b - 256 if b > 127 else b for b in data[:9]]
    print(f"Kasus   : {a.case}")
    print(f"Kernel  : {kernel}  (byte ke-1..9, signed)")
    print(f"Piksel  : 64 byte (byte ke-10..73)")

    if not a.dry_run:
        if not a.port:
            raise SystemExit("Isi --port (lihat --list), atau pakai --dry-run.")
        import serial  # pyserial
        with serial.Serial(a.port, a.baud, bytesize=8, parity="N", stopbits=1, timeout=1) as s:
            s.write(bytes(data))
            s.flush()
            time.sleep(0.05)
        print(f"Terkirim 73 byte ke {a.port} @ {a.baud} 8N1.")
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
