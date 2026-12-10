"""Ubah gambar + kernel demo jadi ROM VHDL untuk mode demo DE1 (tanpa UART).

Menulis:
    src/demo_image_pkg.vhd       konstanta DEMO_ROM (73 byte) yang dibaca de1_top_demo
    demo/hasil_diharapkan.txt    9 tampilan HEX yang harus muncul di board

Sumber gambar (pilih salah satu):
    python python/make_demo_image.py                         # dari demo/gambar_demo.txt (default)
    python python/make_demo_image.py --file gambar_saya.txt  # file teks format sama
    python python/make_demo_image.py --vektor tb/vectors/identity_in.txt   # 73 byte vektor uji
    python python/make_demo_image.py --png demo/contoh/tanda_plus.png  # gambar PNG/JPG apa saja
        Kalau kernel diawali minus, tulis pakai "=": --kernel="-1,-1,-1,-1,8,-1,-1,-1,-1"
        (--png butuh Pillow: pip install pillow. Gambar diubah ke grayscale 8x8,
         bagian transparan dianggap hitam. Default untuk --png:
         --kernel "0,-1,0,-1,4,-1,0,-1,0" (deteksi tepi) dan --skala 6 (piksel 0..42).
         --normal meregangkan kontras (min-max ke 0..255), bagus untuk gambar pucat.
         --balik membalik terang/gelap, cocok untuk gambar hitam di latar putih.)
    Tambah --cek untuk cuma menghitung tanpa mengubah src/ (gambar bawaan aman).
    Tambah --pratinjau hasil.png untuk menyimpan gambar asli | 8x8 | ReLU | hasil 3x3.
    Balik ke gambar bawaan: jalankan lagi tanpa argumen.

Tidak butuh numpy. Hitungannya sama persis dengan python/golden_model.py
(konvolusi 3x3 valid -> ReLU + saturasi 0..255 -> max pooling 2x2).
Setelah menjalankan skrip ini, compile ulang project quartus_de1_demo.
"""
import argparse
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
DEF_TXT = os.path.join(ROOT, "demo", "gambar_demo.txt")
OUT_VHD = os.path.join(ROOT, "src", "demo_image_pkg.vhd")
OUT_RES = os.path.join(ROOT, "demo", "hasil_diharapkan.txt")


def angka(baris):
    return [int(x) for x in re.split(r"[\s,;]+", baris.strip()) if x]


def baca_txt(path):
    """Format: bagian KERNEL (3x3) lalu GAMBAR (8x8), baris # diabaikan."""
    bag, ker, img = None, [], []
    with open(path, encoding="utf-8") as f:
        for n, l in enumerate(f, 1):
            l = l.split("#", 1)[0].strip()
            if not l:
                continue
            up = l.upper()
            if up.startswith("KERNEL"):
                bag = "k"
                continue
            if up.startswith("GAMBAR") or up.startswith("IMAGE") or up.startswith("CITRA"):
                bag = "g"
                continue
            try:
                v = angka(l)
            except ValueError:
                sys.exit(f"{path}:{n}: bukan angka: {l!r}")
            if bag == "k":
                ker.append(v)
            elif bag == "g":
                img.append(v)
            else:
                sys.exit(f"{path}:{n}: angka sebelum judul KERNEL/GAMBAR")
    return ker, img


def baca_vektor(path):
    with open(path, encoding="utf-8") as f:
        b = [int(x) for x in f.read().split()]
    if len(b) != 73:
        sys.exit(f"{path}: harus 73 angka, ada {len(b)}")
    ker = [[(v - 256 if v > 127 else v) for v in b[3 * r:3 * r + 3]] for r in range(3)]
    img = [b[9 + 8 * r:17 + 8 * r] for r in range(8)]
    return ker, img


