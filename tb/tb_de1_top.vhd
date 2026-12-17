-- =============================================================================
-- Testbench : tb_de1_top
-- Menguji   : wrapper board DE1 (de1_top) end-to-end lewat UART_RXD.
--   1. Kirim 73 byte <NAME>_in.txt lewat UART 8N1 (BAUD bps, CPB = 50 MHz / BAUD siklus per bit).
--   2. Tunggu LEDG1 (DONE) = '1', cek LEDG0 (RX) = '1' (aktif tinggi di DE1).
--   3. Cek HEX3..HEX0 statis (tanpa multiplex): HEX3 = indeks, HEX2..0 = nilai.
--      Pola dibaca beberapa kali dalam satu periode scan, harus tetap sama.
--   4. Tekan KEY1 (NEXT) 9 kali: cek kesembilan hasil vs <NAME>_res.txt, lalu
--      indeks kembali ke 0.
--   5. Tekan KEY0 (RESET): LEDG0 dan LEDG1 harus mati, HEX3 kembali 0.
--   6. UART_TXD harus idle '1', LEDR dan LEDG7..2 harus '0'.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_de1_top is
  generic (
    VDIR : string  := "tb/vectors";
    NAME : string  := "example";
    BAUD : integer := 57600              -- Harus sama dengan BAUD_RATE yang diuji di de1_top
  );
end entity;

architecture sim of tb_de1_top is
  constant T_CLK : time := 20 ns;
  constant CPB   : integer := (50000000 + BAUD / 2) / BAUD;   -- 57600 -> 868 siklus/bit
  constant DB    : integer := 1000000;   -- DB_CYCLES display_unit (20 ms)
  constant SCAN  : integer := 12500;     -- SCAN_DIV display_unit

  type int_arr is array (natural range <>) of integer;

  signal clk  : std_logic := '0';
  signal key  : std_logic_vector(3 downto 0) := (others => '1');
  signal rx   : std_logic := '1';
  signal ledg : std_logic_vector(7 downto 0);
  signal ledr : std_logic_vector(9 downto 0);
  signal h0, h1, h2, h3 : std_logic_vector(6 downto 0);
  signal txd  : std_logic;
  signal done : boolean := false;

  function seg2dig(s : std_logic_vector(6 downto 0)) return integer is
  begin
    case s is
      when "1000000" => return 0;
      when "1111001" => return 1;
      when "0100100" => return 2;
      when "0110000" => return 3;
      when "0011001" => return 4;
      when "0010010" => return 5;
      when "0000010" => return 6;
      when "1111000" => return 7;
      when "0000000" => return 8;
      when "0010000" => return 9;
      when others    => return -1;
    end case;
  end function;
