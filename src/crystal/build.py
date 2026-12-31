#!/usr/bin/env python3
"""Assembles world.asm with RGBDS and writes the bytes into the Lua script."""
import re, subprocess, tempfile
from pathlib import Path

here = Path(__file__).resolve().parent
lua = here.parents[1] / "client" / "crystal" / "ha-world-crystal.lua"
with tempfile.TemporaryDirectory() as tmp:
    obj, out, sym = (str(Path(tmp) / n) for n in ("w.o", "w.gb", "w.sym"))
    subprocess.run(["rgbasm", "-o", obj, str(here / "world.asm")], check=True)
    subprocess.run(["rgblink", "-x", "-o", out, "-n", sym, obj], check=True)
    code = Path(out).read_bytes()
    addr = {}
    for line in Path(sym).read_text().splitlines():
        m = re.match(r"[0-9a-f]+:([0-9a-f]{4}) (\w+)$", line, re.I)
        if m:
            addr[m[2]] = int(m[1], 16)

rows = "\n".join(code[i:i + 32].hex() for i in range(0, len(code), 32))
block = "-- BEGIN GENERATED (src/crystal/build.py)\nlocal CODE = [[\n%s\n]]\n" % rows
block += "".join("local %s = 0x%04X\n" % (n, addr[n]) for n in ("HiBegin", "LoBegin", "DataEnd"))
block += "-- END GENERATED"
text, n = re.subn(r"-- BEGIN GENERATED.*?-- END GENERATED", lambda _: block, lua.read_text(encoding="utf-8"), flags=re.S)
assert n == 1
lua.write_text(text, encoding="utf-8")
print(len(code), "bytes")
