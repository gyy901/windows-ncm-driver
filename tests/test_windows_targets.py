"""Exercise target isolation in publication and detect mislabeled driver packages."""
import copy
import hashlib
import importlib.util
import io
import json
from pathlib import Path
import struct
import sys
import tempfile
import types
import unittest
from unittest.mock import patch
import zipfile

SCRIPTS = Path(__file__).resolve().parents[1] / 'scripts'
sys.path.insert(0, str(SCRIPTS))
from driver_targets import load_target, validate_target_metadata
import publish_oss as publish
import verify_public_release as verify


def package_bytes(target, models=None):
    profile = load_target(target)
    models = models or profile['inf_models']
    # Minimal PE structures let this test exercise the whole package validator;
    # Windows CI independently verifies real compiler output with SignTool.
    binary = bytearray(512)
    struct.pack_into('<I', binary, 0x3c, 64)
    binary[64:68] = b'PE\0\0'
    struct.pack_into('<H', binary, 68, 0x8664)
    struct.pack_into('<H', binary, 88, 0x20b)
    struct.pack_into('<H', binary, 156, 1)
    struct.pack_into('<II', binary, 232, 400, 16)
    inf = (f'[Manufacturer]\n%Sample%=Standard,{models}\n[Standard.{models}]\n'
           '%Device%=Install,USB\\MS_COMP_WINNCM\n[Install.NT.Wdf]\n'
           'KmdfLibraryVersion=1.31\n[Version]\nDriverVer=12/03/2026,1.0.0.0\n'
           'CatalogFile=UsbNcmSample.cat\n')
    prefix = 'ncm-reference/UsbNcmSample/UsbNcmSample.'
    files = {prefix + 'sys': bytes(binary), prefix + 'inf': inf.encode('utf-16'),
             prefix + 'cat': b'catalog', 'README.txt': b'test package',
             'ncm-reference/LICENSE-NCM.txt': b'MIT', 'ncm-reference/LICENSE-DMF.txt': b'MIT',
             'beeone-detector/beeone-detector.exe': bytes(binary),
             'ncm-reference/certificates/test.cer': b'certificate'}
    internal = dict(profile, platform='x64', commit='a' * 40,
                    files=[dict(path=k, bytes=len(v), sha256=hashlib.sha256(v).hexdigest()) for k, v in files.items()])
    output = io.BytesIO()
    with zipfile.ZipFile(output, 'w') as z:
        for key, data in files.items():
            z.writestr(key, data)
        z.writestr('manifest.json', json.dumps(internal))
    return output.getvalue()


class TargetPackageTests(unittest.TestCase):
    def test_both_targets_validate_but_unrestricted_22h2_inf_is_rejected(self):
        for target in ('2004', '22h2'):
            with self.subTest(target=target):
                manifest = dict(load_target(target), platform='x64', commit='a' * 40)
                self.assertEqual(verify.verify_package(package_bytes(target), manifest), 8)
        with self.assertRaisesRegex(RuntimeError, 'INF target OS decoration'):
            verify.verify_package(package_bytes('22h2', 'NTamd64'), dict(load_target('22h2'), platform='x64', commit='a' * 40))

    def test_same_commit_cannot_hide_a_cross_target_package(self):
        with self.assertRaisesRegex(RuntimeError, 'Internal manifest target mismatch'):
            verify.verify_package(package_bytes('2004'), dict(load_target('22h2'), platform='x64', commit='a' * 40))

    def test_22h2_metadata_cannot_claim_a_2004_installer(self):
        profile = load_target('22h2')
        metadata = dict(profile, platform='x64', archive=profile['artifact_stem'] + '-x64-Release.zip',
                        installer=dict(target='2004', minimum_windows_build=19041, filename='old-Setup.exe'))
        with self.assertRaisesRegex(RuntimeError, 'target mismatch: installer'):
            validate_target_metadata(metadata, '22h2')


class PublicationIsolationTests(unittest.TestCase):
    def test_matrix_publications_do_not_overwrite_other_targets_manifests(self):
        objects = {}
        fake_oss = types.SimpleNamespace(Auth=lambda *args: None, Bucket=lambda *args: object())

        def upload(bucket, key, path, content_type):
            objects[key] = Path(path).read_bytes()

        def download(url, expected):
            data = objects[url.split('.aliyuncs.com/', 1)[1]]
            self.assertEqual(hashlib.sha256(data).hexdigest(), expected)
            return len(data)

        def urlopen(url, **kwargs):
            return io.BytesIO(objects[url.split('.aliyuncs.com/', 1)[1]])

        env = dict(ALIBABA_CLOUD_OSS_BUCKET='test', ALIBABA_CLOUD_OSS_REGION='cn-shanghai',
                   ALIBABA_CLOUD_ACCESS_KEY_ID='test-only', ALIBABA_CLOUD_ACCESS_KEY_SECRET='test-only',
                   GITHUB_RUN_ID='123', GITHUB_RUN_ATTEMPT='1')
        with tempfile.TemporaryDirectory() as directory, patch.dict('os.environ', env, clear=True), \
                patch.dict(sys.modules, {'oss2': fake_oss}), patch.object(publish, 'upload_public', upload), \
                patch.object(publish, 'verify_download', download), patch.object(publish.urllib.request, 'urlopen', urlopen), \
                patch('builtins.print'):
            for target in ('2004', '22h2'):
                profile = load_target(target)
                archive = Path(directory) / (profile['artifact_stem'] + '-x64-Release.zip')
                archive.write_bytes(package_bytes(target))
                installer = Path(directory) / (profile['artifact_stem'] + '-x64-Setup.exe')
                installer.write_bytes(('MZ installer for ' + target).encode())
                metadata = dict(profile, platform='x64', archive=archive.name, bytes=archive.stat().st_size,
                                sha256=publish.sha256(archive), commit='a' * 40,
                                installer=dict(target=target, minimum_windows_build=profile['minimum_windows_build'],
                                               filename=installer.name, bytes=installer.stat().st_size, sha256=publish.sha256(installer)))
                manifest = Path(directory) / 'manifest.json'
                manifest.write_text(json.dumps(metadata))
                argv = ['publish_oss.py', '--target', target, '--archive', str(archive), '--installer', str(installer),
                        '--manifest', str(manifest), '--commit', 'a' * 40]
                with patch.object(sys, 'argv', argv):
                    self.assertEqual(publish.main(), 0)
                if target == '2004':
                    previous = copy.deepcopy(objects)
            for key, data in previous.items():
                self.assertEqual(objects[key], data, key)
            old = json.loads(objects['windows-ncm-driver/releases/latest/manifest.json'])
            new = json.loads(objects['windows-ncm-driver/releases/windows10-22h2/latest/manifest.json'])
            self.assertEqual(old['target'], '2004')
            self.assertEqual(new['target'], '22h2')
            self.assertNotEqual(old['installer']['versioned_download_url'], new['installer']['versioned_download_url'])


if __name__ == '__main__':
    unittest.main()
