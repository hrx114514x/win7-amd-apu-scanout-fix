# Technical notes: 30.x metadata policy and cross-machine results

[简体中文](technical.zh-CN.md) · [Original 27.x Patch AE](technical-27x.md)

## Intervention point

The current research baseline is amdkmdag.sys 30.0.13044.14002. Original investigation and Patch AD/AE targeted 27.x; callback addresses are not interchangeable.

    CreateAllocation → returned metadata → adjusted segment preferences
    → VidMm placement → SetVidPnSourceAddress(segment, address, handle) → scanout

This changes placement, not device recognition or negotiation return values. On tested affected paths, segment-3 primaries were white; segment-1 placement restored visible composition. The independent hardware cursor could remain visible.
Interpret PrimaryAddress with its segment and descriptor; an address starting with 0xFF must not simply be treated as CPU physical memory.

## Exact metadata replaces the broad size rule

The old 4–32 MiB rule missed small DWM primaries (0x310000 at 1024×768 and 0x240000 at 800×600), while selecting other allocations (0x420000 at 1366×768).

After the original CreateAllocation succeeds, match:

    Flags=0x18080, PrivateSize=0x2F8, Alignment=0x10000,
    Preferred=3, ReadMask=4, WriteMask=4, EvictionMask=4

Only matching records receive Preferred=1, ReadMask|=1, WriteMask|=1. Segment3 remains allowed. Flags, eviction masks, return values and mode parameters are unchanged.
The predicate uses no CPU ID, resolution or private-buffer geometry. The wrapper still limits traversal to 64 records and 0.5–64 MiB allocations.

## Why higher resolutions failed on the 5825U

Full-ring capture disproved the earlier claim that no 1366 allocation existed. The old reader only exported records subsequently matched by Set; absence there did not prove no Create.

| 1366×768 allocation | Size | v14 | v15 |
|---|---|---|---|
| CpuVisible/Cached, Flags 0x5 | 0x420000 | Forced by broad fallback | Native policy retained |
| CpuVisible/Swizzled, Flags 0x18081 | 0x420000 | Forced by broad fallback | Native policy retained |
| DWM, 0x18080 / 0x2F8 | 0x430000 | No successful transition | Exact predicate selects segment 1 |

v15 changes one code byte at RVA 0x4D2917F: 72 42 becomes EB 42, disabling the old size fallback. The desktop predicate and telemetry remain identical.
Canon's 5825U changed from a failed 1366×768 APPLY to success, with CCD confirming the source for about 9 seconds. The tester separately confirmed 1080p and 1080p 100Hz after collection; the 90-second log is not claimed to include those later tests.
This supports the broad fallback as a cause. The separate internal effects of moving the 0x5 and 0x18081 classes have not been isolated.

## Remaining Win7 logon/lock white screen

| Phase | Submitted object | Visible result |
|---|---|---|
| Desktop | 0x18080 / 0x2F8, segment 1 | Normal |
| Lock at 12.402 s | 0x18081 / 0x1E4, size 0x870000, segment 3 | User-observed white screen |
| Desktop at 81.744 s | DWM object, segment 1 | Normal |

All 34 locked snapshots retained that segment-3 object. Source and target stayed 1080p@60 and Set returned success. Aero working does not establish correct logon rendering.
A second-class v16 predicate is a local 5500U experiment awaiting results, not the common release.
Canon reports a normal current logon screen. Its earlier v5 failed when 0x18081 allocations were moved broadly; the working v15 remains unchanged there.

## Boundaries

- **Pure UEFI is unsupported.** The 5500U previously had resolution but no Aero through FlashBootPro without VGA arbitration, and Code 43 with arbitration. Scanout placement does not provide missing firmware/VGA initialization.
- Successful environments: 5500U/Win7/Legacy Support+UEFI First; 5825U/Win8.1/CSM. Manual Win8.1 success does not make the one-click EXE Win8.1-compatible.
- A 4600G failure was reported; the 5850U/L14 crash remains unresolved.
- Migration still depends on KMD layout, segment descriptors, firmware state and output paths, not merely a matching CPU or symptom.

## Release and source

v1.1.0 retains the original APU base installer and installs the supplied signed 30.x SYS unchanged. No user-mode collector is installed.
The original generator in src/ remains 27.x-specific. Historical addresses, eDP changes and hashes are in the [archived notes](technical-27x.md).
Installer build entry: [scripts/build_normal_installer.ps1](../scripts/build_normal_installer.ps1).
