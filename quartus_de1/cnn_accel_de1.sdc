# Clock board DE1 50 MHz (CLOCK_50, PIN_L1), periode 20 ns
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]
derive_clock_uncertainty
# Tombol KEY dan UART_RXD asinkron (sudah disinkronkan double FF di dalam desain),
# LED/HEX tidak kritis waktu. Jalur I/O ini dikecualikan dari analisis timing.
set_false_path -from [get_ports {KEY[*] UART_RXD}]
set_false_path -to   [get_ports {LEDG[*] LEDR[*] HEX0[*] HEX1[*] HEX2[*] HEX3[*] UART_TXD}]
