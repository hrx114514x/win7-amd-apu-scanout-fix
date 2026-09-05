# Archive: 27.x Patch AE technical notes

[简体中文](technical-27x.zh-CN.md) · [Current 30.x policy and status](technical.md)

Historical v1.0.0/27.x documentation follows. Its size filter, addresses and hashes do not describe the current 30.x release.

This document describes the exact failure, the evidence used to isolate it, the binary changes, and the compatibility boundary. The fix changes primary-surface memory-segment selection inside the AMD Windows 7 KMD; it is not an INF device-ID edit.

## 1. Failure boundary

On the tested Lucienne `DEV_164C` system, the legacy Windows 7 driver produced a completely white primary image after taking over the display, while the hardware cursor remained visible and movable. Runtime evidence established that the driver could already:

- identify and start the GPU;
- initialize the internal panel and display timing;
- run GFX, SDMA, and interrupt paths;
- create and update the desktop primary surface;
- use the independent hardware-cursor plane.

Samples taken from the white-screen primary backing store contained varied, coherent pixel data rather than an empty or all-white buffer. Rendering was therefore working. The remaining failure was the final primary-plane fetch from the memory coordinate submitted by the legacy KMD.

The cursor is a separate scanout plane. A normal cursor over a white primary is consistent with a partially working display pipeline and a failed primary plane.

## 2. Root cause: segment 3 renders but does not scan out correctly

Windows 7 VidMm places an allocation according to the preferred and supported segments returned by `DxgkDdiCreateAllocation`. Later, `DxgkDdiSetVidPnSourceAddress` supplies the selected segment and address to the KMD for primary-plane programming.

The two relevant segments on the tested system are:

| Property | Segment 1 | Segment 3 |
| --- | --- | --- |
| Mask | `0x1` | `0x4` |
| Role | CPU-visible local memory | aperture/GART path |
| Observed base | `0xF400000000` | legacy KMD default coordinate |
| Primary scanout | visible | white |

The original KMD returned read and write supported masks of only `0x4` for the primary allocations, forcing VidMm to use segment 3. The GPU could render into the backing store, but Lucienne DCN could not fetch a correct primary image from the aperture/GART coordinate submitted by this old KMD.

```text
Before
GDI / DWM -> primary allocation -> segment 3 aperture/GART
                                      |
                                      +-> GFX writes valid pixels
                                      +-> DCN primary fetch fails -> white

After
GDI / DWM -> primary allocation -> segment 1 local
                                      |
                                      +-> GFX writes valid pixels
                                      +-> DCN primary fetch works -> visible
```

## 3. Binary implementation

The supported base image is the Radeon iCafe 21.11.1 Windows 7 x64 APU driver:

- file version: `27.20.20911.1001`;
- original size: `83,217,912` bytes;
- original SHA-256: `78D27F147E866E3636DCF36E17CCF3D3CE665B2AEC6EEE358F877CD387EE652C`;
- PE ImageBase: `0x140000000`.

The generator appends a `0x2000`-byte executable PE section named `.w7ad`. It contains:

1. `create_allocation_wrapper`, which adjusts the segment policy;
2. `setvidpn_capture_wrapper`, which retains the latest SetVidPn packet and a call count for development-time verification.

Two callback-registration references are redirected:

| Registration site | Original callback | New target |
| --- | --- | --- |
| `0x140009BAE` | CreateAllocation `0x140029FE0` | new section `+0x000` |
| `0x140009CEE` | SetVidPnSourceAddress `0x14002F600` | new section `+0x200` |

The wrapper always calls the original `CreateAllocation` first. It inspects returned allocation records only after a successful return. The default match policy is:

```text
4 MiB <= Size <= 32 MiB
SupportedReadSegmentSet  contains 0x4
SupportedWriteSegmentSet contains 0x4
```

For a matching internal `0x58`-byte allocation record, it changes only:

```text
record + 0x24  PreferredSegment        = 1
record + 0x28  SupportedReadSegments  |= 0x1
record + 0x2C  SupportedWriteSegments |= 0x1
```

Equivalent pseudocode:

```c
status = OriginalCreateAllocation(device, args);
if (status >= 0) {
    for (allocation in args->Allocations) {
        if (allocation.Size >= 0x400000 &&
            allocation.Size <= 0x2000000 &&
            (allocation.ReadMask  & 0x4) != 0 &&
            (allocation.WriteMask & 0x4) != 0) {
            allocation.PreferredSegment = 1;
            allocation.ReadMask  |= 0x1;
            allocation.WriteMask |= 0x1;
        }
    }
}
return status;
```

