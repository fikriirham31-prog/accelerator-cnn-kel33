"""Fasilitas input-output di LAPTOP untuk memeriksa akselerator CNN.

Dosen (atau siapa saja) memasukkan kernel 3x3 dan citra 8x8 sendiri, lalu laptop menampilkan:
  * citra, kernel, hasil konvolusi 6x6, ReLU+saturasi 6x6, dan hasil max pooling 3x3
    menurut golden model (kunci jawaban),
  * hasil RTL VHDL (simulasi ModelSim atau GHDL dari top_module yang sama dengan di FPGA), dan/atau
  * hasil dari board DE1 yang dikirim balik lewat UART (modul result_tx),
  * tabel perbandingan COCOK/BEDA per indeks.

Cara pakai (dari folder root repo):
    py python\\uji_dosen.py                                   menu interaktif
    py python\\uji_dosen.py --acak                            citra + kernel acak
    py python\\uji_dosen.py --kernel="-1,-1,-1,-1,8,-1,-1,-1,-1" --citra citra.txt
    py python\\uji_dosen.py --gambar foto.png                 gambar apa saja -> 8x8
    py python\\uji_dosen.py --vektor example                  pakai tb/vectors/example_in.txt
  Tambahan (boleh digabung):
    --sim modelsim   jalankan testbench top level di ModelSim (vsim harus ada di PATH)
    --sim ghdl       sama, pakai GHDL
    --port COM5      kirim 73 byte ke board DE1 dan baca 9 hasil balikan (tekan KEY0 dulu)

Format --citra: file teks berisi 64 bilangan 0..255 (dipisah spasi/koma/baris).
Vektor yang dipakai disimpan sebagai tb/vectors/dosen_in.txt, dosen_fm.txt, dosen_res.txt
(juga bisa dijalankan manual di ModelSim: do tb/bab3/run_top.do dosen).
"""
import argparse
import os
import re
import shutil
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
import golden_model as g  # noqa: E402

VDIR = os.path.join(ROOT, "tb", "vectors")
NAMA = "dosen"


def angka(teks):
    return [int(x) for x in re.findall(r"-?\d+", teks)]


def cetak(judul, m, w=4):
    print(judul)
    for r in m:
        print("   " + "".join(f"{int(v):{w}d}" for v in r))


def tanya_kernel():
    print("Kernel 3x3: ketik 9 bilangan bulat -128..127, baris demi baris (contoh: 0 -1 0 -1 4 -1 0 -1 0)")
    print("  atau tekan Enter untuk kernel deteksi tepi Laplacian (Wikipedia: edge detection).")
    while True:
        t = input("  kernel > ").strip()
        k = angka(t) if t else [0, -1, 0, -1, 4, -1, 0, -1, 0]
        if len(k) == 9 and all(-128 <= v <= 127 for v in k):
            return np.array(k).reshape(3, 3)
        print(f"  Harus 9 angka -128..127 (dapat {len(k)}). Coba lagi.")


def tanya_citra():
    print("Citra 8x8: ketik 8 baris, tiap baris 8 bilangan 0..255.")
    print("  Ketik 'acak' untuk citra acak 0..40, atau nama file .txt/.png.")
    t = input("  baris 1 / acak / file > ").strip()
    if t.lower() == "acak":
        return np.random.default_rng().integers(0, 41, (8, 8))
    if os.path.isfile(t):
        return dari_file(t)
    rows = [angka(t)]
    while len(rows) < 8:
        rows.append(angka(input(f"  baris {len(rows) + 1} > ")))
    flat = [v for r in rows for v in r]
    if len(flat) != 64 or any(not 0 <= v <= 255 for v in flat):
        raise SystemExit(f"Citra harus 64 angka 0..255 (dapat {len(flat)}).")
    return np.array(flat).reshape(8, 8)


def dari_file(path, skala=6, normal=False, balik=False):
    if path.lower().endswith((".png", ".jpg", ".jpeg", ".bmp", ".gif")):
        import make_demo_image as m
        return np.array(m.baca_png(path, max(1, skala), balik, normal))
    with open(path) as f:
        v = angka(f.read())
    if len(v) == 73:          # file vektor lengkap: buang 9 byte kernel
        v = v[9:]
    if len(v) != 64 or any(not 0 <= x <= 255 for x in v):
        raise SystemExit(f"{path}: harus 64 angka 0..255 (dapat {len(v)}).")
    return np.array(v).reshape(8, 8)


