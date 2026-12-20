-- =============================================================================
-- Modul     : image_mem
-- Pemilik   : Nicholas Hutapea
-- Deskripsi : Memori citra 64 x 8 bit tanpa tanda, baca sinkron (data muncul 1 siklus setelah alamat). Counter tulis img_cnt (0-63).
-- Kontrak   : Tabel 2.6 (Bab II). Jangan ubah nama, lebar, atau tipe port
--             tanpa kesepakatan seluruh anggota.
-- Status    : SELESAI - lolos simulasi (lihat Tabel 3.1)
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity image_mem is
  port (
    clk      : in  std_logic;  -- Clock sistem
    rst      : in  std_logic;  -- Reset aktif rendah
    img_we   : in  std_logic;  -- Enable tulis dari FSM
    rx_data  : in  std_logic_vector(7 downto 0);  -- Data piksel dari UART RX
    pix_addr : in  unsigned(5 downto 0);  -- Alamat baca piksel (0-63)
    pix_val  : out unsigned(7 downto 0);  -- Piksel pada pix_addr
    img_full : out std_logic  -- Flag 64 byte citra terisi
  );
end entity;

architecture rtl of image_mem is
  type mem_t is array (0 to 63) of unsigned(7 downto 0);
  signal mem      : mem_t := (others => (others => '0'));
  signal img_cnt  : integer range 0 to 63 := 0;   -- Pointer tulis
  signal full_reg : std_logic := '0';
  signal val_reg  : unsigned(7 downto 0) := (others => '0');
  signal wr_en    : std_logic;
begin
  pix_val  <= val_reg;
  img_full <= full_reg;
  wr_en    <= img_we and not full_reg;  -- Tulis berlebih setelah penuh diabaikan

  -- Pointer dan flag (dengan reset)
  p_ctl : process(clk, rst)
  begin
    if rst = '0' then
      img_cnt  <= 0;
      full_reg <= '0';
    elsif rising_edge(clk) then
      if wr_en = '1' then
        if img_cnt = 63 then
          full_reg <= '1';
        else
          img_cnt <= img_cnt + 1;
        end if;
      end if;
    end if;
  end process;

  -- Array memori (tanpa reset agar bisa diinfer sebagai RAM) + baca sinkron
  p_mem : process(clk)
  begin
    if rising_edge(clk) then
      if wr_en = '1' then
        mem(img_cnt) <= unsigned(rx_data);
      end if;
      val_reg <= mem(to_integer(pix_addr));
    end if;
  end process;
end architecture;
