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

from prepare_ncm_inf import load_device_policy, validate_inf
from driver_targets import load_target, validate_target_metadata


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
    profile = load_target(manifest.get('target', '2004'))
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        require(archive.testzip() is None, 'ZIP CRC validation failed')
        names = {name for name in archive.namelist() if not name.endswith('/')}
        require(len(names) == len([n for n in archive.namelist() if not n.endswith('/')]), 'Duplicate ZIP entries')
        internal = json.loads(archive.read('manifest.json').decode('utf-8-sig'))
        require(internal['commit'] == manifest['commit'], 'Internal manifest commit mismatch')
        if 'target' in manifest:
            for key in ('target', 'target_os', 'minimum_windows_build', 'inf_models', 'target_platform_version',
                        'kmdf_version', 'netadaptercx_version', 'ncm_source_commit', 'dmf_source_commit', 'platform'):
                require(internal.get(key) == manifest[key], f'Internal manifest target mismatch: {key}')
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
        if 'target' in manifest:
            require(re.search(r'^\[Standard\.' + re.escape(profile['inf_models']) + r'\]\s*$', inf, re.M), 'Wrong INF target OS decoration')
            require(re.search(r'^%Sample%\s*=\s*Standard,' + re.escape(profile['inf_models']) + r'\s*$', inf, re.M), 'Wrong INF Manufacturer target')
            if manifest['target'] == '22h2':
                require(not re.search(r'^\[Standard\.NTamd64\]\s*$', inf, re.M), 'Unrestricted 22H2 Models section')
        if 'beeone_match_policy' in manifest:
            policy = load_device_policy()
            require(manifest['beeone_match_policy'] == policy['revision'], 'Unexpected BeeOne match policy')
            require(manifest['beeone_hardware_ids'] == policy['hardware_ids'], 'Unexpected BeeOne hardware IDs')
            require(internal.get('beeone_match_policy') == manifest['beeone_match_policy'] and
                    internal.get('beeone_hardware_ids') == manifest['beeone_hardware_ids'], 'Internal BeeOne match policy differs')
            validate_inf(inf, manifest.get('target', '2004'))
        return len(expected)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--expected-target', choices=('2004', '22h2'), default='2004')
    parser.add_argument('--manifest-url', required=True)
    parser.add_argument('--expected-commit', required=True)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    manifest = json.loads(fetch(args.manifest_url))
    require(manifest['commit'] == args.expected_commit, 'Unexpected release commit')
    profile = load_target(args.expected_target)
    if 'target' in manifest or args.expected_target != '2004':
        validate_target_metadata(manifest, args.expected_target)
    require(manifest['target_platform_version'] == profile['target_platform_version'], 'Unexpected target SDK')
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
        require(installer['payload_architecture'] == 'x64' and installer['minimum_windows_build'] == profile['minimum_windows_build'], 'Unexpected installer target')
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
    print(f"Verified {profile['target_os']} x64 Host package, stamped INF, embedded signature, both manifests and commit {manifest['commit']}")


if __name__ == '__main__':
    main()
