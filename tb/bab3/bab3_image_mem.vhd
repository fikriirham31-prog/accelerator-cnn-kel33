-- Testbench Bab III: image_mem (Tabel 3.4)
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
use work.bab3_pkg.all;
entity bab3_image_mem is end entity;
architecture sim of bab3_image_mem is
  constant T : time := 20 ns;
  signal clk : std_logic := '0'; signal rst : std_logic := '0';
  signal img_we : std_logic := '0'; signal rx_data : std_logic_vector(7 downto 0) := (others => '0');
  signal pix_addr : unsigned(5 downto 0) := (others => '0');
  signal pix_val : unsigned(7 downto 0); signal img_full : std_logic;
  signal done : boolean := false;
begin
  clk <= not clk after T / 2 when not done;
  dut : entity work.image_mem port map (clk, rst, img_we, rx_data, pix_addr, pix_val, img_full);
  stim : process
    procedure clkw(n : natural) is begin for i in 1 to n loop wait until rising_edge(clk); end loop; wait for 1 ns; end procedure;
    procedure tulis(v : integer) is begin
      rx_data <= std_logic_vector(to_unsigned(v, 8)); img_we <= '1'; clkw(1); img_we <= '0';
    end procedure;
    procedure baca(a : integer; v : out integer) is begin
      pix_addr <= to_unsigned(a, 6); clkw(1); v := to_integer(pix_val);
    end procedure;
    variable v, v0, v1, v31, v62, v63 : integer; variable ok : boolean; variable f63 : std_logic;
  begin
    clkw(3);
    cek(1, img_full = '0', "saat rst = 0: img_full = " & std_logic'image(img_full));
    rst <= '1'; clkw(2);
    ok := true;
    for i in 0 to 63 loop
      if i = 63 then tulis(255); else tulis(4 * i); end if;
      if i = 62 then f63 := img_full; end if;
      if i < 63 and img_full /= '0' then ok := false; end if;
    end loop;
    cek(2, ok and img_full = '1', "img_full = " & std_logic'image(f63) & " setelah piksel ke-63, '1' setelah piksel ke-64");
    baca(0, v0); baca(1, v1); baca(31, v31); baca(62, v62); baca(63, v63);
    cek(3, v0 = 0 and v1 = 4 and v31 = 124 and v62 = 248 and v63 = 255,
        "pix_val = " & s(v0) & ", " & s(v1) & ", " & s(v31) & ", " & s(v62) & ", " & s(v63));
    -- K4: latensi
    pix_addr <= to_unsigned(1, 6); clkw(2);
    wait until rising_edge(clk); pix_addr <= to_unsigned(63, 6); wait for 1 ns;
    v0 := to_integer(pix_val); clkw(1); v := to_integer(pix_val);
    cek(4, v0 = 4 and v = 255, "tepat setelah pix_addr = 63: pix_val = " & s(v0) & "; satu siklus kemudian: " & s(v));
    -- K5: tulis berlebih
    tulis(99); tulis(99);
    baca(0, v0); baca(63, v63);
    cek(5, img_full = '1' and v0 = 0 and v63 = 255, "img_full = " & std_logic'image(img_full) & ", piksel 0 = " & s(v0) & ", piksel 63 = " & s(v63));
    -- K6: tanpa penulisan
    rx_data <= x"63"; img_we <= '0'; clkw(10);
    baca(0, v0); baca(31, v31); baca(63, v63);
    cek(6, img_full = '1' and v0 = 0 and v31 = 124 and v63 = 255, "img_full = " & std_logic'image(img_full) & ", piksel 0/31/63 = " & s(v0) & "/" & s(v31) & "/" & s(v63));
    -- K7: reset lalu tulis ulang
    rst <= '0'; clkw(2);
    f63 := img_full;
    rst <= '1'; clkw(1);
    tulis(7); baca(0, v0); baca(1, v1);
    cek(7, f63 = '0' and v0 = 7 and v1 = 4 and img_full = '0', "img_full = " & std_logic'image(f63) & " saat reset, alamat 0 = " & s(v0) & ", alamat 1 = " & s(v1) & " (isi lama, tidak direset), img_full = " & std_logic'image(img_full));
    report "SELESAI bab3_image_mem" severity note;
    done <= true; wait;
  end process;
end architecture;
