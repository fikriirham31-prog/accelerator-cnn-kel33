-- =============================================================================
-- Testbench : tb_addr_gen_pool
-- Menguji   : addr_gen_pool, Kasus Uji KU16-KU18
--   KU16  blok (0,0): fm_raddr 0,1,6,7 dan res_waddr 0
--   KU17  blok (2,2): fm_raddr 28,29,34,35 dan res_waddr 8
--   KU18  setelah blok ke-9: pool_done aktif tepat satu kali (naik sekali, lalu tetap)
-- Tambahan: seluruh 9 x 6 siklus dibandingkan model, pool_run = 0 menahan counter,
--           clr_all dan reset membersihkan.
-- fm_raddr dicatat pada pool_cnt 0-3 (empat alamat blok 2x2).
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_addr_gen_pool is
end entity;

architecture sim of tb_addr_gen_pool is
  constant T_CLK : time := 20 ns;
  signal clk       : std_logic := '0';
  signal rst       : std_logic := '0';
  signal clr_all   : std_logic := '0';
  signal pool_run  : std_logic := '0';
  signal pool_cnt  : unsigned(2 downto 0);
  signal fm_raddr  : unsigned(5 downto 0);
  signal res_waddr : unsigned(3 downto 0);
  signal pool_done : std_logic;
  signal done      : boolean := false;
  signal done_rise : integer := 0;
begin
  clk <= not clk after T_CLK / 2 when not done;

  dut : entity work.addr_gen_pool
    port map (clk => clk, rst => rst, clr_all => clr_all, pool_run => pool_run,
              pool_cnt => pool_cnt, fm_raddr => fm_raddr, res_waddr => res_waddr,
              pool_done => pool_done);

  mon : process(pool_done)
  begin
    if rising_edge(pool_done) then done_rise <= done_rise + 1; end if;
  end process;

  stim : process
    variable err, seq_err : integer := 0;
    type a4 is array (0 to 3) of integer;
    variable b00, b22 : a4;
    variable w00, w22 : integer;
    variable blk, c, p, q, di, dj : integer;

    procedure check(id : string; cond : boolean; msg : string) is
    begin
      if cond then
        report id & " LULUS: " & msg severity note;
      else
        report id & " GAGAL: " & msg severity error;
        err := err + 1;
      end if;
    end procedure;

    function str(a : a4; w : integer) return string is
    begin
      return integer'image(a(0)) & "," & integer'image(a(1)) & "," & integer'image(a(2)) &
             "," & integer'image(a(3)) & " / res_waddr " & integer'image(w);
    end function;
  begin
    wait for 3 * T_CLK;
    check("RST", pool_cnt = 0 and fm_raddr = 0 and res_waddr = 0 and pool_done = '0',
          "keluaran bersih saat reset");
    rst <= '1';
    wait until rising_edge(clk); wait until rising_edge(clk); wait for 1 ns;
    check("IDLE", pool_cnt = 0 and fm_raddr = 0, "pool_run = 0 menahan counter");

    pool_run <= '1';
    for n in 0 to 9 * 6 - 1 loop
      blk := n / 6; c := n mod 6; p := blk / 3; q := blk mod 3;
      if c = 2 or c = 3 then di := 1; else di := 0; end if;
      if c = 1 or c = 3 then dj := 1; else dj := 0; end if;
      if to_integer(pool_cnt) /= c or to_integer(res_waddr) /= 3 * p + q then
        seq_err := seq_err + 1;
      end if;
      if c <= 3 then
        if to_integer(fm_raddr) /= (2 * p + di) * 6 + (2 * q + dj) then
          seq_err := seq_err + 1;
        end if;
        if blk = 0 then b00(c) := to_integer(fm_raddr); w00 := to_integer(res_waddr); end if;
        if blk = 8 then b22(c) := to_integer(fm_raddr); w22 := to_integer(res_waddr); end if;
      end if;
      if pool_done /= '0' then
        seq_err := seq_err + 1;
        report "pool_done aktif terlalu cepat di siklus " & integer'image(n) severity error;
      end if;
      wait until rising_edge(clk); wait for 1 ns;
    end loop;

    check("KU16", b00 = (0, 1, 6, 7) and w00 = 0, "blok (0,0) fm_raddr " & str(b00, w00));
    check("KU17", b22 = (28, 29, 34, 35) and w22 = 8, "blok (2,2) fm_raddr " & str(b22, w22));
    check("SEQ", seq_err = 0, "54 siklus sesuai model (" & integer'image(seq_err) & " beda)");

    check("KU18a", pool_done = '1', "pool_done = 1 tepat setelah blok ke-9 (siklus 54)");
    for i in 1 to 30 loop wait until rising_edge(clk); end loop;
    wait for 1 ns;
    check("KU18", pool_done = '1' and done_rise = 1,
          "pool_done naik " & integer'image(done_rise) & " kali dan tetap 1 selama 30 siklus berikutnya");
    check("FREEZE", pool_cnt = 0 and res_waddr = 0, "counter berhenti setelah pool_done");

    clr_all <= '1'; wait until rising_edge(clk); wait for 1 ns; clr_all <= '0';
    check("CLR", pool_done = '0' and pool_cnt = 0, "clr_all membersihkan pool_done dan counter");
    for i in 1 to 7 loop wait until rising_edge(clk); end loop;
    wait for 1 ns;
    check("RERUN", pool_cnt = 1 and res_waddr = 1, "jalan lagi setelah clr_all (blok 1, siklus 1)");

    rst <= '0'; wait for 5 ns;
    check("RST2", pool_cnt = 0 and res_waddr = 0 and pool_done = '0', "reset membersihkan counter");
    rst <= '1'; pool_run <= '0';

    if err = 0 then
      report "SEMUA TES addr_gen_pool LULUS" severity note;
    else
      report integer'image(err) & " TES addr_gen_pool GAGAL" severity error;
    end if;
    done <= true;
    wait;
  end process;
end architecture;
