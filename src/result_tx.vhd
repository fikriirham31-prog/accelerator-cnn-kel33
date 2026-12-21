-- =============================================================================
-- Modul     : result_tx
-- Pemilik   : Irham Fikri (integrasi)
-- Deskripsi : Kirim 9 hasil max pooling balik ke PC lewat UART TX (8N1), supaya
--             hasil FPGA bisa dilihat dan dicek otomatis di laptop, bukan hanya di
--             seven segment. Modul ini hanya "mengintip" penulisan result_mem
--             (res_we, res_waddr, max_val) ke salinan 9 byte miliknya sendiri, lalu
--             saat led_done naik dari 0 ke 1 mengirim byte indeks 0..8 berurutan.
--             Tidak ada sinyal ke FSM, jadi jadwal CONV/POOL (452/454 siklus) dan
--             seluruh modul lain tidak berubah.
-- Format    : 9 byte mentah, indeks 0 dulu. 57600 bps di board (CLKS_PER_BIT = 868)
--             -> 9 x 10 bit = 1,6 ms setelah LED DONE menyala.
-- Status    : lolos simulasi (tb_top_module mendekode tx_serial, lihat tb/README.md)
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity result_tx is
  generic (
    CLKS_PER_BIT : integer := 434       -- Sama dengan uart_rx
  );
  port (
    clk       : in  std_logic;
    rst       : in  std_logic;          -- Reset aktif rendah
    res_we    : in  std_logic;          -- Intip tulis result_mem
    res_waddr : in  unsigned(3 downto 0);
    max_val   : in  unsigned(7 downto 0);
    done      : in  std_logic;          -- led_done dari FSM (mulai kirim di tepi naik)
    tx_serial : out std_logic           -- Jalur serial ke PC (idle '1')
  );
end entity;

architecture rtl of result_tx is
  type t_buf is array (0 to 8) of unsigned(7 downto 0);
  signal buf : t_buf := (others => (others => '0'));

  type t_state is (IDLE, START, DATA, STOP);
  signal state    : t_state := IDLE;
  signal done_d   : std_logic := '0';
  signal busy_all : std_logic := '0';                 -- Sedang mengirim 9 byte
  signal idx      : integer range 0 to 8 := 0;        -- Byte ke berapa
  signal bit_i    : integer range 0 to 7 := 0;
  signal clk_cnt  : integer range 0 to CLKS_PER_BIT - 1 := 0;
  signal sh       : unsigned(7 downto 0) := (others => '0');
  signal tx_r     : std_logic := '1';
begin
  tx_serial <= tx_r;

  -- Salinan hasil: ditulis bersamaan dengan result_mem
  p_buf : process(clk)
  begin
    if rising_edge(clk) then
      if res_we = '1' and to_integer(res_waddr) <= 8 then
        buf(to_integer(res_waddr)) <= max_val;
      end if;
    end if;
  end process;

  p_tx : process(clk, rst)
  begin
    if rst = '0' then
      state <= IDLE; done_d <= '0'; busy_all <= '0'; idx <= 0; bit_i <= 0;
      clk_cnt <= 0; tx_r <= '1';
    elsif rising_edge(clk) then
      done_d <= done;
      case state is
        when IDLE =>
          tx_r <= '1';
          if done = '1' and done_d = '0' then        -- Tepi naik DONE: mulai dari indeks 0
            busy_all <= '1'; idx <= 0; sh <= buf(0); clk_cnt <= 0; state <= START;
          elsif busy_all = '1' then                  -- Byte berikutnya
            sh <= buf(idx); clk_cnt <= 0; state <= START;
          end if;

        when START =>                                -- Start bit '0'
          tx_r <= '0';
          if clk_cnt = CLKS_PER_BIT - 1 then
            clk_cnt <= 0; bit_i <= 0; state <= DATA;
          else
            clk_cnt <= clk_cnt + 1;
          end if;

        when DATA =>                                 -- 8 bit data, LSB dulu
          tx_r <= sh(bit_i);
          if clk_cnt = CLKS_PER_BIT - 1 then
            clk_cnt <= 0;
            if bit_i = 7 then state <= STOP; else bit_i <= bit_i + 1; end if;
          else
            clk_cnt <= clk_cnt + 1;
          end if;

        when STOP =>                                 -- Stop bit '1'
          tx_r <= '1';
          if clk_cnt = CLKS_PER_BIT - 1 then
            clk_cnt <= 0; state <= IDLE;
            if idx = 8 then busy_all <= '0'; else idx <= idx + 1; end if;
          else
            clk_cnt <= clk_cnt + 1;
          end if;
      end case;
    end if;
  end process;
end architecture;
