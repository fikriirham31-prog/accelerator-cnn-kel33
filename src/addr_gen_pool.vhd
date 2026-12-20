-- =============================================================================
-- Modul     : addr_gen_pool
-- Pemilik   : Alexander Abie
-- Deskripsi : Counter pool_p, pool_q (0-2) dan pool_cnt (0-5). fm_raddr = (2p+di)*6 + (2q+dj). res_waddr = 3p + q.
-- Kontrak   : Tabel 2.11 (Bab II). Jangan ubah nama, lebar, atau tipe port
--             tanpa kesepakatan seluruh anggota.
-- Status    : SELESAI - lolos simulasi (lihat Tabel 3.1)
-- Jadwal    : 6 siklus per blok 2x2 (fm_mem baca sinkron):
--             c=0     : pool_clr, alamat elemen (0,0)
--             c=1..4  : data tiba, pool_en (alamat elemen berikutnya c<=3)
--             c=5     : max final, res_we menulis ke res_waddr
--             Urutan elemen: c=0:(0,0) 1:(0,1) 2:(1,0) 3:(1,1) -> (di,dj)
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity addr_gen_pool is
  port (
    clk       : in  std_logic;  -- Clock sistem
    rst       : in  std_logic;  -- Reset aktif rendah
    clr_all   : in  std_logic;  -- Kosongkan seluruh counter
    pool_run  : in  std_logic;  -- Enable counter (state POOL)
    pool_cnt  : out unsigned(2 downto 0);  -- Urutan siklus dalam satu blok (0-5)
    fm_raddr  : out unsigned(5 downto 0);  -- Alamat baca peta fitur
    res_waddr : out unsigned(3 downto 0);  -- Alamat tulis memori hasil (0-8)
    pool_done : out std_logic  -- Flag 9 blok selesai
  );
end entity;

architecture rtl of addr_gen_pool is
  signal pool_p, pool_q : integer range 0 to 2 := 0;
  signal c              : integer range 0 to 5 := 0;
  signal done_reg       : std_logic := '0';
  signal di, dj         : integer range 0 to 1;
begin
  pool_cnt  <= to_unsigned(c, 3);
  pool_done <= done_reg;
  res_waddr <= to_unsigned(3 * pool_p + pool_q, 4);

  -- Offset elemen dalam blok 2x2 (c>=4 tidak dipakai, dipaksa 0 agar alamat valid)
  di <= 1 when (c = 2 or c = 3) else 0;
  dj <= 1 when (c = 1 or c = 3) else 0;

  fm_raddr <= to_unsigned((2 * pool_p + di) * 6 + (2 * pool_q + dj), 6);

  p_cnt : process(clk, rst)
  begin
    if rst = '0' then
      pool_p <= 0; pool_q <= 0; c <= 0; done_reg <= '0';
    elsif rising_edge(clk) then
      if clr_all = '1' then
        pool_p <= 0; pool_q <= 0; c <= 0; done_reg <= '0';
      elsif pool_run = '1' and done_reg = '0' then
        if c = 5 then
          c <= 0;
          if pool_q = 2 then
            pool_q <= 0;
            if pool_p = 2 then
              pool_p   <= 0;
              done_reg <= '1';   -- Blok ke-9 selesai (sticky sampai clr_all)
            else
              pool_p <= pool_p + 1;
            end if;
          else
            pool_q <= pool_q + 1;
          end if;
        else
          c <= c + 1;
        end if;
      end if;
    end if;
  end process;
end architecture;
