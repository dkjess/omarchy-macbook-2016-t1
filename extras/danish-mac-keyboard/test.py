#!/usr/bin/env python3
"""Check the generated layout against danish-mac.json: every key, every level, through libxkbcommon."""
import ctypes, json, os, sys
xkb = ctypes.CDLL("libxkbcommon.so.0")
class RMLVO(ctypes.Structure):
    _fields_ = [(n, ctypes.c_char_p) for n in ("rules", "model", "layout", "variant", "options")]
xkb.xkb_context_new.restype = ctypes.c_void_p
xkb.xkb_keymap_new_from_names.restype = ctypes.c_void_p
xkb.xkb_keymap_new_from_names.argtypes = [ctypes.c_void_p, ctypes.POINTER(RMLVO), ctypes.c_int]
xkb.xkb_keymap_key_by_name.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
xkb.xkb_keymap_key_by_name.restype = ctypes.c_uint32
xkb.xkb_keymap_key_get_syms_by_level.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_uint32, ctypes.c_uint32, ctypes.POINTER(ctypes.POINTER(ctypes.c_uint32))]
xkb.xkb_keysym_to_utf32.restype = ctypes.c_uint32
xkb.xkb_keysym_to_utf32.argtypes = [ctypes.c_uint32]
xkb.xkb_keysym_get_name.argtypes = [ctypes.c_uint32, ctypes.c_char_p, ctypes.c_size_t]
ctx = xkb.xkb_context_new(0)
km = xkb.xkb_keymap_new_from_names(ctx, ctypes.byref(RMLVO(b"evdev", b"pc105", b"dkmac", b"", b"")), 0)
assert km, "the layout did not compile"
DEAD = {"´": "dead_acute", "`": "dead_grave", "¨": "dead_diaeresis", "^": "dead_circumflex", "~": "dead_tilde"}
SWAP = {"TLDE": "LSGT", "LSGT": "TLDE"}
fails = checked = 0
for k in json.load(open(sys.argv[1])):
    code = xkb.xkb_keymap_key_by_name(km, SWAP.get(k["key"], k["key"]).encode())
    for lvl, want in enumerate(k["levels"]):
        p = ctypes.POINTER(ctypes.c_uint32)()
        n = xkb.xkb_keymap_key_get_syms_by_level(km, code, 0, lvl, ctypes.byref(p))
        got = p[0] if n else 0
        buf = ctypes.create_string_buffer(64); xkb.xkb_keysym_get_name(got, buf, 64)
        if want["dead"]:
            ok = buf.value.decode() == DEAD[want["char"]]
        elif want["char"] == "":
            ok = buf.value.decode() == "VoidSymbol"
        else:
            ok = xkb.xkb_keysym_to_utf32(got) == ord(want["char"])
        checked += 1
        if not ok:
            fails += 1
            print(f"MISMATCH {k['key']} level {lvl+1}: want {want['char']!r} got {buf.value.decode()}")
print(f"{checked} key/level pairs checked, {fails} mismatches")
sys.exit(1 if fails else 0)
