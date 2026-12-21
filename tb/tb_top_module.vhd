-- =============================================================================
-- Testbench : tb_top_module
-- Pemilik   : Irham Fikri (testbench top level)
-- Menguji   : top_module end-to-end lewat UART, dibandingkan dengan golden_model.py
--
-- Alur uji:
--   1. Kirim 73 byte (9 kernel + 64 piksel) dari <VDIR>/<NAME>_in.txt lewat rx_serial,
--      format 8N1 dengan CLKS_PER_BIT siklus per bit.
--   2. Rekam setiap penulisan fm_mem (36 nilai) dan result_mem (9 nilai), lalu bandingkan
--      dengan <NAME>_fm.txt dan <NAME>_res.txt keluaran python/gen_tb_vectors.py.
--      Setiap alamat harus ditulis tepat satu kali.
--   3. Cek led_done = 1 dan led_rx menyala tetap (aktif rendah -> '0').
--   4. Baca seven segment (an/seg) dan cocokkan digit indeks + nilai. Jika CHECK_ALL_DISP,
--      tekan NEXT 9 kali (debounce 20 ms) sehingga seluruh 9 hasil dicek dan indeks kembali ke 0.
--   5. Kasus Uji fsm_global: kirim byte UART baru saat DONE -> tidak boleh ada tulis memori,
--      hasil tetap sama, led_done tetap 1.
--   6. Jika NAME2 tidak kosong: tekan RESET (debounce 20 ms), lalu kirim vektor NAME2 dan cek
--      ulang. Ini menguji bahwa RESET membersihkan counter dan flag di seluruh sistem.
--
-- Butuh VHDL-2008 (external name untuk mengintip sinyal internal top_module).
-- Contoh (GHDL):  ghdl -r --std=08 tb_top_module -gNAME=seed1 -gVDIR=tb/vectors
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_top_module is
  generic (
    VDIR           : string  := "tb/vectors";  -- Folder test vector
    NAME           : string  := "example";     -- Nama kasus (prefix file)
    NAME2          : string  := "";            -- Kasus kedua setelah RESET ("" = lewati)
    CPB            : integer := 434;           -- CLKS_PER_BIT (434 = 115200 bps @ 50 MHz)
    CHECK_ALL_DISP : boolean := false          -- true: tekan NEXT dan cek kesembilan tampilan
  );
end entity;

architecture sim of tb_top_module is
  constant T_CLK : time := 20 ns;              -- 50 MHz
  constant DB    : integer := 1000000;         -- DB_CYCLES di display_unit (20 ms)
  constant SCAN  : integer := 12500;           -- SCAN_DIV di display_unit

  signal clk      : std_logic := '0';
  signal rst_btn  : std_logic := '1';
  signal next_btn : std_logic := '1';
  signal rx       : std_logic := '1';
  signal led_rx, led_done : std_logic;
  signal an  : std_logic_vector(3 downto 0);
  signal seg : std_logic_vector(6 downto 0);
  signal tx  : std_logic;                       -- UART TX dari FPGA (9 hasil)
  signal done : boolean := false;

  -- Perekam penulisan memori (diisi proses monitor)
  type int_arr is array (natural range <>) of integer;
  signal fm_got   : int_arr(0 to 35) := (others => -1);
  signal fm_cnt   : int_arr(0 to 35) := (others => 0);
  signal res_got  : int_arr(0 to 8)  := (others => -1);
  signal res_cnt  : int_arr(0 to 8)  := (others => 0);
  signal mem_wr_in_done : integer := 0;        -- Tulis k/img saat DONE (harus 0)
  signal clr_mon  : boolean := false;          -- Bersihkan perekam (sebelum kasus kedua)
  signal tx_got   : int_arr(0 to 15) := (others => -1);  -- Byte yang dikirim balik lewat tx_serial
  signal tx_n     : integer := 0;

  -- Ubah pola seven segment (aktif rendah, gfedcba) ke digit; -1 jika tidak valid
  function seg2dig(s : std_logic_vector(6 downto 0)) return integer is
  begin
    case s is
      when "1000000" => return 0;
      when "1111001" => return 1;
      when "0100100" => return 2;
      when "0110000" => return 3;
      when "0011001" => return 4;
      when "0010010" => return 5;
      when "0000010" => return 6;
      when "1111000" => return 7;
      when "0000000" => return 8;
      when "0010000" => return 9;
      when others    => return -1;
    end case;
  end function;
