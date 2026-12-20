-- =============================================================================
-- Modul     : relu_sat
-- Pemilik   : Nicholas Hutapea
-- Deskripsi : Kombinasional: acc(19)=1 -> 0; acc(18 downto 8) /= 0 -> 255; selain itu acc(7 downto 0).
-- Kontrak   : Tabel 2.9 (Bab II). Jangan ubah nama, lebar, atau tipe port
--             tanpa kesepakatan seluruh anggota.
-- Status    : SELESAI - lolos simulasi (lihat Tabel 3.1)
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity relu_sat is
  port (
    acc      : in  signed(19 downto 0);  -- Hasil akumulasi dari MAC
    relu_out : out unsigned(7 downto 0)  -- Nilai terbatas 0-255
  );
end entity;

architecture rtl of relu_sat is
begin
  process(acc)
  begin
    if acc(19) = '1' then                          -- Negatif -> ReLU memotong ke 0
      relu_out <= (others => '0');
    elsif unsigned(acc(18 downto 8)) /= 0 then     -- Lebih dari 255 -> saturasi
      relu_out <= (others => '1');
    else
      relu_out <= unsigned(acc(7 downto 0));
    end if;
  end process;
end architecture;
