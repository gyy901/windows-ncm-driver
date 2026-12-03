Windows NCM reference drivers - @TARGET_OS@ x64

Minimum OS build: @MINIMUM_BUILD@; x64. Compile API baseline: WDK/SDK 19041.
Target profiles share the pinned Windows 10 source/framework baseline.

Source: microsoft/NCM-Driver-for-Windows, release_2004
NCM commit: 40118f55a0843221f04c8036df8b97fa3512a007
DMF commit: 38829d0d112d390835f556997d1cc526e0294364
Framework target: KMDF 1.31 / NetAdapterCx 2.0

ncm-reference/UsbNcmSample: Windows USB Host reference driver.
The Host package keeps its stamped INF, SYS and CAT together.
ncm-reference/certificates: public test signing certificates only.
beeone-detector: read-only USB/PnP diagnostic executable.
manifest.json: build provenance and SHA-256 for every packaged file.

These are test-signed Microsoft reference drivers, not a Microsoft production
signed BeeOne driver. The INF includes measured BeeOne VID 0525/PID A4A1/revision 0601 and the upstream sample ID; see manifest beeone_hardware_ids. Building and
public download have been tested independently from actual Windows 10 2004
installation, loading and BeeOne network operation, which require hardware.

Use a dedicated Windows test machine with the Windows driver test-signing
configuration appropriate to your lab. Trust the supplied public test signing
certificate in that test machine's Local Machine certificate stores as needed.
Then install the Host package only if its INF matches your device, e.g.:
  pnputil /add-driver ncm-reference\UsbNcmSample\UsbNcmSample.inf /install
The unrelated Windows USB Function example is not built or distributed.

The NCM and DMF MIT licenses are included in ncm-reference.
