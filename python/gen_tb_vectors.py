"""Bangkitkan test vector untuk testbench top level (tb/tb_top_module.vhd).

Untuk tiap kasus ditulis tiga file di tb/vectors/:
    <nama>_in.txt   73 byte (9 kernel + 64 piksel), satu bilangan 0-255 per baris
    <nama>_fm.txt   36 nilai peta fitur setelah ReLU + saturasi (urutan baris)
    <nama>_res.txt  9 nilai hasil max pooling (urutan baris, indeks 0-8)

Semua nilai acuan dihitung oleh golden_model.py sehingga FPGA harus sama persis.

Contoh:
    python python/gen_tb_vectors.py            # tulis seluruh kasus standar
"""
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import golden_model as g  # noqa: E402

OUT = os.path.join(HERE, "..", "tb", "vectors")


def kasus():
    """Daftar (nama, citra 8x8, kernel 3x3)."""
    k = []
    # 1. Contoh demo (nilai kecil, hasil bervariasi)
    rng = np.random.default_rng(42)
    k.append(("example", rng.integers(0, 41, (8, 8)), rng.integers(-1, 3, (3, 3))))
    # 2. Acak penuh (piksel 0-255, bobot -128..127)
    for s in (1, 2, 3):
        rng = np.random.default_rng(s)
        k.append((f"seed{s}", rng.integers(0, 256, (8, 8)), rng.integers(-128, 128, (3, 3))))
    # 2b. Acak dengan bobot kecil agar hasil tidak didominasi 0/255
    for s in (11, 12, 13):
        rng = np.random.default_rng(s)
        k.append((f"small{s}", rng.integers(0, 256, (8, 8)), rng.integers(-2, 3, (3, 3))))
    # 3. Akumulasi negatif terbesar: semua piksel 255, semua bobot -128 -> ReLU 0
    k.append(("max_neg", np.full((8, 8), 255), np.full((3, 3), -128)))
    # 4. Akumulasi positif terbesar: semua piksel 255, semua bobot 127 -> saturasi 255
    k.append(("max_pos", np.full((8, 8), 255), np.full((3, 3), 127)))
    # 5. Citra nol: semua hasil 0
    k.append(("zeros", np.zeros((8, 8), int), np.full((3, 3), 127)))
    # 6. Kernel identitas (bobot tengah 1): hasil = max citra 4x4 yang tergeser
    ker = np.zeros((3, 3), int); ker[1, 1] = 1
    k.append(("identity", np.arange(64).reshape(8, 8) * 3 % 256, ker))
    # 7. Hasil tepat di sekitar batas saturasi 255/256
    img = np.zeros((8, 8), int); img[0, 0] = 1; img[1, 1] = 255; img[1, 4] = 128; img[4, 1] = 1
    ker = np.zeros((3, 3), int); ker[1, 1] = 1; ker[0, 0] = 1
    k.append(("sat_edge", img, ker))
    # 8. Campuran tanda dengan nilai batas -128 dan 127
    rng = np.random.default_rng(7)
    ker = np.array([[-128, 127, -1], [0, 1, -128], [127, -2, 64]])
    k.append(("mixed", rng.integers(0, 256, (8, 8)), ker))
    # 9. Kernel nol (Bab III top level kasus 3): semua hasil 0
    rng = np.random.default_rng(5)
    k.append(("kernel0", rng.integers(0, 256, (8, 8)), np.zeros((3, 3), int)))
    # 10. Kernel semua -1 dengan piksel positif (Bab III top level kasus 5): ReLU -> semua 0
    rng = np.random.default_rng(6)
    k.append(("neg1", rng.integers(1, 256, (8, 8)), np.full((3, 3), -1)))
    # 11. Gambar PNG anak ayam (demo/contoh/anak_ayam.png, --normal --balik --skala 4),
    #     sudah diubah ke 8x8 oleh make_demo_image.py. Kernel Laplacian 8-tetangga.
    #     Dipakai di board lewat UART: python python/de1_test.py --port COMx --case anak_ayam
    img = np.array([[25, 25, 33, 63, 34, 25, 25, 25],
                    [17, 18, 12, 18, 5, 15, 18, 17],
                    [9, 11, 35, 22, 16, 4, 12, 10],
                    [8, 7, 25, 28, 5, 7, 7, 12],
                    [21, 7, 0, 0, 2, 9, 10, 20],
                    [15, 12, 1, 1, 1, 3, 8, 16],
                    [11, 16, 39, 25, 26, 35, 17, 11],
                    [6, 18, 40, 32, 33, 40, 17, 6]])
    ker = np.full((3, 3), -1); ker[1, 1] = 8
    k.append(("anak_ayam", img, ker))
    return k


def tulis(path, nilai):
    with open(path, "w") as f:
        f.write("\n".join(str(int(v)) for v in nilai) + "\n")


def main():
    os.makedirs(OUT, exist_ok=True)
    for nama, img, ker in kasus():
        img = np.asarray(img, dtype=np.int64); ker = np.asarray(ker, dtype=np.int64)
        fm = g.relu_sat(g.conv_valid(img, ker))
        res = g.max_pool(fm)
        data = g.to_bytes(img, ker)
        assert len(data) == 73
        tulis(os.path.join(OUT, f"{nama}_in.txt"), data)
        tulis(os.path.join(OUT, f"{nama}_fm.txt"), fm.flatten())
        tulis(os.path.join(OUT, f"{nama}_res.txt"), res.flatten())
        print(f"{nama:9s} hasil = {res.flatten().tolist()}")


if __name__ == "__main__":
    main()
