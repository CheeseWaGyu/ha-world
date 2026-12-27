#!/usr/bin/env python3
"""Assembles world.s (needs cc65) and puts the result into ../client/ha-world.lua."""
import os, re, subprocess, tempfile
from pathlib import Path

src = Path(__file__).resolve().parent
lua = src.parent / "client" / "ha-world.lua"
with tempfile.TemporaryDirectory() as tmp:
    os.chdir(tmp)
    subprocess.check_call(["ca65", str(src / "world.s"), "-o", "world.o"])
    subprocess.check_call(["ld65", "-C", str(src / "world.cfg"), "world.o"])
    image = bytearray(2048)
    for name, addr in (("zpc", 0x30), ("one", 0x100), ("low", 0x300), ("pre", 0x500), ("main", 0x53D)):
        data = Path(name + ".bin").read_bytes()
        image[addr:addr + len(data)] = data
    os.chdir(src)
h = image.hex()
block = "local IMAGE = [[\n%s\n]]" % "\n".join(h[i:i + 128] for i in range(0, len(h), 128))
text, n = re.subn(r"local IMAGE = \[\[.*?\]\]", lambda m: block, lua.read_text(), flags=re.S)
assert n == 1
lua.write_text(text, newline="\n")
print("updated", lua)
