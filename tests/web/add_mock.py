"""Copies the demo project and adds the stand-in SDK (tests/web/ByteBrewSDK_mock.js) to its Included Files, for the HTML5
self-test:  python tests/web/add_mock.py <new folder>"""
import os, re, shutil, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
OUT = sys.argv[1]
if os.path.exists(OUT): shutil.rmtree(OUT)
shutil.copytree(os.path.join(ROOT, 'source', 'GMByteBrew_gml'), OUT, ignore=shutil.ignore_patterns('out', 'third_party', '*.zip'))
os.makedirs(os.path.join(OUT, 'datafiles'), exist_ok=True)
shutil.copy(os.path.join(ROOT, 'tests', 'web', 'ByteBrewSDK_mock.js'), os.path.join(OUT, 'datafiles', 'ByteBrewSDK_mock.js'))
p = os.path.join(OUT, 'GMByteBrew.yyp')
s = open(p, encoding='utf-8').read()
entry = '{"$GMIncludedFile":"","%Name":"ByteBrewSDK_mock.js","CopyToMask":-1,"filePath":"datafiles","name":"ByteBrewSDK_mock.js","resourceType":"GMIncludedFile","resourceVersion":"2.0",},'
s, n = re.subn(r'"IncludedFiles":\[\s*', '"IncludedFiles":[\n    ' + entry + '\n    ', s, count=1)
if n != 1: sys.exit('no IncludedFiles in ' + p)
open(p, 'w', encoding='utf-8', newline='\n').write(s)
print('ok', OUT)
