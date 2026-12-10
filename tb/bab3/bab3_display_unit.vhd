-- Testbench Bab III: display_unit (Tabel 3.12 dan 3.13)
-- Generic DB = DB_CYCLES. Dijalankan dua kali: DB = 1.000.000 (20 ms, nilai asli, untuk tabel
-- hasil) dan DB = 1.000 (20 us, hanya supaya waveform debounce terbaca dalam satu gambar).
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
use work.bab3_pkg.all;
entity bab3_display_unit is generic (DB : integer := 1000000); end entity;
architecture sim of bab3_display_unit is
  constant T : time := 20 ns;
  constant SCAN : integer := 12500;
  signal clk : std_logic := '0';
  signal next_btn, rst_btn : std_logic := '1';
  signal res_val : unsigned(7 downto 0) := (others => '0');
  signal rx_ready, img_full : std_logic := '0';
  signal idx : unsigned(3 downto 0); signal rst : std_logic;
  signal an : std_logic_vector(3 downto 0); signal seg : std_logic_vector(6 downto 0);
  signal led_rx : std_logic; signal done : boolean := false;
  signal n_idx : integer := 0;              -- jumlah perubahan idx
  signal t_idx : time := 0 ns;              -- waktu perubahan idx terakhir
  function seg2dig(sg : std_logic_vector(6 downto 0)) return integer is
  begin
    case sg is
      when "1000000" => return 0; when "1111001" => return 1; when "0100100" => return 2;
      when "0110000" => return 3; when "0011001" => return 4; when "0010010" => return 5;
      when "0000010" => return 6; when "1111000" => return 7; when "0000000" => return 8;
      when "0010000" => return 9; when others => return -1;
    end case;
  end function;
