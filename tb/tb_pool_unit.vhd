-- =============================================================================
-- Testbench : tb_pool_unit
-- Menguji   : pool_unit, Kasus Uji KU10-KU12
--   KU10  keempat nilai sama            -> keluaran = nilai tersebut
--   KU11  keempat nilai 0               -> keluaran 0
--   KU12  maksimum di tiap posisi blok  -> keluaran = maksimum (4 variasi)
-- Tambahan: nilai 255, pool_clr prioritas atas pool_en, pool_en = 0 menahan nilai,
--           reset asinkron.
-- Urutan per blok meniru FSM: 1 siklus pool_clr, lalu 4 siklus pool_en.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_pool_unit is
end entity;

architecture sim of tb_pool_unit is
  constant T_CLK : time := 20 ns;
  signal clk      : std_logic := '0';
  signal rst      : std_logic := '0';
  signal pool_clr : std_logic := '0';
  signal pool_en  : std_logic := '0';
  signal fm_rdata : unsigned(7 downto 0) := (others => '0');
  signal max_val  : unsigned(7 downto 0);
  signal done     : boolean := false;
begin
  clk <= not clk after T_CLK / 2 when not done;

  dut : entity work.pool_unit
    port map (clk => clk, rst => rst, pool_clr => pool_clr, pool_en => pool_en,
              fm_rdata => fm_rdata, max_val => max_val);

  stim : process
    variable err : integer := 0;
    type blk_t is array (0 to 3) of integer;

    procedure check(id : string; cond : boolean; msg : string) is
    begin
      if cond then
        report id & " LULUS: " & msg severity note;
      else
        report id & " GAGAL: " & msg severity error;
        err := err + 1;
      end if;
    end procedure;

    -- Satu blok 2x2: clr lalu 4 nilai, kembalikan max_val
    procedure blok(b : blk_t; variable hasil : out integer) is
    begin
      pool_clr <= '1'; pool_en <= '0';
      wait until rising_edge(clk); wait for 1 ns;
      pool_clr <= '0';
      for i in 0 to 3 loop
        fm_rdata <= to_unsigned(b(i), 8); pool_en <= '1';
        wait until rising_edge(clk); wait for 1 ns;
      end loop;
      pool_en <= '0';
      hasil := to_integer(max_val);
    end procedure;

    function str(b : blk_t) return string is
    begin
      return "(" & integer'image(b(0)) & "," & integer'image(b(1)) & "," &
             integer'image(b(2)) & "," & integer'image(b(3)) & ")";
    end function;

    procedure uji(id : string; b : blk_t; expv : integer) is
      variable h : integer;
    begin
      blok(b, h);
      check(id, h = expv, str(b) & " -> " & integer'image(h) & " (acuan " & integer'image(expv) & ")");
    end procedure;

  begin
    wait for 3 * T_CLK;
    check("RST", max_val = 0, "max_val = 0 saat reset");
    rst <= '1';
    wait until rising_edge(clk);

    uji("KU10", (77, 77, 77, 77), 77);
    uji("KU11", (0, 0, 0, 0), 0);
    uji("KU12a", (200, 10, 20, 30), 200);   -- maksimum di posisi kiri atas
    uji("KU12b", (10, 200, 20, 30), 200);   -- kanan atas
    uji("KU12c", (10, 20, 200, 30), 200);   -- kiri bawah
    uji("KU12d", (10, 20, 30, 200), 200);   -- kanan bawah
    uji("255",  (255, 0, 254, 1), 255);
    uji("SAMA255", (255, 255, 255, 255), 255);
    uji("NAIK", (1, 2, 3, 4), 4);
    uji("TURUN", (4, 3, 2, 1), 4);

    -- pool_clr dan pool_en bersamaan -> 0
    pool_clr <= '1'; pool_en <= '1'; fm_rdata <= to_unsigned(99, 8);
    wait until rising_edge(clk); wait for 1 ns;
    check("CLRPRIO", max_val = 0, "pool_clr prioritas atas pool_en (max_val = " &
          integer'image(to_integer(max_val)) & ")");
    pool_clr <= '0';

    -- pool_en = 0 menahan nilai
    pool_en <= '1'; fm_rdata <= to_unsigned(50, 8);
    wait until rising_edge(clk); wait for 1 ns;
    pool_en <= '0'; fm_rdata <= to_unsigned(250, 8);
    wait until rising_edge(clk); wait until rising_edge(clk); wait for 1 ns;
    check("HOLD", max_val = 50, "pool_en = 0 menahan nilai (max_val = " &
          integer'image(to_integer(max_val)) & ")");

    rst <= '0'; wait for 5 ns;
    check("RST2", max_val = 0, "reset asinkron membersihkan max_val");
    rst <= '1';

    if err = 0 then
      report "SEMUA TES pool_unit LULUS" severity note;
    else
      report integer'image(err) & " TES pool_unit GAGAL" severity error;
    end if;
    done <= true;
    wait;
  end process;
end architecture;