def tulis(nama, isi):
    with open(os.path.join(VDIR, nama), "w", newline="\n") as f:
        f.write("\n".join(str(int(v)) for v in isi) + "\n")


# ---------------------------------------------------------------- simulasi RTL
def sim_modelsim():
    vsim = shutil.which("vsim")
    if not vsim:
        raise SystemExit("vsim tidak ditemukan di PATH. Buka ModelSim lalu jalankan manual:\n"
                         "  do tb/bab3/compile.do\n  do tb/bab3/run_top.do dosen")
    do = ("do tb/bab3/compile.do; "
          f"vsim -t ns -gNAME={NAMA} -gVDIR=tb/vectors work.tb_top_module; run -all; quit -f")
    print("Menjalankan ModelSim (vsim -c), tunggu sekitar 10-60 detik ...")
    p = subprocess.run([vsim, "-c", "-do", do], cwd=ROOT, capture_output=True, text=True)
    return p.stdout + p.stderr


def sim_ghdl():
    gh = shutil.which("ghdl")
    if not gh:
        raise SystemExit("ghdl tidak ditemukan di PATH.")
    b = os.path.join(ROOT, "sim_build")
    os.makedirs(b, exist_ok=True)
    src = ("relu_sat mac_unit kernel_reg image_mem uart_rx addr_gen_conv fm_mem addr_gen_pool "
           "pool_unit result_mem display_unit fsm_global result_tx top_module").split()
    print("Menjalankan GHDL, tunggu sekitar 10-30 detik ...")
    for f in src:
        subprocess.run([gh, "-a", "--std=08", os.path.join(ROOT, "src", f + ".vhd")], cwd=b, check=True)
    subprocess.run([gh, "-a", "--std=08", os.path.join(ROOT, "tb", "tb_top_module.vhd")], cwd=b, check=True)
    subprocess.run([gh, "-e", "--std=08", "tb_top_module"], cwd=b, check=True)
    p = subprocess.run([gh, "-r", "--std=08", "tb_top_module", "--ieee-asserts=disable-at-0",
                        f"-gNAME={NAMA}", f"-gVDIR={VDIR}"], cwd=b, capture_output=True, text=True)
    return p.stdout + p.stderr


def parse_sim(log):
    res = {}
    fm = {}
    for m in re.finditer(r"HASIL_RTL (\d+) (-?\d+) TX (-?\d+)", log):
        res[int(m.group(1))] = (int(m.group(2)), int(m.group(3)))
    for m in re.finditer(r"FM_RTL (\d+) (-?\d+)", log):
        fm[int(m.group(1))] = int(m.group(2))
    gagal = [l.strip() for l in log.splitlines() if "GAGAL" in l]
    lulus = bool(re.search(r"SEMUA TES top_module LULUS", log))
    return res, fm, gagal, lulus


# ---------------------------------------------------------------- board
def board(port, baud, data):
    import serial  # pyserial
    print(f"Kirim 73 byte ke {port} @ {baud} 8N1 (pastikan KEY0/RESET sudah ditekan) ...")
    with serial.Serial(port, baud, bytesize=8, parity="N", stopbits=1, timeout=2) as s:
        s.reset_input_buffer()
        s.write(bytes(data))
        s.flush()
        return list(s.read(9))


