-- =============================================================================
-- Testbench : tb_uart_rx
-- Menguji   : uart_rx (115200 8N1, CLKS_PER_BIT = 434 @ 50 MHz), Kasus Uji KU19-KU21
--   KU19  byte 0x00 (semua bit data 0) -> rx_data = 0x00, rx_ready 1 siklus
--   KU20  byte 0xFF (semua bit data 1) -> rx_data = 0xFF, rx_ready 1 siklus
--   KU21  glitch pendek pada start bit -> kembali ke IDLE, rx_ready tidak aktif
-- Tambahan: byte setelah glitch tetap diterima, pola 0x55/0xAA/0x01/0x80/0xA5,
--           byte berurutan tanpa jeda (1 stop bit), baud meleset +-2%, reset di tengah byte.
-- Monitor terpisah mengecek bahwa rx_ready tidak pernah aktif lebih dari 1 siklus.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_uart_rx is
  generic (CPB : integer := 434);
end entity;

architecture sim of tb_uart_rx is
  constant T_CLK : time := 20 ns;
  constant T_BIT : time := CPB * T_CLK;
  signal clk       : std_logic := '0';
  signal rst       : std_logic := '0';
  signal rx_serial : std_logic := '1';
  signal rx_data   : std_logic_vector(7 downto 0);
  signal rx_ready  : std_logic;
  signal done      : boolean := false;
  signal n_ready   : integer := 0;      -- Jumlah pulsa rx_ready
  signal wide_err  : integer := 0;      -- Pulsa rx_ready yang lebih dari 1 siklus
  signal last_data : std_logic_vector(7 downto 0) := (others => '0');
begin
  clk <= not clk after T_CLK / 2 when not done;

  dut : entity work.uart_rx
    generic map (CLKS_PER_BIT => CPB)
    port map (clk => clk, rst => rst, rx_serial => rx_serial,
              rx_data => rx_data, rx_ready => rx_ready);

  mon : process(clk)
    variable prev : std_logic := '0';
  begin
    if rising_edge(clk) then
      if rx_ready = '1' then
        n_ready <= n_ready + 1;
        last_data <= rx_data;
        if prev = '1' then wide_err <= wide_err + 1; end if;
      end if;
      prev := rx_ready;
    end if;
  end process;

  stim : process
    variable err : integer := 0;
    variable n0  : integer;

    procedure check(id : string; cond : boolean; msg : string) is
    begin
      if cond then
        report id & " LULUS: " & msg severity note;
      else
        report id & " GAGAL: " & msg severity error;
        err := err + 1;
      end if;
    end procedure;

    function hex(v : std_logic_vector(7 downto 0)) return string is
      constant H : string(1 to 16) := "0123456789ABCDEF";
    begin
      return "0x" & H(to_integer(unsigned(v(7 downto 4))) + 1) & H(to_integer(unsigned(v(3 downto 0))) + 1);
    end function;

    -- Kirim satu frame 8N1 dengan durasi bit tb (untuk uji baud meleset)
    procedure kirim(b : integer; tb : time := T_BIT) is
      variable v : std_logic_vector(7 downto 0);
    begin
      v := std_logic_vector(to_unsigned(b, 8));
      rx_serial <= '0'; wait for tb;
      for i in 0 to 7 loop rx_serial <= v(i); wait for tb; end loop;
      rx_serial <= '1'; wait for tb;
    end procedure;

    procedure uji(id : string; b : integer; tb : time := T_BIT; jeda : boolean := true) is
      variable e : std_logic_vector(7 downto 0);
    begin
      e := std_logic_vector(to_unsigned(b, 8));
      n0 := n_ready;
      kirim(b, tb);
      if jeda then wait for T_BIT / 2; end if;
      check(id, n_ready = n0 + 1 and last_data = e,
            "kirim " & hex(e) & " -> rx_data " & hex(last_data) & ", rx_ready " &
            integer'image(n_ready - n0) & " pulsa");
    end procedure;
  begin
    wait for 5 * T_CLK;
    check("RST", rx_ready = '0' and rx_data = x"00", "keluaran bersih saat reset");
    rst <= '1';
    wait for 10 * T_CLK;

    uji("KU19", 16#00#);
    uji("KU20", 16#FF#);

    -- KU21: glitch rendah sepanjang 1/4 bit, lalu tunggu selama satu frame penuh
    n0 := n_ready;
    rx_serial <= '0'; wait for T_BIT / 4;
    rx_serial <= '1'; wait for 11 * T_BIT;
    check("KU21", n_ready = n0, "glitch 1/4 bit -> rx_ready " & integer'image(n_ready - n0) &
          " pulsa (harus 0)");
    uji("GLITCH+", 16#A5#);                    -- Byte setelah glitch tetap benar

    uji("55", 16#55#);
    uji("AA", 16#AA#);
    uji("01", 16#01#);
    uji("80", 16#80#);

    -- Byte berurutan tanpa jeda tambahan (hanya 1 stop bit)
    n0 := n_ready;
    for i in 0 to 7 loop kirim(16#30# + i); end loop;
    wait for T_BIT / 2;
    check("B2B", n_ready = n0 + 8 and last_data = x"37",
          "8 byte berurutan -> " & integer'image(n_ready - n0) & " pulsa, terakhir " & hex(last_data));

    -- Toleransi baud: pengirim 2% lebih cepat dan 2% lebih lambat
    uji("BAUD+2%", 16#C3#, T_BIT * 98 / 100);
    uji("BAUD-2%", 16#3C#, T_BIT * 102 / 100);

    -- Reset di tengah byte, lalu byte berikutnya harus tetap diterima benar
    n0 := n_ready;
    rx_serial <= '0'; wait for 4 * T_BIT;
    rst <= '0'; wait for 3 * T_CLK; rx_serial <= '1'; wait for 2 * T_BIT; rst <= '1';
    wait for 2 * T_BIT;
    check("RSTMID", n_ready = n0, "reset di tengah byte tidak menghasilkan rx_ready");
    uji("AFTERRST", 16#5A#);

    check("WIDTH", wide_err = 0, "rx_ready selalu tepat 1 siklus (" & integer'image(n_ready) &
          " pulsa diperiksa)");

    if err = 0 then
      report "SEMUA TES uart_rx LULUS" severity note;
    else
      report integer'image(err) & " TES uart_rx GAGAL" severity error;
    end if;
    done <= true;
    wait;
  end process;
end architecture;
