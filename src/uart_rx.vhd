-- =============================================================================
-- Modul     : uart_rx
-- Pemilik   : Nicholas Hutapea
-- Deskripsi : UART receiver 8N1 (CLKS_PER_BIT: 434 = 115200 bps simulasi, 868 = 57600 bps board DE1): sync double FF, FSM lokal IDLE/START/DATA/STOP, sampling di tengah bit.
-- Kontrak   : Tabel 2.4 (Bab II). Jangan ubah nama, lebar, atau tipe port
--             tanpa kesepakatan seluruh anggota.
-- Status    : SELESAI - lolos simulasi (lihat Tabel 3.1)
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_rx is
  generic (
    CLKS_PER_BIT : integer := 434
  );
  port (
    clk       : in  std_logic;  -- Clock sistem 50 MHz
    rst       : in  std_logic;  -- Reset aktif rendah
    rx_serial : in  std_logic;  -- Jalur serial dari PC
    rx_data   : out std_logic_vector(7 downto 0);  -- Byte paralel hasil konversi
    rx_ready  : out std_logic  -- Pulsa 1 siklus: byte valid
  );
end entity;

architecture rtl of uart_rx is
  type t_state is (IDLE, START, DATA, STOP);
  signal state     : t_state := IDLE;
  signal clk_cnt   : integer range 0 to CLKS_PER_BIT - 1 := 0;  -- Pencacah durasi bit
  signal bit_index : integer range 0 to 7 := 0;                 -- Indeks bit data
  signal shift_reg : std_logic_vector(7 downto 0) := (others => '0');
  signal rx_sync1, rx_sync2 : std_logic := '1';                 -- Sinkronisasi double FF
begin

  -- Sinkronisasi input asinkron ke domain clock (hindari metastabilitas)
  p_sync : process(clk, rst)
  begin
    if rst = '0' then
      rx_sync1 <= '1';
      rx_sync2 <= '1';
    elsif rising_edge(clk) then
      rx_sync1 <= rx_serial;
      rx_sync2 <= rx_sync1;
    end if;
  end process;

  -- FSM penerima
  p_fsm : process(clk, rst)
  begin
    if rst = '0' then
      state     <= IDLE;
      clk_cnt   <= 0;
      bit_index <= 0;
      shift_reg <= (others => '0');
      rx_data   <= (others => '0');
      rx_ready  <= '0';
    elsif rising_edge(clk) then
      rx_ready <= '0';  -- Default: pulsa hanya 1 siklus

      case state is
        -- Tunggu start bit (falling edge)
        when IDLE =>
          clk_cnt   <= 0;
          bit_index <= 0;
          if rx_sync2 = '0' then
            state <= START;
          end if;

        -- Verifikasi start bit di tengah durasi bit (tolak glitch)
        when START =>
          if clk_cnt = CLKS_PER_BIT / 2 then
            clk_cnt <= 0;
            if rx_sync2 = '0' then
              state <= DATA;
            else
              state <= IDLE;
            end if;
          else
            clk_cnt <= clk_cnt + 1;
          end if;

        -- Ambil 8 bit data, LSB dulu, sampling tiap 1 periode bit
        when DATA =>
          if clk_cnt = CLKS_PER_BIT - 1 then
            clk_cnt <= 0;
            shift_reg(bit_index) <= rx_sync2;
            if bit_index = 7 then
              bit_index <= 0;
              state     <= STOP;
            else
              bit_index <= bit_index + 1;
            end if;
          else
            clk_cnt <= clk_cnt + 1;
          end if;

        -- Tunggu stop bit, lalu keluarkan byte
        when STOP =>
          if clk_cnt = CLKS_PER_BIT - 1 then
            clk_cnt  <= 0;
            rx_data  <= shift_reg;
            rx_ready <= '1';
            state    <= IDLE;
          else
            clk_cnt <= clk_cnt + 1;
          end if;
      end case;
    end if;
  end process;

end architecture;
