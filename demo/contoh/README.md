# Contoh gambar PNG untuk demo DE1

Akselerator cuma nerima gambar **8x8 grayscale**, jadi gambar apa pun bakal diperkecil jadi 64 kotak.
Detail kecil (mata, garis) hilang; yang tersisa cuma blok terang/gelap besar. Itu normal.

Semua contoh di sini sudah dicek di simulasi GHDL (`tb_de1_top_demo` LULUS untuk ketiganya).
File `*_hasil.txt` = output lengkap skrip (8x8, konvolusi 6x6, ReLU, pooling 3x3).
File `*_pratinjau.png` = gambar asli | 8x8 yang dikirim | ReLU 6x6 | hasil 3x3.

| Gambar | Perintah (dari folder repo) | HEX indeks 0..8 |
|---|---|---|
| `tanda_plus.png` | `python python/make_demo_image.py --png demo/contoh/tanda_plus.png` | 000 084 000 084 000 084 000 084 000 |
| `senyum.png` | `python python/make_demo_image.py --png demo/contoh/senyum.png` | 077 042 077 084 042 084 119 055 119 |
| `anak_ayam.png` | `python python/make_demo_image.py --png demo/contoh/anak_ayam.png --normal --balik --skala 4 --kernel="-1,-1,-1,-1,8,-1,-1,-1,-1"` | 139 032 011 090 119 029 167 038 135 |

Catatan:
- `tanda_plus` paling gampang dijelasin: kernel deteksi tepi bikin hasil 3x3 berbentuk tanda plus juga (084 di atas, kiri, kanan, bawah).
- `anak_ayam` warnanya pucat semua (kuning muda di latar terang), jadi pakai `--normal` (regangkan kontras)
  dan `--balik` (bagian gelap jadi terang). Yang kebaca di 8x8: jengger merah (atas tengah), paruh, dan kaki (bawah).
- Balik ke gambar bawaan (`086 086 075 064 084 111 064 111 097`):
  `python python/make_demo_image.py` (tanpa argumen), terus compile ulang.
