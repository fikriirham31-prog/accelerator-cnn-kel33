-- =============================================================================
-- Testbench : tb_verifikasi
-- Pemilik   : Irham Fikri (paket verifikasi untuk dosen)
-- Menguji   : top_module (RTL lengkap, sama dengan yang ada di FPGA) dengan SELURUH
--             set test vector sekaligus. Tidak perlu mengubah file src/ apa pun.
--
-- File VFILE (verifikasi/vectors_all.txt, dibuat verifikasi/buat_test_vector.py),
-- satu kasus per baris:   id  73 byte input  36 peta fitur  9 hasil
-- Baris yang diawali '#' diabaikan.
--
-- Cara kerja: untuk SETIAP baris dibuat satu salinan top_module (for-generate),
-- semuanya berjalan paralel sehingga 118 kasus selesai dalam ~0,25 ms waktu simulasi.
-- Untuk setiap salinan:
--   1. Kirim 73 byte lewat rx_serial (UART 8N1, CPB siklus per bit).
--   2. Rekam 36 nilai yang ditulis ke fm_mem dan 9 nilai yang ditulis ke result_mem
--      (external name VHDL-2008, sama seperti tb_top_module).
--   3. Terima 9 byte yang dikirim balik lewat tx_serial (result_tx -> laptop).
--   4. Bandingkan peta fitur 6x6, hasil 3x3, dan 9 byte UART TX dengan acuan.
-- Di akhir: satu baris per kasus di transcript + file OUTFILE, lalu ringkasan.
--
-- Generic:
--   CPB = 16 (default) -> UART dipercepat. CPB = 434 -> baud asli 115200 (lebih lama).
-- GHDL    : ghdl -r --std=08 tb_verifikasi
-- ModelSim: do verifikasi/modelsim/run_verifikasi.do
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_verifikasi is
  generic (
    VFILE   : string  := "verifikasi/vectors_all.txt";
    OUTFILE : string  := "verifikasi/hasil_sim_rtl.txt";
    CPB     : integer := 16
  );
end entity;

