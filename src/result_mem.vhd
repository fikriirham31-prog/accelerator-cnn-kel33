-- =============================================================================
-- Modul     : result_mem
-- Pemilik   : Alexander Abie
-- Deskripsi : Memori hasil 9 x 8 bit (peta fitur akhir 3x3).
-- Kontrak   : Tabel 2.13 (Bab II). Jangan ubah nama, lebar, atau tipe port
--             tanpa kesepakatan seluruh anggota.
-- Status    : SELESAI - lolos simulasi (lihat Tabel 3.1)
-- Catatan   : Baca KOMBINASIONAL (res_val langsung mengikuti idx) karena
--             hanya dipakai untuk tampilan. Tidak ada reset, jadi isi lama
--             bertahan sampai ditimpa proses berikutnya.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity result_mem is
  port (
    clk       : in  std_logic;  -- Clock sistem
    res_we    : in  std_logic;  -- Enable tulis dari FSM
    res_waddr : in  unsigned(3 downto 0);  -- Alamat tulis (0-8)
    max_val   : in  unsigned(7 downto 0);  -- Data tulis
    idx       : in  unsigned(3 downto 0);  -- Indeks baca dari unit tampilan
    res_val   : out unsigned(7 downto 0)  -- Nilai hasil pada idx
  );
end entity;

architecture rtl of result_mem is
  type mem_t is array (0 to 8) of unsigned(7 downto 0);
  signal mem : mem_t := (others => (others => '0'));
begin
  process(clk)
  begin
    if rising_edge(clk) then
      if res_we = '1' and to_integer(res_waddr) <= 8 then
        mem(to_integer(res_waddr)) <= max_val;
      end if;
    end if;
  end process;

  -- Indeks di luar 0-8 -> 0
  res_val <= mem(to_integer(idx)) when to_integer(idx) <= 8 else (others => '0');
end architecture;
