-- =============================================================================
-- Testbench : tb_fsm_global
-- Menguji   : fsm_global, Kasus Uji KU22-KU23
--   KU22  RESET ditekan di tiap state (6 skenario) -> kembali ke IDLE (clr_all = 1,
--         semua enable 0), lalu lanjut ke LOAD_KERNEL setelah RESET dilepas
--   KU23  data UART baru (rx_ready) saat DONE -> diabaikan, tidak ada penulisan memori
-- Tambahan: urutan state normal, k_we/img_we mengikuti rx_ready hanya di state yang benar,
--           jadwal CONV (Tabel 2.17, 11 siklus) dan POOL (Tabel 2.18, 6 siklus).
-- State dikenali dari keluaran: IDLE = clr_all, LOAD_KERNEL = k_we (dengan rx_ready = 1),
-- LOAD_IMAGE = img_we (dengan rx_ready = 1), CONV = conv_run, POOL = pool_run, DONE = led_done.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_fsm_global is
end entity;

architecture sim of tb_fsm_global is
  constant T_CLK : time := 20 ns;
  signal clk       : std_logic := '0';
  signal rst       : std_logic := '0';
  signal rx_ready  : std_logic := '0';
  signal k_full    : std_logic := '0';
  signal img_full  : std_logic := '0';
  signal conv_done : std_logic := '0';
  signal pool_done : std_logic := '0';
  signal mac_cnt   : unsigned(3 downto 0) := (others => '0');
  signal pool_cnt  : unsigned(2 downto 0) := (others => '0');
  signal clr_all, k_we, img_we, acc_clr, acc_en, fm_we : std_logic;
  signal pool_clr, pool_en, res_we, conv_run, pool_run, led_done : std_logic;
  signal done : boolean := false;
