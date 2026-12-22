"""Bangkitkan SET TEST VECTOR untuk verifikasi akselerator CNN Kelompok 33.

Keluaran (folder verifikasi/):
    test_vectors.csv    satu baris per kasus: nama, sumber, kernel, piksel, peta fitur, hasil
                        (buka di Excel / Google Sheets)
    test_vectors.html   katalog visual semua kasus (buka di browser)
    vectors_all.txt     format untuk testbench VHDL tb/tb_verifikasi.vhd (ModelSim/GHDL)
    cek_referensi.txt   bukti bahwa 3 model referensi yang berbeda memberi hasil sama

Sumber input:
  A. Contoh dari buku Dive into Deep Learning (d2l.ai), bab 7.2 "Convolutions for Images":
     https://d2l.ai/chapter_convolutional-neural-networks/conv-layer.html
     - X=[[0,1,2],[3,4,5],[6,7,8]], K=[[0,1],[2,3]] -> [[19,25],[37,43]]
     - deteksi tepi vertikal K=[[1,-1]] -> baris [0,1,0,0,0,-1,0]
  B. Kernel standar pengolahan citra (Wikipedia "Kernel (image processing)" dan "Sobel operator"):
     https://en.wikipedia.org/wiki/Kernel_(image_processing)
     https://en.wikipedia.org/wiki/Sobel_operator
     identity, edge 4-tetangga, edge 8-tetangga, sharpen, box blur (x9), gaussian (x16),
     Sobel Gx, Sobel Gy. Box/gaussian dipakai TANPA pembagi (hardware bobot bulat 8 bit).
  C. Citra asli dataset UCI "Optical Recognition of Handwritten Digits" (8x8, piksel 0..16),
     gambar pertama tiap digit 0-9 (sklearn.datasets.load_digits):
     https://archive.ics.uci.edu/dataset/80/optical+recognition+of+handwritten+digits
     https://scikit-learn.org/stable/modules/generated/sklearn.datasets.load_digits.html
  D. Kasus batas & acak yang sudah ada di tb/vectors (dipakai testbench sejak awal).
  E. Tambahan acak (bobot kecil supaya hasil tidak cuma 0/255; acak penuh sudah ada di D), seed tetap supaya bisa diulang.

Hasil acuan dihitung TIGA cara yang independen, harus sama persis:
  1. verifikasi/cnn_ref.py         (pure Python, dipakai aplikasi laptop)
  2. python/golden_model.py        (numpy, dipakai testbench sejak awal)
  3. SciPy + scikit-image          (scipy.signal.correlate2d mode 'valid', numpy.clip,
                                    skimage.measure.block_reduce(np.max)) -- library pihak ketiga
                                    (opsional: kalau belum terpasang, langkah 3 dilewati)

Pakai:  python verifikasi/buat_test_vector.py
"""
import csv
import html
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, "python"))
import cnn_ref as ref          # noqa: E402
import golden_model as gm     # noqa: E402

URL_D2L = "https://d2l.ai/chapter_convolutional-neural-networks/conv-layer.html"
URL_WIKI = "https://en.wikipedia.org/wiki/Kernel_(image_processing)"
URL_SOBEL = "https://en.wikipedia.org/wiki/Sobel_operator"
URL_UCI = "https://archive.ics.uci.edu/dataset/80/optical+recognition+of+handwritten+digits"

KERNEL_STD = [
    ("identity", [[0, 0, 0], [0, 1, 0], [0, 0, 0]], URL_WIKI),
    ("edge4", [[0, -1, 0], [-1, 4, -1], [0, -1, 0]], URL_WIKI),
    ("edge8", [[-1, -1, -1], [-1, 8, -1], [-1, -1, -1]], URL_WIKI),
    ("sharpen", [[0, -1, 0], [-1, 5, -1], [0, -1, 0]], URL_WIKI),
    ("boxblur_x9", [[1, 1, 1], [1, 1, 1], [1, 1, 1]], URL_WIKI),
    ("gauss_x16", [[1, 2, 1], [2, 4, 2], [1, 2, 1]], URL_WIKI),
    ("sobel_gx", [[1, 0, -1], [2, 0, -2], [1, 0, -1]], URL_SOBEL),
    ("sobel_gy", [[1, 2, 1], [0, 0, 0], [-1, -2, -1]], URL_SOBEL),
]


