"""Cek silang golden model dengan sumber referensi yang dipakai umum.

Tujuan: membuktikan ke dosen bahwa "kunci jawaban" (python/golden_model.py, yang juga
dipakai testbench VHDL dan pengujian board) benar, karena hasilnya sama dengan:

  1. RUMUS MANUAL  : definisi matematis konvolusi (cross-correlation) valid, stride 1,
                     ditulis ulang dengan loop Python murni (tanpa NumPy).
  2. SciPy         : scipy.signal.correlate2d(citra, kernel, mode="valid")
                     https://docs.scipy.org/doc/scipy/reference/generated/scipy.signal.correlate2d.html
  3. PyTorch       : torch.nn.functional.conv2d (layer konvolusi CNN standar) lalu
                     clamp(0,255) dan torch.nn.functional.max_pool2d(kernel_size=2)
                     https://pytorch.org/docs/stable/generated/torch.nn.functional.conv2d.html
                     https://pytorch.org/docs/stable/generated/torch.nn.functional.max_pool2d.html

Data uji:
  a. Semua test vector di tb/vectors (yang dipakai simulasi ModelSim dan board),
     termasuk cek bahwa file *_res.txt sama dengan hasil referensi.
  b. Kernel standar dari Wikipedia "Kernel (image processing)"
     (https://en.wikipedia.org/wiki/Kernel_(image_processing)): identity, edge detection
     (2 versi), sharpen, box blur dan Gaussian blur 3x3 (versi bilangan bulat, tanpa /9 dan /16
     karena FPGA memakai bobot integer), plus Sobel dan Prewitt.
  c. N data acak (default 1000): piksel 0..255, bobot -128..127.

SciPy dan PyTorch opsional: kalau tidak terinstal, kolomnya ditulis "tidak ada".
    py -m pip install numpy scipy          (PyTorch: py -m pip install torch)

Contoh:
    python python/cek_referensi.py
    python python/cek_referensi.py --acak 5000 --detail
"""
import argparse
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import golden_model as g  # noqa: E402

VDIR = os.path.join(HERE, "..", "tb", "vectors")

WIKI = {
    "identity": [[0, 0, 0], [0, 1, 0], [0, 0, 0]],
    "edge_4": [[0, -1, 0], [-1, 4, -1], [0, -1, 0]],
    "edge_8": [[-1, -1, -1], [-1, 8, -1], [-1, -1, -1]],
    "sharpen": [[0, -1, 0], [-1, 5, -1], [0, -1, 0]],
    "box_blur(x9)": [[1, 1, 1], [1, 1, 1], [1, 1, 1]],
    "gauss_blur(x16)": [[1, 2, 1], [2, 4, 2], [1, 2, 1]],
    "sobel_x": [[1, 0, -1], [2, 0, -2], [1, 0, -1]],
    "prewitt_y": [[1, 1, 1], [0, 0, 0], [-1, -1, -1]],
}


# ---------------------------------------------------------------- referensi
def ref_manual(img, ker):
    """Definisi: out[r][c] = sum_i sum_j img[r+i][c+j] * ker[i][j]; ReLU+sat; max 2x2."""
    img = [[int(v) for v in r] for r in img]
    ker = [[int(v) for v in r] for r in ker]
    conv = [[sum(img[r + i][c + j] * ker[i][j] for i in range(3) for j in range(3))
             for c in range(6)] for r in range(6)]
    fm = [[0 if v < 0 else 255 if v > 255 else v for v in r] for r in conv]
    return [max(fm[2 * p][2 * q], fm[2 * p][2 * q + 1], fm[2 * p + 1][2 * q], fm[2 * p + 1][2 * q + 1])
            for p in range(3) for q in range(3)]


def ref_scipy():
    try:
        from scipy.signal import correlate2d
    except ImportError:
        return None

    def f(img, ker):
        conv = correlate2d(np.asarray(img, np.int64), np.asarray(ker, np.int64), mode="valid")
        fm = np.clip(conv, 0, 255)
        return [int(v) for v in fm.reshape(3, 2, 3, 2).max(axis=(1, 3)).flatten()]
    return f


