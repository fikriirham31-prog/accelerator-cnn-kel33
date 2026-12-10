-- =============================================================================
-- Testbench : tb_de1_top_demo
-- Menguji   : varian demo DE1 tanpa UART (src/de1_top_demo.vhd).
--   1. Power-up tanpa input apa pun: loader internal harus mengirim 73 byte
--      DEMO_ROM sendiri (LEDR0 nyala saat kirim, LEDR1 saat selesai).
--   2. Tunggu LEDG1 (DONE) = '1', cek LEDG0 (RX) = '1'.
--   3. Cek HEX3..HEX0 untuk kesembilan hasil pakai KEY1 (NEXT) vs RES_FILE
--      (default demo/hasil_diharapkan.txt, ditulis make_demo_image.py).
--   4. Tekan KEY0 (RESET): DONE mati, lalu setelah dilepas loader kirim ulang
--      otomatis dan DONE nyala lagi dengan hasil indeks 0 yang sama.
--   5. UART_RXD dibiarkan idle '1' (tidak dipakai), UART_TXD harus '1'.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_de1_top_demo is
  generic (
    RES_FILE : string := "demo/hasil_diharapkan.txt";
    CPB      : integer := 434;
    START    : integer := 3000000
  );
end entity;

architecture sim of tb_de1_top_demo is
  constant T_CLK : time := 20 ns;
  constant DB    : integer := 1000000;   -- DB_CYCLES display_unit (20 ms)
  constant SCAN  : integer := 12500;     -- SCAN_DIV display_unit
  constant T_MAX : integer := START + 73 * 11 * CPB + 5000;

  type int_arr is array (natural range <>) of integer;

  signal clk  : std_logic := '0';
  signal key  : std_logic_vector(3 downto 0) := (others => '1');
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

  dut : entity work.de1_top_demo
    generic map (CLKS_PER_BIT => CPB, START_DELAY => START)
    port map (CLOCK_50 => clk, KEY => key, LEDG => ledg, LEDR => ledr,
              HEX0 => h0, HEX1 => h1, HEX2 => h2, HEX3 => h3,
              UART_RXD => '1', UART_TXD => txd);

  stim : process
    variable err : integer := 0;
    variable res_exp : int_arr(0 to 8);
    variable n : integer;
    variable saw_send : boolean := false;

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

    procedure tunggu_done is
    begin
      saw_send := false;
      for k in 0 to T_MAX loop
        exit when ledg(1) = '1';
        if ledr(0) = '1' then saw_send := true; end if;
        wait until rising_edge(clk);
      end loop;
      check(saw_send, "LEDR0 (loader mengirim) tidak pernah nyala");
      check(ledg(1) = '1', "LEDG1 (DONE) tidak menyala, loader gagal mengisi inti");
      check(ledg(0) = '1', "LEDG0 (RX) harus nyala tetap setelah 73 byte");
      -- DONE bisa nyala sebelum stop bit kedua byte terakhir selesai dikirim
      wait_clk(2 * CPB);
      check(ledr(1) = '1', "LEDR1 (loader selesai) harus nyala");
    end procedure;

    procedure cek_hex(i_exp, v_exp : integer) is
      variable d0, d1, d2, d3 : integer;
    begin
      wait_clk(4 * SCAN + 8);
      d0 := seg2dig(h0); d1 := seg2dig(h1); d2 := seg2dig(h2); d3 := seg2dig(h3);
      check(d3 = i_exp, "HEX3 (indeks) = " & integer'image(d3) &
            ", harusnya " & integer'image(i_exp));
      check(d2 * 100 + d1 * 10 + d0 = v_exp, "HEX2..0 indeks " & integer'image(i_exp) &
            " = " & integer'image(d2) & integer'image(d1) & integer'image(d0) &
            ", harusnya " & integer'image(v_exp));
      report "Tampilan HEX3..0 = " & integer'image(d3) & " " & integer'image(d2) &
             integer'image(d1) & integer'image(d0) severity note;
    end procedure;

  begin
    load(RES_FILE, res_exp, n);
    check(n = 9, RES_FILE & " harus 9 nilai");

    wait_clk(10);
    check(ledg(1) = '0', "LEDG1 (DONE) harus mati saat awal");
    check(ledr(1 downto 0) = "00", "LEDR1..0 harus mati saat menunggu START_DELAY");

    report "Power-up: tunggu loader mengirim gambar demo" severity note;
    tunggu_done;
    cek_hex(0, res_exp(0));
    for i in 1 to 8 loop
      tekan(1);                          -- KEY1 = NEXT
      cek_hex(i, res_exp(i));
    end loop;
    tekan(1);
    cek_hex(0, res_exp(0));              -- 8 -> 0

    check(txd = '1', "UART_TXD harus idle '1'");
    check(ledr(9 downto 2) = "00000000", "LEDR9..2 harus mati");
    check(ledg(7 downto 2) = "000000", "LEDG7..2 harus mati");

    report "Tekan KEY0 (RESET): inti di-reset, loader kirim ulang" severity note;
    key(0) <= '0'; wait_clk(DB + 10);
    check(ledg(1) = '0', "LEDG1 (DONE) harus mati selama RESET");
    check(ledr(1 downto 0) = "00", "Loader harus berhenti selama KEY0 ditekan");
    key(0) <= '1';
    tunggu_done;
    cek_hex(0, res_exp(0));

    if err = 0 then
      report "SEMUA TES de1_top_demo LULUS" severity note;
    else
      report integer'image(err) & " TES de1_top_demo GAGAL" severity error;
    end if;
    done <= true;
    wait;
  end process;
end architecture;
