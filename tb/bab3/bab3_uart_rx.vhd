-- Testbench Bab III: uart_rx (Tabel 3.2). CLKS_PER_BIT asli 434 (115200 bps @ 50 MHz)
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
use work.bab3_pkg.all;
entity bab3_uart_rx is generic (CPB : integer := 434); end entity;
architecture sim of bab3_uart_rx is
  constant T : time := 20 ns;
  signal clk : std_logic := '0'; signal rst : std_logic := '0';
  signal rx_serial : std_logic := '1';
  signal rx_data : std_logic_vector(7 downto 0); signal rx_ready : std_logic;
  signal n_ready : integer := 0;          -- jumlah pulsa rx_ready
  signal w_max   : integer := 0;          -- lebar pulsa rx_ready terpanjang (siklus)
  signal w_cur   : integer := 0;
  signal last    : std_logic_vector(7 downto 0) := (others => '0');
  signal done : boolean := false;
begin
  clk <= not clk after T / 2 when not done;
  dut : entity work.uart_rx generic map (CLKS_PER_BIT => CPB)
    port map (clk => clk, rst => rst, rx_serial => rx_serial, rx_data => rx_data, rx_ready => rx_ready);

  mon : process(clk) begin
    if rising_edge(clk) then
      if rx_ready = '1' then
        if w_cur = 0 then n_ready <= n_ready + 1; last <= rx_data; end if;
        w_cur <= w_cur + 1;
        if w_cur + 1 > w_max then w_max <= w_cur + 1; end if;
      else w_cur <= 0; end if;
    end if;
  end process;

  stim : process
    procedure clkw(n : natural) is begin for i in 1 to n loop wait until rising_edge(clk); end loop; end procedure;
    -- Kirim satu frame 8N1 (LSB dulu); jeda = jumlah bit idle setelah stop bit
    procedure kirim(b : integer; jeda : natural := 1) is
      variable v : std_logic_vector(7 downto 0) := std_logic_vector(to_unsigned(b, 8));
    begin
      rx_serial <= '0'; wait for CPB * T;
      for i in 0 to 7 loop rx_serial <= v(i); wait for CPB * T; end loop;
      rx_serial <= '1'; wait for CPB * T;
      if jeda > 0 then wait for jeda * CPB * T; end if;
    end procedure;
    variable n0 : integer;
  begin
    clkw(5); rst <= '1'; clkw(5);
    -- K1: jalur idle
    n0 := n_ready; wait for 12 * CPB * T;
    cek(1, n_ready = n0, "idle 12 periode bit, pulsa rx_ready = " & s(n_ready - n0));
    -- K2-K5: satu byte
    n0 := n_ready; kirim(16#55#);
    cek(2, n_ready = n0 + 1 and last = x"55", "rx_data = " & hx(last) & " (" & s(to_integer(unsigned(last))) & "), pulsa = " & s(n_ready - n0) & ", lebar rx_ready = " & s(w_max) & " siklus");
    n0 := n_ready; kirim(16#A3#);
    cek(3, n_ready = n0 + 1 and last = x"A3", "rx_data = " & hx(last) & " (" & s(to_integer(unsigned(last))) & ")");
    n0 := n_ready; kirim(16#00#);
    cek(4, n_ready = n0 + 1 and last = x"00", "rx_data = " & hx(last) & ", pulsa rx_ready = " & s(n_ready - n0));
    n0 := n_ready; kirim(16#FF#);
    cek(5, n_ready = n0 + 1 and last = x"FF", "rx_data = " & hx(last));
    -- K6: dua byte beruntun tanpa jeda (start bit langsung setelah stop bit)
    n0 := n_ready; kirim(16#12#, 0);
    cek(6, n_ready = n0 + 1 and last = x"12", "byte 1: rx_data = " & hx(last));
    kirim(16#34#, 1);
    cek(6, n_ready = n0 + 2 and last = x"34", "byte 2: rx_data = " & hx(last) & ", total pulsa = " & s(n_ready - n0) & ", lebar maks = " & s(w_max) & " siklus");
    -- K7: glitch '0' selama seperempat bit
    n0 := n_ready;
    rx_serial <= '0'; wait for (CPB / 4) * T; rx_serial <= '1';
    wait for 12 * CPB * T;
    cek(7, n_ready = n0, "glitch " & s(CPB / 4) & " siklus: pulsa rx_ready = " & s(n_ready - n0));
    kirim(16#5A#);
    cek(7, n_ready = n0 + 1 and last = x"5A", "byte 0x5A setelah glitch tetap terbaca benar (FSM sudah kembali IDLE): " & hx(last));
    -- K8: reset saat state DATA (setelah 4 bit data)
    n0 := n_ready;
    rx_serial <= '0'; wait for CPB * T;
    for i in 0 to 3 loop rx_serial <= '0'; wait for CPB * T; end loop;
    rst <= '0'; rx_serial <= '1'; clkw(10); rst <= '1';
    wait for 12 * CPB * T;
    cek(8, n_ready = n0, "reset di tengah DATA: pulsa rx_ready = " & s(n_ready - n0) & ", rx_data = " & hx(rx_data));
    kirim(16#C3#);
    cek(8, n_ready = n0 + 1 and last = x"C3", "byte berikutnya 0xC3 terbaca benar: " & hx(last));
    report "SELESAI bab3_uart_rx" severity note;
    done <= true; wait;
  end process;
end architecture;
