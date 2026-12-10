-- Testbench Bab III: addr_gen_pool (Tabel 3.9)
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
use work.bab3_pkg.all;
entity bab3_addr_gen_pool is end entity;
architecture sim of bab3_addr_gen_pool is
  constant T : time := 20 ns;
  signal clk : std_logic := '0'; signal rst : std_logic := '0';
  signal clr_all, pool_run : std_logic := '0';
  signal pool_cnt : unsigned(2 downto 0); signal fm_raddr : unsigned(5 downto 0);
  signal res_waddr : unsigned(3 downto 0); signal pool_done : std_logic; signal done : boolean := false;
  type iarr is array (natural range <>) of integer;
begin
  clk <= not clk after T / 2 when not done;
  dut : entity work.addr_gen_pool port map (clk, rst, clr_all, pool_run, pool_cnt, fm_raddr, res_waddr, pool_done);
  stim : process
    procedure clkw(n : natural) is begin for i in 1 to n loop wait until rising_edge(clk); end loop; wait for 1 ns; end procedure;
    -- Rekam satu blok (6 siklus): fm_raddr pada pool_cnt 0..3
    procedure blok(fa : out iarr; rw : out integer; ok_cnt : out boolean) is
    begin
      ok_cnt := true; rw := to_integer(res_waddr);
      for c in 0 to 5 loop
        if to_integer(pool_cnt) /= c then ok_cnt := false; end if;
        if to_integer(res_waddr) /= rw then ok_cnt := false; end if;
        if c <= 3 then fa(c) := to_integer(fm_raddr); end if;
        clkw(1);
      end loop;
    end procedure;
    function f4(a : iarr) return string is begin
      return s(a(0)) & ", " & s(a(1)) & ", " & s(a(2)) & ", " & s(a(3)); end function;
    variable fa : iarr(0 to 3); variable rw : integer; variable okc, ok : boolean;
    variable snap : iarr(0 to 2); variable d0 : std_logic; variable rws : string(1 to 17);
  begin
    clkw(2); rst <= '1'; clr_all <= '1'; clkw(1); clr_all <= '0';
    pool_run <= '1'; ok := true;
    for b in 0 to 8 loop
      blok(fa, rw, okc); ok := ok and okc;
      rws(2 * b + 1) := character'val(48 + rw); if b < 8 then rws(2 * b + 2) := ','; end if;
      case b is
        when 0 => cek(1, fa = (0,1,6,7) and rw = 0, "fm_raddr = " & f4(fa) & "; res_waddr = " & s(rw));
        when 1 => cek(2, fa = (2,3,8,9) and rw = 1, "fm_raddr = " & f4(fa) & "; res_waddr = " & s(rw));
        when 2 => cek(3, fa = (4,5,10,11) and rw = 2, "fm_raddr = " & f4(fa) & "; res_waddr = " & s(rw));
        when 3 => cek(4, fa = (12,13,18,19) and rw = 3, "fm_raddr = " & f4(fa) & "; res_waddr = " & s(rw));
        when 8 => d0 := pool_done;
                  cek(5, fa = (28,29,34,35) and rw = 8, "fm_raddr = " & f4(fa) & "; res_waddr = " & s(rw));
        when others => null;
      end case;
    end loop;
    cek(6, pool_done = '1', "pool_done = '1' setelah 9 x 6 = 54 siklus");
    cek(7, ok, "pool_cnt 0..5 lalu kembali 0 pada ke-9 blok, res_waddr berurutan " & rws(1 to 17));
    -- K8: tahan lalu bersihkan
    clr_all <= '1'; clkw(1); clr_all <= '0'; clkw(9);    -- blok (0,1), pool_cnt = 3
    pool_run <= '0'; clkw(1);
    snap := (to_integer(pool_cnt), to_integer(fm_raddr), to_integer(res_waddr));
    clkw(10);
    cek(8, snap = (to_integer(pool_cnt), to_integer(fm_raddr), to_integer(res_waddr)),
        "10 siklus pool_run = 0: pool_cnt = " & s(snap(0)) & ", fm_raddr = " & s(snap(1)) & ", res_waddr = " & s(snap(2)) & " (tetap)");
    clr_all <= '1'; clkw(1); clr_all <= '0';
    cek(8, pool_cnt = 0 and fm_raddr = 0 and res_waddr = 0 and pool_done = '0',
        "setelah clr_all: pool_cnt = " & s(to_integer(pool_cnt)) & ", fm_raddr = " & s(to_integer(fm_raddr)) & ", res_waddr = " & s(to_integer(res_waddr)) & ", pool_done = " & std_logic'image(pool_done));
    report "SELESAI bab3_addr_gen_pool" severity note;
    done <= true; wait;
  end process;
end architecture;
