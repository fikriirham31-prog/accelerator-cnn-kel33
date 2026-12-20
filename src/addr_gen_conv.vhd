-- =============================================================================
-- Modul     : addr_gen_conv
-- Pemilik   : Nicholas Hutapea
-- Deskripsi : Counter out_r, out_c (0-5) dan mac_cnt (0-10). pix_addr = out_r*8 + out_c + offset(m), offset = 0,1,2,8,9,10,16,17,18 (LUT). fm_waddr = out_r*6 + out_c.
-- Kontrak   : Tabel 2.7 (Bab II). Jangan ubah nama, lebar, atau tipe port
--             tanpa kesepakatan seluruh anggota.
-- Status    : SELESAI - lolos simulasi (lihat Tabel 3.1)
-- Jadwal    : 11 siklus per posisi (karena memori baca sinkron):
--             m=0     : acc_clr, alamat bobot/piksel ke-0 diberikan
--             m=1..9  : data ke-(m-1) tiba, acc_en (alamat ke-m diberikan, m<=8)
--             m=10    : akumulator final, fm_we menulis relu_out ke fm_waddr
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity addr_gen_conv is
  port (
    clk       : in  std_logic;  -- Clock sistem
    rst       : in  std_logic;  -- Reset aktif rendah
    clr_all   : in  std_logic;  -- Kosongkan seluruh counter
    conv_run  : in  std_logic;  -- Enable counter (state CONV)
    mac_cnt   : out unsigned(3 downto 0);  -- Urutan siklus dalam satu posisi (0-10)
    pix_addr  : out unsigned(5 downto 0);  -- Alamat piksel
    k_addr    : out unsigned(3 downto 0);  -- Alamat bobot
    fm_waddr  : out unsigned(5 downto 0);  -- Alamat tulis peta fitur
    conv_done : out std_logic  -- Flag 36 posisi selesai
  );
end entity;

architecture rtl of addr_gen_conv is
  type offs_t is array (0 to 8) of integer range 0 to 18;
  constant OFFS : offs_t := (0, 1, 2, 8, 9, 10, 16, 17, 18);  -- Offset jendela 3x3

  signal out_r, out_c : integer range 0 to 5  := 0;
  signal m            : integer range 0 to 10 := 0;
  signal done_reg     : std_logic := '0';
begin
  mac_cnt   <= to_unsigned(m, 4);
  conv_done <= done_reg;
  fm_waddr  <= to_unsigned(out_r * 6 + out_c, 6);

  -- Alamat bobot: 0-8; di luar itu (m=9,10) dipaksa 0 (data tidak dipakai)
  k_addr <= to_unsigned(m, 4) when m <= 8 else (others => '0');

  -- Alamat piksel = basis jendela + offset LUT
  pix_addr <= to_unsigned(out_r * 8 + out_c + OFFS(m), 6) when m <= 8
              else to_unsigned(out_r * 8 + out_c, 6);

  p_cnt : process(clk, rst)
  begin
    if rst = '0' then
      out_r <= 0; out_c <= 0; m <= 0; done_reg <= '0';
    elsif rising_edge(clk) then
      if clr_all = '1' then
        out_r <= 0; out_c <= 0; m <= 0; done_reg <= '0';
      elsif conv_run = '1' and done_reg = '0' then
        if m = 10 then
          m <= 0;
          if out_c = 5 then
            out_c <= 0;
            if out_r = 5 then
              out_r    <= 0;
              done_reg <= '1';   -- Posisi ke-36 selesai (sticky sampai clr_all)
            else
              out_r <= out_r + 1;
            end if;
          else
            out_c <= out_c + 1;
          end if;
        else
          m <= m + 1;
        end if;
      end if;
    end if;
  end process;
end architecture;
