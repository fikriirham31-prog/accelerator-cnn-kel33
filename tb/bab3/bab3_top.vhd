-- Testbench Bab III: top_module, kasus 7 (waktu proses) dan 8 (RESET di tengah penerimaan)
-- MODE 0: kirim 73 byte NAME, ukur siklus dari pulsa rx_ready byte ke-73 sampai led_done.
-- MODE 1: kirim 30 byte, tahan RESET > 20 ms, lepas, lalu kirim 73 byte NAME dan bandingkan.
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
use std.textio.all; use work.bab3_pkg.all;
entity bab3_top is
  generic (VDIR : string := "vectors"; NAME : string := "example"; MODE : integer := 0; CPB : integer := 434);
end entity;
architecture sim of bab3_top is
  constant T : time := 20 ns; constant DB : integer := 1000000;
  signal clk : std_logic := '0'; signal rst_btn, next_btn, rx : std_logic := '1';
  signal led_rx, led_done : std_logic; signal an : std_logic_vector(3 downto 0); signal seg : std_logic_vector(6 downto 0);
  signal done : boolean := false;
  type int_arr is array (natural range <>) of integer;
  signal res_got : int_arr(0 to 8) := (others => -1);
  signal n_rx : integer := 0; signal t_last_rx, t_done : time := 0 ns;
begin
  clk <= not clk after T / 2 when not done;
  dut : entity work.top_module generic map (CLKS_PER_BIT => CPB)
    port map (clk_50mhz => clk, rst_btn => rst_btn, next_btn => next_btn, rx_serial => rx,
              led_rx => led_rx, led_done => led_done, an => an, seg => seg);
  mon : process
    alias rx_ready  is <<signal .bab3_top.dut.rx_ready  : std_logic>>;
    alias sys_rst   is <<signal .bab3_top.dut.sys_rst   : std_logic>>;
    alias res_we    is <<signal .bab3_top.dut.res_we    : std_logic>>;
    alias res_waddr is <<signal .bab3_top.dut.res_waddr : unsigned(3 downto 0)>>;
    alias max_val   is <<signal .bab3_top.dut.max_val   : unsigned(7 downto 0)>>;
  begin
    wait until rising_edge(clk);
    if sys_rst = '0' then n_rx <= 0; res_got <= (others => -1);
    else
      if rx_ready = '1' then n_rx <= n_rx + 1; t_last_rx <= now; end if;
      if res_we = '1' then res_got(to_integer(res_waddr)) <= to_integer(max_val); end if;
      if led_done = '1' and t_done = 0 ns then t_done <= now; end if;
    end if;
    if done then wait; end if;
  end process;
  stim : process
    procedure clkw(n : natural) is begin for i in 1 to n loop wait until rising_edge(clk); end loop; end procedure;
    procedure uart_send(b : integer) is
      variable v : std_logic_vector(7 downto 0) := std_logic_vector(to_unsigned(b, 8));
    begin
      rx <= '0'; wait for CPB * T;
      for i in 0 to 7 loop rx <= v(i); wait for CPB * T; end loop;
      rx <= '1'; wait for 2 * CPB * T;
    end procedure;
    procedure load(fname : string; arr : out int_arr) is
      file f : text; variable l : line; variable v, i : integer := 0;
    begin
      file_open(f, fname, read_mode);
      while not endfile(f) loop readline(f, l); if l'length > 0 then read(l, v); arr(arr'low + i) := v; i := i + 1; end if; end loop;
      file_close(f);
    end procedure;
    variable bytes : int_arr(0 to 72); variable res_exp : int_arr(0 to 8); variable ok : boolean;
    variable n_before : integer; variable ld : std_logic;
  begin
    load(VDIR & "/" & NAME & "_in.txt", bytes); load(VDIR & "/" & NAME & "_res.txt", res_exp);
    clkw(10);
    if MODE = 1 then
      for i in 0 to 29 loop uart_send(bytes(i)); end loop;
      n_before := n_rx;
      rst_btn <= '0'; clkw(DB + 20); ld := led_done;
      rst_btn <= '1'; clkw(DB + 20);
    end if;
    for i in 0 to 72 loop uart_send(bytes(i)); end loop;
    for k in 0 to 3000 loop exit when led_done = '1'; clkw(1); end loop;
    clkw(5);
    ok := res_got = res_exp and led_done = '1';
    if MODE = 0 then
      cek(7, ok and n_rx = 73, NAME & ": 73 pulsa rx_ready, led_done menyala " & s((t_done - t_last_rx) / T) &
          " siklus (" & s((t_done - t_last_rx) / 1 ns) & " ns) setelah pulsa rx_ready byte ke-73; hasil sama dengan golden model");
    else
      cek(8, ok and n_rx = 73, NAME & ": " & s(n_before) & " byte diterima sebelum RESET, led_done saat RESET = " & std_logic'image(ld) &
          "; setelah RESET dan kirim ulang 73 byte: rx_ready = " & s(n_rx) & " kali, 9 hasil sama dengan golden model = " & boolean'image(ok));
    end if;
    report "SELESAI bab3_top" severity note;
    done <= true; wait;
  end process;
end architecture;