def daftar_kasus():
    """List of (nama, kategori, sumber, img 8x8, ker 3x3, catatan)."""
    k = []
    # A. d2l.ai
    img = np.zeros((8, 8), int); img[0:3, 0:3] = np.arange(9).reshape(3, 3)
    ker = np.zeros((3, 3), int); ker[0:2, 0:2] = [[0, 1], [2, 3]]
    k.append(("d2l_corr2d", "A. buku d2l.ai", URL_D2L, img, ker,
              "X 3x3 dan K 2x2 dari buku ditaruh di pojok kiri atas (sisanya 0). "
              "Peta fitur kiri atas harus [[19,25],[37,43]] persis seperti di buku."))
    img = np.ones((8, 8), int) * 100; img[:, 2:6] = 0
    ker = np.zeros((3, 3), int); ker[0, 0:2] = [1, -1]
    k.append(("d2l_tepi_vertikal", "A. buku d2l.ai", URL_D2L, img, ker,
              "Citra 1-0-1 (dikali 100) dan K=[[1,-1]] dari buku. Buku: baris [0,1,0,0,0,-1]; "
              "setelah ReLU jadi [0,100,0,0,0,0] (nilai -1 dipotong ReLU)."))
    # B x C. Kernel standar x citra UCI digits
    with open(os.path.join(HERE, "sumber", "uci_digits_10.json")) as f:
        digits = json.load(f)["gambar"]
    for kn, ker, url in KERNEL_STD:
        for d in digits:
            k.append((f"uci{d['digit']}_{kn}", "B+C. kernel standar x UCI digits",
                      f"{url} ; {URL_UCI}", np.array(d["image"]), np.array(ker),
                      f"Digit {d['digit']} (load_digits index {d['index']}), kernel {kn}"))
    # D. Kasus lama tb/vectors (batas & acak)
    vdir = os.path.join(ROOT, "tb", "vectors")
    for fn in sorted(os.listdir(vdir)):
        if fn.endswith("_in.txt"):
            nm = fn[:-7]
            data = [int(x) for x in open(os.path.join(vdir, fn)).read().split()]
            img, ker = ref.dari_byte(data)
            k.append((nm, "D. kasus batas/acak (tb/vectors)", "python/gen_tb_vectors.py",
                      np.array(img), np.array(ker), "Kasus uji lama, dipakai testbench sejak awal"))
    # E. Acak tambahan
    for s in range(101, 121):
        rng = np.random.default_rng(s)
        if s % 2:
            img, ker = rng.integers(0, 256, (8, 8)), rng.integers(-1, 2, (3, 3))
        else:
            img, ker = rng.integers(0, 64, (8, 8)), rng.integers(-2, 5, (3, 3))
        k.append((f"acak{s}", "E. acak (seed tetap)", f"numpy default_rng({s})", img, ker,
                  "piksel 0..255, bobot -1..1" if s % 2 else "piksel 0..63, bobot -2..4"))
    return k


def ref_scipy(img, ker):
    """Referensi ke-3: library pihak ketiga. Return None kalau tidak terpasang."""
    try:
        from scipy.signal import correlate2d
        from skimage.measure import block_reduce
    except ImportError:
        return None
    acc = correlate2d(img.astype(np.int64), ker.astype(np.int64), mode="valid")
    fm = np.clip(acc, 0, 255)
    res = block_reduce(fm, block_size=(2, 2), func=np.max)
    return acc, fm, res


