-- Testbench Bab III: mac_unit (Tabel 3.6)
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
use work.bab3_pkg.all;
entity bab3_mac_unit is end entity;
architecture sim of bab3_mac_unit is
  constant T : time := 20 ns;
  signal clk : std_logic := '0'; signal rst : std_logic := '0';
  signal acc_clr, acc_en : std_logic := '0';
  signal pix_val : unsigned(7 downto 0) := (others => '0'); signal k_val : signed(7 downto 0) := (others => '0');
  signal acc : signed(19 downto 0); signal done : boolean := false;
begin
  clk <= not clk after T / 2 when not done;
  dut : entity work.mac_unit port map (clk, rst, acc_clr, acc_en, pix_val, k_val, acc);
  stim : process
    procedure clkw(n : natural) is begin for i in 1 to n loop wait until rising_edge(clk); end loop; wait for 1 ns; end procedure;
    procedure mac(p, k : integer) is begin
      pix_val <= to_unsigned(p, 8); k_val <= to_signed(k, 8); acc_en <= '1'; clkw(1); acc_en <= '0';
    end procedure;
    procedure clr is begin acc_clr <= '1'; clkw(1); acc_clr <= '0'; end procedure;
    impure function a return integer is begin return to_integer(acc); end function;
    variable v : integer;
  begin
    clkw(2); rst <= '1'; clkw(1);
    mac(50, 50); v := a;                 -- isi akumulator dulu agar clear terlihat
    clr; cek(1, a = 0, "acc sebelum clear = " & s(v) & ", sesudah acc_clr = " & s(a));
    mac(10, 3);   cek(2, a = 30, "acc = " & s(a));
    mac(20, -2);  cek(3, a = -10, "acc = " & s(a));
    mac(255, 127); cek(4, a = 32375, "acc = " & s(a));
    mac(255, -128); cek(5, a = -265, "acc = " & s(a));
    pix_val <= to_unsigned(200, 8); k_val <= to_signed(100, 8); acc_en <= '0'; clkw(5);
    cek(6, a = -265, "5 siklus acc_en = 0 dengan (200, 100): acc = " & s(a));
    pix_val <= to_unsigned(10, 8); k_val <= to_signed(10, 8); acc_clr <= '1'; acc_en <= '1'; clkw(1); acc_clr <= '0'; acc_en <= '0';
    cek(7, a = 0, "acc_clr = acc_en = '1': acc = " & s(a));
    for i in 1 to 9 loop mac(255, 127); end loop;
    cek(8, a = 291465, "acc = " & s(a) & " (batas 20 bit: 524287)");
    clr; for i in 1 to 9 loop mac(255, -128); end loop;
    cek(9, a = -293760, "acc = " & s(a) & " (batas 20 bit: -524288)");
    clkw(3);
    report "SELESAI bab3_mac_unit" severity note;
    done <= true; wait;
  end process;
end architecture;
