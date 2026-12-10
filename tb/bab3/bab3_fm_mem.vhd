-- Testbench Bab III: fm_mem (Tabel 3.8)
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
use work.bab3_pkg.all;
entity bab3_fm_mem is end entity;
architecture sim of bab3_fm_mem is
  constant T : time := 20 ns;
  signal clk : std_logic := '0';
  signal fm_we : std_logic := '0'; signal fm_waddr, fm_raddr : unsigned(5 downto 0) := (others => '0');
  signal relu_out : unsigned(7 downto 0) := (others => '0'); signal fm_rdata : unsigned(7 downto 0);
  signal done : boolean := false;
begin
  clk <= not clk after T / 2 when not done;
  dut : entity work.fm_mem port map (clk, fm_we, fm_waddr, relu_out, fm_raddr, fm_rdata);
  stim : process
    procedure clkw(n : natural) is begin for i in 1 to n loop wait until rising_edge(clk); end loop; wait for 1 ns; end procedure;
    procedure tulis(a, v : integer) is begin
      fm_waddr <= to_unsigned(a, 6); relu_out <= to_unsigned(v, 8); fm_we <= '1'; clkw(1); fm_we <= '0';
    end procedure;
    procedure baca(a : integer; v : out integer) is begin
      fm_raddr <= to_unsigned(a, 6); clkw(1); v := to_integer(fm_rdata);
    end procedure;
    variable v, v0, v35 : integer; variable ok : boolean;
  begin
    clkw(2);
    tulis(0, 60); baca(0, v); cek(1, v = 60, "fm_rdata = " & s(v));
    tulis(35, 255); baca(35, v); cek(2, v = 255, "fm_rdata = " & s(v));
    for i in 0 to 35 loop tulis(i, 5 * i); end loop;
    ok := true; for i in 0 to 35 loop baca(i, v); if v /= 5 * i then ok := false; end if; end loop;
    cek(3, ok, "36 alamat dibaca ulang = 0, 5, 10, ..., 175 (semua sesuai)");
    relu_out <= to_unsigned(99, 8); fm_we <= '0';
    for i in 0 to 35 loop fm_waddr <= to_unsigned(i, 6); clkw(1); end loop;
    ok := true; for i in 0 to 35 loop baca(i, v); if v /= 5 * i then ok := false; end if; end loop;
    cek(4, ok, "fm_we = 0 selama 36 siklus dengan relu_out = 99: isi tetap 5i");
    fm_raddr <= to_unsigned(2, 6); clkw(2);
    wait until rising_edge(clk); fm_raddr <= to_unsigned(20, 6); wait for 1 ns;
    v0 := to_integer(fm_rdata); clkw(1); v := to_integer(fm_rdata);
    cek(5, v0 = 10 and v = 100, "tepat setelah fm_raddr = 20: fm_rdata = " & s(v0) & "; satu siklus kemudian: " & s(v));
    -- K6: tulis 200 ke alamat 10 (isi lama 50) dan baca alamat 10 pada siklus yang sama
    wait until rising_edge(clk);
    fm_waddr <= to_unsigned(10, 6); fm_raddr <= to_unsigned(10, 6); relu_out <= to_unsigned(200, 8); fm_we <= '1';
    clkw(1); fm_we <= '0'; v0 := to_integer(fm_rdata);
    clkw(1); v := to_integer(fm_rdata);
    cek(6, v0 = 50 and v = 200, "baca bersamaan tulis: fm_rdata = " & s(v0) & " (data lama), siklus berikutnya = " & s(v) & " (data baru)");
    report "SELESAI bab3_fm_mem" severity note;
    done <= true; wait;
  end process;
end architecture;
