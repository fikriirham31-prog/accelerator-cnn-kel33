-- Paket bantu: cetak hasil per kasus untuk testbench Bab III
library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
package bab3_pkg is
  procedure cek(no : integer; ok : boolean; hasil : string);
  function s(i : integer) return string;
  function hx(v : std_logic_vector) return string;
end package;
package body bab3_pkg is
  procedure cek(no : integer; ok : boolean; hasil : string) is
  begin
    if ok then report "K" & integer'image(no) & " LULUS: " & hasil severity note;
    else report "K" & integer'image(no) & " GAGAL: " & hasil severity error; end if;
  end procedure;
  function s(i : integer) return string is begin return integer'image(i); end function;
  function hx(v : std_logic_vector) return string is
    constant d : string(1 to 16) := "0123456789ABCDEF";
    variable n : integer := to_integer(unsigned(v));
  begin
    return "0x" & d(n / 16 + 1) & d(n mod 16 + 1);
  end function;
end package body;
