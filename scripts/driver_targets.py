"""Shared Windows build profiles and isolated OSS publication paths."""
import json
from pathlib import Path


def load_target(target):
    profiles = json.loads(Path(__file__).with_name('windows-targets.json').read_text(encoding='utf-8'))
    if target not in profiles:
        raise RuntimeError(f'Unknown Windows target: {target}')
    return profiles[target]


def release_paths(target, commit, run, attempt):
    prefix = load_target(target)['release_prefix']
    return f'{prefix}/{commit}/{run}-{attempt}', f'{prefix}/latest'


def validate_target_metadata(metadata, target):
    profile = load_target(target)
    for key in ('target', 'target_os', 'minimum_windows_build', 'inf_models',
                'target_platform_version', 'kmdf_version', 'netadaptercx_version',
                'ncm_source_commit', 'dmf_source_commit'):
        if metadata.get(key) != profile[key]:
            raise RuntimeError(f'Release target mismatch: {key}')
    if metadata.get('platform') != 'x64':
        raise RuntimeError('Release target mismatch: platform')
    if metadata.get('archive') != f"{profile['artifact_stem']}-x64-Release.zip":
        raise RuntimeError('Release target mismatch: archive filename')
    if 'installer' in metadata:
        installer = metadata['installer']
        if (installer.get('target') != target or
                installer.get('minimum_windows_build') != profile['minimum_windows_build'] or
                installer.get('filename') != f"{profile['artifact_stem']}-x64-Setup.exe"):
            raise RuntimeError('Release target mismatch: installer')
    return profile
