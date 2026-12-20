-- =============================================================================
-- Modul     : fm_mem
-- Pemilik   : Alexander Abie
-- Deskripsi : Memori peta fitur 36 x 8 bit.
-- Kontrak   : Tabel 2.10 (Bab II). Jangan ubah nama, lebar, atau tipe port
--             tanpa kesepakatan seluruh anggota.
-- Status    : SELESAI - lolos simulasi (lihat Tabel 3.1)
-- Catatan   : Baca SINKRON (fm_rdata muncul 1 siklus setelah fm_raddr),
--             sama seperti kernel_reg dan image_mem. Jadwal POOL bergantung
--             pada latensi ini.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity fm_mem is
  port (
    clk      : in  std_logic;  -- Clock sistem
    fm_we    : in  std_logic;  -- Enable tulis dari FSM
    fm_waddr : in  unsigned(5 downto 0);  -- Alamat tulis (0-35)
    relu_out : in  unsigned(7 downto 0);  -- Data tulis
    fm_raddr : in  unsigned(5 downto 0);  -- Alamat baca (0-35)
    fm_rdata : out unsigned(7 downto 0)  -- Data baca
  );
end entity;

architecture rtl of fm_mem is
  type mem_t is array (0 to 35) of unsigned(7 downto 0);
  signal mem     : mem_t := (others => (others => '0'));
  signal rd_reg  : unsigned(7 downto 0) := (others => '0');
begin
  fm_rdata <= rd_reg;

  process(clk)
  begin
    if rising_edge(clk) then
      if fm_we = '1' and to_integer(fm_waddr) <= 35 then
        mem(to_integer(fm_waddr)) <= relu_out;
      end if;
      if to_integer(fm_raddr) <= 35 then
        rd_reg <= mem(to_integer(fm_raddr));
      else
        rd_reg <= (others => '0');
      end if;
    end if;
  end process;
end architecture;
