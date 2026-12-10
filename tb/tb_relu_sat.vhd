-- =============================================================================
-- Testbench : tb_relu_sat
-- Menguji   : relu_sat (kombinasional), Kasus Uji KU05-KU09 + sapuan nilai
--   KU05 -1 -> 0   KU06 0 -> 0   KU07 255 -> 255   KU08 256 -> 255
--   KU09 291465 (akumulator maksimum) -> 255
-- Tambahan: -293760 (minimum), batas bit 20 (-524288, 524287), dan sapuan
--           -2000..2000 dibandingkan dengan min(max(x, 0), 255).
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_relu_sat is
end entity;

architecture sim of tb_relu_sat is
  signal acc      : signed(19 downto 0) := (others => '0');
  signal relu_out : unsigned(7 downto 0);
begin
  dut : entity work.relu_sat port map (acc => acc, relu_out => relu_out);

  stim : process
    variable err : integer := 0;
    variable sweep_err : integer := 0;

    function ref(x : integer) return integer is
    begin
      if x < 0 then return 0; elsif x > 255 then return 255; else return x; end if;
    end function;

    procedure uji(id : string; x : integer) is
    begin
      acc <= to_signed(x, 20);
      wait for 10 ns;
      if to_integer(relu_out) = ref(x) then
        report id & " LULUS: masukan " & integer'image(x) & " -> " &
               integer'image(to_integer(relu_out)) severity note;
      else
        report id & " GAGAL: masukan " & integer'image(x) & " -> " &
               integer'image(to_integer(relu_out)) & ", acuan " & integer'image(ref(x)) severity error;
        err := err + 1;
      end if;
    end procedure;
  begin
    uji("KU05", -1);
    uji("KU06", 0);
    uji("KU07", 255);
    uji("KU08", 256);
    uji("KU09", 291465);
    uji("MIN",  -293760);
    uji("B20-", -524288);
    uji("B20+", 524287);
    uji("ONE",  1);
    uji("128",  128);
    uji("254",  254);
    uji("511",  511);
    uji("512",  512);

    for x in -2000 to 2000 loop
      acc <= to_signed(x, 20);
      wait for 1 ns;
      if to_integer(relu_out) /= ref(x) then
        report "SWEEP GAGAL: masukan " & integer'image(x) & " -> " &
               integer'image(to_integer(relu_out)) severity error;
        sweep_err := sweep_err + 1;
      end if;
    end loop;
    if sweep_err = 0 then
      report "SWEEP LULUS: -2000..2000 sesuai acuan" severity note;
    end if;
    err := err + sweep_err;

    if err = 0 then
      report "SEMUA TES relu_sat LULUS" severity note;
    else
      report integer'image(err) & " TES relu_sat GAGAL" severity error;
    end if;
    wait;
  end process;
end architecture;
