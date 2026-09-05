# Win7 AMD APU White-Screen Fix

[简体中文](README.zh-CN.md)

Restores a visible hardware-accelerated desktop and Aero on selected AMD APUs affected by legacy-driver white screens.

## Install

**Pure UEFI is unsupported. CSM/Legacy initialization is required; FlashBootPro does not remove this requirement.**

1. Download [Win7-AMD-APU-Fix-v1.1.0.exe](https://github.com/hrx114514x/win7-amd-apu-scanout-fix/releases/download/v1.1.0/Win7-AMD-APU-Fix-v1.1.0.exe).
2. Run it and complete AMD setup.
3. Restart.

The one-click entry is for **Windows 7 x64 only**. It retains the Radeon iCafe APU base package and installs the supplied signed amdkmdag.sys 30.0.13044.14002, not a full AMD suite upgrade. No collector or test-mode setup is installed. [v1.0.0](https://github.com/hrx114514x/win7-amd-apu-scanout-fix/releases/tag/v1.0.0) remains available.

## Tested systems and remaining issues

| Machine | Environment | Current result |
|---|---|---|
| Lenovo Xiaoxin Air 14ALC 2021 / 82LM, Ryzen 5 5500U (DEV_164C) | Win7 SP1 x64, Legacy Support + UEFI First | Aero, 1080p desktop and low-resolution switching work; the current 30.x common policy still leaves logon/lock screens white |
| Beelink Ryzen 7 5825U (DEV_15E7), tested by Canon | Win8.1 x64, CSM, manual installation | Aero, 720p and 1366×768 work; tester confirmed 1080p, 1080p 100Hz and a normal logon screen |

These are project observations and tester reports, not proof that this EXE supports both operating systems. A separate 5500U logon experiment is pending and is not the common release. A 4600G failure was reported; the 5850U/L14 crash remains unresolved. A matching CPU or symptom does not guarantee the same cause.

## Updated policy

The old **4–32 MiB** filter missed small DWM primaries and could move unrelated mode-transition allocations.

After the original CreateAllocation succeeds, the current rule matches:

    Flags=0x18080  PrivateSize=0x2F8  Alignment=0x10000
    Preferred=3   Read=4   Write=4   Eviction=4

Only this class receives Preferred=1, Read|=1, Write|=1. The broad size fallback is disabled. Observed desktop submissions move from segment 3 to segment 1 without CPU-model or resolution-specific rules.

This restored higher-resolution switching on the 5825U. Win7 logon/lock uses another 0x18081 / 0x1E4 class and is not automatically covered.

[Technical details and A/B evidence](docs/technical.md) · [Original 27.x Patch AE notes](docs/technical-27x.md)

## Source and installation scope

The original generator in src/ targets 27.20.20911.1001; the 30.x policy is documented above. Callback addresses and structure layouts are build-specific.

The base INF binding scope is unchanged, including DEV_1636 / DEV_164C / DEV_1638. Other IDs require a matching INF. INF matching does not establish display, lock-screen or firmware-path support.

The fix and investigation were developed in this project, with signing help from [CanonKong](https://winraid.level1techs.com/u/canon-kong/summary).
Project code is MIT-licensed; third-party components retain their respective ownership.