def baca_png(path, skala, balik, normal):
    try:
        from PIL import Image
    except ImportError:
        sys.exit("--png butuh Pillow: pip install pillow")
    im = Image.open(path)
    if im.mode in ("RGBA", "LA", "P"):
        # Bagian transparan jadi hitam (0), bukan warna acak dari kanal RGB
        im = im.convert("RGBA")
        latar = Image.new("RGBA", im.size, (0, 0, 0, 255))
        im = Image.alpha_composite(latar, im)
    # BOX = rata-rata tiap blok, jadi gambar 64x64 dengan kotak 8x8 jadi pas
    im = im.convert("L").resize((8, 8), Image.BOX)
    px = [im.getpixel((c, r)) for r in range(8) for c in range(8)]
    if normal:
        # Regangkan kontras: piksel tergelap jadi 0, paling terang jadi 255
        lo, hi = min(px), max(px)
        if hi > lo:
            px = [(v - lo) * 255 // (hi - lo) for v in px]
    if balik:
        px = [255 - v for v in px]
    return [[px[8 * r + c] // skala for c in range(8)] for r in range(8)]


def cek(ker, img):
    if len(ker) != 3 or any(len(r) != 3 for r in ker):
        sys.exit(f"KERNEL harus 3 baris x 3 angka, dapat {[len(r) for r in ker]}")
    if len(img) != 8 or any(len(r) != 8 for r in img):
        sys.exit(f"GAMBAR harus 8 baris x 8 angka, dapat {[len(r) for r in img]}")
    for r in ker:
        for v in r:
            if not -128 <= v <= 127:
                sys.exit(f"Bobot kernel {v} di luar -128..127")
    for r in img:
        for v in r:
            if not 0 <= v <= 255:
                sys.exit(f"Piksel {v} di luar 0..255")


def konvolusi(ker, img):
    """Konvolusi 3x3 valid (tanpa padding) -> 6x6, nilai mentah bertanda."""
    return [[sum(img[r + i][c + j] * ker[i][j] for i in range(3) for j in range(3))
             for c in range(6)] for r in range(6)]


def relu(conv):
    """ReLU + saturasi 0..255 (sama seperti relu_sat.vhd)."""
    return [[max(0, min(255, v)) for v in r] for r in conv]


def pooling(fm):
    """Max pooling 2x2 stride 2 -> 9 nilai (urutan baris)."""
    return [max(fm[2 * p][2 * q], fm[2 * p][2 * q + 1],
                fm[2 * p + 1][2 * q], fm[2 * p + 1][2 * q + 1])
            for p in range(3) for q in range(3)]


def hitung(ker, img):
    """Golden model murni Python: hasil 9 nilai max pooling (urutan baris)."""
    return pooling(relu(konvolusi(ker, img)))


def cetak_matriks(judul, m, lebar):
    print(judul)
    for r in m:
        print("  " + " ".join(f"{v:{lebar}d}" for v in r))


def simpan_pratinjau(path, png, img, fm, res):
    """Simpan gambar perbandingan: asli | 8x8 ke FPGA | ReLU 6x6 | hasil 3x3."""
    from PIL import Image, ImageDraw
    T, P = 240, 16
    def kotak(m):
        n = len(m)
        mx = max(max(r) for r in m) or 1
        im = Image.new("L", (n, n))
        im.putdata([v * 255 // mx for r in m for v in r])
        im = im.resize((T, T), Image.NEAREST).convert("RGB")
        d = ImageDraw.Draw(im)
        sel = T // n
        for r in range(n):
            for c in range(n):
                v = m[r][c]
                warna = (0, 0, 0) if v * 255 // mx > 128 else (255, 255, 255)
                d.text((c * sel + 3, r * sel + 2), str(v), fill=warna)
        return im
    panel = []
    if png:
        a = Image.open(png).convert("RGBA")
        a = Image.alpha_composite(Image.new("RGBA", a.size, (0, 0, 0, 255)), a).convert("RGB")
        a.thumbnail((T, T))
        bg = Image.new("RGB", (T, T), (60, 60, 60))
        bg.paste(a, ((T - a.width) // 2, (T - a.height) // 2))
        panel.append(("Gambar asli", bg))
    panel += [("8x8 dikirim ke FPGA", kotak(img)), ("ReLU 6x6 (fm_mem)", kotak(fm)),
              ("Hasil 3x3 = HEX 0..8", kotak([res[0:3], res[3:6], res[6:9]]))]
    out = Image.new("RGB", (len(panel) * (T + P) + P, T + 2 * P + 14), (255, 255, 255))
    d = ImageDraw.Draw(out)
    for i, (judul, im) in enumerate(panel):
        x = P + i * (T + P)
        d.text((x, 6), judul, fill=(0, 0, 0))
        out.paste(im, (x, P + 8))
    out.save(path)


def cetak_ascii(img):
    """Pratinjau kasar 8x8 di terminal: gelap -> terang."""
    tingkat = " .:-=+*#%@"
    mx = max(max(r) for r in img) or 1
    print("Pratinjau 8x8 (gelap ' ' .. terang '@'):")
    for r in img:
        print("  |" + "".join(tingkat[min(9, v * 10 // (mx + 1))] * 2 for v in r) + "|")


def tulis_vhd(ker, img, res, sumber):
    kb = [v & 0xFF for r in ker for v in r]
    baris_k = "    " + ", ".join(f"{v:3d}" for v in kb) + ","
    baris_g = [
        "    " + ", ".join(f"{v:3d}" for v in r) + ("," if i < 7 else "")
        for i, r in enumerate(img)
    ]
    hasil = " ".join(f"{v:03d}" for v in res)
    teks = f"""-- =============================================================================
-- FILE INI DIBUAT OTOMATIS oleh python/make_demo_image.py. Jangan edit manual:
-- ubah demo/gambar_demo.txt lalu jalankan  python python/make_demo_image.py
-- Sumber      : {sumber}
-- Kernel 3x3  : {ker}
-- Hasil HEX2..0 yang diharapkan (indeks 0..8):
--   {hasil}
-- =============================================================================
package demo_image_pkg is
  constant DEMO_N_BYTES : integer := 73;
  type demo_rom_t is array (0 to DEMO_N_BYTES - 1) of integer range 0 to 255;
  -- Urutan kirim sama seperti dari PC: 9 byte kernel (komplemen dua), 64 piksel
  constant DEMO_ROM : demo_rom_t := (
    -- Kernel
{baris_k}
    -- Gambar 8x8, baris demi baris
{chr(10).join(baris_g)}
  );
end package;
"""
    with open(OUT_VHD, "w", encoding="utf-8", newline="\n") as f:
        f.write(teks)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--file", help="file teks KERNEL/GAMBAR (default demo/gambar_demo.txt)")
    ap.add_argument("--vektor", help="file 73 byte, misal tb/vectors/identity_in.txt")
    ap.add_argument("--png", help="gambar apa saja, diubah ke grayscale 8x8 (butuh Pillow)")
    ap.add_argument("--kernel", default="0,-1,0,-1,4,-1,0,-1,0",
                    help='9 bobot untuk --png (default deteksi tepi "0,-1,0,-1,4,-1,0,-1,0")')
    ap.add_argument("--skala", type=int, default=6,
                    help="pembagi piksel untuk --png (default 6 -> 0..42, 1 = 0..255 apa adanya)")
    ap.add_argument("--normal", action="store_true", help="--png: regangkan kontras ke 0..255 dulu")
    ap.add_argument("--balik", action="store_true", help="--png: balik terang/gelap")
    ap.add_argument("--cek", action="store_true", help="cuma hitung dan tampilkan, tidak menulis file")
    ap.add_argument("--pratinjau", metavar="FILE.png",
                    help="simpan gambar perbandingan asli | 8x8 | ReLU 6x6 | hasil 3x3 (butuh Pillow)")
    a = ap.parse_args()

    if a.png:
        k = angka(a.kernel)
        if len(k) != 9:
            sys.exit("--kernel harus 9 angka")
        ker = [k[0:3], k[3:6], k[6:9]]
        img = baca_png(a.png, max(1, a.skala), a.balik, a.normal)
        opsi = [f"--skala {max(1, a.skala)}"] + (["--normal"] if a.normal else []) + (["--balik"] if a.balik else [])
        sumber = os.path.basename(a.png) + " (" + ", ".join(opsi) + ")"
    elif a.vektor:
        ker, img = baca_vektor(a.vektor)
        sumber = os.path.basename(a.vektor)
    else:
        path = a.file or DEF_TXT
        ker, img = baca_txt(path)
        sumber = os.path.relpath(path, ROOT).replace(os.sep, "/")
    cek(ker, img)
    conv = konvolusi(ker, img)
    fm = relu(conv)
    res = pooling(fm)

    print(f"Sumber: {sumber}")
    cetak_matriks("Kernel 3x3:", ker, 4)
    cetak_matriks("Gambar 8x8 (nilai piksel yang dikirim ke FPGA):", img, 3)
    cetak_ascii(img)
    cetak_matriks("Konvolusi 6x6 (sebelum ReLU):", conv, 5)
    cetak_matriks("ReLU + saturasi 0..255 (isi fm_mem):", fm, 3)
    cetak_matriks("Max pooling 2x2 -> 3x3 (isi result_mem):", [res[0:3], res[3:6], res[6:9]], 3)
    print("\nYang harus muncul di board (HEX3 = indeks, HEX2..0 = nilai):")
    for i, v in enumerate(res):
        print(f"  KEY1 {i}x  ->  {i} {v:03d}")

    if a.pratinjau:
        simpan_pratinjau(a.pratinjau, a.png, img, fm, res)
        print(f"\nPratinjau disimpan: {a.pratinjau}")
    if a.cek:
        print("\n--cek: src/ dan demo/hasil_diharapkan.txt tidak diubah.")
        return
    tulis_vhd(ker, img, res, sumber)
    os.makedirs(os.path.dirname(OUT_RES), exist_ok=True)
    with open(OUT_RES, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(str(v) for v in res) + "\n")
    print(f"\nDitulis: {os.path.relpath(OUT_VHD, ROOT)} dan {os.path.relpath(OUT_RES, ROOT)}")
    print("Sekarang compile ulang: lihat quartus_de1_demo/README.md")


if __name__ == "__main__":
    main()
