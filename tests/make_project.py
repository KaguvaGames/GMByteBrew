"""Copies the demo with other options of the extension, to build and test them:
    python tests/make_project.py <new folder> [Option=Value ...]      all=1 turns every switch on
    python tests/make_project.py <new folder> AndroidPush=True
Then build that folder with the scripts in tools/."""
import json, os, shutil, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT, ARGS = sys.argv[1], dict(a.split('=', 1) for a in sys.argv[2:])
if os.path.exists(OUT): sys.exit(OUT + ' exists: give a new folder')
shutil.copytree(os.path.join(ROOT, 'source', 'GMByteBrew_gml'), OUT, ignore=shutil.ignore_patterns('out', 'third_party'))
p = os.path.join(OUT, 'extensions', 'GMByteBrew', 'GMByteBrew.yy')
d = json.load(open(p, encoding='utf-8'))
everything = ARGS.pop('all', '')
for o in d['options']:
    if everything and o['optType'] == 0: o['defaultValue'] = 'True'
    if o['name'] in ARGS: o['defaultValue'] = ARGS.pop(o['name'])
if ARGS: sys.exit('no such option: ' + ', '.join(ARGS))
json.dump(d, open(p, 'w', encoding='utf-8', newline='\n'), indent=2)
print({o['name']: o['defaultValue'] for o in d['options'] if o['optType'] != 5})
