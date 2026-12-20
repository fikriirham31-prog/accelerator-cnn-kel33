-- =============================================================================
-- Modul     : fsm_global
-- Pemilik   : Irham Fikri
-- Deskripsi : FSM Moore 6 state: IDLE, LOAD_KERNEL, LOAD_IMAGE, CONV, POOL, DONE. Jadwal CONV 11 siklus/posisi (Tabel 2.17), POOL 6 siklus/blok (Tabel 2.18). RESET (rst=0) -> IDLE dari state mana pun.
-- Kontrak   : Tabel 2.3, 2.15-2.18 (Bab II). Jangan ubah nama, lebar, atau tipe port
--             tanpa kesepakatan seluruh anggota.
-- Status    : SELESAI - lolos simulasi (lihat Tabel 3.1)
-- Catatan   : - Transisi state hanya bergantung state + flag status.
--             - k_we / img_we = (state LOAD_*) AND rx_ready, karena register
--               tujuan menulis setiap k_we/img_we = '1' (tidak punya qualifier
--               sendiri). rx_data ditahan uart_rx, jadi byte tidak hilang.
--             - IDLE hanya 1 siklus (membersihkan counter), lalu langsung
--               LOAD_KERNEL agar byte pertama dari PC tidak terlewat.
-- =============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity fsm_global is
  port (
    clk       : in  std_logic;  -- Clock sistem
    rst       : in  std_logic;  -- Reset sistem aktif rendah
    rx_ready  : in  std_logic;  -- Status: byte diterima
    k_full    : in  std_logic;  -- Status: 9 byte kernel
    img_full  : in  std_logic;  -- Status: 64 byte citra
    conv_done : in  std_logic;  -- Status: 36 posisi selesai
    pool_done : in  std_logic;  -- Status: 9 blok selesai
    mac_cnt   : in  unsigned(3 downto 0);  -- Penjadwalan di CONV
    pool_cnt  : in  unsigned(2 downto 0);  -- Penjadwalan di POOL
    clr_all   : out std_logic;  -- Kosongkan counter dan flag
    k_we      : out std_logic;  -- Tulis register kernel
    img_we    : out std_logic;  -- Tulis memori citra
    acc_clr   : out std_logic;  -- Reset akumulator
    acc_en    : out std_logic;  -- Enable akumulasi
    fm_we     : out std_logic;  -- Tulis peta fitur
    pool_clr  : out std_logic;  -- Reset register maksimum
    pool_en   : out std_logic;  -- Enable pembandingan
    res_we    : out std_logic;  -- Tulis memori hasil
    conv_run  : out std_logic;  -- Enable counter konvolusi (state CONV)
    pool_run  : out std_logic;  -- Enable counter pooling (state POOL)
    led_done  : out std_logic  -- Aktif pada state DONE
  );
end entity;

architecture rtl of fsm_global is
  type t_state is (IDLE, LOAD_KERNEL, LOAD_IMAGE, CONV, POOL, DONE);
  signal state, nstate : t_state := IDLE;
begin

  -- Register state; reset asinkron -> IDLE dari state mana pun
  p_state : process(clk, rst)
  begin
    if rst = '0' then
      state <= IDLE;
    elsif rising_edge(clk) then
      state <= nstate;
    end if;
  end process;

  -- Logika next-state
  p_next : process(state, k_full, img_full, conv_done, pool_done)
  begin
    nstate <= state;
    case state is
      when IDLE        => nstate <= LOAD_KERNEL;
      when LOAD_KERNEL => if k_full    = '1' then nstate <= LOAD_IMAGE; end if;
      when LOAD_IMAGE  => if img_full  = '1' then nstate <= CONV;       end if;
      when CONV        => if conv_done = '1' then nstate <= POOL;       end if;
      when POOL        => if pool_done = '1' then nstate <= DONE;       end if;
      when DONE        => nstate <= DONE;  -- Keluar hanya lewat RESET
    end case;
  end process;

  -- Logika keluaran
  p_out : process(state, rx_ready, mac_cnt, pool_cnt)
    variable m : integer range 0 to 15;
    variable c : integer range 0 to 7;
  begin
    m := to_integer(mac_cnt);
    c := to_integer(pool_cnt);

    clr_all  <= '0'; k_we     <= '0'; img_we   <= '0';
    acc_clr  <= '0'; acc_en   <= '0'; fm_we    <= '0';
    pool_clr <= '0'; pool_en  <= '0'; res_we   <= '0';
    conv_run <= '0'; pool_run <= '0'; led_done <= '0';

    case state is
      when IDLE =>
        clr_all <= '1';

      when LOAD_KERNEL =>
        k_we <= rx_ready;

      when LOAD_IMAGE =>
        img_we <= rx_ready;

      when CONV =>                      -- Tabel 2.17: 11 siklus per posisi
        conv_run <= '1';
        if m = 0 then
          acc_clr <= '1';
        elsif m >= 1 and m <= 9 then
          acc_en <= '1';
        elsif m = 10 then
          fm_we <= '1';
        end if;

      when POOL =>                      -- Tabel 2.18: 6 siklus per blok
        pool_run <= '1';
        if c = 0 then
          pool_clr <= '1';
        elsif c >= 1 and c <= 4 then
          pool_en <= '1';
        elsif c = 5 then
          res_we <= '1';
        end if;

      when DONE =>
        led_done <= '1';
    end case;
  end process;

end architecture;
