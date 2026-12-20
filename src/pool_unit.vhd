-- =============================================================================
-- Modul     : pool_unit
-- Pemilik   : Alexander Abie
-- Deskripsi : Register maksimum 8 bit + komparator. pool_clr -> 0, pool_en -> bandingkan dan perbarui.
-- Kontrak   : Tabel 2.12 (Bab II). Jangan ubah nama, lebar, atau tipe port
--             tanpa kesepakatan seluruh anggota.
-- Status    : SELESAI - lolos simulasi (lihat Tabel 3.1)
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pool_unit is
  port (
    clk      : in  std_logic;  -- Clock sistem
    rst      : in  std_logic;  -- Reset aktif rendah
    pool_clr : in  std_logic;  -- Reset register maksimum ke 0
    pool_en  : in  std_logic;  -- Enable pembandingan
    fm_rdata : in  unsigned(7 downto 0);  -- Nilai dari memori peta fitur
    max_val  : out unsigned(7 downto 0)  -- Nilai maksimum blok
  );
end entity;

architecture rtl of pool_unit is
  signal max_reg : unsigned(7 downto 0) := (others => '0');
begin
  max_val <= max_reg;

  process(clk, rst)
  begin
    if rst = '0' then
      max_reg <= (others => '0');
    elsif rising_edge(clk) then
      if pool_clr = '1' then               -- Prioritas atas pool_en
        max_reg <= (others => '0');
      elsif pool_en = '1' then
        if fm_rdata > max_reg then
          max_reg <= fm_rdata;
        end if;
      end if;
    end if;
  end process;
end architecture;
