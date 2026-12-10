-- Testbench Bab III: pool_unit (Tabel 3.10)
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
use work.bab3_pkg.all;
entity bab3_pool_unit is end entity;
architecture sim of bab3_pool_unit is
  constant T : time := 20 ns;
  signal clk : std_logic := '0'; signal rst : std_logic := '0';
  signal pool_clr, pool_en : std_logic := '0';
  signal fm_rdata : unsigned(7 downto 0) := (others => '0'); signal max_val : unsigned(7 downto 0);
  signal done : boolean := false;
begin
  clk <= not clk after T / 2 when not done;
  dut : entity work.pool_unit port map (clk, rst, pool_clr, pool_en, fm_rdata, max_val);
  stim : process
    procedure clkw(n : natural) is begin for i in 1 to n loop wait until rising_edge(clk); end loop; wait for 1 ns; end procedure;
    procedure en(v : integer) is begin fm_rdata <= to_unsigned(v, 8); pool_en <= '1'; clkw(1); pool_en <= '0'; end procedure;
    procedure clr is begin pool_clr <= '1'; clkw(1); pool_clr <= '0'; end procedure;
    -- satu blok seperti jadwal Tabel 2.18: clear lalu 4 nilai
    procedure blk(no, a, b, c, d, e : integer) is begin
      clr; en(a); en(b); en(c); en(d); clkw(1);
      cek(no, to_integer(max_val) = e, s(a) & ", " & s(b) & ", " & s(c) & ", " & s(d) & " -> max_val = " & s(to_integer(max_val)));
    end procedure;
    variable v, v0 : integer;
  begin
    clkw(2); rst <= '1'; clkw(1);
    blk(1, 1, 3, 7, 9, 9); blk(2, 9, 7, 3, 1, 9); blk(3, 2, 8, 5, 1, 8);
    blk(4, 5, 5, 5, 5, 5); blk(5, 0, 0, 0, 0, 0); blk(6, 0, 0, 0, 255, 255);
    -- K7: blok baru berisi 10, lalu pool_en = 0 dengan nilai lebih besar
    clr; en(10); v0 := to_integer(max_val);
    fm_rdata <= to_unsigned(200, 8); clkw(1); fm_rdata <= to_unsigned(77, 8); clkw(1);
    cek(7, v0 = 10 and max_val = 10, "max_val = " & s(v0) & ", lalu fm_rdata = 200 dan 77 dengan pool_en = 0 -> max_val = " & s(to_integer(max_val)));
    -- K8: blok sebelumnya bernilai 9, lalu pool_clr dan 4, 2, 1, 3
    clr; en(9); v := to_integer(max_val);
    clr; v0 := to_integer(max_val); en(4); en(2); en(1); en(3);
    cek(8, v = 9 and v0 = 0 and max_val = 4, "blok lama = " & s(v) & "; setelah pool_clr = " & s(v0) & "; setelah 4, 2, 1, 3 = " & s(to_integer(max_val)));
    clkw(2);
    report "SELESAI bab3_pool_unit" severity note;
    done <= true; wait;
  end process;
end architecture;