def main():
    ap = argparse.ArgumentParser(description="Input-output akselerator CNN di laptop")
    ap.add_argument("--kernel", help='9 bobot -128..127, contoh --kernel="0,-1,0,-1,4,-1,0,-1,0"')
    ap.add_argument("--citra", help="file teks 64 angka 0..255")
    ap.add_argument("--gambar", help="file PNG/JPG apa saja (diubah ke 8x8 grayscale)")
    ap.add_argument("--skala", type=int, default=6, help="pembagi piksel untuk --gambar (default 6)")
    ap.add_argument("--normal", action="store_true", help="--gambar: regangkan kontras")
    ap.add_argument("--balik", action="store_true", help="--gambar: balik terang/gelap")
    ap.add_argument("--acak", action="store_true", help="citra 0..40 dan kernel -2..2 acak")
    ap.add_argument("--seed", type=int, help="seed untuk --acak (biar bisa diulang)")
    ap.add_argument("--vektor", help="pakai tb/vectors/NAMA_in.txt yang sudah ada")
    ap.add_argument("--sim", choices=["modelsim", "ghdl"], help="jalankan simulasi RTL top level")
    ap.add_argument("--port", help="COM port board DE1 (lihat: py python\\de1_test.py --list)")
    ap.add_argument("--baud", type=int, default=57600)
    a = ap.parse_args()

    # ---- input
    if a.vektor:
        b = angka(open(os.path.join(VDIR, a.vektor + "_in.txt")).read())
        ker = np.array([v - 256 if v > 127 else v for v in b[:9]]).reshape(3, 3)
        img = np.array(b[9:]).reshape(8, 8)
    elif a.acak:
        rng = np.random.default_rng(a.seed)
        img, ker = rng.integers(0, 41, (8, 8)), rng.integers(-2, 3, (3, 3))
    elif a.kernel or a.citra or a.gambar:
        k = angka(a.kernel) if a.kernel else [0, -1, 0, -1, 4, -1, 0, -1, 0]
        if len(k) != 9 or any(not -128 <= v <= 127 for v in k):
            raise SystemExit("--kernel harus 9 angka -128..127")
        ker = np.array(k).reshape(3, 3)
        src = a.gambar or a.citra
        if not src:
            raise SystemExit("Isi --citra atau --gambar")
        img = dari_file(src, a.skala, a.normal, a.balik)
    else:
        print("=== Uji akselerator CNN: masukkan data sendiri ===\n")
        ker = tanya_kernel()
        img = tanya_citra()

    # ---- golden model
    conv = g.conv_valid(img, ker)
    fm = g.relu_sat(conv)
    res = g.max_pool(fm).flatten()
    print()
    cetak("Kernel 3x3 (byte ke-1..9):", ker)
    cetak("Citra 8x8 (byte ke-10..73):", img)
    cetak("Konvolusi 6x6 (akumulator, sebelum ReLU):", conv, 7)
    cetak("ReLU + saturasi 0..255 (peta fitur fm_mem):", fm)
    cetak("Max pooling 2x2 -> hasil 3x3 (result_mem):", res.reshape(3, 3))
    print("Tampilan seven segment (indeks + nilai):", " ".join(g.display_strings(res.reshape(3, 3))))

    data = [int(v) & 0xFF for v in ker.flatten()] + [int(v) for v in img.flatten()]
    tulis(NAMA + "_in.txt", data)
    tulis(NAMA + "_fm.txt", fm.flatten())
    tulis(NAMA + "_res.txt", res)
    print(f"\nVektor disimpan: tb/vectors/{NAMA}_in.txt, _fm.txt, _res.txt")

    kolom = {}
    # ---- simulasi RTL
    if a.sim:
        log = sim_modelsim() if a.sim == "modelsim" else sim_ghdl()
        rr, rfm, gagal, lulus = parse_sim(log)
        if not rr:
            print(log[-3000:])
            raise SystemExit("Hasil RTL tidak ditemukan di log simulasi (lihat log di atas).")
        kolom["RTL"] = [rr[i][0] for i in range(9)]
        kolom["RTL_TX"] = [rr[i][1] for i in range(9)]
        fm_ok = all(rfm.get(i) == int(v) for i, v in enumerate(fm.flatten()))
        print(f"\nSimulasi {a.sim}: peta fitur 6x6 RTL {'SAMA' if fm_ok else 'BEDA'} dengan golden; "
              f"testbench {'LULUS' if lulus else 'ADA GAGAL'}")
        for l in gagal[:10]:
            print("  ", l)

    # ---- board
    if a.port:
        bal = board(a.port, a.baud, data)
        if len(bal) < 9:
            print(f"Board hanya membalas {len(bal)} byte. Tekan KEY0 (RESET) lalu ulangi, dan pastikan "
                  "bitstream sudah versi dengan result_tx. Hasil tetap bisa dicek di HEX.")
        kolom["BOARD"] = bal + [None] * (9 - len(bal))

    # ---- tabel
    if kolom:
        print("\n  Indeks  Golden  " + "  ".join(f"{k:>6s}" for k in kolom) + "   Status")
        semua = True
        for i in range(9):
            vals = [kolom[k][i] for k in kolom]
            ok = all(v == int(res[i]) for v in vals)
            semua &= ok
            print(f"    {i}      {int(res[i]):3d}   " +
                  "  ".join(f"{'---' if v is None else v:>6}" for v in vals) +
                  f"   {'COCOK' if ok else 'BEDA'}")
        print("\nKESIMPULAN:", "SEMUA 9 HASIL SAMA PERSIS DENGAN GOLDEN MODEL (error 0)" if semua
              else "ADA YANG BEDA")
    else:
        print("\nTambahkan --sim modelsim / --sim ghdl dan/atau --port COMx untuk membandingkan dengan RTL/board.")


if __name__ == "__main__":
    main()