def ref_torch():
    try:
        import torch
        import torch.nn.functional as F
    except ImportError:
        return None

    def f(img, ker):
        x = torch.tensor(np.asarray(img), dtype=torch.float64).reshape(1, 1, 8, 8)
        w = torch.tensor(np.asarray(ker), dtype=torch.float64).reshape(1, 1, 3, 3)
        y = F.conv2d(x, w)                      # PyTorch conv2d = cross-correlation, sama dengan CNN
        y = torch.clamp(y, 0, 255)              # ReLU + saturasi 8 bit
        y = F.max_pool2d(y, kernel_size=2)      # stride default = kernel_size = 2
        return [int(round(v)) for v in y.flatten().tolist()]
    return f


def golden(img, ker):
    return [int(v) for v in g.max_pool(g.relu_sat(g.conv_valid(np.asarray(img), np.asarray(ker)))).flatten()]


# ---------------------------------------------------------------- data
def baca(path):
    with open(path) as f:
        return [int(x) for x in f.read().split()]


def vektor_repo():
    out = []
    for fn in sorted(os.listdir(VDIR)):
        if fn.endswith("_in.txt"):
            nm = fn[:-7]
            b = baca(os.path.join(VDIR, fn))
            ker = np.array([v - 256 if v > 127 else v for v in b[:9]]).reshape(3, 3)
            img = np.array(b[9:]).reshape(8, 8)
            rp = os.path.join(VDIR, nm + "_res.txt")
            res = baca(rp) if os.path.exists(rp) else None
            out.append((nm, img, ker, res))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--acak", type=int, default=1000, help="jumlah data acak (default 1000)")
    ap.add_argument("--seed", type=int, default=2026)
    ap.add_argument("--detail", action="store_true", help="cetak hasil 9 nilai tiap vektor repo")
    a = ap.parse_args()

    refs = [("manual", ref_manual), ("SciPy", ref_scipy()), ("PyTorch", ref_torch())]
    aktif = [(n, f) for n, f in refs if f is not None]
    print("Referensi aktif :", ", ".join(n for n, _ in aktif))
    for n, f in refs:
        if f is None:
            print(f"  ({n} tidak terinstal, dilewati)")
    print()

    total = beda = 0

    def uji(nama, img, ker, res_file=None, cetak=False):
        nonlocal total, beda
        gld = golden(img, ker)
        kol = []
        ok_all = True
        for n, f in aktif:
            ok = f(img, ker) == gld
            kol.append("COCOK" if ok else "BEDA")
            ok_all &= ok
        if res_file is not None:
            ok = res_file == gld
            kol.append("COCOK" if ok else "BEDA")
            ok_all &= ok
        total += 1
        beda += not ok_all
        if cetak:
            print(f"  {nama:16s} " + "  ".join(f"{k:7s}" for k in kol)
                  + ("   " + " ".join(f"{v:03d}" for v in gld) if a.detail else ""))
        return ok_all

    hdr = "  ".join(f"{n:7s}" for n, _ in aktif)
    print("A. Test vector repo (tb/vectors) - dipakai ModelSim dan board")
    print(f"  {'vektor':16s} {hdr}  file_res")
    for nm, img, ker, res in vektor_repo():
        uji(nm, img, ker, res, True)

    print("\nB. Kernel standar Wikipedia 'Kernel (image processing)' pada 20 citra acak tiap kernel")
    print(f"  {'kernel':16s} {hdr}")
    rng = np.random.default_rng(a.seed)
    for nm, k in WIKI.items():
        ok = all(uji(nm, rng.integers(0, 256, (8, 8)), np.array(k)) for _ in range(20))
        print(f"  {nm:16s} " + "  ".join(f"{'COCOK' if ok else 'BEDA':7s}" for _ in aktif))

    print(f"\nC. {a.acak} data acak (piksel 0..255, bobot -128..127, juga bobot kecil -3..3)")
    n_ok = 0
    for i in range(a.acak):
        img = rng.integers(0, 256, (8, 8))
        ker = rng.integers(-128, 128, (3, 3)) if i % 2 == 0 else rng.integers(-3, 4, (3, 3))
        n_ok += uji(f"acak{i}", img, ker)
    print(f"  {n_ok}/{a.acak} cocok dengan semua referensi")

    print()
    if beda == 0:
        print(f"KESIMPULAN: {total} kasus, golden model SAMA PERSIS dengan semua referensi (error 0).")
    else:
        print(f"KESIMPULAN: {beda} dari {total} kasus BEDA. Periksa golden_model.py!")
        sys.exit(1)


if __name__ == "__main__":
    main()
