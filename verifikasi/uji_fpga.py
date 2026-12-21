"""APLIKASI UJI LAPTOP <-> FPGA untuk akselerator CNN Kelompok 33 (EL2002).

Dosen bisa:
  1. Memasukkan sendiri kernel 3x3 dan gambar 8x8 (ketik, pilih test vector, acak,
     atau buka file PNG/JPG).
  2. Melihat hasil acuan dari model referensi: konvolusi 6x6 -> ReLU 6x6 -> pooling 3x3.
  3. Menekan "Kirim ke FPGA": 73 byte dikirim lewat UART (57600 8N1) ke board DE1,
     board MENGIRIM BALIK 9 hasil (modul result_tx), dan aplikasi menandai tiap
     angka hijau (sama) atau merah (beda). Tekan KEY0 (RESET) di board sebelum kirim.
  4. "Uji beberapa test vector di FPGA": kasus dikirim satu per satu (KEY0 tiap kasus),
     hasil disimpan ke CSV.
  5. Tanpa board: "Simpan untuk ModelSim" lalu jalankan
        do verifikasi/modelsim/run_dosen.do
     di ModelSim, kemudian "Bandingkan hasil ModelSim".

Jalankan:   python verifikasi/uji_fpga.py
Butuh   :   Python 3 (Tkinter sudah ikut di installer Windows)
            pip install pyserial        (untuk kirim ke FPGA)
            pip install pillow          (opsional, untuk buka PNG/JPG)

Mode teks (tanpa jendela):
    python verifikasi/uji_fpga.py --list                       daftar port serial
    python verifikasi/uji_fpga.py --port COM5 --kasus 1        satu test vector ke FPGA
    python verifikasi/uji_fpga.py --port COM5 --kasus 1 2 3    beberapa test vector ke FPGA
    python verifikasi/uji_fpga.py --cek-sim                    bandingkan hasil ModelSim/GHDL
"""
import argparse
import csv
import datetime
import os
import random
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cnn_ref as ref  # noqa: E402

BAUD = 57600                                   # sama dengan BAUD_RATE di src/de1_top.vhd
VECT = os.path.join(HERE, "vectors_all.txt")
DOSEN_VEC = os.path.join(HERE, "vector_dosen.txt")
DOSEN_SIM = os.path.join(HERE, "hasil_sim_dosen.txt")
RTL_SIM = os.path.join(HERE, "hasil_sim_rtl.txt")

KERNEL_PRESET = {
    "Edge 4-tetangga (Laplacian)": [[0, -1, 0], [-1, 4, -1], [0, -1, 0]],
    "Edge 8-tetangga": [[-1, -1, -1], [-1, 8, -1], [-1, -1, -1]],
    "Sobel Gx (tepi vertikal)": [[1, 0, -1], [2, 0, -2], [1, 0, -1]],
    "Sobel Gy (tepi horizontal)": [[1, 2, 1], [0, 0, 0], [-1, -2, -1]],
    "Sharpen": [[0, -1, 0], [-1, 5, -1], [0, -1, 0]],
    "Identity": [[0, 0, 0], [0, 1, 0], [0, 0, 0]],
    "Box blur (x9)": [[1, 1, 1], [1, 1, 1], [1, 1, 1]],
    "Gaussian (x16)": [[1, 2, 1], [2, 4, 2], [1, 2, 1]],
}


# ----------------------------------------------------------------------------
# Komunikasi serial dengan board
# ----------------------------------------------------------------------------
def daftar_port():
    try:
        from serial.tools import list_ports
    except ImportError:
        return []
    return [(p.device, p.description) for p in list_ports.comports()]


