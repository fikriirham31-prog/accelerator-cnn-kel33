-- Testbench Bab III: kernel_reg (Tabel 3.3)
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
use work.bab3_pkg.all;
entity bab3_kernel_reg is end entity;
architecture sim of bab3_kernel_reg is
  constant T : time := 20 ns;
  signal clk : std_logic := '0'; signal rst : std_logic := '0';
  signal k_we : std_logic := '0'; signal rx_data : std_logic_vector(7 downto 0) := (others => '0');
  signal k_addr : unsigned(3 downto 0) := (others => '0');
  signal k_val : signed(7 downto 0); signal k_full : std_logic;
  signal done : boolean := false;
  type iarr is array (0 to 8) of integer;
  constant KV : iarr := (-128, 127, -1, 0, 1, -100, 100, -2, 55);
begin
  clk <= not clk after T / 2 when not done;
  dut : entity work.kernel_reg port map (clk, rst, k_we, rx_data, k_addr, k_val, k_full);
  stim : process
    procedure clkw(n : natural) is begin for i in 1 to n loop wait until rising_edge(clk); end loop; wait for 1 ns; end procedure;
    procedure tulis(v : integer) is begin
      rx_data <= std_logic_vector(to_signed(v, 8)); k_we <= '1'; clkw(1); k_we <= '0';
    end procedure;
    procedure baca(a : integer; v : out integer) is begin
      k_addr <= to_unsigned(a, 4); clkw(1); v := to_integer(k_val);
    end procedure;
    variable v, v0, v8 : integer; variable ok : boolean; variable full_awal : std_logic;
  begin
    clkw(3);
    cek(1, k_full = '0' and k_val = 0, "saat rst = 0: k_full = " & std_logic'image(k_full) & ", k_val = " & s(to_integer(k_val)));
    rst <= '1'; clkw(2);
    rx_data <= x"55"; k_we <= '0'; clkw(5);
    baca(0, v);
    cek(2, k_full = '0' and v = 0, "5 siklus k_we = 0: k_full = " & std_logic'image(k_full) & ", isi alamat 0 = " & s(v));
    -- K3: tulis 9 byte
    ok := true;
    for i in 0 to 8 loop
      tulis(KV(i));
      if i < 8 and k_full /= '0' then ok := false; end if;
      if i = 7 then full_awal := k_full; end if;
    end loop;
    cek(3, ok and k_full = '1', "k_full = '0' setelah byte ke-1..8 (byte ke-8: " & std_logic'image(full_awal) & "), '1' setelah byte ke-9");
    -- K4: baca ulang
    ok := true;
    for i in 0 to 8 loop baca(i, v); if v /= KV(i) then ok := false; end if; end loop;
    cek(4, ok, "k_addr 0..8 -> k_val = -128, 127, -1, 0, 1, -100, 100, -2, 55");
    -- K5: latensi baca
    k_addr <= to_unsigned(0, 4); clkw(2);
    wait until rising_edge(clk); k_addr <= to_unsigned(1, 4); wait for 1 ns;
    v0 := to_integer(k_val);                     -- masih data alamat 0
    clkw(1); v := to_integer(k_val);             -- 1 siklus kemudian
    cek(5, v0 = -128 and v = 127, "tepat setelah k_addr = 1: k_val = " & s(v0) & "; satu siklus kemudian: k_val = " & s(v));
    -- K6: tulis berlebih
    tulis(99); tulis(99);
    baca(0, v0); baca(8, v8);
    cek(6, k_full = '1' and v0 = -128 and v8 = 55, "k_full = " & std_logic'image(k_full) & ", alamat 0 = " & s(v0) & ", alamat 8 = " & s(v8));
    -- K7: alamat di luar jangkauan
    baca(9, v); baca(15, v0);
    cek(7, v = 0 and v0 = 0, "k_addr = 9 -> " & s(v) & ", k_addr = 15 -> " & s(v0));
    -- K8: reset saat berisi
    rst <= '0'; clkw(2); rst <= '1'; clkw(1);
    baca(0, v0); baca(8, v8);
    cek(8, k_full = '0' and v0 = 0 and v8 = 0, "k_full = " & std_logic'image(k_full) & ", alamat 0 = " & s(v0) & ", alamat 8 = " & s(v8));
    -- K9: tulis setelah reset
    tulis(5); baca(0, v); baca(1, v0);
    cek(9, v = 5 and v0 = 0 and k_full = '0', "alamat 0 = " & s(v) & ", alamat 1 = " & s(v0) & ", k_full = " & std_logic'image(k_full));
    report "SELESAI bab3_kernel_reg" severity note;
    done <= true; wait;
  end process;
end architecture;
