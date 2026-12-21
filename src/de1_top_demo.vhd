-- =============================================================================
-- Modul     : de1_top_demo
-- Deskripsi : Varian DEMO wrapper board DE1 (Cyclone II EP2C20F484C7) untuk
--             pengujian TANPA kabel USB-RS232.
--             Gambar + kernel (73 byte) ditanam sebagai ROM konstanta DEMO_ROM di
--             src/demo_image_pkg.vhd. File itu dibuat oleh python/make_demo_image.py
--             dari demo/gambar_demo.txt, jadi gambarnya bisa diganti sendiri. Sebuah FSM kecil ("demo loader")
--             mengirim 73 byte itu sebagai sinyal serial UART 8N1 115200 bps
--             ke jalur rx_serial di dalam chip, persis seperti yang dikirim PC.
--             Jadi de1_top, top_module, dan 13 modul inti (termasuk uart_rx)
--             TIDAK diubah sama sekali, dan uart_rx tetap ikut teruji di board.
--
--             Kapan data dikirim:
--               * Setelah board diprogram (power-up), tunggu START_DELAY siklus
--                 (default 60 ms), lalu kirim 73 byte (~7 ms).
--               * Setiap KEY0 (RESET) ditekan lalu dilepas: loader ikut di-reset,
--                 tunggu START_DELAY (lebih lama dari debounce RESET 20 ms di
--                 display_unit, jadi inti sudah keluar dari reset), lalu kirim
--                 ulang. Hasil akhirnya selalu sama.
--
--             Pemetaan pin sama dengan de1_top (KEY0 = RESET, KEY1 = NEXT,
--             LEDG0 = RX, LEDG1 = DONE, HEX3 = indeks, HEX2..0 = nilai), plus:
--               LEDR0 = loader sedang mengirim, LEDR1 = loader selesai (73 byte)
--             UART_RXD dari port DB9 TIDAK dipakai; UART_TXD mengirim 9 hasil ke PC saat DONE.
--
--             Hasil yang diharapkan untuk gambar bawaan ("example"):
--               086 086 075 064 084 111 064 111 097
--             (untuk gambar lain lihat demo/hasil_diharapkan.txt)
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.demo_image_pkg.all;

entity de1_top_demo is
  generic (
    CLKS_PER_BIT : integer := 434;       -- 50 MHz / 115200 bps
    START_DELAY  : integer := 3000000    -- 60 ms @ 50 MHz (> debounce 20 ms)
  );
  port (
    CLOCK_50 : in  std_logic;
    KEY      : in  std_logic_vector(3 downto 0);   -- Aktif rendah
    LEDG     : out std_logic_vector(7 downto 0);   -- Aktif tinggi
    LEDR     : out std_logic_vector(9 downto 0);   -- Aktif tinggi
    HEX0     : out std_logic_vector(6 downto 0);   -- Aktif rendah, bit 0 = a
    HEX1     : out std_logic_vector(6 downto 0);
    HEX2     : out std_logic_vector(6 downto 0);
    HEX3     : out std_logic_vector(6 downto 0);
    UART_RXD : in  std_logic;                      -- Tidak dipakai di mode demo
    UART_TXD : out std_logic
  );
end entity;

architecture rtl of de1_top_demo is
  -- ROM gambar ada di src/demo_image_pkg.vhd (dibuat python/make_demo_image.py)
  constant N_BYTES : integer := DEMO_N_BYTES;

  -- Frame UART: 1 start + 8 data + 2 stop (stop kedua = jeda antar byte)
  constant FRAME_BITS : integer := 11;

  type t_ld is (LD_WAIT, LD_SEND, LD_DONE);
  signal ld_state : t_ld := LD_WAIT;
  signal key0_s1, key0_s2 : std_logic := '1';
  signal dly_cnt  : integer range 0 to START_DELAY := 0;
  signal baud_cnt : integer range 0 to CLKS_PER_BIT - 1 := 0;
  signal bit_idx  : integer range 0 to FRAME_BITS - 1 := 0;
  signal byte_idx : integer range 0 to N_BYTES - 1 := 0;
  signal frame    : std_logic_vector(FRAME_BITS - 1 downto 0) := (others => '1');
  signal tx       : std_logic := '1';   -- Jalur serial internal ke de1_top

  function make_frame(b : integer) return std_logic_vector is
  begin
    -- Bit 0 dikirim pertama: start '0', data LSB dulu, lalu 2 stop '1'
    return "11" & std_logic_vector(to_unsigned(b, 8)) & '0';
  end function;
begin

  -- Inti + wrapper board asli, tanpa perubahan. UART_RXD diganti jalur internal.
  -- de1_top menerima baud rate (bukan CLKS_PER_BIT), jadi dikonversi balik:
  -- 434 siklus/bit -> 115207 bps -> de1_top menghitung lagi 434. Pengirim dan
  -- penerima internal selalu memakai pembagi yang sama.
  U_DE1 : entity work.de1_top
    generic map (CLK_FREQ_HZ => 50000000,
                 BAUD_RATE   => (50000000 + CLKS_PER_BIT / 2) / CLKS_PER_BIT)
    port map (
      CLOCK_50 => CLOCK_50,
      KEY      => KEY,
      LEDG     => LEDG,
      LEDR     => open,               -- Diganti indikator loader di bawah
      HEX0     => HEX0,
      HEX1     => HEX1,
      HEX2     => HEX2,
      HEX3     => HEX3,
      UART_RXD => tx,
      UART_TXD => UART_TXD
    );

  -- Demo loader: pengganti PC + kabel, mengirim DEMO_ROM lewat UART 8N1
  p_loader : process(CLOCK_50)
  begin
    if rising_edge(CLOCK_50) then
      key0_s1 <= KEY(0);
      key0_s2 <= key0_s1;

      if key0_s2 = '0' then           -- KEY0 ditekan: ulang dari awal
        ld_state <= LD_WAIT;
        dly_cnt  <= 0;
        tx       <= '1';
      else
        case ld_state is
          when LD_WAIT =>             -- Tunggu inti keluar dari reset
            tx <= '1';
            if dly_cnt = START_DELAY - 1 then
              dly_cnt  <= 0;
              byte_idx <= 0;
              bit_idx  <= 0;
              baud_cnt <= 0;
              frame    <= make_frame(DEMO_ROM(0));
              ld_state <= LD_SEND;
            else
              dly_cnt <= dly_cnt + 1;
            end if;

          when LD_SEND =>
            tx <= frame(bit_idx);
            if baud_cnt = CLKS_PER_BIT - 1 then
              baud_cnt <= 0;
              if bit_idx = FRAME_BITS - 1 then
                bit_idx <= 0;
                if byte_idx = N_BYTES - 1 then
                  ld_state <= LD_DONE;
                else
                  byte_idx <= byte_idx + 1;
                  frame    <= make_frame(DEMO_ROM(byte_idx + 1));
                end if;
              else
                bit_idx <= bit_idx + 1;
              end if;
            else
              baud_cnt <= baud_cnt + 1;
            end if;

          when LD_DONE =>
            tx <= '1';
        end case;
      end if;
    end if;
  end process;

  LEDR(0)          <= '1' when ld_state = LD_SEND else '0';
  LEDR(1)          <= '1' when ld_state = LD_DONE else '0';
  LEDR(9 downto 2) <= (others => '0');

end architecture;
