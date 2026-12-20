-- =============================================================================
-- Modul     : kernel_reg
-- Pemilik   : Nicholas Hutapea
-- Deskripsi : Register file 9 x 8 bit bertanda. Counter tulis k_cnt (0-8),
--             flag k_full saat 9 byte terisi. Baca sinkron (data muncul
--             1 siklus setelah alamat).
-- Kontrak   : Tabel 2.5 (Bab II). Jangan ubah nama, lebar, atau tipe port
--             tanpa kesepakatan seluruh anggota.
-- Status    : SELESAI - lolos tb_kernel_reg
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity kernel_reg is
  port (
    clk     : in  std_logic;                      -- Clock sistem 50 MHz
    rst     : in  std_logic;                      -- Reset aktif rendah
    k_we    : in  std_logic;                      -- Enable tulis dari FSM
    rx_data : in  std_logic_vector(7 downto 0);   -- Byte kernel dari UART RX
    k_addr  : in  unsigned(3 downto 0);           -- Alamat baca bobot (0-8)
    k_val   : out signed(7 downto 0);             -- Bobot pada k_addr
    k_full  : out std_logic                       -- Flag 9 byte kernel terisi
  );
end entity;

architecture rtl of kernel_reg is
  type reg_array is array (0 to 8) of signed(7 downto 0);

  signal regs     : reg_array := (others => (others => '0'));  -- 9 register bobot
  signal k_cnt    : integer range 0 to 8 := 0;                 -- Pointer tulis
  signal full_reg : std_logic := '0';                          -- Flag penuh
  signal val_reg  : signed(7 downto 0) := (others => '0');     -- Keluaran baca sinkron
begin
  -- Penugasan kontinu register internal ke port output
  k_val  <= val_reg;
  k_full <= full_reg;

  process(clk, rst)
  begin
    -- Reset: kosongkan isi register, counter, dan flag
    if rst = '0' then
      regs     <= (others => (others => '0'));
      k_cnt    <= 0;
      full_reg <= '0';
      val_reg  <= (others => '0');

    elsif rising_edge(clk) then
      -- 1. TULIS: hanya jika k_we = '1' dan belum penuh (tulis berlebih diabaikan)
      if k_we = '1' and full_reg = '0' then
        regs(k_cnt) <= signed(rx_data);
        if k_cnt = 8 then
          full_reg <= '1';          -- Byte ke-9 tertulis
        else
          k_cnt <= k_cnt + 1;
        end if;
      end if;

      -- 2. BACA SINKRON: data muncul 1 siklus setelah alamat
      --    Alamat di luar 0-8 mengembalikan 0
      if to_integer(k_addr) <= 8 then
        val_reg <= regs(to_integer(k_addr));
      else
        val_reg <= (others => '0');
      end if;
    end if;
  end process;
end architecture;
