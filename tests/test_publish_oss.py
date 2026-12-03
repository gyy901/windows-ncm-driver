"""Release integrity checks, without cloud credentials or uploads."""
import hashlib
import http.server
import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import threading
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts'))

spec = importlib.util.spec_from_file_location('publish_oss', Path(__file__).resolve().parents[1] / 'scripts/publish_oss.py')
publish = importlib.util.module_from_spec(spec)
spec.loader.exec_module(publish)


class ReleaseIntegrityTests(unittest.TestCase):
    def test_anonymous_download_rejects_changed_content(self):
        payload = b'actual downloaded driver package'

        class Handler(http.server.BaseHTTPRequestHandler):
            def do_GET(self):
                self.send_response(200)
                self.end_headers()
                self.wfile.write(payload)

            def log_message(self, *args):
                pass

        with http.server.ThreadingHTTPServer(('127.0.0.1', 0), Handler) as server:
            thread = threading.Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                url = f'http://127.0.0.1:{server.server_port}/release.zip'
                self.assertEqual(publish.verify_download(url, hashlib.sha256(payload).hexdigest()), len(payload))
                with self.assertRaisesRegex(RuntimeError, 'SHA-256 mismatch'):
                    publish.verify_download(url, '0' * 64)
            finally:
                server.shutdown()
                thread.join()

    def test_inconsistent_manifest_rejected_before_cloud_access(self):
        with tempfile.TemporaryDirectory() as directory:
            archive = Path(directory) / 'driver.zip'
            archive.write_bytes(b'package')
            manifest = Path(directory) / 'manifest.json'
            valid = dict(archive=archive.name, commit='a' * 40, bytes=archive.stat().st_size, sha256=publish.sha256(archive))
            for key in valid:
                with self.subTest(key=key):
                    metadata = dict(valid)
                    metadata[key] = 'tampered'
                    manifest.write_text(json.dumps(metadata), encoding='utf-8-sig')
                    argv = ['publish_oss.py', '--archive', str(archive), '--manifest', str(manifest), '--commit', 'a' * 40]
                    with patch.object(sys, 'argv', argv), patch.dict('os.environ', {}, clear=True):
                        with self.assertRaisesRegex(RuntimeError, f'match archive: {key}'):
                            publish.main()


class InstallerManifestTests(unittest.TestCase):
    def test_tampered_installer_rejected_before_cloud_access(self):
        with tempfile.TemporaryDirectory() as directory:
            archive = Path(directory) / 'driver.zip'
            archive.write_bytes(b'zip')
            installer = Path(directory) / 'Setup.exe'
            installer.write_bytes(b'expected installer')
            metadata = dict(archive=archive.name, commit='b' * 40, bytes=archive.stat().st_size,
                            sha256=publish.sha256(archive), installer=dict(filename=installer.name,
                            bytes=installer.stat().st_size, sha256=publish.sha256(installer)))
            manifest = Path(directory) / 'manifest.json'
            manifest.write_text(json.dumps(metadata))
            installer.write_bytes(b'tampered installer')
            argv = ['publish_oss.py', '--archive', str(archive), '--manifest', str(manifest),
                    '--installer', str(installer), '--commit', 'b' * 40]
            with patch.object(sys, 'argv', argv), patch.dict('os.environ', {}, clear=True):
                with self.assertRaisesRegex(RuntimeError, 'match installer:'):
                    publish.main()


if __name__ == '__main__':
    unittest.main()
