# Technical notes

## Failure boundary

On the tested Lucienne system, the legacy Windows 7 KMD could:

- identify and start the GPU;
- initialize the internal panel;
- run GFX command submission, SDMA and interrupts;
- render non-white desktop pixels into the primary allocation;
- display the hardware cursor.

The remaining failure was primary scanout from the legacy segment-3 aperture/GART coordinate. A matching INF entry alone did not solve this.

## Working policy

The CreateAllocation wrapper calls the original KMD callback first. For each returned allocation it applies the policy only when:

- `Size` is within a build-time range (4–32 MiB by default);
- both supported read and write segment masks contain the configured source mask (`0x4`, segment 3 by default).

It then:

- sets `PreferredSegment.SegmentId0` to the configured local segment (1 by default);
- ORs the local mask (`0x1`) into supported read and write masks;
- leaves the original source segment supported as fallback.

The hook does not check CPU model, PCI device ID, subsystem ID or panel model.

## Why Patch AD fixed basic but not Aero

The first successful policy matched only the exact `0x870000` basic primary. Windows 7 became fully visible at native resolution, proving the local-segment workaround, but switching to Aero created `0x880000` scanout surfaces and returned to white output.

The final policy covers 4–32 MiB displayable allocations. In the successful Aero run:

- basic primaries: `0x870000`;
- Aero scanout allocations: three allocations of `0x880000`;
- effective segment: 1;
- double-buffer addresses: `0xF400000000` and `0xF400880000`;
- observed SetVidPn submissions during the bounded trace: 1024.

The user directly confirmed a visible Aero desktop and normal return to the host OS.

## Normal-mode signed build

CanonKong added an embedded Windows 7-compatible signature to the proved Patch AE image. Removing only the Authenticode certificate table from that signed file produces the exact same patched code, byte for byte. The signed build was then installed on the verified 5500U system with `TESTSIGNING` and `NOINTEGRITYCHECKS` absent from its boot entry. Windows 7 loaded it in normal mode, and both the basic desktop and Aero remained visible.

The normal-user Release wraps the original Radeon iCafe setup and places this signed fixed image for the next boot. It does not change BCD or enable Test Mode.

## Binary profile boundary

The source driver uses fixed callback registration sites and structure layouts. `src/patch_driver.py` therefore accepts only one exact SHA-256 and verifies original instruction bytes before every rewrite. Supporting a new KMD build requires a new reviewed profile; changing the hash check alone is unsafe.

## Firmware eDP preservation

The default build also returns early from the tested legacy boot-only DC cleanup routine. On the verified laptop this preserved the firmware-programmed eDP state until the KMD established its own display path. It can be disabled at build time for controlled comparisons, but the tested release keeps it enabled.

## Telemetry

The proved driver retains a passive in-image ring recording allocation policy decisions and the latest SetVidPn request. This repository does not install or publish the project-specific arbitrary kernel-memory reader used during research; the stable driver exposes no user-mode telemetry device by itself.
