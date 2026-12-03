#!/usr/bin/env python3
"""Apply the measured BeeOne binding before catalog creation, and verify its scope."""
import argparse
import json
from pathlib import Path
import re
from driver_targets import load_target

SAMPLE_ID = r'USB\MS_COMP_WINNCM'


def load_device_policy():
    return json.loads(Path(__file__).with_name('beeone-device.json').read_text(encoding='utf-8'))


def validate_capture(capture):
    """Reject whole-device matching unless the recorded configuration is one NCM function."""
    policy = load_device_policy()
    for key, value in policy['observed_device'].items():
        if capture.get(key) != value:
            raise RuntimeError(f'USB capture differs from binding policy: {key}')
    data = bytes.fromhex(capture['configuration_hex'])
    if len(data) < 9 or data[:2] != b'\x09\x02' or int.from_bytes(data[2:4], 'little') != len(data) or data[4] != 2:
        raise RuntimeError('Expected a complete two-interface configuration')
    records = []
    offset = 0
    while offset < len(data):
        length = data[offset]
        if length < 2 or offset + length > len(data):
            raise RuntimeError('Truncated or invalid USB descriptor')
        records.append(data[offset:offset + length])
        offset += length
    interfaces = [d for d in records if d[1] == 4]
    if any(len(d) != 9 for d in interfaces):
        raise RuntimeError('Invalid interface descriptor')
    expected = {(0, 0, 1, 2, 13, 0), (1, 0, 0, 10, 0, 1), (1, 1, 2, 10, 0, 1)}
    actual = [tuple(d[2:8]) for d in interfaces]
    if len(actual) != 3 or set(actual) != expected:
        raise RuntimeError('Configuration is not the observed single NCM function')
    iads = [d for d in records if d[1] == 11]
    if len(iads) != 1 or iads[0][2:7] != bytes((0, 2, 2, 13, 0)):
        raise RuntimeError('Unexpected NCM interface association')
    if bytes((5, 36, 6, 0, 1)) not in records:
        raise RuntimeError('Missing control=0/data=1 CDC Union')
    if not any(len(d) == 6 and d[:5] == bytes((6, 36, 26, 0, 1)) for d in records):
        raise RuntimeError('Missing NCM 1.0 functional descriptor')
    return policy['hardware_ids']


def model_ids(text, section):
    active = False
    result = []
    for raw in text.splitlines():
        line = raw.split(';', 1)[0].strip()
        if line.startswith('['):
            active = line.casefold() == f'[Standard.{section}]'.casefold()
        elif active and '=' in line:
            fields = [x.strip().upper() for x in line.split('=', 1)[1].split(',')]
            if len(fields) != 2 or fields[0] != 'USBNCM_DEVICE':
                raise RuntimeError('Unexpected INF Models entry')
            result.append(fields[1])
    return result


def validate_inf(text, target):
    section = load_target(target)['inf_models']
    expected = [SAMPLE_ID] + load_device_policy()['hardware_ids']
    actual = model_ids(text, section)
    if sorted(actual) != sorted(expected):
        raise RuntimeError(f'INF device match scope differs from policy: {actual}')
    sections = re.findall(r'^\[Standard\.(.*?)\]\s*$', text, re.M | re.I)
    if sections != [section]:
        raise RuntimeError(f'Unexpected alternative INF Models sections: {sections}')


def prepare_inf(text, target):
    policy = load_device_policy()
    template = r'%UsbNcm.DeviceDesc%=UsbNcm_Device,USB\MS_COMP_WINNCM'
    if text.count(template) != 1 or '[Strings]' not in text or 'NT$ARCH$' not in text:
        raise RuntimeError('Upstream Host INF template changed; refusing blind patch')
    entries = '\r\n'.join(f'%BeeOne.DeviceDesc%=UsbNcm_Device,{value}' for value in policy['hardware_ids'])
    text = text.replace(template, template + '\r\n' + entries)
    text = text.replace('[Strings]', '[Strings]\r\nBeeOne.DeviceDesc="' + policy['display_name'] + '"', 1)
    text = text.replace('CatalogFile=UsbNcmFnSample.cat', 'CatalogFile=UsbNcmSample.cat')
    text = text.replace('NT$ARCH$', load_target(target)['inf_models'].replace('amd64', '$ARCH$'))
    validate_inf(text.replace('$ARCH$', 'amd64'), target)
    return text


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--inf', type=Path, required=True)
    parser.add_argument('--target', choices=('2004', '22h2'), required=True)
    parser.add_argument('--validate', action='store_true')
    args = parser.parse_args()
    policy = load_device_policy()
    capture = json.loads((Path(__file__).resolve().parents[1] / policy['descriptor_fixture']).read_text(encoding='utf-8'))
    validate_capture(capture)
    text = args.inf.read_bytes().decode('utf-16')
    if args.validate:
        validate_inf(text, args.target)
    else:
        args.inf.write_bytes(prepare_inf(text, args.target).encode('utf-16'))
    print(f"BeeOne INF {'verified' if args.validate else 'prepared'}: target={args.target}; policy={policy['revision']}; IDs={policy['hardware_ids']}")


if __name__ == '__main__':
    main()