def sel(v, mx, warna=True):
    if not warna:
        return f"<td>{v}</td>"
    t = 0 if mx <= 0 else max(0, min(1, v / mx))
    g = int(255 - 200 * t)
    fg = "#fff" if t > 0.6 else "#111"
    return f'<td style="background:rgb({g},{g},{g});color:{fg}">{v}</td>'


def tabel(m, mx=255, warna=True, judul=""):
    rows = "".join("<tr>" + "".join(sel(v, mx, warna) for v in b) + "</tr>" for b in m)
    return f'<div class="m"><div class="h">{judul}</div><table>{rows}</table></div>'


def main():
    kasus = daftar_kasus()
    log = []
    pakai_scipy = ref_scipy(np.zeros((8, 8), int), np.zeros((3, 3), int)) is not None
    rows_csv, lines_vhd, blok_html = [], [], []
    for i, (nama, kat, sumber, img, ker, cat) in enumerate(kasus, start=1):
        img = np.asarray(img, dtype=np.int64); ker = np.asarray(ker, dtype=np.int64)
        L = [list(map(int, b)) for b in img]; KR = [list(map(int, b)) for b in ker]
        assert not ref.cek_input(L, KR), (nama, ref.cek_input(L, KR))
        acc, fm, res = ref.hitung(L, KR)
        # Model 2: golden_model.py
        g_fm = gm.relu_sat(gm.conv_valid(img, ker)); g_res = gm.max_pool(g_fm)
        ok2 = g_fm.tolist() == fm and g_res.tolist() == res
        ok3 = None
        if pakai_scipy:
            s_acc, s_fm, s_res = ref_scipy(img, ker)
            ok3 = s_acc.tolist() == acc and s_fm.tolist() == fm and s_res.tolist() == res
        if not ok2 or ok3 is False:
            raise SystemExit(f"BEDA antar model referensi pada {nama}!")
        log.append(f"{i:3d} {nama:24s} cnn_ref=golden_model:{'SAMA' if ok2 else 'BEDA'}  "
                   f"cnn_ref=scipy/skimage:{'SAMA' if ok3 else ('BEDA' if ok3 is False else '-')}  "
                   f"hasil={ref.ratakan(res)}")
        data = ref.ke_byte(L, KR)
        lines_vhd.append(" ".join(str(v) for v in [i] + data + ref.ratakan(fm) + ref.ratakan(res)))
        rows_csv.append({"id": i, "nama": nama, "kategori": kat, "sumber": sumber, "catatan": cat,
                         "kernel_3x3": " ".join(map(str, ref.ratakan(KR))),
                         "piksel_8x8": " ".join(map(str, ref.ratakan(L))),
                         "peta_fitur_6x6": " ".join(map(str, ref.ratakan(fm))),
                         "hasil_3x3 (HEX idx0..8)": " ".join(map(str, ref.ratakan(res))),
                         "tampilan_HEX": " ".join(f"{j}{v:03d}" for j, v in enumerate(ref.ratakan(res)))})
        mx_img = max(1, max(ref.ratakan(L)))
        src = " ".join(f'<a href="{html.escape(u.strip())}">{html.escape(u.strip())}</a>'
                       if u.strip().startswith("http") else html.escape(u.strip())
                       for u in sumber.split(";"))
        blok_html.append(
            f'<section id="k{i}"><h3>#{i} {html.escape(nama)} <span class="kat">{html.escape(kat)}</span></h3>'
            f'<p class="src">Sumber: {src}<br>{html.escape(cat)}</p><div class="row">'
            + tabel(L, mx_img, True, "Gambar 8x8") + tabel(KR, 0, False, "Kernel 3x3")
            + tabel(acc, 0, False, "Konvolusi 6x6 (akumulator)")
            + tabel(fm, 255, True, "ReLU+saturasi 6x6") + tabel(res, 255, True, "Hasil 3x3 (HEX)")
            + "</div></section>")

    with open(os.path.join(HERE, "test_vectors.csv"), "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(rows_csv[0].keys()))
        w.writeheader(); w.writerows(rows_csv)
    with open(os.path.join(HERE, "vectors_all.txt"), "w", newline="\n") as f:
        f.write("# id, 73 byte input (9 kernel komplemen dua + 64 piksel), 36 peta fitur, 9 hasil\n")
        f.write("\n".join(lines_vhd) + "\n")
    with open(os.path.join(HERE, "cek_referensi.txt"), "w", encoding="utf-8") as f:
        f.write("Cek silang 3 model referensi (dibuat oleh verifikasi/buat_test_vector.py)\n")
        f.write("scipy/skimage: " + ("dipakai" if pakai_scipy else "TIDAK terpasang, dilewati") + "\n\n")
        f.write("\n".join(log) + f"\n\nTotal {len(kasus)} kasus, semua model referensi SAMA.\n")
    daftar = "".join(f'<li><a href="#k{r["id"]}">#{r["id"]} {html.escape(r["nama"])}</a> '
                     f'<code>{r["tampilan_HEX"]}</code></li>' for r in rows_csv)
    with open(os.path.join(HERE, "test_vectors.html"), "w", encoding="utf-8") as f:
        f.write(HTML_HEAD.format(n=len(kasus)) + f"<ol class='toc'>{daftar}</ol>"
                + "".join(blok_html) + "</body></html>")
    print("\n".join(log))
    print(f"\n{len(kasus)} kasus ditulis ke verifikasi/ (csv, html, vectors_all.txt, cek_referensi.txt)")
    print("scipy/skimage:", "dipakai, semua SAMA" if pakai_scipy else "tidak terpasang (dilewati)")


HTML_HEAD = """<!DOCTYPE html><html lang="id"><head><meta charset="utf-8">
<title>Test vector akselerator CNN Kelompok 33</title><style>
body{{font-family:system-ui,Segoe UI,Arial,sans-serif;margin:24px;color:#111;max-width:1200px}}
h1{{font-size:22px}} h3{{margin:18px 0 4px;font-size:16px}} .kat{{font-weight:400;color:#666;font-size:13px}}
.src{{font-size:12px;color:#444;margin:2px 0 6px}} .row{{display:flex;gap:14px;flex-wrap:wrap;align-items:flex-start}}
.m .h{{font-size:11px;color:#555;margin-bottom:2px}} table{{border-collapse:collapse}}
td{{border:1px solid #ccc;padding:2px 5px;font:12px ui-monospace,Consolas,monospace;text-align:right;min-width:22px}}
section{{border-top:1px solid #ddd;padding-top:6px}} .toc{{columns:3;font-size:12px}} code{{font-size:11px}}
.box{{background:#f4f6fb;border:1px solid #d9deea;padding:10px 14px;border-radius:6px;font-size:14px}}
</style></head><body>
<h1>Test vector akselerator CNN (konvolusi 3x3 &rarr; ReLU+saturasi &rarr; max pool 2x2) &mdash; {n} kasus</h1>
<div class="box">Setiap kasus: <b>input</b> = kernel 3x3 (bobot -128..127) + gambar 8x8 (0..255), dikirim ke FPGA
sebagai 73 byte. <b>Output</b> = peta fitur 6x6 dan 9 hasil yang tampil di HEX (indeks 0-8).
Konvolusi di CNN = cross-correlation tanpa membalik kernel (lihat
<a href="https://d2l.ai/chapter_convolutional-neural-networks/conv-layer.html">d2l.ai 7.2</a>).
Semua output acuan dihitung 3 cara independen (pure Python, NumPy, SciPy correlate2d + scikit-image block_reduce)
dan hasilnya sama. Kategori A dan B+C memakai contoh/kernel/data dari sumber publik (link di tiap kasus).
Cara cek di laptop: <code>python verifikasi/uji_fpga.py</code>.</div>
"""

if __name__ == "__main__":
    main()
