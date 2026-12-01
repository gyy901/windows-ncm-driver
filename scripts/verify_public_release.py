"""Verify a public NCM Host release without cloud credentials."""
import argparse
import urllib.request, hashlib, json, io, zipfile, pathlib, struct, re
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--manifest-url', required=True)
parser.add_argument('--expected-commit', required=True)
parser.add_argument('--output', type=pathlib.Path)
args = parser.parse_args()
if not args.manifest_url.startswith('https://'):
    raise ValueError('A public HTTPS manifest URL is required')
def fetch(url):
 with urllib.request.urlopen(urllib.request.Request(url,headers={'Cache-Control':'no-cache'}),timeout=60) as response:
  assert response.status==200
  return response.read()
manifest=json.loads(fetch(args.manifest_url))
assert manifest['commit'] == args.expected_commit, 'Unexpected release commit'
assert manifest['target_platform_version']=='10.0.19041.0'
assert manifest['kmdf_version']=='1.31' and manifest['netadaptercx_version']=='2.0'
for key in ['download_url','versioned_download_url']:
 b=fetch(manifest[key]);assert len(b)==manifest['bytes'];assert hashlib.sha256(b).hexdigest()==manifest['sha256']
 print(key,manifest[key],'HTTP 200',len(b),'bytes',manifest['sha256'])
z=zipfile.ZipFile(io.BytesIO(b));assert z.testzip() is None
names={n for n in z.namelist() if not n.endswith('/')}
internal=json.loads(z.read('manifest.json').decode('utf-8-sig'))
assert internal['commit']==manifest['commit']
expected={f['path'] for f in internal['files']}
assert names==expected|{'manifest.json'},(names,expected)
for f in internal['files']:
 b=z.read(f['path']);assert len(b)==f['bytes'];assert hashlib.sha256(b).hexdigest()==f['sha256']
 assert not re.search(r'\.(pfx|pem|key|p12)$|testkey|\.env',f['path'],re.I)
 if f['path'].endswith(('.sys','.exe')):
  pe=struct.unpack_from('<I',b,0x3c)[0];assert b[pe:pe+4]==b'PE\0\0';machine=struct.unpack_from('<H',b,pe+4)[0];assert machine==0x8664
  optional=pe+24;assert struct.unpack_from('<H',b,optional)[0]==0x20b
  subsystem=struct.unpack_from('<H',b,optional+68)[0]
  if f['path'].endswith('.sys'):
   assert subsystem==1
   cert_offset,cert_size=struct.unpack_from('<II',b,optional+112+4*8)
   assert cert_offset>0 and cert_size>0
   print('Driver PE: x64 native, signed certificate table',cert_size,'bytes')
for ext in ['sys','inf','cat']:
 assert 'ncm-reference/UsbNcmSample/UsbNcmSample.'+ext in names
inf=z.read('ncm-reference/UsbNcmSample/UsbNcmSample.inf').decode('utf-16')
assert '$ARCH$' not in inf and '$KMDFVERSION$' not in inf
assert re.search(r'KmdfLibraryVersion\s*=\s*1\.31',inf)
assert re.search(r'(?im)^DriverVer\s*=\s*\d',inf)
assert re.search(r'(?im)^CatalogFile\s*=\s*UsbNcmSample.cat',inf)
assert 'NTamd64' in inf
versioned_manifest=manifest['versioned_download_url'].rsplit('/',1)[0]+'/manifest.json'
assert json.loads(fetch(versioned_manifest))==manifest
if args.output:
 args.output.write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
print('All',len(expected),'file hashes, sizes, complete Host package, INF, x64 PE and both public manifests verified')
print('Verified commit:', manifest['commit'])
