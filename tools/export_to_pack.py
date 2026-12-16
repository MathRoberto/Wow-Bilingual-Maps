#!/usr/bin/env python3
"""Turn a `/wbm export` result into a language pack. Pure Python 3, no dependencies.

  1. In game: /wbm export      then  /reload   (switch the game language and repeat: every language is kept)
  2. Take WTF/Account/<ACCOUNT>/SavedVariables/WoWBilingualMaps.lua
  3. python3 tools/export_to_pack.py WoWBilingualMaps.lua
  -> writes Locales/pack_<locale>.lua (add it to the .toc before Core.lua)

The pack holds the names *as that client shows them* by uiMapID / AreaTable ID, so players of other languages
can pick it as their second language. WoW saves tables in two styles ([id] = "x" and plain positional lists with
nil gaps, where the position is the ID); this reader handles both.
"""
import pathlib, re, sys

class LuaTable:
    """Minimal reader for the subset of Lua that SavedVariables files use."""
    def __init__(self, text):
        self.s, self.i = text, 0

    def ws(self):
        while self.i < len(self.s):
            c = self.s[self.i]
            if c in " \t\r\n,;":
                self.i += 1
            elif self.s.startswith("--", self.i):
                self.i = self.s.find("\n", self.i) if "\n" in self.s[self.i:] else len(self.s)
            else:
                break

    def string(self):
        q = self.s[self.i]; self.i += 1; out = []
        while self.s[self.i] != q:
            c = self.s[self.i]
            if c == "\\":
                self.i += 1; n = self.s[self.i]
                if n.isdigit():
                    j = self.i
                    while j < self.i + 3 and self.s[j].isdigit(): j += 1
                    out.append(bytes([int(self.s[self.i:j])])); self.i = j; continue
                out.append({"n": "\n", "t": "\t", "r": "\r"}.get(n, n).encode("utf-8")); self.i += 1; continue
            out.append(c.encode("utf-8")); self.i += 1
        self.i += 1
        return b"".join(out).decode("utf-8", "replace")

    def value(self):
        self.ws(); c = self.s[self.i]
        if c == "{": return self.table()
        if c in "\"'": return self.string()
        m = re.compile(r"-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?|true|false|nil").match(self.s, self.i)
        if not m: raise ValueError(f"unexpected text at {self.i}: {self.s[self.i:self.i+30]!r}")
        self.i = m.end(); t = m.group()
        if t in ("true", "false", "nil"): return {"true": True, "false": False, "nil": None}[t]
        return float(t) if re.search(r"[.eE]", t) else int(t)

    def table(self):
        self.i += 1; out, pos = {}, 1
        while True:
            self.ws()
            if self.s[self.i] == "}": self.i += 1; return out
            if self.s[self.i] == "[":
                self.i += 1; k = self.value(); self.ws(); self.i += 1      # ]
                self.ws(); self.i += 1; out[k] = self.value()              # =
            else:
                m = re.compile(r"([A-Za-z_]\w*)\s*=(?!=)").match(self.s, self.i)
                if m: self.i = m.end(); out[m.group(1)] = self.value()
                else:
                    v = self.value()
                    if v is not None: out[pos] = v
                    pos += 1

def load_savedvariables(path):
    text = pathlib.Path(path).read_text(encoding="utf-8", errors="replace")
    m = re.search(r"WoWBilingualMapsDB\s*=\s*", text)
    if not m: sys.exit("WoWBilingualMapsDB not found in that file.")
    p = LuaTable(text); p.i = m.end()
    return p.value()

def clean(name):
    """Drop placeholder/test names the game data contains."""
    return isinstance(name, str) and name and not (name.startswith("***") or "UNUSED" in name or "<" in name
                                                  or name.upper().startswith("DEPRECATED"))

def q(s): return s.replace("\\", "\\\\").replace('"', '\\"')

def write_pack(exp):
    loc = exp["locale"]
    maps = {k: v for k, v in exp.get("maps", {}).items() if clean(v)}
    areas = {k: v for k, v in exp.get("areas", {}).items() if clean(v)}
    areas.update({k: v for k, v in exp.get("newAreas", {}).items() if clean(v)})
    lines = [f"-- Language pack {loc}: names as shown by a {loc} game client (generated with /wbm export, build {exp.get('build')}).",
             "local _, WBM = ...", "WBM.Data = WBM.Data or {}", "WBM.Subzones = WBM.Subzones or {}", f"WBM.Data.{loc} = {{"]
    lines += [f'\t[{k}] = "{q(v)}",' for k, v in sorted(maps.items())]
    lines += ["}", f"WBM.Subzones.{loc} = {{"]
    lines += [f'\t[{k}] = "{q(v)}",' for k, v in sorted(areas.items())] + ["}"]
    out = pathlib.Path("Locales") / f"pack_{loc}.lua"
    out.parent.mkdir(exist_ok=True)
    out.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"{out}: {len(maps)} maps, {len(areas)} areas ({loc})")

def main(path):
    db = load_savedvariables(path)
    exports = dict(db.get("exports") or {})                     # 0.9.2+: one export per game language
    legacy = db.get("export")                                   # older versions: a single export
    if legacy and legacy.get("locale") not in exports:
        exports[legacy["locale"]] = legacy
    if not exports: sys.exit("No export found. Run /wbm export in game, then /reload.")
    for loc in sorted(exports):
        write_pack(exports[loc])

if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "WoWBilingualMaps.lua")
