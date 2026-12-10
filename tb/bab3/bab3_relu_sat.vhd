-- Testbench Bab III: relu_sat (Tabel 3.7). Masukan diubah di tengah periode clock
-- (bukan di tepi) untuk menunjukkan blok ini kombinasional.
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
use work.bab3_pkg.all;
entity bab3_relu_sat is end entity;
architecture sim of bab3_relu_sat is
  constant T : time := 20 ns;
  signal clk : std_logic := '0';
  signal acc : signed(19 downto 0) := (others => '0'); signal relu_out : unsigned(7 downto 0);
  signal done : boolean := false;
begin
  clk <= not clk after T / 2 when not done;   -- hanya acuan waktu di waveform, tidak dipakai DUT
  dut : entity work.relu_sat port map (acc, relu_out);
  stim : process
    procedure uji(no, x, e : integer) is begin
      wait until rising_edge(clk); wait for 7 ns;      -- di tengah periode
      acc <= to_signed(x, 20); wait for 1 ns;            -- 1 ns kemudian, belum ada tepi clock
      cek(no, to_integer(relu_out) = e, "acc = " & s(x) & " -> relu_out = " & s(to_integer(relu_out)) & " (1 ns setelah acc berubah)");
    end procedure;
    variable ok : boolean := true; variable e : integer;
  begin
    uji(1, 0, 0); uji(2, 60, 60); uji(3, 255, 255); uji(4, 256, 255); uji(5, 300, 255);
    uji(6, -1, 0); uji(7, -60, 0); uji(8, 291465, 255); uji(9, -293760, 0);
    uji(10, 524287, 255); uji(10, -524288, 0);
    -- Sapuan tambahan -2000..2000 dibandingkan model
    for x in -2000 to 2000 loop
      acc <= to_signed(x, 20); wait for 1 ns;
      if x < 0 then e := 0; elsif x > 255 then e := 255; else e := x; end if;
      if to_integer(relu_out) /= e then ok := false; end if;
    end loop;
    cek(11, ok, "sapuan acc = -2000..2000 sama dengan model max(0, min(255, acc))");
    report "SELESAI bab3_relu_sat" severity note;
    done <= true; wait;
  end process;
end architecture;
