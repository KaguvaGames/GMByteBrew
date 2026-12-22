"""Writes the .yy files of the scripts and the demo, and GMByteBrew.yyp, by hand (never gm-cli resourcetool):
    python tools/gen_demo_yy.py"""
import os, sys
sys.dont_write_bytecode = True
N = 'GMByteBrew'
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
G = os.path.join(ROOT, 'source', N + '_gml')
sys.path.insert(0, os.path.join(ROOT, 'tools'))
from demo_templates import *

EV = {"Create_0": (0, 0), "Step_0": (0, 3), "Step_1": (1, 3), "Draw_64": (64, 8), "Draw_75": (75, 8)}
O, R = 'obj_bb_demo', 'rm_bb_demo'
d = os.path.join(G, 'objects', O)
write(os.path.join(d, O + '.yy'), object_yy(O, [EV[f[:-4]] for f in sorted(os.listdir(d)) if f.endswith('.gml')], None))
API = [N + s for s in ("_functions", "_pretend", "_web")]  # N itself is the name of the extension
DEMO = ["scr_bb_demo", "scr_bb_tests"]
for s in API + [N + "_API"]:
    write(os.path.join(G, 'scripts', s, s + '.yy'), script_yy(s).replace('{"name":"Scripts","path":"folders/Demo/Scripts.yy",}', '{"name":"%s","path":"folders/%s.yy",}' % (N, N)))
for s in DEMO: write(os.path.join(G, 'scripts', s, s + '.yy'), script_yy(s))
write(os.path.join(G, 'rooms', R, R + '.yy'), room_yy(R, [O]))
res = [("ExtensionCore", "extensions/ExtensionCore/ExtensionCore.yy"), (N, f"extensions/{N}/{N}.yy")]
res += [(s, f"scripts/{s}/{s}.yy") for s in ["ExtensionCore_api", "ExtensionCore_exports", N + "_API"] + API + DEMO]
res += [(o, f"objects/{o}/{o}.yy") for o in (O,)] + [(R, f"rooms/{R}/{R}.yy")]
write(os.path.join(G, N + '.yyp'), project_yy(N, res, [R]))
print('ok', len(res), 'resources')
