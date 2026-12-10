-- =============================================================================
-- FILE INI DIBUAT OTOMATIS oleh python/make_demo_image.py. Jangan edit manual:
-- ubah demo/gambar_demo.txt lalu jalankan  python python/make_demo_image.py
-- Sumber      : demo/gambar_demo.txt
-- Kernel 3x3  : [[0, 0, 2], [0, -1, 0], [2, -1, 0]]
-- Hasil HEX2..0 yang diharapkan (indeks 0..8):
--   086 086 075 064 084 111 064 111 097
-- =============================================================================
package demo_image_pkg is
  constant DEMO_N_BYTES : integer := 73;
  type demo_rom_t is array (0 to DEMO_N_BYTES - 1) of integer range 0 to 255;
  -- Urutan kirim sama seperti dari PC: 9 byte kernel (komplemen dua), 64 piksel
  constant DEMO_ROM : demo_rom_t := (
    -- Kernel
      0,   0,   2,   0, 255,   0,   2, 255,   0,
    -- Gambar 8x8, baris demi baris
      3,  31,  26,  17,  17,  35,   3,  28,
      8,   3,  21,  40,  30,  31,  29,  32,
     21,   5,  34,  18,  20,  15,   7,  37,
     32,  26,  16,  33,  22,  18,  18,   9,
      3,  22,  36,   2,  35,  33,  11,  25,
      6,  31,  28,  14,   2,  39,  18,  36,
     27,  31,  31,   7,  14,  19,  20,   1,
     22,   6,  30,  28,  37,  30,  15,  39
  );
end package;