architecture sim of tb_verifikasi is
  constant T_CLK : time := 20 ns;
  constant MAXN  : integer := 400;

  type int_arr  is array (natural range <>) of integer;
  subtype in_t  is int_arr(0 to 72);
  subtype fm_t  is int_arr(0 to 35);
  subtype res_t is int_arr(0 to 8);
  type kasus_t is record
    id   : integer;
    data : in_t;
    fm   : fm_t;
    res  : res_t;
  end record;
  type kasus_tab is array (natural range <>) of kasus_t;
  type fm_tab   is array (natural range <>) of fm_t;
  type res_tab  is array (natural range <>) of res_t;
  type bool_tab is array (natural range <>) of boolean;

  -- Baca seluruh file saat elaborasi
  impure function baca(fname : string) return kasus_tab is
    file f : text open read_mode is fname;
    variable l : line;
    variable t : kasus_tab(1 to MAXN);
    variable n, v : integer := 0;
  begin
    while not endfile(f) loop
      readline(f, l);
      if l'length > 0 then
        if l(l'left) /= '#' then
          n := n + 1;
          read(l, t(n).id);
          for i in 0 to 72 loop read(l, v); t(n).data(i) := v; end loop;
          for i in 0 to 35 loop read(l, v); t(n).fm(i) := v; end loop;
          for i in 0 to 8 loop read(l, v); t(n).res(i) := v; end loop;
        end if;
      end if;
    end loop;
    if n = 0 then n := 1; t(1).id := -1; end if;
    return t(1 to n);
  end function;

  constant TV : kasus_tab := baca(VFILE);
  constant N  : integer := TV'length;

  signal clk     : std_logic := '0';
  signal done    : boolean := false;
  signal fm_got  : fm_tab(1 to N);
  signal res_got : res_tab(1 to N);
  signal tx_got  : res_tab(1 to N);
  signal selesai : bool_tab(1 to N) := (others => false);
begin
  clk <= not clk after T_CLK / 2 when not done;

  g_kasus : for k in 1 to N generate
    signal rx       : std_logic := '1';
    signal tx       : std_logic;
    signal led_rx, led_done : std_logic;
    signal an  : std_logic_vector(3 downto 0);
    signal seg : std_logic_vector(6 downto 0);
  begin
    dut : entity work.top_module
      generic map (CLKS_PER_BIT => CPB)
      port map (clk_50mhz => clk, rst_btn => '1', next_btn => '1', rx_serial => rx,
                led_rx => led_rx, led_done => led_done, an => an, seg => seg,
                tx_serial => tx);

    -- 1. Kirim 73 byte (8N1)
    p_kirim : process
      variable s : std_logic_vector(7 downto 0);
    begin
      for i in 1 to 10 loop wait until rising_edge(clk); end loop;
      for b in 0 to 72 loop
        s := std_logic_vector(to_unsigned(TV(k).data(b), 8));
        rx <= '0';
        for c in 1 to CPB loop wait until rising_edge(clk); end loop;
        for i in 0 to 7 loop
          rx <= s(i);
          for c in 1 to CPB loop wait until rising_edge(clk); end loop;
        end loop;
        rx <= '1';
        for c in 1 to CPB loop wait until rising_edge(clk); end loop;
      end loop;
      wait;
    end process;

    -- 2. Rekam penulisan fm_mem dan result_mem
    p_rekam : process
      alias fm_we     is <<signal dut.fm_we     : std_logic>>;
      alias fm_waddr  is <<signal dut.fm_waddr  : unsigned(5 downto 0)>>;
      alias relu_out  is <<signal dut.relu_out  : unsigned(7 downto 0)>>;
      alias res_we    is <<signal dut.res_we    : std_logic>>;
      alias res_waddr is <<signal dut.res_waddr : unsigned(3 downto 0)>>;
      alias max_val   is <<signal dut.max_val   : unsigned(7 downto 0)>>;
      variable f : fm_t := (others => -1);
      variable r : res_t := (others => -1);
    begin
      wait until rising_edge(clk);
      if fm_we = '1' and to_integer(fm_waddr) <= 35 then
        f(to_integer(fm_waddr)) := to_integer(relu_out);
        fm_got(k) <= f;
      end if;
      if res_we = '1' and to_integer(res_waddr) <= 8 then
        r(to_integer(res_waddr)) := to_integer(max_val);
        res_got(k) <= r;
      end if;
      if done then wait; end if;
    end process;

    -- 3. "Laptop": terima 9 byte dari tx_serial (sampling di tengah bit)
    p_tx : process
      variable s : std_logic_vector(7 downto 0);
      variable r : res_t := (others => -1);
    begin
      tx_got(k) <= r;
      for b in 0 to 8 loop
        wait until tx = '0' or done;
        exit when done;
        for c in 1 to CPB / 2 loop wait until rising_edge(clk); end loop;
        for i in 0 to 7 loop
          for c in 1 to CPB loop wait until rising_edge(clk); end loop;
          s(i) := tx;
        end loop;
        for c in 1 to CPB loop wait until rising_edge(clk); end loop;
        r(b) := to_integer(unsigned(s));
        tx_got(k) <= r;
      end loop;
      selesai(k) <= true;
      wait;
    end process;
  end generate;

  -- 4. Tunggu semua salinan selesai, bandingkan, tulis hasil
  p_akhir : process
    file fo : text;
    variable st : file_open_status;
    variable lo : line;
    variable semua : boolean;
    variable ok : boolean;
    variable n_ok, n_bad, bfm, bres, btx : integer := 0;
    variable siklus : integer := 0;
  begin
    -- Batas waktu: 73 byte x 10 bit + 450 siklus hitung + 9 byte balik + cadangan
    while siklus < (73 + 9 + 4) * 10 * CPB + 5000 loop
      wait until rising_edge(clk);
      siklus := siklus + 1;
      semua := true;
      for k in 1 to N loop
        if not selesai(k) then semua := false; end if;
      end loop;
      exit when semua;
    end loop;
    wait until rising_edge(clk);

    file_open(st, fo, OUTFILE, write_mode);
    assert st = open_ok report "Tidak bisa menulis " & OUTFILE severity failure;
    write(lo, string'("# id status | 36 peta fitur RTL | 9 hasil RTL | 9 byte UART TX"));
    writeline(fo, lo);
    for k in 1 to N loop
      bfm := 0; bres := 0; btx := 0;
      for i in 0 to 35 loop
        if fm_got(k)(i) /= TV(k).fm(i) then bfm := bfm + 1; end if;
      end loop;
      for i in 0 to 8 loop
        if res_got(k)(i) /= TV(k).res(i) then bres := bres + 1; end if;
        if tx_got(k)(i) /= TV(k).res(i) then btx := btx + 1; end if;
      end loop;
      ok := bfm = 0 and bres = 0 and btx = 0 and selesai(k);
      if ok then n_ok := n_ok + 1; else n_bad := n_bad + 1; end if;

      write(lo, TV(k).id);
      if ok then write(lo, string'(" LULUS |")); else write(lo, string'(" GAGAL |")); end if;
      for i in 0 to 35 loop write(lo, ' '); write(lo, fm_got(k)(i)); end loop;
      write(lo, string'(" |"));
      for i in 0 to 8 loop write(lo, ' '); write(lo, res_got(k)(i)); end loop;
      write(lo, string'(" |"));
      for i in 0 to 8 loop write(lo, ' '); write(lo, tx_got(k)(i)); end loop;
      writeline(fo, lo);

      write(lo, string'("Kasus #")); write(lo, TV(k).id);
      if ok then write(lo, string'(" LULUS  hasil RTL ="));
      else write(lo, string'(" GAGAL  hasil RTL =")); end if;
      for i in 0 to 8 loop write(lo, ' '); write(lo, res_got(k)(i)); end loop;
      if not ok then
        write(lo, string'("  | acuan ="));
        for i in 0 to 8 loop write(lo, ' '); write(lo, TV(k).res(i)); end loop;
        write(lo, string'("  | beda fm/hasil/tx = "));
        write(lo, bfm); write(lo, '/'); write(lo, bres); write(lo, '/'); write(lo, btx);
        report lo.all severity error;
      else
        report lo.all severity note;
      end if;
      deallocate(lo);
    end loop;
    file_close(fo);

    if n_bad = 0 then
      report "SEMUA TES tb_verifikasi LULUS: " & integer'image(n_ok) & " dari " &
             integer'image(N) & " kasus cocok (peta fitur 6x6, hasil 3x3, dan 9 byte UART TX)."
             severity note;
    else
      report "RINGKASAN: " & integer'image(n_ok) & " lulus, " & integer'image(n_bad) &
             " GAGAL dari " & integer'image(N) severity error;
    end if;
    report "Hasil per kasus ditulis ke " & OUTFILE severity note;
    done <= true;
    wait;
  end process;
end architecture;
