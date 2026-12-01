#!/usr/bin/env python3
"""Verify a public NCM Host release without cloud credentials."""

import argparse
import hashlib
import io
import json
from pathlib import Path
import re
import struct
import urllib.request
import zipfile


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def fetch(url):
    require(url.startswith('https://'), 'A public HTTPS URL is required')
    request = urllib.request.Request(url, headers={'Cache-Control': 'no-cache'})
    with urllib.request.urlopen(request, timeout=60) as response:
        require(response.status == 200, f'Unexpected HTTP status: {response.status}')
        return response.read()


def verify_package(data, manifest):
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        require(archive.testzip() is None, 'ZIP CRC validation failed')
        names = {name for name in archive.namelist() if not name.endswith('/')}
        require(len(names) == len([n for n in archive.namelist() if not n.endswith('/')]), 'Duplicate ZIP entries')
        internal = json.loads(archive.read('manifest.json').decode('utf-8-sig'))
        require(internal['commit'] == manifest['commit'], 'Internal manifest commit mismatch')
        expected = {entry['path'] for entry in internal['files']}
        require(names == expected | {'manifest.json'}, 'ZIP files do not match internal manifest')
        for entry in internal['files']:
            path = entry['path']
            content = archive.read(path)
            require(len(content) == entry['bytes'], f'File size mismatch: {path}')
            require(hashlib.sha256(content).hexdigest() == entry['sha256'], f'File hash mismatch: {path}')
            require(not re.search(r'\.(pfx|pem|key|p12)$|testkey|\.env', path, re.I), f'Unexpected sensitive file: {path}')
            if path.endswith(('.sys', '.exe')):
                pe = struct.unpack_from('<I', content, 0x3c)[0]
                require(content[pe:pe + 4] == b'PE\0\0', f'Invalid PE: {path}')
                require(struct.unpack_from('<H', content, pe + 4)[0] == 0x8664, f'Expected x64 PE: {path}')
                optional = pe + 24
                require(struct.unpack_from('<H', content, optional)[0] == 0x20b, f'Expected PE32+: {path}')
                if path.endswith('.sys'):
                    require(struct.unpack_from('<H', content, optional + 68)[0] == 1, 'Driver must use native subsystem')
                    cert_offset, cert_size = struct.unpack_from('<II', content, optional + 112 + 4 * 8)
                    require(cert_offset > 0 and cert_size > 0 and cert_offset + cert_size <= len(content), 'Missing embedded driver signature')
        prefix = 'ncm-reference/UsbNcmSample/UsbNcmSample.'
        for extension in ('sys', 'inf', 'cat'):
            require(prefix + extension in names, f'Missing Host package file: {extension}')
        for path in ('README.txt', 'ncm-reference/LICENSE-NCM.txt', 'ncm-reference/LICENSE-DMF.txt', 'beeone-detector/beeone-detector.exe'):
            require(path in names, f'Missing release file: {path}')
        require(any(n.startswith('ncm-reference/certificates/') and n.endswith('.cer') for n in names), 'Missing public test certificate')
        inf = archive.read(prefix + 'inf').decode('utf-16')
        require('$ARCH$' not in inf and '$KMDFVERSION$' not in inf, 'Unstamped INF')
        require(re.search(r'KmdfLibraryVersion\s*=\s*1\.31\s*$', inf, re.M), 'Expected KMDF 1.31 INF')
        require(re.search(r'(?im)^DriverVer\s*=\s*\d', inf), 'Missing DriverVer')
        require(re.search(r'(?im)^CatalogFile\s*=\s*UsbNcmSample.cat\s*$', inf), 'Wrong catalog in INF')
        require('NTamd64' in inf, 'Expected x64 INF')
        return len(expected)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--manifest-url', required=True)
    parser.add_argument('--expected-commit', required=True)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    manifest = json.loads(fetch(args.manifest_url))
    require(manifest['commit'] == args.expected_commit, 'Unexpected release commit')
    require(manifest['target_platform_version'] == '10.0.19041.0', 'Unexpected target SDK')
    require(manifest['kmdf_version'] == '1.31' and manifest['netadaptercx_version'] == '2.0', 'Unexpected framework versions')
    for key in ('download_url', 'versioned_download_url'):
        data = fetch(manifest[key])
        require(len(data) == manifest['bytes'], 'Archive size mismatch')
        require(hashlib.sha256(data).hexdigest() == manifest['sha256'], 'Archive SHA-256 mismatch')
        count = verify_package(data, manifest)
        print(f'{key}: HTTP 200; {len(data)} bytes; {count} file hashes verified; {manifest[key]}')
    versioned_manifest = manifest['versioned_download_url'].rsplit('/', 1)[0] + '/manifest.json'
    require(json.loads(fetch(versioned_manifest)) == manifest, 'Public manifests differ')
    if 'installer' in manifest:
        installer = manifest['installer']
        require(installer['payload_architecture'] == 'x64' and installer['minimum_windows_build'] == 19041, 'Unexpected installer target')
        for key in ('download_url', 'versioned_download_url'):
            data = fetch(installer[key])
            require(len(data) == installer['bytes'], 'Installer size mismatch')
            require(hashlib.sha256(data).hexdigest() == installer['sha256'], 'Installer SHA-256 mismatch')
            require(data[:2] == b'MZ', 'Installer is not a Windows executable')
            pe = struct.unpack_from('<I', data, 0x3c)[0]
            require(data[pe:pe + 4] == b'PE\0\0' and struct.unpack_from('<H', data, pe + 4)[0] == 0x14c, 'Expected Inno 6 x86 bootstrap for x64 payload')
            print(f'Installer {key}: HTTP 200; {len(data)} bytes; SHA256 {installer["sha256"]}; {installer[key]}')
    if args.output:
        args.output.write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
    print(f"Verified x64 Host package, stamped INF, embedded signature, both manifests and commit {manifest['commit']}")


if __name__ == '__main__':
    main()
