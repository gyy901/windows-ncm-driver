#!/usr/bin/env python3
"""Upload and publicly verify a Windows NCM release in Alibaba Cloud OSS."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
import tempfile
import urllib.request
from pathlib import Path

from driver_targets import release_paths, validate_target_metadata


def required_env(name: str) -> str:
    value = os.environ.get(name, "").strip()
    if not value:
        raise RuntimeError(f"missing required environment variable: {name}")
    return value


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def public_url(bucket: str, region: str, object_key: str) -> str:
    return f"https://{bucket}.oss-{region}.aliyuncs.com/{object_key}"


def upload_public(bucket, object_key: str, path: Path, content_type: str) -> str:
    import oss2

    bucket.put_object_from_file(
        object_key,
        str(path),
        headers={"Content-Type": content_type, "x-oss-object-acl": oss2.OBJECT_ACL_PUBLIC_READ,
                 "Cache-Control": "no-cache"},
    )
    return object_key


def verify_download(url: str, expected_sha256: str) -> int:
    digest = hashlib.sha256()
    with tempfile.NamedTemporaryFile(prefix="oss-release-", suffix=".zip") as downloaded:
        with urllib.request.urlopen(url, timeout=60) as response:
            if response.status != 200:
                raise RuntimeError(f"public OSS URL returned HTTP {response.status}: {url}")
            for chunk in iter(lambda: response.read(1024 * 1024), b""):
                downloaded.write(chunk)
                digest.update(chunk)
        downloaded.flush()
        if digest.hexdigest() != expected_sha256:
            raise RuntimeError(
                f"downloaded SHA-256 mismatch: expected {expected_sha256}, got {digest.hexdigest()}"
            )
        return downloaded.tell()


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--target", choices=("2004", "22h2"), default="2004")
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--installer", type=Path)
    parser.add_argument("--commit", required=True)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()

    if not args.archive.is_file():
        raise RuntimeError(f"archive does not exist: {args.archive}")
    if not args.manifest.is_file():
        raise RuntimeError(f"manifest does not exist: {args.manifest}")
    if not re.fullmatch(r"[0-9a-f]{40}", args.commit):
        raise RuntimeError("commit must be a full Git SHA")

    archive_hash = sha256(args.archive)
    metadata = json.loads(args.manifest.read_text(encoding="utf-8-sig"))
    for key, expected in {"commit": args.commit, "archive": args.archive.name,
                          "sha256": archive_hash, "bytes": args.archive.stat().st_size}.items():
        if metadata.get(key) != expected:
            raise RuntimeError(f"release manifest does not match archive: {key}")
    installer_metadata = metadata.get("installer")
    if bool(args.installer) != bool(installer_metadata):
        raise RuntimeError("installer file and manifest metadata must be supplied together")
    if args.installer:
        if not args.installer.is_file():
            raise RuntimeError("installer file does not exist")
        for key, expected in {"filename": args.installer.name, "bytes": args.installer.stat().st_size,
                              "sha256": sha256(args.installer)}.items():
            if installer_metadata.get(key) != expected:
                raise RuntimeError(f"release manifest does not match installer: {key}")

    validate_target_metadata(metadata, args.target)

    bucket_name = required_env("ALIBABA_CLOUD_OSS_BUCKET")
    region = required_env("ALIBABA_CLOUD_OSS_REGION")
    access_key_id = required_env("ALIBABA_CLOUD_ACCESS_KEY_ID")
    access_key_secret = required_env("ALIBABA_CLOUD_ACCESS_KEY_SECRET")
    if not re.fullmatch(r"[a-z]{2}-[a-z0-9-]+", region):
        raise RuntimeError("invalid OSS region identifier")

    try:
        import oss2
    except ImportError as exc:
        raise RuntimeError("oss2 is required; run python -m pip install oss2") from exc

    auth = oss2.Auth(access_key_id, access_key_secret)
    bucket = oss2.Bucket(auth, f"https://oss-{region}.aliyuncs.com", bucket_name)
    archive_name = args.archive.name
    run = os.environ.get("GITHUB_RUN_ID", "local")
    attempt = os.environ.get("GITHUB_RUN_ATTEMPT", "1")
    if not re.fullmatch(r"[a-zA-Z0-9-]+", run) or not attempt.isdigit():
        raise RuntimeError("invalid build run identity")
    versioned_prefix, latest_prefix = release_paths(args.target, args.commit, run, attempt)
    versioned_key = f"{versioned_prefix}/{archive_name}"
    latest_key = f"{latest_prefix}/{archive_name}"
    manifest_key = f"{latest_prefix}/manifest.json"

    upload_public(bucket, versioned_key, args.archive, "application/zip")
    versioned_url = public_url(bucket_name, region, versioned_key)
    verify_download(versioned_url, archive_hash)
    if args.installer:
        installer_versioned_key = f"{versioned_prefix}/{args.installer.name}"
        installer_latest_key = f"{latest_prefix}/{args.installer.name}"
        upload_public(bucket, installer_versioned_key, args.installer, "application/vnd.microsoft.portable-executable")
        verify_download(public_url(bucket_name, region, installer_versioned_key), installer_metadata["sha256"])
    upload_public(bucket, latest_key, args.archive, "application/zip")
    latest_url = public_url(bucket_name, region, latest_key)
    downloaded_bytes = verify_download(latest_url, archive_hash)
    if args.installer:
        upload_public(bucket, installer_latest_key, args.installer, "application/vnd.microsoft.portable-executable")
        installer_metadata.update(download_url=public_url(bucket_name, region, installer_latest_key),
                                  versioned_download_url=public_url(bucket_name, region, installer_versioned_key))
        verify_download(installer_metadata["download_url"], installer_metadata["sha256"])

    metadata.update(
        {
            "archive": archive_name,
            "sha256": archive_hash,
            "commit": args.commit,
            "versioned_download_url": public_url(bucket_name, region, versioned_key),
            "download_url": public_url(bucket_name, region, latest_key),
            "workflow_run_id": run,
            "workflow_run_attempt": attempt,
        }
    )
    with tempfile.NamedTemporaryFile("w", encoding="utf-8", suffix=".json", delete=False) as manifest_file:
        json.dump(metadata, manifest_file, ensure_ascii=False, indent=2)
        manifest_file.write("\n")
        manifest_path = Path(manifest_file.name)
    try:
        upload_public(bucket, f"{versioned_prefix}/manifest.json", manifest_path, "application/json; charset=utf-8")
        upload_public(bucket, manifest_key, manifest_path, "application/json; charset=utf-8")
    finally:
        manifest_path.unlink(missing_ok=True)

    for key in (manifest_key, f"{versioned_prefix}/manifest.json"):
        with urllib.request.urlopen(public_url(bucket_name, region, key), timeout=60) as response:
            if json.load(response) != metadata:
                raise RuntimeError(f"public manifest mismatch: {key}")
    result = {
        "target": args.target,
        "bucket": bucket_name,
        "region": region,
        "download_url": latest_url,
        "versioned_download_url": versioned_url,
        "manifest_url": public_url(bucket_name, region, manifest_key),
        "versioned_manifest_url": public_url(bucket_name, region, f"{versioned_prefix}/manifest.json"),
        "sha256": archive_hash,
        "downloaded_bytes": downloaded_bytes,
        "public_download_verified": True,
    }
    if args.installer:
        result.update(installer_download_url=installer_metadata["download_url"],
                      versioned_installer_download_url=installer_metadata["versioned_download_url"],
                      installer_sha256=installer_metadata["sha256"], installer_bytes=installer_metadata["bytes"])
    print(json.dumps(result, ensure_ascii=False))

    if args.output:
        args.output.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    github_output = os.environ.get("GITHUB_OUTPUT")
    if github_output:
        with open(github_output, "a", encoding="utf-8") as output:
            output.write(f"download_url={latest_url}\n")
            output.write(f"versioned_download_url={versioned_url}\n")
            output.write(f"manifest_url={public_url(bucket_name, region, manifest_key)}\n")
            output.write(f"sha256={archive_hash}\n")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as error:  # noqa: BLE001 - CI should show a concise actionable error.
        print(f"publish_oss.py: {error}", file=sys.stderr)
        raise SystemExit(1)
