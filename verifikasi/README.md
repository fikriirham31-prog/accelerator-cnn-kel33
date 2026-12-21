# Paket verifikasi untuk dosen

Panduan lengkap (langkah demi langkah + semua kode): dokumen **Paket Verifikasi untuk Dosen - Kelompok 33** (.docx/.pdf).

| Apa | Perintah |
|---|---|
| Aplikasi laptop (input kernel + gambar, hitung acuan, kirim ke FPGA, bandingkan) | `py verifikasi\uji_fpga.py` |
| Katalog 118 test vector (visual) | buka `verifikasi/test_vectors.html` |
| ModelSim: semua testbench semua modul + 118 test vector | `do verifikasi/modelsim/compile_semua.do` lalu `do verifikasi/modelsim/run_semua_modul.do` |
| ModelSim: 118 test vector dengan wave | `do verifikasi/modelsim/run_verifikasi.do` |
| ModelSim: input dari dosen (dari aplikasi, "Simpan untuk ModelSim") | `do verifikasi/modelsim/run_dosen.do` |
| Cek hasil simulasi di laptop | `py verifikasi\uji_fpga.py --cek-sim` |
| Bangkitkan ulang test vector + cek silang 3 model referensi | `py verifikasi\buat_test_vector.py` |
| Versi GHDL dari run_semua_modul.do | `bash verifikasi/cek_ghdl.sh` |

Sumber test vector: contoh di buku Dive into Deep Learning bab 7.2 (https://d2l.ai/chapter_convolutional-neural-networks/conv-layer.html),
kernel standar Wikipedia (https://en.wikipedia.org/wiki/Kernel_(image_processing), https://en.wikipedia.org/wiki/Sobel_operator),
citra 8x8 dataset UCI Optical Recognition of Handwritten Digits (https://archive.ics.uci.edu/dataset/80/optical+recognition+of+handwritten+digits),
plus kasus batas dan acak. Output acuan dihitung dengan `cnn_ref.py` (Python murni), `python/golden_model.py` (NumPy),
dan SciPy `correlate2d` + scikit-image `block_reduce`; ketiganya sama untuk 118/118 kasus (`cek_referensi.txt`).