begin
  clk <= not clk after T_CLK / 2 when not done;

  dut : entity work.top_module
    generic map (CLKS_PER_BIT => CPB)
    port map (clk_50mhz => clk, rst_btn => rst_btn, next_btn => next_btn, rx_serial => rx,
              led_rx => led_rx, led_done => led_done, an => an, seg => seg, tx_serial => tx);

  -- Dekoder UART TX (sisi PC): sampling di tengah bit, simpan tiap byte yang diterima
  tx_mon : process
    variable v : std_logic_vector(7 downto 0);
  begin
    wait until tx = '0' or clr_mon or done;
    if done then wait; end if;
    if clr_mon then
      tx_got <= (others => -1); tx_n <= 0;
      wait until not clr_mon;
    else
      wait for (CPB + CPB / 2) * T_CLK;           -- Tengah bit data 0
      for i in 0 to 7 loop
        v(i) := tx; wait for CPB * T_CLK;
      end loop;
      if tx /= '1' then
        report "GAGAL: stop bit tx_serial bukan 1" severity error;
      end if;
      if tx_n <= 15 then tx_got(tx_n) <= to_integer(unsigned(v)); end if;
      tx_n <= tx_n + 1;
      if tx /= '1' then wait until tx = '1'; end if;
    end if;
  end process;

  -- Monitor: rekam tiap penulisan fm_mem dan result_mem
  monitor : process
    alias fm_we     is <<signal .tb_top_module.dut.fm_we     : std_logic>>;
    alias fm_waddr  is <<signal .tb_top_module.dut.fm_waddr  : unsigned(5 downto 0)>>;
    alias relu_out  is <<signal .tb_top_module.dut.relu_out  : unsigned(7 downto 0)>>;
    alias res_we    is <<signal .tb_top_module.dut.res_we    : std_logic>>;
    alias res_waddr is <<signal .tb_top_module.dut.res_waddr : unsigned(3 downto 0)>>;
    alias max_val   is <<signal .tb_top_module.dut.max_val   : unsigned(7 downto 0)>>;
    alias k_we      is <<signal .tb_top_module.dut.k_we      : std_logic>>;
    alias img_we    is <<signal .tb_top_module.dut.img_we    : std_logic>>;
    variable a : integer;
  begin
    wait until rising_edge(clk);
    if clr_mon then
      fm_got <= (others => -1); fm_cnt <= (others => 0);
      res_got <= (others => -1); res_cnt <= (others => 0);
      mem_wr_in_done <= 0;
    else
      if fm_we = '1' then
        a := to_integer(fm_waddr);
        if a <= 35 then
          fm_got(a) <= to_integer(relu_out); fm_cnt(a) <= fm_cnt(a) + 1;
        else
          report "GAGAL: fm_waddr di luar 0-35: " & integer'image(a) severity error;
        end if;
      end if;
      if res_we = '1' then
        a := to_integer(res_waddr);
        if a <= 8 then
          res_got(a) <= to_integer(max_val); res_cnt(a) <= res_cnt(a) + 1;
        else
          report "GAGAL: res_waddr di luar 0-8: " & integer'image(a) severity error;
        end if;
      end if;
      if led_done = '1' and (k_we = '1' or img_we = '1' or fm_we = '1' or res_we = '1') then
        mem_wr_in_done <= mem_wr_in_done + 1;
      end if;
    end if;
    if done then wait; end if;
  end process;

  stim : process
    variable err : integer := 0;
    variable res_exp : int_arr(0 to 8);
    variable res_snap : int_arr(0 to 8);

    procedure check(cond : boolean; msg : string) is
    begin
      if not cond then
        report "GAGAL: " & msg severity error;
        err := err + 1;
      end if;
    end procedure;

    procedure wait_clk(n : natural) is
    begin
      for i in 1 to n loop wait until rising_edge(clk); end loop;
    end procedure;

    -- Kirim satu byte UART 8N1 (LSB dulu), diikuti 1 bit jeda idle
    procedure uart_send(b : integer) is
      variable v : std_logic_vector(7 downto 0);
    begin
      v := std_logic_vector(to_unsigned(b, 8));
      rx <= '0'; wait for CPB * T_CLK;
      for i in 0 to 7 loop rx <= v(i); wait for CPB * T_CLK; end loop;
      rx <= '1'; wait for 2 * CPB * T_CLK;
    end procedure;

    -- Baca file bilangan bulat (satu per baris) ke array
    procedure load(fname : string; arr : out int_arr; n : out integer) is
      file f : text;
      variable st : file_open_status;
      variable l : line; variable v : integer; variable i : integer := 0;
    begin
      file_open(st, f, fname, read_mode);
      assert st = open_ok report "Tidak bisa membuka " & fname severity failure;
      while not endfile(f) loop
        readline(f, l);
        if l'length > 0 then
          read(l, v); arr(arr'low + i) := v; i := i + 1;
        end if;
      end loop;
      file_close(f);
      n := i;
    end procedure;

    -- Tekan tombol aktif rendah lebih lama dari debounce, lalu lepas dan tunggu stabil
    procedure tekan(signal btn : out std_logic) is
    begin
      btn <= '0'; wait_clk(DB + 10);
      btn <= '1'; wait_clk(DB + 10);
    end procedure;

    -- Baca 4 digit seven segment dalam satu frame pindai, cek indeks dan nilai
    procedure cek_tampilan(i_exp, v_exp : integer) is
      variable d : int_arr(0 to 3) := (others => -1);  -- 0 = kanan (satuan), 3 = kiri (indeks)
    begin
      for k in 0 to 4 * SCAN + 8 loop
        wait until rising_edge(clk); wait for 1 ns;
        case an is
          when "1110" => d(0) := seg2dig(seg);
          when "1101" => d(1) := seg2dig(seg);
          when "1011" => d(2) := seg2dig(seg);
          when "0111" => d(3) := seg2dig(seg);
          when others => check(false, "an tidak valid (lebih dari satu digit aktif)");
        end case;
      end loop;
      check(d(3) = i_exp, "digit indeks tampil " & integer'image(d(3)) &
            ", harusnya " & integer'image(i_exp));
      check(d(2) * 100 + d(1) * 10 + d(0) = v_exp, "tampilan indeks " & integer'image(i_exp) &
            " = " & integer'image(d(2)) & integer'image(d(1)) & integer'image(d(0)) &
            ", harusnya " & integer'image(v_exp));
    end procedure;

    -- Jalankan satu kasus penuh: kirim 73 byte, tunggu DONE, bandingkan
    procedure jalankan(nm : string) is
      variable bytes : int_arr(0 to 72);
      variable fm_exp : int_arr(0 to 35);
      variable n : integer;
      variable t0 : time;
    begin
      report "=== Kasus " & nm & " ===" severity note;
      load(VDIR & "/" & nm & "_in.txt", bytes, n);
      check(n = 73, nm & "_in.txt harus 73 byte, ditemukan " & integer'image(n));
      load(VDIR & "/" & nm & "_fm.txt", fm_exp, n);
      check(n = 36, nm & "_fm.txt harus 36 nilai");
      load(VDIR & "/" & nm & "_res.txt", res_exp, n);
      check(n = 9, nm & "_res.txt harus 9 nilai");

      t0 := now;
      for i in 0 to 72 loop
        uart_send(bytes(i));
        if i = 0 then
          check(led_done = '0', "led_done tidak boleh aktif saat menerima");
        end if;
      end loop;

      -- Tunggu DONE (CONV 36 x 11 + POOL 9 x 6 siklus, beri batas aman)
      for k in 0 to 2000 loop
        exit when led_done = '1';
        wait until rising_edge(clk);
      end loop;
      check(led_done = '1', "led_done tidak aktif setelah 2000 siklus");
      report "DONE " & integer'image((now - t0) / 1 us) & " us setelah byte pertama" severity note;
      wait_clk(2);

      for i in 0 to 35 loop
        check(fm_cnt(i) = 1, "fm_mem[" & integer'image(i) & "] ditulis " &
              integer'image(fm_cnt(i)) & " kali (harus 1)");
        check(fm_got(i) = fm_exp(i), "fm_mem[" & integer'image(i) & "] = " &
              integer'image(fm_got(i)) & ", harusnya " & integer'image(fm_exp(i)));
      end loop;
      for i in 0 to 8 loop
        check(res_cnt(i) = 1, "result_mem[" & integer'image(i) & "] ditulis " &
              integer'image(res_cnt(i)) & " kali (harus 1)");
        check(res_got(i) = res_exp(i), "hasil[" & integer'image(i) & "] = " &
              integer'image(res_got(i)) & ", harusnya " & integer'image(res_exp(i)));
      end loop;
      check(led_rx = '0', "led_rx harus menyala tetap (aktif rendah) setelah 73 byte");

      -- Hasil yang dikirim balik ke PC lewat tx_serial (result_tx): 9 byte, indeks 0..8
      for k in 0 to 10 * 10 * CPB loop
        exit when tx_n >= 9;
        wait until rising_edge(clk);
      end loop;
      wait_clk(2 * CPB);
      check(tx_n = 9, "tx_serial mengirim " & integer'image(tx_n) & " byte (harus 9)");
      for i in 0 to 8 loop
        check(tx_got(i) = res_exp(i), "tx_serial byte " & integer'image(i) & " = " &
              integer'image(tx_got(i)) & ", harusnya " & integer'image(res_exp(i)));
      end loop;
      -- Baris ini dibaca python/uji_dosen.py untuk menampilkan hasil RTL di laptop
      for i in 0 to 35 loop
        report "FM_RTL " & integer'image(i) & " " & integer'image(fm_got(i)) severity note;
      end loop;
      for i in 0 to 8 loop
        report "HASIL_RTL " & integer'image(i) & " " & integer'image(res_got(i)) &
               " TX " & integer'image(tx_got(i)) severity note;
      end loop;
    end procedure;

  begin
    wait_clk(10);

    -- ---------------- Kasus utama ----------------
    jalankan(NAME);

    -- Tampilan seven segment
    cek_tampilan(0, res_exp(0));
    if CHECK_ALL_DISP then
      for i in 1 to 8 loop
        tekan(next_btn);
        cek_tampilan(i, res_exp(i));
      end loop;
      tekan(next_btn);
      cek_tampilan(0, res_exp(0));             -- Indeks 8 -> kembali ke 0
    end if;

    -- Kasus Uji fsm_global: data UART baru saat DONE harus diabaikan
    res_snap := res_got;
    for i in 0 to 4 loop
      uart_send(16#A5# + i);
    end loop;
    wait_clk(20);
    check(led_done = '1', "led_done harus tetap 1 setelah data baru saat DONE");
    check(mem_wr_in_done = 0, "ada " & integer'image(mem_wr_in_done) &
          " penulisan memori saat DONE (harus 0)");
    for i in 0 to 8 loop
      check(res_cnt(i) = 1 and res_got(i) = res_snap(i),
            "hasil[" & integer'image(i) & "] berubah setelah data baru saat DONE");
    end loop;
    cek_tampilan(0, res_exp(0));

    -- ---------------- RESET lalu kasus kedua ----------------
    if NAME2'length > 0 then
      report "Tekan RESET" severity note;
      rst_btn <= '0'; wait_clk(DB + 10);
      check(led_done = '0', "led_done harus 0 saat RESET ditekan");
      clr_mon <= true; wait_clk(2); clr_mon <= false;
      rst_btn <= '1'; wait_clk(DB + 10);
      check(led_done = '0', "led_done harus 0 setelah RESET (menunggu data baru)");
      check(led_rx = '1', "led_rx harus mati setelah RESET (aktif rendah -> '1')");
      jalankan(NAME2);
      cek_tampilan(0, res_exp(0));
    end if;

    -- Ringkasan
    if err = 0 then
      report "SEMUA TES top_module LULUS (" & NAME & ")" severity note;
    else
      report integer'image(err) & " TES top_module GAGAL (" & NAME & ")" severity error;
    end if;
    done <= true;
    wait;
  end process;
end architecture;
