-- =============================================================================
-- Modul     : display_unit
-- Pemilik   : Alexander Abie
-- Deskripsi : Debounce 20 ms (1.000.000 siklus), edge detector NEXT, register idx 0-8, pemecah digit, scanner ~1 kHz, LUT seven segment aktif rendah, logika LED RX.
-- Kontrak   : Tabel 2.14 (Bab II). Jangan ubah nama, lebar, atau tipe port
--             tanpa kesepakatan seluruh anggota.
-- Status    : SELESAI - lolos simulasi (lihat Tabel 3.1)
-- Catatan   : - Ditambah generic DB_CYCLES (default 1.000.000 = 20 ms) HANYA
--               agar testbench bisa memakai nilai kecil. Port tidak berubah.
--             - Format tampilan: [idx][ratusan][puluhan][satuan], sama dengan
--               display_strings() di golden_model.py (contoh "5120").
--             - LED_ACTIVE_LOW: ubah ke false jika LED board aktif tinggi.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity display_unit is
  generic (
    DB_CYCLES : integer := 1000000   -- Durasi debounce: 20 ms @ 50 MHz
  );
  port (
    clk      : in  std_logic;  -- Clock sistem 50 MHz
    next_btn : in  std_logic;  -- Tombol NEXT (aktif rendah)
    rst_btn  : in  std_logic;  -- Tombol RESET (aktif rendah)
    res_val  : in  unsigned(7 downto 0);  -- Nilai hasil dari memori hasil
    rx_ready : in  std_logic;  -- Pulsa byte diterima (memulai kedipan LED RX)
    img_full : in  std_logic;  -- Flag 73 byte lengkap (LED RX menyala tetap)
    idx      : out unsigned(3 downto 0);  -- Indeks hasil (0-8)
    rst      : out std_logic;  -- Reset sistem aktif rendah (hasil debounce RESET)
    an       : out std_logic_vector(3 downto 0);  -- Pemilih digit (aktif rendah)
    seg      : out std_logic_vector(6 downto 0);  -- Pola segmen (aktif rendah)
    led_rx   : out std_logic  -- Indikator penerimaan data
  );
end entity;

architecture rtl of display_unit is
  constant LED_ACTIVE_LOW : boolean := true;
  constant SCAN_DIV  : integer := 12500;     -- 50 MHz / 12500 = 4 kHz per digit -> 1 kHz per frame
  constant BLINK_DIV : integer := 5000000;   -- Toggle tiap 100 ms -> kedip 5 Hz

  -- Sinkronisasi dan debounce tombol
  signal rst_s1, rst_s2   : std_logic := '1';
  signal nxt_s1, nxt_s2   : std_logic := '1';
  signal rst_db, nxt_db   : std_logic := '1';
  signal rst_cnt, nxt_cnt : integer range 0 to DB_CYCLES := 0;
  signal nxt_prev         : std_logic := '1';

  -- Indeks hasil
  signal idx_reg : integer range 0 to 8 := 0;

  -- Pemecah digit dan scanner
  signal res_q  : unsigned(7 downto 0) := (others => '0');  -- Register pipeline res_val
  signal d_hund, d_tens, d_ones : integer range 0 to 9 := 0;  -- Register digit BCD
  signal scan_cnt : integer range 0 to SCAN_DIV - 1 := 0;
  signal digit_sel : unsigned(1 downto 0) := (others => '0');
  signal cur_digit : integer range 0 to 9 := 0;
  signal cur_an    : std_logic_vector(3 downto 0);
  signal an_r      : std_logic_vector(3 downto 0) := "1111";     -- Register keluaran an
  signal seg_r     : std_logic_vector(6 downto 0) := "1111111";  -- Register keluaran seg

  -- Tabel konversi biner 8 bit -> 3 digit BCD (ratus, puluh, satu), dihitung saat sintesis.
  -- Menggantikan pembagi /100, /10, mod 10 kombinasional yang menjadi jalur kritis
  -- di Cyclone II (LUT 4 masukan). Isi tabel = 12 bit: ratus(11:8) puluh(7:4) satu(3:0).
  type bcd_rom_t is array (0 to 255) of unsigned(11 downto 0);
  function make_bcd_rom return bcd_rom_t is
    variable r : bcd_rom_t;
  begin
    for v in 0 to 255 loop
      r(v) := to_unsigned(v / 100, 4) & to_unsigned((v / 10) mod 10, 4) & to_unsigned(v mod 10, 4);
    end loop;
    return r;
  end function;
  constant BCD_ROM : bcd_rom_t := make_bcd_rom;

  -- LED RX
  signal started   : std_logic := '0';
  signal blink_cnt : integer range 0 to BLINK_DIV - 1 := 0;
  signal blink_st  : std_logic := '0';
  signal led_on    : std_logic;

  -- LUT seven segment aktif rendah, urutan bit g f e d c b a
  function seven_lut(d : integer) return std_logic_vector is
  begin
    case d is
      when 0 => return "1000000";
      when 1 => return "1111001";
      when 2 => return "0100100";
      when 3 => return "0110000";
      when 4 => return "0011001";
      when 5 => return "0010010";
      when 6 => return "0000010";
      when 7 => return "1111000";
      when 8 => return "0000000";
      when 9 => return "0010000";
      when others => return "1111111";
    end case;
  end function;
