"""Model referensi akselerator CNN Kelompok 33, PURE PYTHON (tanpa numpy).

Dipakai oleh uji_fpga.py (aplikasi laptop) supaya bisa jalan di laptop mana pun
yang cuma punya Python. Operasinya sama persis dengan hardware:

    citra 8x8 (0..255)  --konvolusi 3x3, valid, stride 1-->  akumulator 6x6 (bertanda)
                        --ReLU + saturasi 0..255-------->  peta fitur 6x6
                        --max pooling 2x2 stride 2------>  hasil 3x3 (9 angka di HEX)

"Konvolusi" di CNN = cross-correlation (kernel TIDAK dibalik), sesuai istilah di
Dive into Deep Learning (d2l.ai) bab "Convolutions for Images" dan nn.Conv2d PyTorch.
"""

IMG, K, FM, RES = 8, 3, 6, 3


def konvolusi(img, ker):
    """img 8x8, ker 3x3 (list of list) -> akumulator 6x6 (bilangan bulat bertanda)."""
    out = []
    for r in range(FM):
        baris = []
        for c in range(FM):
            s = 0
            for i in range(K):
                for j in range(K):
                    s += img[r + i][c + j] * ker[i][j]
            baris.append(s)
        out.append(baris)
    return out


def relu_sat(acc):
    """Negatif -> 0, lebih dari 255 -> 255 (sama dengan relu_sat.vhd)."""
    return [[min(255, max(0, v)) for v in baris] for baris in acc]


def max_pool(fm):
    """Max pooling 2x2 stride 2: 6x6 -> 3x3."""
    return [[max(fm[2 * p][2 * q], fm[2 * p][2 * q + 1],
                 fm[2 * p + 1][2 * q], fm[2 * p + 1][2 * q + 1])
             for q in range(RES)] for p in range(RES)]


def hitung(img, ker):
    """Semua tahap sekaligus: (akumulator 6x6, peta fitur 6x6, hasil 3x3)."""
    acc = konvolusi(img, ker)
    fm = relu_sat(acc)
    return acc, fm, max_pool(fm)


def ratakan(m):
    return [v for baris in m for v in baris]


def jadi_matriks(v, n):
    return [list(v[i * n:(i + 1) * n]) for i in range(n)]


def ke_byte(img, ker):
    """73 byte yang dikirim ke FPGA: 9 bobot (komplemen dua) lalu 64 piksel, urutan baris."""
    return [v & 0xFF for v in ratakan(ker)] + [int(v) for v in ratakan(img)]


def dari_byte(data):
    """Kebalikan ke_byte: 73 byte -> (img 8x8, ker 3x3)."""
    ker = [b - 256 if b > 127 else b for b in data[:9]]
    return jadi_matriks(data[9:73], IMG), jadi_matriks(ker, K)


def cek_input(img, ker):
    """Kembalikan daftar pesan salah (kosong = valid)."""
    salah = []
    if len(ker) != 3 or any(len(b) != 3 for b in ker):
        salah.append("kernel harus 3x3")
    elif any(not -128 <= v <= 127 for v in ratakan(ker)):
        salah.append("bobot kernel harus -128..127 (8 bit bertanda)")
    if len(img) != 8 or any(len(b) != 8 for b in img):
        salah.append("gambar harus 8x8")
    elif any(not 0 <= v <= 255 for v in ratakan(img)):
        salah.append("piksel harus 0..255 (8 bit)")
    return salah


def baca_test_vectors(path):
    """Baca vectors_all.txt -> list of dict (id, nama, img, ker, fm, res)."""
    import os
    meta = {}
    csv = os.path.join(os.path.dirname(path), "test_vectors.csv")
    if os.path.exists(csv):
        import csv as _csv
        with open(csv, encoding="utf-8") as f:
            for row in _csv.DictReader(f):
                meta[int(row["id"])] = row
    kasus = []
    with open(path) as f:
        for baris in f:
            t = baris.split()
            if not t or t[0].startswith("#"):
                continue
            v = [int(x) for x in t]
            i, data, fm, res = v[0], v[1:74], v[74:110], v[110:119]
            img, ker = dari_byte(data)
            m = meta.get(i, {})
            kasus.append(dict(id=i, nama=m.get("nama", f"kasus{i}"),
                              kategori=m.get("kategori", ""), sumber=m.get("sumber", ""),
                              img=img, ker=ker, fm=jadi_matriks(fm, FM),
                              res=jadi_matriks(res, RES)))
    return kasus
