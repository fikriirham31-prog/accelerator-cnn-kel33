-- =============================================================================
-- Testbench : tb_mac_unit
-- Menguji   : mac_unit (Kasus Uji KU01-KU04 + reset, hold, nilai campuran)
--   KU01  255 x -128 satu kali            -> acc = -32640
--   KU02  9 x (255 x -128)                -> acc = -293760 (muat di 20 bit)
--   KU03  9 x (255 x 127)                 -> acc = 291465
--   KU04  acc_clr dan acc_en bersamaan    -> acc = 0 (acc_clr prioritas)
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_mac_unit is
end entity;

architecture sim of tb_mac_unit is
  constant T_CLK : time := 20 ns;
  signal clk     : std_logic := '0';
  signal rst     : std_logic := '0';
  signal acc_clr : std_logic := '0';
  signal acc_en  : std_logic := '0';
  signal pix_val : unsigned(7 downto 0) := (others => '0');
  signal k_val   : signed(7 downto 0) := (others => '0');
  signal acc     : signed(19 downto 0);
  signal done    : boolean := false;
begin
  clk <= not clk after T_CLK / 2 when not done;

  dut : entity work.mac_unit
    port map (clk => clk, rst => rst, acc_clr => acc_clr, acc_en => acc_en,
              pix_val => pix_val, k_val => k_val, acc => acc);

  stim : process
    variable err : integer := 0;

    procedure check(id : string; cond : boolean; msg : string) is
    begin
      if cond then
        report id & " LULUS: " & msg severity note;
      else
        report id & " GAGAL: " & msg severity error;
        err := err + 1;
      end if;
    end procedure;

    procedure clr is
    begin
      acc_clr <= '1'; acc_en <= '0';
      wait until rising_edge(clk); wait for 1 ns;
      acc_clr <= '0';
    end procedure;

    procedure mac(p, k : integer) is
    begin
      pix_val <= to_unsigned(p, 8); k_val <= to_signed(k, 8); acc_en <= '1';
      wait until rising_edge(clk); wait for 1 ns;
      acc_en <= '0';
    end procedure;

    function s(v : signed) return string is
    begin
      return integer'image(to_integer(v));
    end function;

    variable ref : integer;
    type iv is array (0 to 8) of integer;
    constant PX : iv := (0, 255, 1, 128, 77, 200, 255, 3, 99);
    constant KW : iv := (-128, 127, -1, 0, 1, -100, -128, 127, 50);
  begin
    -- Reset asinkron
    wait for 3 * T_CLK;
    check("RST", acc = 0, "acc = 0 saat reset (acc = " & s(acc) & ")");
    rst <= '1';
    wait until rising_edge(clk); wait for 1 ns;

    -- KU01
    clr; mac(255, -128);
    check("KU01", acc = -32640, "255 x -128 -> acc = " & s(acc) & " (acuan -32640)");

    -- KU02
    clr;
    for i in 1 to 9 loop mac(255, -128); end loop;
    check("KU02", acc = -293760, "9 x 255 x -128 -> acc = " & s(acc) & " (acuan -293760)");

    -- KU03
    clr;
    for i in 1 to 9 loop mac(255, 127); end loop;
    check("KU03", acc = 291465, "9 x 255 x 127 -> acc = " & s(acc) & " (acuan 291465)");

    -- KU04: acc sedang bernilai 291465, aktifkan acc_clr dan acc_en bersamaan
    pix_val <= to_unsigned(255, 8); k_val <= to_signed(127, 8);
    acc_clr <= '1'; acc_en <= '1';
    wait until rising_edge(clk); wait for 1 ns;
    check("KU04", acc = 0, "acc_clr + acc_en bersamaan -> acc = " & s(acc) & " (acuan 0)");
    acc_clr <= '0'; acc_en <= '0';

    -- Tambahan: acc_en = 0 menahan nilai
    mac(10, 10);
    pix_val <= to_unsigned(255, 8); k_val <= to_signed(127, 8);
    wait until rising_edge(clk); wait until rising_edge(clk); wait for 1 ns;
    check("HOLD", acc = 100, "acc_en = 0 menahan nilai (acc = " & s(acc) & ", acuan 100)");

    -- Tambahan: 9 pasangan campuran tanda, cek tiap langkah
    clr; ref := 0;
    for i in 0 to 8 loop
      mac(PX(i), KW(i));
      ref := ref + PX(i) * KW(i);
      if acc /= ref then
        check("MIX", false, "langkah " & integer'image(i) & " acc = " & s(acc) &
              ", acuan " & integer'image(ref));
      end if;
    end loop;
    check("MIX", acc = ref, "9 pasangan campuran -> acc = " & s(acc) & " (acuan " &
          integer'image(ref) & ")");

    -- Tambahan: reset asinkron di tengah akumulasi
    rst <= '0'; wait for 5 ns;
    check("RST2", acc = 0, "reset asinkron membersihkan acc (acc = " & s(acc) & ")");
    rst <= '1';

    if err = 0 then
      report "SEMUA TES mac_unit LULUS" severity note;
    else
      report integer'image(err) & " TES mac_unit GAGAL" severity error;
    end if;
    done <= true;
    wait;
  end process;
end architecture;