begin

  rst <= rst_db;                          -- Reset sistem = level RESET terdebounce
  idx <= to_unsigned(idx_reg, 4);

  -- 1. Sinkronisasi + debounce kedua tombol
  p_btn : process(clk)
  begin
    if rising_edge(clk) then
      rst_s1 <= rst_btn;  rst_s2 <= rst_s1;
      nxt_s1 <= next_btn; nxt_s2 <= nxt_s1;

      -- Debounce RESET: level baru harus stabil DB_CYCLES siklus
      if rst_s2 /= rst_db then
        if rst_cnt = DB_CYCLES - 1 then
          rst_db  <= rst_s2;
          rst_cnt <= 0;
        else
          rst_cnt <= rst_cnt + 1;
        end if;
      else
        rst_cnt <= 0;
      end if;

      -- Debounce NEXT
      if nxt_s2 /= nxt_db then
        if nxt_cnt = DB_CYCLES - 1 then
          nxt_db  <= nxt_s2;
          nxt_cnt <= 0;
        else
          nxt_cnt <= nxt_cnt + 1;
        end if;
      else
        nxt_cnt <= 0;
      end if;

      nxt_prev <= nxt_db;
    end if;
  end process;

  -- 2. Register indeks: naik 1 saat NEXT ditekan (tepi turun terdebounce), 8 -> 0
  p_idx : process(clk, rst_db)
  begin
    if rst_db = '0' then
      idx_reg <= 0;
    elsif rising_edge(clk) then
      if nxt_prev = '1' and nxt_db = '0' then
        if idx_reg = 8 then
          idx_reg <= 0;
        else
          idx_reg <= idx_reg + 1;
        end if;
      end if;
    end if;
  end process;

  -- 3. Pemecah digit nilai 0-255 (digit kiri dipakai untuk indeks).
  --    Dua tahap register: res_val -> res_q -> BCD_ROM -> d_*. Memutus jalur
  --    result_mem -> pembagi -> seg yang tidak lolos 50 MHz di Cyclone II.
  --    Latensi tampilan bertambah beberapa siklus (< 0,1 us), tidak terlihat mata.
  p_bcd : process(clk)
    variable b : unsigned(11 downto 0);
  begin
    if rising_edge(clk) then
      res_q  <= res_val;
      b      := BCD_ROM(to_integer(res_q));
      d_hund <= to_integer(b(11 downto 8));
      d_tens <= to_integer(b(7 downto 4));
      d_ones <= to_integer(b(3 downto 0));
    end if;
  end process;

  -- 4. Scanner multiplexing ~1 kHz
  p_scan : process(clk)
  begin
    if rising_edge(clk) then
      if scan_cnt = SCAN_DIV - 1 then
        scan_cnt  <= 0;
        digit_sel <= digit_sel + 1;
      else
        scan_cnt <= scan_cnt + 1;
      end if;
    end if;
  end process;

  -- 5. Pemilih digit (aktif rendah) dan LUT
  p_mux : process(digit_sel, d_hund, d_tens, d_ones, idx_reg)
  begin
    case digit_sel is
      when "00"   => cur_an <= "1110"; cur_digit <= d_ones;   -- Kanan: satuan
      when "01"   => cur_an <= "1101"; cur_digit <= d_tens;
      when "10"   => cur_an <= "1011"; cur_digit <= d_hund;
      when others => cur_an <= "0111"; cur_digit <= idx_reg;  -- Kiri: indeks
    end case;
  end process;

  -- an dan seg diregister bersama agar selalu sejajar (1 siklus setelah digit_sel)
  p_out : process(clk)
  begin
    if rising_edge(clk) then
      an_r  <= cur_an;
      seg_r <= seven_lut(cur_digit);
    end if;
  end process;
  an  <= an_r;
  seg <= seg_r;

  -- 6. LED RX: mati sebelum data, berkedip saat menerima, menyala tetap bila lengkap
  p_led : process(clk, rst_db)
  begin
    if rst_db = '0' then
      started   <= '0';
      blink_cnt <= 0;
      blink_st  <= '0';
    elsif rising_edge(clk) then
      if rx_ready = '1' then
        started <= '1';
      end if;
      if blink_cnt = BLINK_DIV - 1 then
        blink_cnt <= 0;
        blink_st  <= not blink_st;
      else
        blink_cnt <= blink_cnt + 1;
      end if;
    end if;
  end process;

  led_on <= '1'      when img_full = '1' else   -- Selesai: menyala tetap
            blink_st when started  = '1' else   -- Sedang menerima: kedip
            '0';                                -- Belum ada data: mati

  led_rx <= not led_on when LED_ACTIVE_LOW else led_on;

end architecture;