begin
  clk <= not clk after T_CLK / 2 when not done;

  dut : entity work.de1_top
    generic map (CLK_FREQ_HZ => 50000000, BAUD_RATE => BAUD)
    port map (CLOCK_50 => clk, KEY => key, LEDG => ledg, LEDR => ledr,
              HEX0 => h0, HEX1 => h1, HEX2 => h2, HEX3 => h3,
              UART_RXD => rx, UART_TXD => txd);

  stim : process
    variable err : integer := 0;
    variable bytes : int_arr(0 to 72);
    variable res_exp : int_arr(0 to 8);
    variable n : integer;

    procedure check(cond : boolean; msg : string) is
    begin
      if not cond then
        report "GAGAL: " & msg severity error;
        err := err + 1;
      end if;
    end procedure;

    procedure wait_clk(k : natural) is
    begin
      for i in 1 to k loop wait until rising_edge(clk); end loop;
    end procedure;

    procedure uart_send(b : integer) is
      variable v : std_logic_vector(7 downto 0);
    begin
      v := std_logic_vector(to_unsigned(b, 8));
      rx <= '0'; wait for CPB * T_CLK;
      for i in 0 to 7 loop rx <= v(i); wait for CPB * T_CLK; end loop;
      rx <= '1'; wait for 2 * CPB * T_CLK;
    end procedure;

    procedure load(fname : string; arr : out int_arr; cnt : out integer) is
      file f : text;
      variable st : file_open_status;
      variable l : line; variable v : integer; variable i : integer := 0;
    begin
      file_open(st, f, fname, read_mode);
      assert st = open_ok report "Tidak bisa membuka " & fname severity failure;
      while not endfile(f) loop
        readline(f, l);
        if l'length > 0 then
          read(l, v); arr(arr'low + i) := v; i := i + 1;
        end if;
      end loop;
      file_close(f);
      cnt := i;
    end procedure;

    procedure tekan(idx : natural) is
    begin
      key(idx) <= '0'; wait_clk(DB + 10);
      key(idx) <= '1'; wait_clk(DB + 10);
    end procedure;

    -- HEX harus statis: baca di 8 titik sepanjang satu frame scan, semua sama
    procedure cek_hex(i_exp, v_exp : integer) is
      variable s0, s1, s2, s3 : std_logic_vector(6 downto 0);
      variable d0, d1, d2, d3 : integer;
    begin
      wait_clk(4 * SCAN + 8);            -- Pastikan semua digit sudah ter-update
      s0 := h0; s1 := h1; s2 := h2; s3 := h3;
      for k in 1 to 8 loop
        wait_clk(SCAN / 2);
        check(h0 = s0 and h1 = s1 and h2 = s2 and h3 = s3,
              "HEX berubah selama scan (harusnya statis)");
      end loop;
      d0 := seg2dig(s0); d1 := seg2dig(s1); d2 := seg2dig(s2); d3 := seg2dig(s3);
      check(d3 = i_exp, "HEX3 (indeks) = " & integer'image(d3) &
            ", harusnya " & integer'image(i_exp));
      check(d2 * 100 + d1 * 10 + d0 = v_exp, "HEX2..0 indeks " & integer'image(i_exp) &
            " = " & integer'image(d2) & integer'image(d1) & integer'image(d0) &
            ", harusnya " & integer'image(v_exp));
      report "Tampilan HEX3..0 = " & integer'image(d3) & " " & integer'image(d2) &
             integer'image(d1) & integer'image(d0) severity note;
    end procedure;

  begin
    wait_clk(10);
    check(ledg(1) = '0', "LEDG1 (DONE) harus mati sebelum data");
    check(ledg(0) = '0', "LEDG0 (RX) harus mati sebelum data");

    load(VDIR & "/" & NAME & "_in.txt", bytes, n);
    check(n = 73, NAME & "_in.txt harus 73 byte");
    load(VDIR & "/" & NAME & "_res.txt", res_exp, n);
    check(n = 9, NAME & "_res.txt harus 9 nilai");

    for i in 0 to 72 loop uart_send(bytes(i)); end loop;

    for k in 0 to 2000 loop
      exit when ledg(1) = '1';
      wait until rising_edge(clk);
    end loop;
    check(ledg(1) = '1', "LEDG1 (DONE) tidak menyala setelah 2000 siklus");
    check(ledg(0) = '1', "LEDG0 (RX) harus nyala tetap setelah 73 byte (aktif tinggi)");

    cek_hex(0, res_exp(0));
    for i in 1 to 8 loop
      tekan(1);                          -- KEY1 = NEXT
      cek_hex(i, res_exp(i));
    end loop;
    tekan(1);
    cek_hex(0, res_exp(0));              -- 8 -> 0

    check(txd = '1', "UART_TXD harus idle '1'");
    check(ledr = "0000000000", "LEDR harus mati semua");
    check(ledg(7 downto 2) = "000000", "LEDG7..2 harus mati");

    report "Tekan KEY0 (RESET)" severity note;
    tekan(0);
    check(ledg(1) = '0', "LEDG1 (DONE) harus mati setelah RESET");
    check(ledg(0) = '0', "LEDG0 (RX) harus mati setelah RESET");
    wait_clk(4 * SCAN + 8);
    check(seg2dig(h3) = 0, "HEX3 harus kembali ke indeks 0 setelah RESET");

    if err = 0 then
      report "SEMUA TES de1_top LULUS (" & NAME & ")" severity note;
    else
      report integer'image(err) & " TES de1_top GAGAL (" & NAME & ")" severity error;
    end if;
    done <= true;
    wait;
  end process;
end architecture;