class Board:
    """Kirim 73 byte, terima 9 byte hasil balik dari result_tx (indeks 0 dulu)."""

    def __init__(self, port, baud=BAUD):
        import serial
        self.s = serial.Serial(port, baud, bytesize=8, parity="N", stopbits=1, timeout=0.2)

    def close(self):
        self.s.close()

    def uji(self, img, ker, timeout=1.5):
        """Return hasil 3x3 dari FPGA, atau raise TimeoutError."""
        self.s.reset_input_buffer()
        self.s.write(bytes(ref.ke_byte(img, ker)))
        self.s.flush()
        buf = bytearray()
        t0 = time.time()
        while time.time() - t0 < timeout and len(buf) < 9:
            buf += self.s.read(9 - len(buf))
        if len(buf) < 9:
            raise TimeoutError(f"tidak ada balasan lengkap dari FPGA ({len(buf)} dari 9 byte)")
        return ref.jadi_matriks(list(buf[:9]), 3)


def bandingkan(fm_a, res_a, fm_b, res_b):
    beda_fm = sum(1 for a, b in zip(ref.ratakan(fm_a), ref.ratakan(fm_b)) if a != b)
    beda_res = sum(1 for a, b in zip(ref.ratakan(res_a), ref.ratakan(res_b)) if a != b)
    return beda_fm, beda_res


def tulis_vector(path, kasus):
    """kasus: list of (id, img, ker) -> format vectors_all.txt (acuan ikut dihitung)."""
    with open(path, "w", newline="\n") as f:
        f.write("# id, 73 byte input, 36 peta fitur acuan, 9 hasil acuan (dibuat uji_fpga.py)\n")
        for i, img, ker in kasus:
            _, fm, res = ref.hitung(img, ker)
            f.write(" ".join(str(v) for v in [i] + ref.ke_byte(img, ker)
                             + ref.ratakan(fm) + ref.ratakan(res)) + "\n")


def baca_hasil_sim(path):
    """hasil_sim_*.txt dari tb_verifikasi -> {id: (status, fm 6x6, res 3x3, tx 3x3)}."""
    out = {}
    with open(path) as f:
        for baris in f:
            if not baris.strip() or baris.startswith("#"):
                continue
            kiri, fm, res, tx = baris.split("|")
            i, st = kiri.split()
            out[int(i)] = (st, ref.jadi_matriks([int(x) for x in fm.split()], 6),
                           ref.jadi_matriks([int(x) for x in res.split()], 3),
                           ref.jadi_matriks([int(x) for x in tx.split()], 3))
    return out