Segment 3 is not removed. The supported masks change from `0x4` to `0x5`: segment 1 becomes preferred while the original route remains available to VidMm as a fallback.

The wrapper caps the inspected allocation count at 64. Minimum and maximum size, local segment ID/mask, and source mask are assembly-time parameters rather than CPU-model checks.

## 4. Why the first visible desktop still failed with Aero

The first effective policy matched only an exact `0x870000` basic primary. It restored a native-resolution desktop and recorded:

```text
original: preferred=0, readMask=0x4, writeMask=0x4
patched:  preferred=1, readMask=0x5, writeMask=0x5
submit:   segment=1, address=0xF400000000
```

Enabling Aero created `0x880000` DWM scanout buffers. The exact-size rule missed them, so the primary became white again.

Patch AE replaced the single-size check with the semantic 4–32 MiB plus segment-mask filter. The successful Aero trace recorded:

- basic primaries of `0x870000`;
- three Aero scanout allocations of `0x880000`;
- effective segment 1;
- flip addresses `0xF400000000` and `0xF400880000`;
- 1024 SetVidPn submissions during the 180-second bounded trace;
- stable DWM alternation between the two local buffers.

This A/B result shows both that the local-segment workaround is effective and that the earlier Aero failure was only a missed allocation class.

## 5. Firmware eDP-state preservation

The release build includes a separate small change at VA `0x141F95970`: the original entry bytes `48 89 4C 24 08` become `C3 90 90 90 90`, returning immediately from a legacy boot-time display cleanup routine.

On the tested machine, the old routine shut down the firmware-established internal-panel state before the KMD had established a working replacement, observed as a transition from white to an unlit panel. Preserving the inherited eDP state addresses panel takeover timing. The segment-1 policy separately fixes the primary-surface scanout address.

## 6. Hardware and binary scope

The hook does not read the CPU model, system vendor, subsystem ID, PCI device ID, or panel model. Its decision uses only allocation size and the segment capabilities returned by the KMD.

The logic is therefore not restricted to Ryzen 5 5500U. The current generator does, however, accept only one exact `amdkmdag.sys` build because callback sites and internal field layouts are version-specific. Supporting another KMD build requires a reviewed binary profile; simply removing the SHA-256 guard is not safe.

The INF contains Renoir `DEV_1636`, Lucienne `DEV_164C`, and Cezanne `DEV_1638` installation paths. They load the same KMD image, although Cezanne has its own INF settings section and can select different ASIC-specific code at runtime. The semantic allocation hook is therefore applicable as a candidate to all three IDs, but completed hardware verification currently covers only Lucienne `DEV_164C`.

## 7. Reproducibility and provenance

| Object | SHA-256 |
| --- | --- |
| Original `amdkmdag.sys` | `78D27F147E866E3636DCF36E17CCF3D3CE665B2AEC6EEE358F877CD387EE652C` |
| Signed fixed SYS in the release | `76A43F0416918EE1C57A9A34EDD5FE527FE8C746B108D2E264259A7D91FCFC36` |
| Patched code after certificate removal and PE-field normalization | `0352C59A99C422BE20DFCC55EEFFAAC5222A1C78956B59FB80A5451288C3E1FE` |
| v1.0.0 installer | `1EF4E4F35DA95116A9975BAF33FCB7B34643392E2C9CBF8ACAFB4D036352062D` |

After removing the Authenticode certificate table and normalizing the PE checksum/security-directory fields, the signed release image is byte-for-byte identical to the Patch AE code that produced the successful basic and Aero runs.

Source map:

- [`src/aero_local_segment_hooks.S`](../src/aero_local_segment_hooks.S): CreateAllocation/SetVidPn wrappers and segment policy;
- [`src/patch_driver.py`](../src/patch_driver.py): PE validation, section insertion, eDP change, and callback redirection;
- [`scripts/build.ps1`](../scripts/build.ps1): source-build entry point;
- [`tests/check_hook_blob.py`](../tests/check_hook_blob.py): hook-layout and critical-field checks;
- [`scripts/build_normal_installer.ps1`](../scripts/build_normal_installer.ps1): release-installer builder.

## 8. Verified result

On Lenovo 82LM / Ryzen 5 5500U / Lucienne `DEV_164C` / Windows 7 SP1 x64 / 1920×1080 eDP:

- the AMD KMD takes over the GPU;
- moving the primary from segment 3 to segment 1 restores the basic desktop;
- the expanded allocation filter restores Aero/DWM double-buffered scanout;
- hardware cursor, window movement, and transparent composition are visible.

The result demonstrates a concrete memory-segment/scanout incompatibility between the legacy KMD and the newer APU rather than an INF identification problem.
