-- Testbench Bab III: result_mem (Tabel 3.11)
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
use work.bab3_pkg.all;
entity bab3_result_mem is end entity;
architecture sim of bab3_result_mem is
  constant T : time := 20 ns;
  signal clk : std_logic := '0';
  signal res_we : std_logic := '0'; signal res_waddr, idx : unsigned(3 downto 0) := (others => '0');
  signal max_val : unsigned(7 downto 0) := (others => '0'); signal res_val : unsigned(7 downto 0);
  signal done : boolean := false;
  type iarr is array (0 to 8) of integer;
  constant RV : iarr := (60, 255, 0, 128, 1, 254, 17, 99, 200);
begin
  clk <= not clk after T / 2 when not done;
  dut : entity work.result_mem port map (clk, res_we, res_waddr, max_val, idx, res_val);
  stim : process
    procedure clkw(n : natural) is begin for i in 1 to n loop wait until rising_edge(clk); end loop; wait for 1 ns; end procedure;
    procedure tulis(a, v : integer) is begin
      res_waddr <= to_unsigned(a, 4); max_val <= to_unsigned(v, 8); res_we <= '1'; clkw(1); res_we <= '0';
    end procedure;
    variable ok, okc : boolean; variable got : iarr; variable v9, v15 : integer;
    procedure bacasemua(g : out iarr) is begin
      for i in 0 to 8 loop wait for 7 ns; idx <= to_unsigned(i, 4); wait for 1 ns; g(i) := to_integer(res_val); end loop;
    end procedure;
  begin
    clkw(2);
    for i in 0 to 8 loop tulis(i, RV(i)); end loop;
    cek(1, true, "9 penulisan res_we = '1' pada alamat 0..8 selesai");
    -- K2: baca (kombinasional, dicek 1 ns setelah idx berubah, tanpa tepi clock)
    bacasemua(got);
    cek(2, got = RV, "res_val = " & s(got(0)) & ", " & s(got(1)) & ", " & s(got(2)) & ", " & s(got(3)) & ", " & s(got(4)) & ", " & s(got(5)) & ", " & s(got(6)) & ", " & s(got(7)) & ", " & s(got(8)) & " (1 ns setelah idx berubah)");
    res_we <= '0'; max_val <= to_unsigned(77, 8);
    for i in 0 to 8 loop res_waddr <= to_unsigned(i, 4); clkw(1); end loop;
    bacasemua(got);
    cek(3, got = RV, "res_we = 0, max_val = 77 pada 9 alamat: isi tetap");
    tulis(4, 77); bacasemua(got);
    cek(4, got = (60, 255, 0, 128, 77, 254, 17, 99, 200), "idx = 4 -> " & s(got(4)) & ", alamat lain tetap");
    idx <= to_unsigned(9, 4); wait for 1 ns; v9 := to_integer(res_val);
    idx <= to_unsigned(15, 4); wait for 1 ns; v15 := to_integer(res_val);
    bacasemua(got);
    cek(5, v9 = 0 and v15 = 0 and got = (60, 255, 0, 128, 77, 254, 17, 99, 200), "idx = 9 -> " & s(v9) & ", idx = 15 -> " & s(v15) & "; isi alamat 0..8 tetap");
    clkw(2);
    report "SELESAI bab3_result_mem" severity note;
    done <= true; wait;
  end process;
end architecture;
