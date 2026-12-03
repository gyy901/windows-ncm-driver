"""Measured USB topology constrains which physical device the INF may claim."""
import copy
import json
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts'))
from prepare_ncm_inf import load_device_policy, prepare_inf, validate_capture, validate_inf


class BeeOneBindingTests(unittest.TestCase):
    def setUp(self):
        self.capture = json.loads((ROOT / 'tests/fixtures/beeone-usb-0601.json').read_text())
        self.upstream = (ROOT / 'docs/references/NCM-Driver-for-Windows/host/UsbNcmSample.inf').read_bytes().decode('utf-16')

    def test_real_configuration_is_one_ncm_function(self):
        self.assertEqual(validate_capture(self.capture), [r'USB\VID_0525&PID_A4A1&REV_0601'])

    def test_composite_device_or_other_firmware_requires_new_evidence(self):
        for key, value in [('device_class', 0), ('revision', 1538), ('configuration_count', 2)]:
            capture = copy.deepcopy(self.capture)
            capture[key] = value
            with self.subTest(key=key), self.assertRaisesRegex(RuntimeError, 'differs from binding policy'):
                validate_capture(capture)

    def test_truncated_or_changed_interface_is_rejected(self):
        capture = copy.deepcopy(self.capture)
        capture['configuration_hex'] = capture['configuration_hex'][:-2]
        with self.assertRaisesRegex(RuntimeError, 'complete two-interface'):
            validate_capture(capture)
        data = bytearray.fromhex(self.capture['configuration_hex'])
        # The known control interface 02/0d/00 must not silently become a different function.
        control = data.index(bytes.fromhex('0904000001020d00'))
        data[control + 6] = 3
        capture['configuration_hex'] = data.hex()
        with self.assertRaisesRegex(RuntimeError, 'not the observed single NCM'):
            validate_capture(capture)

    def test_both_targets_add_the_observed_revision_and_keep_os_limits(self):
        for target in ('2004', '22h2'):
            with self.subTest(target=target):
                text = prepare_inf(self.upstream, target).replace('$ARCH$', 'amd64')
                validate_inf(text, target)
                self.assertIn('CatalogFile=UsbNcmSample.cat', text)
                self.assertIn('BeeOne USB NCM Network Adapter (Test)', text)
                self.assertNotIn('&MI_', text)

    def test_old_sample_only_inf_no_longer_qualifies_as_beeone_adapted(self):
        text = self.upstream.replace('NT$ARCH$', 'NTamd64')
        with self.assertRaisesRegex(RuntimeError, 'match scope differs'):
            validate_inf(text, '2004')

    def test_unmeasured_revisionless_parent_or_guessed_interface_is_rejected(self):
        text = prepare_inf(self.upstream, '2004').replace('$ARCH$', 'amd64')
        measured = load_device_policy()['hardware_ids'][0]
        for unsafe in (r'USB\VID_0525&PID_A4A1', r'USB\VID_0525&PID_A4A1&MI_00', r'USB\Class_02&SubClass_0D&Prot_00'):
            with self.subTest(unsafe=unsafe), self.assertRaisesRegex(RuntimeError, 'match scope differs'):
                validate_inf(text.replace(measured, unsafe), '2004')

    def test_changed_upstream_template_is_not_blindly_patched(self):
        with self.assertRaisesRegex(RuntimeError, 'template changed'):
            prepare_inf(self.upstream.replace('USB\\MS_COMP_WINNCM', 'USB\\OTHER'), '2004')


if __name__ == '__main__':
    unittest.main()
