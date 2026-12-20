-- =============================================================================
-- Modul     : mac_unit
-- Pemilik   : Nicholas Hutapea
-- Deskripsi : 1 pengali + 1 akumulator 20 bit bertanda. Piksel u8 diperluas ke 9 bit bertanda, hasil kali 17 bit, sign-extend ke 20 bit. acc_clr diprioritaskan atas acc_en.
-- Kontrak   : Tabel 2.8 (Bab II). Jangan ubah nama, lebar, atau tipe port
--             tanpa kesepakatan seluruh anggota.
-- Status    : SELESAI - lolos simulasi (lihat Tabel 3.1)
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity mac_unit is
  port (
    clk     : in  std_logic;  -- Clock sistem
    rst     : in  std_logic;  -- Reset aktif rendah
    acc_clr : in  std_logic;  -- Reset akumulator ke 0
    acc_en  : in  std_logic;  -- Akumulasi hasil kali
    pix_val : in  unsigned(7 downto 0);  -- Piksel dari memori citra
    k_val   : in  signed(7 downto 0);  -- Bobot dari register kernel
    acc     : out signed(19 downto 0)  -- Hasil akumulasi satu posisi
  );
end entity;

architecture rtl of mac_unit is
  signal prod    : signed(16 downto 0);            -- 9 bit x 8 bit = 17 bit
  signal acc_reg : signed(19 downto 0) := (others => '0');
begin
  -- Piksel tanpa tanda diperluas ke 9 bit bertanda agar perkalian bertanda benar
  prod <= signed('0' & std_logic_vector(pix_val)) * k_val;
  acc  <= acc_reg;

  process(clk, rst)
  begin
    if rst = '0' then
      acc_reg <= (others => '0');
    elsif rising_edge(clk) then
      if acc_clr = '1' then            -- Prioritas tertinggi
        acc_reg <= (others => '0');
      elsif acc_en = '1' then
        acc_reg <= acc_reg + resize(prod, 20);
      end if;
    end if;
  end process;
end architecture;