begin
  clk <= not clk after T / 2 when not done;
  dut : entity work.display_unit generic map (DB_CYCLES => DB)
    port map (clk, next_btn, rst_btn, res_val, rx_ready, img_full, idx, rst, an, seg, led_rx);

  mon : process(idx) begin
    if now > 0 ns then n_idx <= n_idx + 1; t_idx <= now; end if;
  end process;

  stim : process
    procedure clkw(n : natural) is begin for i in 1 to n loop wait until rising_edge(clk); end loop; wait for 1 ns; end procedure;
    -- Baca satu frame pindai, kembalikan 4 digit "IRPS" (indeks, ratusan, puluhan, satuan)
    procedure tampil(r : out string(1 to 4)) is
      variable d : integer;
    begin
      r := "????";
      for k in 0 to 4 * SCAN + 8 loop
        wait until rising_edge(clk); wait for 1 ns;
        d := seg2dig(seg);
        case an is
          when "1110" => r(4) := character'val(48 + d);
          when "1101" => r(3) := character'val(48 + d);
          when "1011" => r(2) := character'val(48 + d);
          when "0111" => r(1) := character'val(48 + d);
          when others => r := "XXXX";
        end case;
      end loop;
    end procedure;
    procedure tekan(signal b : out std_logic) is begin
      b <= '0'; clkw(DB + 20); b <= '1'; clkw(DB + 20);
    end procedure;
    -- 5 getaran: rendah DB/4, tinggi DB/8 (setiap pulsa lebih pendek dari DB)
    procedure getar(signal b : out std_logic) is begin
      for i in 1 to 5 loop b <= '0'; clkw(DB / 4); b <= '1'; clkw(DB / 8); end loop;
      clkw(DB + 20);
    end procedure;
    variable r : string(1 to 4); variable n0, i0 : integer; variable t0, t1 : time;
    variable ta : time; variable seq : string(1 to 24); variable per : time;
    variable ok : boolean; variable nt : integer; variable l0 : std_logic;
  begin
    clkw(5);
    res_val <= to_unsigned(60, 8); tampil(r);
    cek(1, r = "0060", "idx = " & s(to_integer(idx)) & ", res_val = 60 -> tampil " & r);
    res_val <= to_unsigned(0, 8); tampil(r);
    cek(3, r = "0000", "idx = 0, res_val = 0 -> tampil " & r);
    -- K6: NEXT bergetar
    n0 := n_idx; getar(next_btn);
    cek(6, n_idx = n0 and idx = 0, "5 pulsa NEXT masing-masing " & s(DB / 4) & " siklus (< DB = " & s(DB) & "): idx = " & s(to_integer(idx)));
    -- K7: NEXT stabil lalu dilepas
    n0 := n_idx; t0 := now; next_btn <= '0'; clkw(DB + 20);
    i0 := to_integer(idx); t1 := t_idx;
    next_btn <= '1'; clkw(DB + 20);
    cek(7, n_idx = n0 + 1 and idx = 1 and i0 = 1, "idx 0 -> " & s(to_integer(idx)) & " (" & s(n_idx - n0) & " kali berubah); idx naik " & s((t1 - t0) / T) & " siklus setelah tombol ditekan, sebelum tombol dilepas");
    -- K2
    tekan(next_btn); res_val <= to_unsigned(255, 8); tampil(r);
    cek(2, r = "2255", "idx = " & s(to_integer(idx)) & ", res_val = 255 -> tampil " & r);
    for i in 3 to 8 loop tekan(next_btn); end loop;
    tampil(r);
    cek(4, r = "8255", "idx = " & s(to_integer(idx)) & ", res_val = 255 -> tampil " & r);
    n0 := n_idx; tekan(next_btn);
    cek(8, idx = 0 and n_idx = n0 + 1, "idx 8 -> " & s(to_integer(idx)));
    -- K5: scanning
    res_val <= to_unsigned(123, 8);
    wait until an'event; ta := now; ok := true; seq := (others => ' ');
    for k in 0 to 7 loop
      wait until an'event;
      if k = 0 then per := now - ta; end if;
      if (now - ta) /= per then ok := false; end if;
      ta := now;
      if k < 4 then
        seq(6 * k + 1 to 6 * k + 4) := to_string(an);
        if k < 3 then seq(6 * k + 5) := ','; end if;
      end if;
    end loop;
    cek(5, ok, "urutan an " & seq(1 to 22) & " ...; tiap digit aktif " & s(per / 1 us) & " us, satu frame 4 digit = " & s(4 * per / 1 us) & " us (refresh " & s(1 sec / (4 * per)) & " Hz)");
    -- K9: RESET
    tekan(next_btn); tekan(next_btn); tekan(next_btn);
    i0 := to_integer(idx);
    getar(rst_btn);
    l0 := rst;
    n0 := to_integer(idx);
    rst_btn <= '0'; clkw(DB + 20);
    cek(9, i0 = 3 and l0 = '1' and n0 = 3 and rst = '0' and idx = 0,
        "getaran RESET: rst = " & std_logic'image(l0) & ", idx tetap " & s(n0) & "; RESET stabil > DB: rst = " & std_logic'image(rst) & ", idx = " & s(to_integer(idx)));
    rst_btn <= '1'; clkw(DB + 20);
    cek(9, rst = '1', "RESET dilepas: rst kembali " & std_logic'image(rst) & " setelah DB siklus");
    -- K10: LED RX (aktif rendah: '1' = mati)
    clkw(1000); l0 := led_rx;
    rx_ready <= '1'; clkw(1); rx_ready <= '0';
    nt := 0;
    for k in 1 to 25 loop   -- amati 250 ms dalam langkah 10 ms
      ta := now; clkw(500000);
      if led_rx /= l0 then nt := nt + 1; l0 := led_rx; end if;
    end loop;
    img_full <= '1'; clkw(10); ok := led_rx = '0';
    for k in 1 to 15 loop clkw(500000); if led_rx /= '0' then ok := false; end if; end loop;
    img_full <= '0'; rst_btn <= '0'; clkw(DB + 20); rst_btn <= '1'; clkw(DB + 20);
    cek(10, nt >= 2 and ok and led_rx = '1',
        "sebelum data: led_rx = '1' (mati); setelah rx_ready: led_rx berubah " & s(nt) & " kali dalam 250 ms (toggle tiap 100 ms); img_full = 1: led_rx = '0' tetap 150 ms; setelah RESET: led_rx = " & std_logic'image(led_rx) & " (mati)");
    report "SELESAI bab3_display_unit" severity note;
    done <= true; wait;
  end process;
end architecture;
