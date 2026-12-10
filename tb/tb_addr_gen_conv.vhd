-- =============================================================================
-- Testbench : tb_addr_gen_conv
-- Menguji   : addr_gen_conv, Kasus Uji KU13-KU15
--   KU13  posisi (0,0): pix_addr 0,1,2,8,9,10,16,17,18
--   KU14  posisi (5,5): pix_addr 45,46,47,53,54,55,61,62,63
--   KU15  setelah posisi ke-36: conv_done aktif tepat satu kali (naik sekali, lalu tetap)
-- Tambahan: seluruh 36 x 11 siklus dibandingkan model (mac_cnt, pix_addr, k_addr,
--           fm_waddr), conv_run = 0 menahan counter, clr_all dan reset membersihkan.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_addr_gen_conv is
end entity;

architecture sim of tb_addr_gen_conv is
  constant T_CLK : time := 20 ns;
  signal clk       : std_logic := '0';
  signal rst       : std_logic := '0';
  signal clr_all   : std_logic := '0';
  signal conv_run  : std_logic := '0';
  signal mac_cnt   : unsigned(3 downto 0);
  signal pix_addr  : unsigned(5 downto 0);
  signal k_addr    : unsigned(3 downto 0);
  signal fm_waddr  : unsigned(5 downto 0);
  signal conv_done : std_logic;
  signal done      : boolean := false;
  signal done_rise : integer := 0;     -- Jumlah tepi naik conv_done
begin
  clk <= not clk after T_CLK / 2 when not done;

  dut : entity work.addr_gen_conv
    port map (clk => clk, rst => rst, clr_all => clr_all, conv_run => conv_run,
              mac_cnt => mac_cnt, pix_addr => pix_addr, k_addr => k_addr,
              fm_waddr => fm_waddr, conv_done => conv_done);

  -- Hitung tepi naik conv_done
  mon : process(conv_done)
  begin
    if rising_edge(conv_done) then done_rise <= done_rise + 1; end if;
  end process;

  stim : process
    variable err, seq_err : integer := 0;
    type offs_t is array (0 to 8) of integer;
    constant OFFS : offs_t := (0, 1, 2, 8, 9, 10, 16, 17, 18);
    type pos_t is array (0 to 8) of integer;
    variable p00, p55 : pos_t;
    variable r, c, m, ep : integer;

    procedure check(id : string; cond : boolean; msg : string) is
    begin
      if cond then
        report id & " LULUS: " & msg severity note;
      else
        report id & " GAGAL: " & msg severity error;
        err := err + 1;
      end if;
    end procedure;

    function str(p : pos_t) return string is
    begin
      return integer'image(p(0)) & "," & integer'image(p(1)) & "," & integer'image(p(2)) & "," &
             integer'image(p(3)) & "," & integer'image(p(4)) & "," & integer'image(p(5)) & "," &
             integer'image(p(6)) & "," & integer'image(p(7)) & "," & integer'image(p(8));
    end function;
  begin
    wait for 3 * T_CLK;
    check("RST", mac_cnt = 0 and pix_addr = 0 and fm_waddr = 0 and conv_done = '0',
          "keluaran bersih saat reset");
    rst <= '1';
    wait until rising_edge(clk); wait for 1 ns;

    -- conv_run = 0: counter tidak bergerak
    wait until rising_edge(clk); wait until rising_edge(clk); wait for 1 ns;
    check("IDLE", mac_cnt = 0 and pix_addr = 0, "conv_run = 0 menahan counter");

    -- Jalankan 36 posisi x 11 siklus dan bandingkan dengan model tiap siklus
    conv_run <= '1';
    for n in 0 to 36 * 11 - 1 loop
      ep := n / 11; m := n mod 11; r := ep / 6; c := ep mod 6;
      if m <= 8 then
        if (to_integer(pix_addr) /= r * 8 + c + OFFS(m)) or (to_integer(k_addr) /= m) then
          seq_err := seq_err + 1;
        end if;
        if ep = 0  then p00(m) := to_integer(pix_addr); end if;
        if ep = 35 then p55(m) := to_integer(pix_addr); end if;
      end if;
      if to_integer(mac_cnt) /= m or to_integer(fm_waddr) /= r * 6 + c then
        seq_err := seq_err + 1;
      end if;
      if conv_done /= '0' then
        seq_err := seq_err + 1;
        report "conv_done aktif terlalu cepat di siklus " & integer'image(n) severity error;
      end if;
      wait until rising_edge(clk); wait for 1 ns;
    end loop;

    check("KU13", p00 = (0, 1, 2, 8, 9, 10, 16, 17, 18), "posisi (0,0) pix_addr = " & str(p00));
    check("KU14", p55 = (45, 46, 47, 53, 54, 55, 61, 62, 63), "posisi (5,5) pix_addr = " & str(p55));
    check("SEQ", seq_err = 0, "396 siklus sesuai model (" & integer'image(seq_err) & " beda)");

    -- Setelah siklus ke-396 conv_done harus 1, tetap 1, dan counter berhenti
    check("KU15a", conv_done = '1', "conv_done = 1 tepat setelah posisi ke-36 (siklus 396)");
    for i in 1 to 50 loop wait until rising_edge(clk); end loop;
    wait for 1 ns;
    check("KU15", conv_done = '1' and done_rise = 1,
          "conv_done naik " & integer'image(done_rise) & " kali dan tetap 1 selama 50 siklus berikutnya");
    check("FREEZE", mac_cnt = 0 and pix_addr = 0, "counter berhenti setelah conv_done");

    -- clr_all membersihkan flag dan counter, lalu bisa jalan lagi
    clr_all <= '1'; wait until rising_edge(clk); wait for 1 ns; clr_all <= '0';
    check("CLR", conv_done = '0' and mac_cnt = 0, "clr_all membersihkan conv_done dan counter");
    for i in 1 to 13 loop wait until rising_edge(clk); end loop;
    wait for 1 ns;
    check("RERUN", mac_cnt = 2 and fm_waddr = 1, "jalan lagi setelah clr_all (posisi 1, siklus 2)");

    -- Reset di tengah jalan
    rst <= '0'; wait for 5 ns;
    check("RST2", mac_cnt = 0 and fm_waddr = 0 and conv_done = '0', "reset membersihkan counter");
    rst <= '1'; conv_run <= '0';

    if err = 0 then
      report "SEMUA TES addr_gen_conv LULUS" severity note;
    else
      report integer'image(err) & " TES addr_gen_conv GAGAL" severity error;
    end if;
    done <= true;
    wait;
  end process;
end architecture;