begin
  clk <= not clk after T_CLK / 2 when not done;

  dut : entity work.fsm_global
    port map (clk => clk, rst => rst, rx_ready => rx_ready, k_full => k_full,
              img_full => img_full, conv_done => conv_done, pool_done => pool_done,
              mac_cnt => mac_cnt, pool_cnt => pool_cnt, clr_all => clr_all,
              k_we => k_we, img_we => img_we, acc_clr => acc_clr, acc_en => acc_en,
              fm_we => fm_we, pool_clr => pool_clr, pool_en => pool_en, res_we => res_we,
              conv_run => conv_run, pool_run => pool_run, led_done => led_done);

  stim : process
    variable err : integer := 0;
    type st_t is (S_IDLE, S_LOAD_KERNEL, S_LOAD_IMAGE, S_CONV, S_POOL, S_DONE, S_UNKNOWN);

    procedure check(id : string; cond : boolean; msg : string) is
    begin
      if cond then
        report id & " LULUS: " & msg severity note;
      else
        report id & " GAGAL: " & msg severity error;
        err := err + 1;
      end if;
    end procedure;

    -- Pola keluaran -> state. Dipanggil dengan rx_ready = 1 agar LOAD_* terlihat.
    impure function state_now return st_t is
      variable v : std_logic_vector(0 to 11);
    begin
      v := clr_all & k_we & img_we & acc_clr & acc_en & fm_we & pool_clr & pool_en &
           res_we & conv_run & pool_run & led_done;
      if    v = "100000000000" then return S_IDLE;
      elsif v = "010000000000" then return S_LOAD_KERNEL;
      elsif v = "001000000000" then return S_LOAD_IMAGE;
      elsif conv_run = '1' and pool_run = '0' and clr_all = '0' and k_we = '0' and img_we = '0'
            and led_done = '0' then return S_CONV;
      elsif pool_run = '1' and conv_run = '0' and clr_all = '0' and k_we = '0' and img_we = '0'
            and led_done = '0' then return S_POOL;
      elsif v = "000000000001" then return S_DONE;
      else return S_UNKNOWN;
      end if;
    end function;

    procedure clk1 is
    begin
      wait until rising_edge(clk); wait for 1 ns;
    end procedure;

    -- Reset singkat lalu bawa FSM ke state target
    procedure ke_state(target : st_t) is
    begin
      rx_ready <= '1'; k_full <= '0'; img_full <= '0'; conv_done <= '0'; pool_done <= '0';
      mac_cnt <= (others => '0'); pool_cnt <= (others => '0');
      rst <= '0'; wait for 5 ns;
      if target = S_IDLE then
        -- Lepas reset sesaat setelah tepi clock agar FSM teramati di IDLE
        wait until rising_edge(clk); wait for 1 ns; rst <= '1'; wait for 1 ns;
        return;
      end if;
      rst <= '1'; clk1;                                   -- IDLE -> LOAD_KERNEL
      if target = S_LOAD_KERNEL then return; end if;
      k_full <= '1'; clk1;                                -- -> LOAD_IMAGE
      if target = S_LOAD_IMAGE then return; end if;
      img_full <= '1'; clk1;                              -- -> CONV
      if target = S_CONV then return; end if;
      conv_done <= '1'; clk1;                             -- -> POOL
      if target = S_POOL then return; end if;
      pool_done <= '1'; clk1;                             -- -> DONE
    end procedure;

    variable s : st_t;
    variable ok : boolean;
    variable lulus : integer := 0;
  begin
    -- Urutan normal
    wait for 2 * T_CLK; rx_ready <= '1'; wait for 1 ns;
    check("RST", state_now = S_IDLE, "saat reset FSM di IDLE (clr_all = 1)");
    rst <= '1'; clk1;
    check("SEQ1", state_now = S_LOAD_KERNEL, "IDLE -> LOAD_KERNEL tanpa syarat");
    clk1; clk1;
    check("SEQ2", state_now = S_LOAD_KERNEL, "tetap LOAD_KERNEL selama k_full = 0");
    rx_ready <= '0'; wait for 1 ns;
    check("KWE", k_we = '0', "k_we = 0 saat rx_ready = 0");
    rx_ready <= '1'; k_full <= '1'; clk1;
    check("SEQ3", state_now = S_LOAD_IMAGE, "k_full = 1 -> LOAD_IMAGE");
    rx_ready <= '0'; wait for 1 ns;
    check("IWE", img_we = '0' and k_we = '0', "img_we = 0 saat rx_ready = 0, k_we tidak aktif");
    rx_ready <= '1'; img_full <= '1'; clk1;
    check("SEQ4", state_now = S_CONV, "img_full = 1 -> CONV");

    -- Jadwal CONV per mac_cnt
    ok := true;
    for m in 0 to 10 loop
      mac_cnt <= to_unsigned(m, 4); wait for 1 ns;
      if (acc_clr = '1') /= (m = 0) or (acc_en = '1') /= (m >= 1 and m <= 9) or
         (fm_we = '1') /= (m = 10) or conv_run /= '1' then
        ok := false;
        report "jadwal CONV salah di mac_cnt " & integer'image(m) severity error;
      end if;
    end loop;
    check("CONVSCH", ok, "mac_cnt 0: acc_clr, 1-9: acc_en, 10: fm_we");
    clk1;
    check("SEQ5", state_now = S_CONV, "tetap CONV selama conv_done = 0");
    conv_done <= '1'; clk1;
    check("SEQ6", state_now = S_POOL, "conv_done = 1 -> POOL");

    ok := true;
    for c in 0 to 5 loop
      pool_cnt <= to_unsigned(c, 3); wait for 1 ns;
      if (pool_clr = '1') /= (c = 0) or (pool_en = '1') /= (c >= 1 and c <= 4) or
         (res_we = '1') /= (c = 5) or pool_run /= '1' then
        ok := false;
        report "jadwal POOL salah di pool_cnt " & integer'image(c) severity error;
      end if;
    end loop;
    check("POOLSCH", ok, "pool_cnt 0: pool_clr, 1-4: pool_en, 5: res_we");
    pool_done <= '1'; clk1;
    check("SEQ7", state_now = S_DONE, "pool_done = 1 -> DONE");

    -- KU23: rx_ready saat DONE, flag berubah pun FSM tetap di DONE tanpa penulisan
    ok := true;
    k_full <= '0'; img_full <= '0'; conv_done <= '0'; pool_done <= '0';
    for i in 0 to 19 loop
      if i mod 2 = 0 then rx_ready <= '1'; else rx_ready <= '0'; end if;
      mac_cnt <= to_unsigned(i mod 11, 4); pool_cnt <= to_unsigned(i mod 6, 3);
      wait for 1 ns;
      if k_we /= '0' or img_we /= '0' or fm_we /= '0' or res_we /= '0' or
         acc_en /= '0' or led_done /= '1' then
        ok := false;
      end if;
      clk1;
    end loop;
    check("KU23", ok and led_done = '1',
          "rx_ready 10 pulsa saat DONE -> k_we/img_we/fm_we/res_we tetap 0, FSM tetap DONE");

    -- KU22: RESET di tiap state
    for t in S_IDLE to S_DONE loop
      ke_state(t);
      rx_ready <= '1'; wait for 1 ns;
      s := state_now;
      if s /= t then
        check("KU22-" & st_t'image(t), false, "gagal mencapai state (terbaca " & st_t'image(s) & ")");
      else
        rst <= '0'; wait for 1 ns;                           -- Reset asinkron
        s := state_now;
        -- Flag status ikut bersih saat reset (dibersihkan modul lain oleh rst/clr_all)
        k_full <= '0'; img_full <= '0'; conv_done <= '0'; pool_done <= '0';
        mac_cnt <= (others => '0'); pool_cnt <= (others => '0');
        clk1; clk1;
        ok := (s = S_IDLE) and state_now = S_IDLE;           -- Tetap IDLE selama reset ditahan
        rst <= '1'; clk1;
        ok := ok and state_now = S_LOAD_KERNEL;              -- Mulai lagi dari awal
        check("KU22-" & st_t'image(t), ok,
              "reset di " & st_t'image(t) & " -> IDLE (clr_all = 1, enable lain 0), lalu LOAD_KERNEL");
        if ok then lulus := lulus + 1; end if;
      end if;
    end loop;
    check("KU22", lulus = 6, integer'image(lulus) & " dari 6 skenario reset lulus");

    if err = 0 then
      report "SEMUA TES fsm_global LULUS" severity note;
    else
      report integer'image(err) & " TES fsm_global GAGAL" severity error;
    end if;
    done <= true;
    wait;
  end process;
end architecture;
