-- Testbench Bab III: fsm_global (Tabel 3.14)
-- FSM dihubungkan dengan addr_gen_conv dan addr_gen_pool asli supaya mac_cnt, pool_cnt,
-- conv_done, dan pool_done berasal dari counter sebenarnya. k_full, img_full, dan
-- rx_ready dikendalikan testbench. State dibaca dari pola keluaran Moore.
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
use work.bab3_pkg.all;
entity bab3_fsm_global is end entity;
architecture sim of bab3_fsm_global is
  constant T : time := 20 ns;
  signal clk : std_logic := '0'; signal rst : std_logic := '0';
  signal rx_ready, k_full, img_full : std_logic := '0';
  signal conv_done, pool_done : std_logic;
  signal mac_cnt : unsigned(3 downto 0); signal pool_cnt : unsigned(2 downto 0);
  signal clr_all, k_we, img_we, acc_clr, acc_en, fm_we, pool_clr, pool_en, res_we, conv_run, pool_run, led_done : std_logic;
  signal pix_addr, fm_waddr, fm_raddr : unsigned(5 downto 0); signal k_addr, res_waddr : unsigned(3 downto 0);
  signal n_conv, n_pool : integer := 0;
  signal done : boolean := false;
begin
  clk <= not clk after T / 2 when not done;
  dut : entity work.fsm_global port map (clk, rst, rx_ready, k_full, img_full, conv_done, pool_done, mac_cnt, pool_cnt,
    clr_all, k_we, img_we, acc_clr, acc_en, fm_we, pool_clr, pool_en, res_we, conv_run, pool_run, led_done);
  agc : entity work.addr_gen_conv port map (clk, rst, clr_all, conv_run, mac_cnt, pix_addr, k_addr, fm_waddr, conv_done);
  agp : entity work.addr_gen_pool port map (clk, rst, clr_all, pool_run, pool_cnt, fm_raddr, res_waddr, pool_done);

  hitung : process(clk) begin
    if rising_edge(clk) then
      if conv_run = '1' then n_conv <= n_conv + 1; end if;
      if pool_run = '1' then n_pool <= n_pool + 1; end if;
    end if;
  end process;

  stim : process
    procedure clkw(n : natural) is begin for i in 1 to n loop wait until rising_edge(clk); end loop; wait for 1 ns; end procedure;
    -- Tebak state dari keluaran Moore; rx_ready dipulsakan 1 ns di tengah siklus untuk membedakan LOAD_*
    procedure st(r : out string(1 to 11)) is
      variable kw, iw : std_logic;
    begin
      rx_ready <= '1'; wait for 1 ns; kw := k_we; iw := img_we; rx_ready <= '0'; wait for 0 ns;
      if clr_all = '1' then r := "IDLE       ";
      elsif kw = '1' then r := "LOAD_KERNEL";
      elsif iw = '1' then r := "LOAD_IMAGE ";
      elsif conv_run = '1' then r := "CONV       ";
      elsif pool_run = '1' then r := "POOL       ";
      elsif led_done = '1' then r := "DONE       ";
      else r := "?          "; end if;
    end procedure;
    function b2s(b : boolean) return std_logic is begin if b then return '1'; else return '0'; end if; end function;
    function lain_nol(a, b, c, d, e, f, g, h, i, j, k : std_logic) return boolean is
    begin return (a or b or c or d or e or f or g or h or i or j or k) = '0'; end function;
    variable r : string(1 to 11); variable ok : boolean; variable w : string(1 to 33);
    variable kw1, iw1, kw0 : std_logic; variable c0, p0 : integer;
    type slist is array (0 to 5) of string(1 to 11);
    constant ST_ALL : slist := ("IDLE       ", "LOAD_KERNEL", "LOAD_IMAGE ", "CONV       ", "POOL       ", "DONE       ");
    procedure ke(n : integer) is begin   -- dari IDLE (rst = 0) bawa FSM ke state ke-n
      k_full <= '0'; img_full <= '0';
      if n = 0 then clkw(2); return; end if;
      rst <= '1'; clkw(1);
      if n >= 2 then k_full <= '1'; clkw(1); end if;
      if n >= 3 then img_full <= '1'; clkw(1); end if;
      if n >= 4 then while conv_done = '0' loop clkw(1); end loop; clkw(1); end if;
      if n >= 5 then while pool_done = '0' loop clkw(1); end loop; clkw(1); end if;
      clkw(2);
    end procedure;
  begin
    clkw(3); st(r);
    cek(1, r = "IDLE       " and clr_all = '1' and led_done = '0' and
        lain_nol(k_we, img_we, acc_clr, acc_en, fm_we, pool_clr, pool_en, res_we, conv_run, pool_run, led_done),
        "rst = 0: state " & r & ", clr_all = " & std_logic'image(clr_all) & ", kontrol lain = 0, led_done = " & std_logic'image(led_done));
    wait until falling_edge(clk); rst <= '1'; clkw(1); st(r);
    cek(2, r = "LOAD_KERNEL", "satu siklus setelah rst = 1: state " & r);
    -- K3
    wait until falling_edge(clk); rx_ready <= '1'; wait for 1 ns; kw1 := k_we; iw1 := img_we;
    wait until falling_edge(clk); rx_ready <= '0'; wait for 1 ns; kw0 := k_we;
    cek(3, kw1 = '1' and iw1 = '0' and kw0 = '0', "rx_ready = 1 -> k_we = " & std_logic'image(kw1) & ", img_we = " & std_logic'image(iw1) & "; rx_ready = 0 -> k_we = " & std_logic'image(kw0));
    -- K4
    k_full <= '1'; clkw(1); st(r);
    wait until falling_edge(clk); rx_ready <= '1'; wait for 1 ns; kw1 := k_we; iw1 := img_we; rx_ready <= '0';
    cek(4, r = "LOAD_IMAGE " and iw1 = '1' and kw1 = '0', "state " & r & ", rx_ready = 1 -> img_we = " & std_logic'image(iw1) & ", k_we = " & std_logic'image(kw1));
    -- K5
    wait until falling_edge(clk); img_full <= '1'; c0 := n_conv; clkw(1); st(r);
    cek(5, r = "CONV       " and conv_run = '1', "state " & r & ", conv_run = " & std_logic'image(conv_run));
    -- K6: jadwal posisi pertama (mac_cnt = 0..10), periksa di tengah tiap siklus
    ok := true; w := (others => ' ');
    for m in 0 to 10 loop
      if to_integer(mac_cnt) /= m then ok := false; end if;
      if acc_clr /= b2s(m = 0) or acc_en /= b2s(m >= 1 and m <= 9) or fm_we /= b2s(m = 10) then ok := false; end if;
      w(3 * m + 1) := std_logic'image(acc_clr)(2); w(3 * m + 2) := std_logic'image(acc_en)(2); w(3 * m + 3) := std_logic'image(fm_we)(2);
      if pool_clr = '1' or pool_en = '1' or res_we = '1' or k_we = '1' or img_we = '1' then ok := false; end if;
      clkw(1);
    end loop;
    cek(6, ok, "(acc_clr, acc_en, fm_we) untuk mac_cnt 0..10 = " & w);
    -- K7
    while conv_done = '0' loop clkw(1); end loop;
    clkw(1); st(r); p0 := n_pool;
    cek(7, r = "POOL       " and pool_run = '1' and conv_run = '0', "state " & r & ", pool_run = " & std_logic'image(pool_run) & ", conv_run = " & std_logic'image(conv_run));
    -- K8
    ok := true; w := (others => ' ');
    for c in 0 to 5 loop
      if to_integer(pool_cnt) /= c then ok := false; end if;
      if pool_clr /= b2s(c = 0) or pool_en /= b2s(c >= 1 and c <= 4) or res_we /= b2s(c = 5) then ok := false; end if;
      w(3 * c + 1) := std_logic'image(pool_clr)(2); w(3 * c + 2) := std_logic'image(pool_en)(2); w(3 * c + 3) := std_logic'image(res_we)(2);
      if acc_clr = '1' or acc_en = '1' or fm_we = '1' then ok := false; end if;
      clkw(1);
    end loop;
    cek(8, ok, "(pool_clr, pool_en, res_we) untuk pool_cnt 0..5 = " & w(1 to 18));
    -- K9
    while pool_done = '0' loop clkw(1); end loop;
    clkw(1); st(r);
    cek(9, r = "DONE       " and led_done = '1', "state " & r & ", led_done = " & std_logic'image(led_done));
    cek(12, n_conv - c0 = 397 and n_pool - p0 = 55, "siklus state CONV = " & s(n_conv - c0) & " (396 kerja + 1 transisi), POOL = " & s(n_pool - p0) & " (54 + 1), total = " & s(n_conv - c0 + n_pool - p0));
    -- K10
    ok := true;
    for i in 1 to 5 loop
      wait until falling_edge(clk); rx_ready <= '1'; wait for 1 ns;
      if k_we = '1' or img_we = '1' then ok := false; end if;
      wait until falling_edge(clk); rx_ready <= '0';
    end loop;
    clkw(3); st(r);
    cek(10, ok and r = "DONE       ", "5 pulsa rx_ready: k_we = img_we = 0 sepanjang waktu, state tetap " & r);
    -- K11: reset dari tiap state
    for n in 0 to 5 loop
      rst <= '0'; clkw(2); ke(n); st(r);
      ok := r = ST_ALL(n);
      wait until falling_edge(clk); wait for 3 ns; rst <= '0'; wait for 1 ns; st(r);   -- reset asinkron, di luar tepi clock
      cek(11, ok and r = "IDLE       " and clr_all = '1', "dari " & ST_ALL(n) & ": rst = 0 -> state " & r);
    end loop;
    clkw(3);
    report "SELESAI bab3_fsm_global" severity note;
    done <= true; wait;
  end process;
end architecture;
