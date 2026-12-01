Windows NCM reference drivers - Windows 10 version 2004 x64

Source: microsoft/NCM-Driver-for-Windows, release_2004
NCM commit: 40118f55a0843221f04c8036df8b97fa3512a007
DMF commit: 38829d0d112d390835f556997d1cc526e0294364
Framework target: KMDF 1.31 / NetAdapterCx 2.0

ncm-reference/UsbNcmSample: Windows USB Host reference driver.
ncm-reference/UsbNcmFnSample: Windows USB Function reference driver.
Each package keeps its stamped INF, SYS and CAT together.
ncm-reference/certificates: public test signing certificates only.
beeone-detector: read-only USB/PnP diagnostic executable.
manifest.json: build provenance and SHA-256 for every packaged file.

These are test-signed Microsoft reference drivers, not a Microsoft production
signed BeeOne driver. Hardware IDs remain upstream sample IDs. Building and
public download have been tested independently from actual Windows 10 2004
installation, loading and BeeOne network operation, which require hardware.

Use a dedicated Windows test machine with the Windows driver test-signing
configuration appropriate to your lab. Trust the supplied public test signing
certificate in that test machine's Local Machine certificate stores as needed.
Then install the Host package only if its INF matches your device, e.g.:
  pnputil /add-driver ncm-reference\UsbNcmSample\UsbNcmSample.inf /install
Do not install the Function package on an ordinary USB Host PC.

The NCM and DMF MIT licenses are included in ncm-reference.