def baca_gambar(path, skala=1, balik=False, normal=False):
    """PNG/JPG -> 8x8 grayscale 0..255 (dibagi skala)."""
    from PIL import Image
    im = Image.open(path).convert("L").resize((8, 8), Image.LANCZOS)
    px = list(im.getdata())
    if normal:
        lo, hi = min(px), max(px)
        px = [0 if hi == lo else (v - lo) * 255 // (hi - lo) for v in px]
    if balik:
        px = [255 - v for v in px]
    px = [v // max(1, skala) for v in px]
    return ref.jadi_matriks(px, 8)


# ----------------------------------------------------------------------------
# Mode teks
# ----------------------------------------------------------------------------
def cetak(judul, m, w=4):
    print(judul)
    for b in m:
        print("   " + "".join(f"{v:{w}d}" for v in b))


def cli(a):
    kasus = ref.baca_test_vectors(VECT)
    if a.cek_sim:
        path = a.cek_sim if isinstance(a.cek_sim, str) else RTL_SIM
        sim = baca_hasil_sim(path)
        vec = {k["id"]: k for k in kasus}
        if os.path.basename(path) == os.path.basename(DOSEN_SIM):
            vec = {k["id"]: k for k in ref.baca_test_vectors(DOSEN_VEC)}
        ok = 0
        for i, (st, fm, res, tx) in sorted(sim.items()):
            k = vec[i]
            bf, br = bandingkan(k["fm"], k["res"], fm, res)
            bt = bandingkan(k["fm"], k["res"], k["fm"], tx)[1]
            hasil = "COCOK" if bf == br == bt == 0 else f"BEDA (fm {bf}, hasil {br}, tx {bt})"
            ok += hasil == "COCOK"
            print(f"#{i:3d} {k['nama']:22s} RTL={ref.ratakan(res)}  {hasil}")
        print(f"\n{ok}/{len(sim)} kasus hasil simulasi RTL cocok dengan model referensi.")
        return
    if not a.port:
        raise SystemExit("Isi --port (lihat --list) atau pakai --cek-sim / mode jendela.")
    dipilih = [k for k in kasus if k["id"] in a.kasus]
    if not dipilih:
        raise SystemExit(f"kasus {a.kasus} tidak ada (1..{len(kasus)})")
    b = Board(a.port, a.baud)
    rows, ok = [], 0
    try:
        for k in dipilih:
            if not a.tanpa_tanya:
                input(f"Kasus #{k['id']} {k['nama']}: tekan KEY0 (RESET) di board, lalu Enter...")
            try:
                res = b.uji(k["img"], k["ker"])
                br = bandingkan(k["fm"], k["res"], k["fm"], res)[1]
                st = "COCOK" if br == 0 else f"BEDA({br} dari 9)"
            except TimeoutError as e:
                res, st = None, f"ERROR: {e}"
            ok += st == "COCOK"
            print(f"#{k['id']:3d} {k['nama']:22s} acuan={ref.ratakan(k['res'])}  "
                  f"FPGA={ref.ratakan(res) if res else '-'}  {st}")
            if len(dipilih) == 1 and res:
                cetak("Hasil FPGA 3x3:", res)
            rows.append([k["id"], k["nama"], " ".join(map(str, ref.ratakan(k["res"]))),
                         " ".join(map(str, ref.ratakan(res))) if res else "", st])
    finally:
        b.close()
    print(f"\n{ok}/{len(dipilih)} kasus: hasil FPGA = model referensi")
    if len(dipilih) > 1:
        simpan_laporan(rows)


def simpan_laporan(rows):
    nama = os.path.join(HERE, "laporan_uji_fpga_" + datetime.datetime.now().strftime("%Y%m%d_%H%M%S") + ".csv")
    with open(nama, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["id", "nama", "hasil_acuan", "hasil_fpga", "status"])
        w.writerows(rows)
    print("Laporan disimpan:", nama)
    return nama


# ----------------------------------------------------------------------------
# Mode jendela (Tkinter)
# ----------------------------------------------------------------------------
def gui():
    import threading
    import tkinter as tk
    from tkinter import filedialog, messagebox, ttk

    kasus = ref.baca_test_vectors(VECT)
    HIJAU, MERAH, ABU = "#c8f0c8", "#f6b8b8", "#eeeeee"

    root = tk.Tk()
    root.title("Uji Akselerator CNN Kelompok 33 - laptop <-> FPGA DE1")
    root.geometry("1330x780")
    st = ttk.Style()
    try:
        st.theme_use("clam")
    except tk.TclError:
        pass
    FONT = ("Consolas", 10)
    FONT_B = ("Consolas", 10, "bold")

    # ---------- bar atas: port ----------
    top = ttk.Frame(root, padding=6)
    top.pack(fill="x")
    ttk.Label(top, text="Port:").pack(side="left")
    port_var = tk.StringVar()
    port_cb = ttk.Combobox(top, textvariable=port_var, width=30)
    port_cb.pack(side="left", padx=4)

    def isi_port():
        ps = daftar_port()
        port_cb["values"] = [f"{d} - {desc}" for d, desc in ps]
        if ps and not port_var.get():
            port_cb.current(0)
        if not ps:
            log("Tidak ada port serial (atau pyserial belum terpasang: pip install pyserial).")
    ttk.Button(top, text="Refresh", command=isi_port).pack(side="left")
    ttk.Label(top, text="  Baud:").pack(side="left")
    baud_var = tk.StringVar(value=str(BAUD))
    ttk.Entry(top, textvariable=baud_var, width=8).pack(side="left")
    auto_rst = tk.BooleanVar(value=True)
    ttk.Checkbutton(top, text="Ingatkan tekan KEY0 (RESET) sebelum kirim",
                    variable=auto_rst).pack(side="left", padx=10)

    body = ttk.Frame(root, padding=(6, 0))
    body.pack(fill="both", expand=True)

    def grid_label(parent, n, judul, w=5):
        fr = ttk.LabelFrame(parent, text=judul, padding=4)
        cells = []
        for r in range(n):
            row = []
            for c in range(n):
                lb = tk.Label(fr, text="", width=w, font=FONT, relief="solid", bd=1, bg=ABU)
                lb.grid(row=r, column=c, padx=1, pady=1)
                row.append(lb)
            cells.append(row)
        return fr, cells

    def grid_entry(parent, n, judul, w=4):
        fr = ttk.LabelFrame(parent, text=judul, padding=4)
        cells = []
        for r in range(n):
            row = []
            for c in range(n):
                e = tk.Entry(fr, width=w, font=FONT, justify="right")
                e.grid(row=r, column=c, padx=1, pady=1)
                e.insert(0, "0")
                row.append(e)
            cells.append(row)
        return fr, cells

    # ---------- kolom 1: INPUT ----------
    k1 = ttk.Frame(body)
    k1.pack(side="left", fill="y", padx=4)
    ttk.Label(k1, text="1. INPUT", font=("Segoe UI", 12, "bold")).pack(anchor="w")
    pilih = ttk.Frame(k1)
    pilih.pack(fill="x", pady=2)
    ttk.Label(pilih, text="Test vector:").grid(row=0, column=0, sticky="w")
    tv_var = tk.StringVar()
    tv_cb = ttk.Combobox(pilih, textvariable=tv_var, width=32, state="readonly",
                         values=[f"#{k['id']} {k['nama']}" for k in kasus])
    tv_cb.grid(row=0, column=1, sticky="w")
    ttk.Label(pilih, text="Kernel standar:").grid(row=1, column=0, sticky="w")
    kp_var = tk.StringVar()
    kp_cb = ttk.Combobox(pilih, textvariable=kp_var, width=32, state="readonly",
                         values=list(KERNEL_PRESET))
    kp_cb.grid(row=1, column=1, sticky="w")
    sumber_lbl = ttk.Label(k1, text="", wraplength=360, foreground="#555")
    sumber_lbl.pack(anchor="w")
    fr_k, ent_k = grid_entry(k1, 3, "Kernel 3x3 (bobot -128..127)")
    fr_k.pack(anchor="w", pady=2)
    fr_i, ent_i = grid_entry(k1, 8, "Gambar 8x8 (piksel 0..255)")
    fr_i.pack(anchor="w", pady=2)
    tb1 = ttk.Frame(k1)
    tb1.pack(fill="x", pady=2)

    # ---------- kolom 2: ACUAN ----------
    k2 = ttk.Frame(body)
    k2.pack(side="left", fill="y", padx=8)
    ttk.Label(k2, text="2. ACUAN (model referensi di laptop)",
              font=("Segoe UI", 12, "bold")).pack(anchor="w")
    fr_acc, lb_acc = grid_label(k2, 6, "Konvolusi 6x6 (sebelum ReLU)", 5)
    fr_acc.pack(anchor="w", pady=2)
    fr_fm, lb_fm = grid_label(k2, 6, "ReLU + saturasi 0..255 (6x6)", 4)
    fr_fm.pack(anchor="w", pady=2)
    fr_res, lb_res = grid_label(k2, 3, "Max pooling 2x2 -> hasil 3x3 (HEX idx 0-8)", 4)
    fr_res.pack(anchor="w", pady=2)

    # ---------- kolom 3: FPGA ----------
    k3 = ttk.Frame(body)
    k3.pack(side="left", fill="both", expand=True, padx=8)
    ttk.Label(k3, text="3. HASIL FPGA / SIMULASI", font=("Segoe UI", 12, "bold")).pack(anchor="w")
    fr_ffm, lb_ffm = grid_label(k3, 6, "Peta fitur 6x6 (dari simulasi RTL ModelSim)", 4)
    fr_ffm.pack(anchor="w", pady=2)
    fr_fres, lb_fres = grid_label(k3, 3, "Hasil dari FPGA (3x3)", 4)
    fr_fres.pack(anchor="w", pady=2)
    verdict = tk.Label(k3, text="belum diuji", font=("Segoe UI", 15, "bold"), bg=ABU, width=24)
    verdict.pack(anchor="w", pady=4)
    status = ttk.Label(k3, text="", font=("Consolas", 10, "bold"))
    status.pack(anchor="w")
    man = ttk.LabelFrame(k3, text="Tanpa kabel / tanpa balasan: ketik 9 angka yang terlihat di HEX",
                         padding=4)
    man.pack(anchor="w", fill="x", pady=2)
    ent_man = []
    for i in range(9):
        ttk.Label(man, text=str(i)).grid(row=0, column=i, sticky="w")
        e = tk.Entry(man, width=4, font=FONT, justify="right")
        e.grid(row=1, column=i, padx=1)
        ent_man.append(e)
    tb3 = ttk.Frame(k3)
    tb3.pack(fill="x", pady=4)
    logbox = tk.Text(k3, height=12, font=("Consolas", 9))
    logbox.pack(fill="both", expand=True)

    def log(msg):
        logbox.insert("end", msg + "\n")
        logbox.see("end")

    # ---------- logika ----------
    def baca_entry(cells, lo, hi, nama):
        m = []
        for r, row in enumerate(cells):
            b = []
            for c, e in enumerate(row):
                t = e.get().strip() or "0"
                try:
                    v = int(t)
                except ValueError:
                    raise ValueError(f"{nama} baris {r} kolom {c}: '{t}' bukan bilangan bulat")
                if not lo <= v <= hi:
                    raise ValueError(f"{nama} baris {r} kolom {c}: {v} di luar {lo}..{hi}")
                b.append(v)
            m.append(b)
        return m

    def tulis_entry(cells, m):
        for row, vals in zip(cells, m):
            for e, v in zip(row, vals):
                e.delete(0, "end"); e.insert(0, str(v))

    def warna_abu(v, mx=255):
        t = 0 if mx <= 0 else max(0.0, min(1.0, v / mx))
        g = int(255 - 190 * t)
        return f"#{g:02x}{g:02x}{g:02x}", ("white" if t > 0.6 else "black")

    def tampil(cells, m, mx=255, shade=True):
        for row, vals in zip(cells, m):
            for lb, v in zip(row, vals):
                if shade:
                    bg, fg = warna_abu(v, mx)
                else:
                    bg, fg = ("#dfe9f7" if v > 0 else ("#f7e3df" if v < 0 else ABU)), "black"
                lb.config(text=str(v), bg=bg, fg=fg)

    def kosongkan(cells):
        for row in cells:
            for lb in row:
                lb.config(text="", bg=ABU, fg="black")

    state = {"img": None, "ker": None, "fm": None, "res": None}

    def ambil_input():
        ker = baca_entry(ent_k, -128, 127, "Kernel")
        img = baca_entry(ent_i, 0, 255, "Gambar")
        return img, ker

    def hitung(*_):
        try:
            img, ker = ambil_input()
        except ValueError as e:
            messagebox.showerror("Input salah", str(e)); return None
        acc, fm, res = ref.hitung(img, ker)
        state.update(img=img, ker=ker, fm=fm, res=res)
        tampil(lb_acc, acc, shade=False)
        tampil(lb_fm, fm)
        tampil(lb_res, res)
        kosongkan(lb_ffm); kosongkan(lb_fres)
        verdict.config(text="belum diuji", bg=ABU)
        status.config(text="HEX harus: " + " ".join(f"{i}{v:03d}" for i, v in enumerate(ref.ratakan(res))))
        return img, ker

    def tandai(cells_out, got, exp):
        for row, g, e in zip(cells_out, got, exp):
            for lb, gv, ev in zip(row, g, e):
                lb.config(text=str(gv), bg=HIJAU if gv == ev else MERAH, fg="black")

    def tampil_hasil_fpga(fm, res, sumber):
        if fm is None:
            fm = state["fm"]; kosongkan(lb_ffm); n = 9
        else:
            tandai(lb_ffm, fm, state["fm"]); n = 45
        bf, br = bandingkan(state["fm"], state["res"], fm, res)
        tandai(lb_fres, res, state["res"])
        if bf == 0 and br == 0:
            verdict.config(text=f"COCOK {n}/{n} ({sumber})", bg=HIJAU)
        else:
            verdict.config(text=f"BEDA: {bf} fm, {br} hasil ({sumber})", bg=MERAH)
        log(f"[{sumber}] hasil = {ref.ratakan(res)}  acuan = {ref.ratakan(state['res'])}  "
            + ("COCOK" if bf == br == 0 else f"BEDA fm {bf}, hasil {br}"))

    def port_dipilih():
        p = port_var.get().split(" - ")[0].strip()
        if not p:
            messagebox.showwarning("Port", "Pilih port serial dulu (Refresh). Kabel USB-RS232 harus tercolok.")
        return p

    def buka_board():
        p = port_dipilih()
        if not p:
            return None
        try:
            return Board(p, int(baud_var.get()))
        except ImportError:
            messagebox.showerror("pyserial", "Pasang dulu: pip install pyserial"); return None
        except Exception as e:
            messagebox.showerror("Port", f"Gagal membuka {p}: {e}"); return None

    def kirim():
        if hitung() is None:
            return
        b = buka_board()
        if not b:
            return
        try:
            if auto_rst.get() and not messagebox.askokcancel(
                    "RESET dulu", "Tekan KEY0 (RESET) di board DE1 sampai LEDG1 (DONE) mati,\nlalu klik OK untuk kirim."):
                return
            log(f"Kirim 73 byte ke {b.s.port} @ {b.s.baudrate} 8N1 ...")
            t0 = time.time()
            res = b.uji(state["img"], state["ker"])
            log(f"9 byte hasil diterima dalam {1000 * (time.time() - t0):.0f} ms.")
            tampil_hasil_fpga(None, res, "FPGA")
        except TimeoutError as e:
            verdict.config(text="Tidak ada balasan", bg="#fde7b0")
            log(f"{e}.\n  - Kalau LEDG1 sudah nyala dari tes sebelumnya: tekan KEY0 lalu kirim lagi.\n"
                "  - Kalau board memakai bitstream lama (tanpa result_tx): baca HEX di board (KEY1 = NEXT)\n"
                "    lalu ketik 9 angkanya di kotak 'ketik 9 angka yang terlihat di HEX'.")
        finally:
            b.close()

    def bandingkan_manual():
        if state["res"] is None and hitung() is None:
            return
        try:
            v = [int(e.get()) for e in ent_man]
        except ValueError:
            messagebox.showerror("Input", "Isi 9 angka dari HEX (indeks 0 sampai 8)."); return
        res = ref.jadi_matriks(v, 3)
        br = sum(1 for a, b in zip(v, ref.ratakan(state["res"])) if a != b)
        kosongkan(lb_ffm)
        tandai(lb_fres, res, state["res"])
        verdict.config(text="COCOK 9/9 (HEX)" if br == 0 else f"BEDA {br}/9 (HEX)", bg=HIJAU if br == 0 else MERAH)
        log(f"[HEX manual] {v}  acuan {ref.ratakan(state['res'])}  " + ("COCOK" if br == 0 else f"BEDA {br}"))

    def uji_semua():
        from tkinter import simpledialog
        t = simpledialog.askstring("Uji beberapa kasus", f"Nomor test vector (1..{len(kasus)}), pisah spasi.\n"
                                   "Contoh: 1 2 3 13 23 83   atau  1-10", parent=root)
        if not t:
            return
        pilih = set()
        for bag in t.replace(",", " ").split():
            if "-" in bag:
                a_, b_ = bag.split("-"); pilih.update(range(int(a_), int(b_) + 1))
            elif bag.isdigit():
                pilih.add(int(bag))
        daftar = [k for k in kasus if k["id"] in pilih]
        b = buka_board()
        if not b or not daftar:
            return
        rows, ok = [], 0
        try:
            for k in daftar:
                if not messagebox.askokcancel("Kasus berikutnya", f"Kasus #{k['id']} {k['nama']}\n"
                                              "Tekan KEY0 (RESET) di board, lalu OK. Cancel = berhenti."):
                    break
                tulis_entry(ent_k, k["ker"]); tulis_entry(ent_i, k["img"]); hitung()
                try:
                    res = b.uji(k["img"], k["ker"])
                    br = bandingkan(k["fm"], k["res"], k["fm"], res)[1]
                    stt = "COCOK" if br == 0 else f"BEDA({br} dari 9)"
                    tampil_hasil_fpga(None, res, "FPGA")
                except TimeoutError as e:
                    res, stt = None, f"ERROR: {e}"
                ok += stt == "COCOK"
                rows.append([k["id"], k["nama"], " ".join(map(str, ref.ratakan(k["res"]))),
                             " ".join(map(str, ref.ratakan(res))) if res else "", stt])
                log(f"#{k['id']:3d} {k['nama']:22s} {stt}")
                root.update()
        finally:
            b.close()
        if rows:
            nama = simpan_laporan(rows)
            log(f"SELESAI: {ok}/{len(rows)} kasus hasil FPGA = acuan. Laporan: {nama}")
            verdict.config(text=f"{ok}/{len(rows)} KASUS COCOK", bg=HIJAU if ok == len(rows) else MERAH)

    def muat_kasus(*_):
        k = kasus[tv_cb.current()]
        tulis_entry(ent_k, k["ker"]); tulis_entry(ent_i, k["img"])
        sumber_lbl.config(text=f"{k['kategori']} | sumber: {k['sumber']}")
        hitung()

    def muat_kernel(*_):
        tulis_entry(ent_k, KERNEL_PRESET[kp_var.get()]); hitung()

    def acak():
        tulis_entry(ent_i, [[random.randint(0, 255) for _ in range(8)] for _ in range(8)])
        tulis_entry(ent_k, [[random.randint(-2, 2) for _ in range(3)] for _ in range(3)])
        sumber_lbl.config(text="acak (random)"); hitung()

    def nol():
        tulis_entry(ent_i, [[0] * 8 for _ in range(8)]); sumber_lbl.config(text=""); hitung()

    def buka_gambar():
        path = filedialog.askopenfilename(filetypes=[("Gambar", "*.png *.jpg *.jpeg *.bmp"), ("Semua", "*.*")])
        if not path:
            return
        try:
            img = baca_gambar(path, skala=6, normal=True)
        except ImportError:
            messagebox.showerror("Pillow", "Pasang dulu: pip install pillow"); return
        tulis_entry(ent_i, img)
        sumber_lbl.config(text=f"{os.path.basename(path)} -> grayscale 8x8, kontras diregang, dibagi 6 (0..42)")
        hitung()

    def simpan_modelsim():
        if hitung() is None:
            return
        tulis_vector(DOSEN_VEC, [(1, state["img"], state["ker"])])
        log(f"Ditulis {DOSEN_VEC}.\nDi ModelSim (folder kerja = root repo):  do verifikasi/modelsim/run_dosen.do\n"
            "Lalu klik 'Bandingkan hasil ModelSim'.")

    def baca_modelsim():
        if not os.path.exists(DOSEN_SIM):
            messagebox.showinfo("ModelSim", f"Belum ada {DOSEN_SIM}. Jalankan do verifikasi/modelsim/run_dosen.do dulu.")
            return
        vec = ref.baca_test_vectors(DOSEN_VEC)[0]
        tulis_entry(ent_k, vec["ker"]); tulis_entry(ent_i, vec["img"]); hitung()
        stt, fm, res, tx = baca_hasil_sim(DOSEN_SIM)[1]
        tampil_hasil_fpga(fm, res, "simulasi RTL")
        log(f"[simulasi RTL] 9 byte yang dikirim result_tx = {ref.ratakan(tx)}")

    ttk.Button(tb1, text="Acak", command=acak).pack(side="left")
    ttk.Button(tb1, text="Gambar nol", command=nol).pack(side="left", padx=2)
    ttk.Button(tb1, text="Buka PNG/JPG...", command=buka_gambar).pack(side="left", padx=2)
    ttk.Button(tb1, text="HITUNG ACUAN", command=hitung).pack(side="left", padx=2)
    ttk.Button(tb3, text="KIRIM KE FPGA", command=kirim).pack(side="left")
    ttk.Button(tb3, text="Bandingkan angka HEX", command=bandingkan_manual).pack(side="left", padx=3)
    tb3b = ttk.Frame(k3)
    tb3b.pack(fill="x", pady=2, before=logbox)
    ttk.Button(tb3b, text="Uji beberapa test vector di FPGA...", command=uji_semua).pack(side="left")
    tb4 = ttk.Frame(k3)
    tb4.pack(fill="x", before=logbox)
    ttk.Label(tb4, text="Tanpa board:").pack(side="left")
    ttk.Button(tb4, text="Simpan untuk ModelSim", command=simpan_modelsim).pack(side="left", padx=3)
    ttk.Button(tb4, text="Bandingkan hasil ModelSim", command=baca_modelsim).pack(side="left", padx=3)

    tv_cb.bind("<<ComboboxSelected>>", muat_kasus)
    kp_cb.bind("<<ComboboxSelected>>", muat_kernel)
    for row in ent_k + ent_i:
        for e in row:
            e.bind("<Return>", hitung)

    isi_port()
    if os.environ.get("UJI_FPGA_PORT"):            # untuk uji otomatis aplikasi ini
        port_var.set(os.environ["UJI_FPGA_PORT"])
    tv_cb.current(0)
    muat_kasus()
    if os.environ.get("UJI_FPGA_AUTOKIRIM"):
        auto_rst.set(False)
        root.after(800, kirim)
    log(f"{len(kasus)} test vector dimuat dari verifikasi/vectors_all.txt. Pilih kasus atau ketik sendiri, "
        "lalu KIRIM KE FPGA.")
    root.mainloop()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--list", action="store_true", help="daftar port serial")
    ap.add_argument("--port", help="COM5 (Windows) atau /dev/ttyUSB0 (Linux)")
    ap.add_argument("--baud", type=int, default=BAUD)
    ap.add_argument("--kasus", type=int, nargs="+", default=[1], help="nomor test vector (lihat test_vectors.html)")
    ap.add_argument("--tanpa-tanya", action="store_true", help="jangan minta tekan KEY0 tiap kasus")
    ap.add_argument("--cek-sim", nargs="?", const=True,
                    help="bandingkan hasil simulasi RTL (default verifikasi/hasil_sim_rtl.txt)")
    a = ap.parse_args()
    if a.list:
        for d, desc in daftar_port():
            print(f"{d:14s} {desc}")
        return
    if a.port or a.cek_sim:
        cli(a)
    else:
        gui()


if __name__ == "__main__":
    main()
