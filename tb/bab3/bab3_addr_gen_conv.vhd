-- Testbench Bab III: addr_gen_conv (Tabel 3.5)
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
use work.bab3_pkg.all;
entity bab3_addr_gen_conv is end entity;
architecture sim of bab3_addr_gen_conv is
  constant T : time := 20 ns;
  signal clk : std_logic := '0'; signal rst : std_logic := '0';
  signal clr_all, conv_run : std_logic := '0';
  signal mac_cnt, k_addr : unsigned(3 downto 0); signal pix_addr, fm_waddr : unsigned(5 downto 0);
  signal conv_done : std_logic; signal done : boolean := false;
  type iarr is array (natural range <>) of integer;
begin
  clk <= not clk after T / 2 when not done;
  dut : entity work.addr_gen_conv port map (clk, rst, clr_all, conv_run, mac_cnt, pix_addr, k_addr, fm_waddr, conv_done);
  stim : process
    procedure clkw(n : natural) is begin for i in 1 to n loop wait until rising_edge(clk); end loop; wait for 1 ns; end procedure;
    function lst(a : iarr) return string is
    begin
      if a'length = 1 then return s(a(a'low)); end if;
      return s(a(a'low)) & ", " & lst(a(a'low + 1 to a'high));
    end function;
    -- Rekam satu posisi (11 siklus): pix_addr dan k_addr pada mac_cnt 0..8
    procedure posisi(pa, ka : out iarr; fw : out integer; ok_cnt : out boolean) is
    begin
      ok_cnt := true; fw := to_integer(fm_waddr);
      for m in 0 to 10 loop
        if to_integer(mac_cnt) /= m then ok_cnt := false; end if;
        if m <= 8 then pa(m) := to_integer(pix_addr); ka(m) := to_integer(k_addr); end if;
        clkw(1);
      end loop;
    end procedure;
    variable pa, ka : iarr(0 to 8); variable fw : integer; variable okc, ok, kok : boolean;
    variable maxpa, ncyc : integer := 0; variable snap : iarr(0 to 4); variable d0 : std_logic;
  begin
    clkw(2); rst <= '1'; clr_all <= '1'; clkw(1); clr_all <= '0';
    conv_run <= '1'; ok := true;
    for p in 0 to 35 loop
      posisi(pa, ka, fw, okc); ok := ok and okc;
      for m in 0 to 8 loop if pa(m) > maxpa then maxpa := pa(m); end if; end loop;
      kok := true; for m in 0 to 8 loop if ka(m) /= m then kok := false; end if; end loop;
      if p = 0 then cek(1, pa = (0,1,2,8,9,10,16,17,18) and kok and fw = 0, "pix_addr = " & lst(pa) & "; k_addr = " & lst(ka) & "; fm_waddr = " & s(fw)); end if;
      if p = 1 then cek(2, pa = (1,2,3,9,10,11,17,18,19) and fw = 1, "pix_addr = " & lst(pa) & "; fm_waddr = " & s(fw)); end if;
      if p = 6 then cek(3, pa = (8,9,10,16,17,18,24,25,26) and fw = 6, "pix_addr = " & lst(pa) & "; fm_waddr = " & s(fw)); end if;
      if p = 35 then
        d0 := conv_done;
        cek(4, pa = (45,46,47,53,54,55,61,62,63) and fw = 35 and kok, "pix_addr = " & lst(pa) & "; fm_waddr = " & s(fw));
      end if;
    end loop;
    cek(5, conv_done = '1', "conv_done = '1' setelah 36 x 11 = 396 siklus; pix_addr maksimum selama proses = " & s(maxpa));
    cek(6, ok, "mac_cnt 0..10 lalu kembali 0 pada ke-36 posisi (396 siklus)");
    -- K7: tahan
    clr_all <= '1'; clkw(1); clr_all <= '0'; clkw(16);   -- posisi (0,1), mac_cnt = 5
    conv_run <= '0'; clkw(1);
    snap := (to_integer(mac_cnt), to_integer(pix_addr), to_integer(k_addr), to_integer(fm_waddr), 0);
    clkw(10);
    cek(7, snap = (to_integer(mac_cnt), to_integer(pix_addr), to_integer(k_addr), to_integer(fm_waddr), 0) and conv_done = '0',
        "10 siklus conv_run = 0: mac_cnt = " & s(snap(0)) & ", pix_addr = " & s(snap(1)) & ", k_addr = " & s(snap(2)) & ", fm_waddr = " & s(snap(3)) & " (tetap)");
    -- K8: pembersihan setelah conv_done
    conv_run <= '1'; clkw(400);
    d0 := conv_done; clr_all <= '1'; clkw(1); clr_all <= '0';
    cek(8, d0 = '1' and conv_done = '0' and mac_cnt = 0 and pix_addr = 0 and fm_waddr = 0,
        "sebelum: conv_done = " & std_logic'image(d0) & "; sesudah clr_all: conv_done = " & std_logic'image(conv_done) & ", mac_cnt = " & s(to_integer(mac_cnt)) & ", pix_addr = " & s(to_integer(pix_addr)) & ", fm_waddr = " & s(to_integer(fm_waddr)));
    report "SELESAI bab3_addr_gen_conv" severity note;
    done <= true; wait;
  end process;
end architecture;
