-- =============================================================================
-- Modul     : de1_top
-- Deskripsi : Wrapper top-level khusus board Altera/Terasic DE1
--             (Cyclone II EP2C20F484C7). Isinya hanya top_module (tidak diubah)
--             plus penyesuaian ke I/O board:
--               * HEX0-HEX3 di DE1 punya pin segmen sendiri per digit (tidak ada
--                 pin anode/multiplex). Keluaran an/seg yang di-scan ~1 kHz
--                 di-"demultiplex": tiap digit punya register 7 bit yang diisi
--                 saat an(i) = '0'. Hasilnya tampilan statis, tanpa kedip.
--               * Segmen HEX DE1 aktif rendah, sama dengan LUT display_unit
--                 (urutan bit gfedcba, bit 0 = a). Tidak perlu dibalik.
--               * KEY0-3 DE1 aktif rendah (ditekan = '0'), sama dengan
--                 rst_btn/next_btn. Tidak perlu dibalik.
--               * LEDG/LEDR DE1 aktif tinggi. led_rx dari display_unit aktif
--                 rendah, jadi dibalik. led_done dari fsm_global aktif tinggi.
--             Pemetaan (sumber pin: DE1 User Manual v1.0.17, Tabel 4.2-4.5, 4.9):
--               KEY0 = RESET, KEY1 = NEXT
--               HEX3 = indeks hasil (0-8), HEX2/HEX1/HEX0 = ratusan/puluhan/satuan
--               LEDG0 = LED RX (kedip saat menerima, nyala tetap saat 73 byte lengkap)
--               LEDG1 = LED DONE
--               UART_RXD = data dari PC (RS-232 DB9), UART_TXD = 9 hasil balik ke PC saat DONE
--             Baud rate UART dipilih lewat generic BAUD_RATE (default 57600 bps,
--             karena kabel USB-RS232 CH340 yang dipakai gagal dibuka di 115200).
--             Pembagi clock dihitung otomatis: CLKS_PER_BIT = CLK_FREQ_HZ / BAUD_RATE
--             (dibulatkan). 57600 -> 868 siklus/bit, 115200 -> 434, 9600 -> 5208.
--             Untuk ganti baud: ubah angka default BAUD_RATE di bawah, compile ulang.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity de1_top is
  generic (
    CLK_FREQ_HZ : integer := 50000000;   -- Clock board DE1 (CLOCK_50)
    BAUD_RATE   : integer := 57600       -- Pilihan: 9600, 57600, 115200 (harus sama dengan PC)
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
    UART_RXD : in  std_logic;
    UART_TXD : out std_logic
  );
end entity;

architecture rtl of de1_top is
  -- Pembagi baud, dibulatkan ke bilangan bulat terdekat.
  -- 50 MHz / 57600 = 868,06 -> 868 (galat 0,007%, jauh di bawah toleransi UART ~2%)
  constant CLKS_PER_BIT : integer := (CLK_FREQ_HZ + BAUD_RATE / 2) / BAUD_RATE;

  signal an       : std_logic_vector(3 downto 0);
  signal seg      : std_logic_vector(6 downto 0);
  signal led_rx_n : std_logic;   -- Aktif rendah dari display_unit
  signal led_done : std_logic;   -- Aktif tinggi dari fsm_global

  -- Register per digit, awal semua segmen mati ('1' = mati)
  signal hex0_r, hex1_r, hex2_r, hex3_r : std_logic_vector(6 downto 0) := (others => '1');
begin

  U_CORE : entity work.top_module
    generic map (CLKS_PER_BIT => CLKS_PER_BIT)
    port map (
      clk_50mhz => CLOCK_50,
      rst_btn   => KEY(0),
      next_btn  => KEY(1),
      rx_serial => UART_RXD,
      led_rx    => led_rx_n,
      led_done  => led_done,
      an        => an,
      seg       => seg,
      tx_serial => UART_TXD           -- 9 hasil dikirim balik ke PC saat DONE
    );

  -- Demultiplex: simpan pola seg ke digit yang sedang aktif.
  -- an(0) = digit kanan (satuan) ... an(3) = digit kiri (indeks).
  p_demux : process(CLOCK_50)
  begin
    if rising_edge(CLOCK_50) then
      if an(0) = '0' then hex0_r <= seg; end if;
      if an(1) = '0' then hex1_r <= seg; end if;
      if an(2) = '0' then hex2_r <= seg; end if;
      if an(3) = '0' then hex3_r <= seg; end if;
    end if;
  end process;

  HEX0 <= hex0_r;
  HEX1 <= hex1_r;
  HEX2 <= hex2_r;
  HEX3 <= hex3_r;

  LEDG(0)          <= not led_rx_n;   -- Aktif rendah -> aktif tinggi
  LEDG(1)          <= led_done;
  LEDG(7 downto 2) <= (others => '0');
  LEDR             <= (others => '0');

end architecture;
