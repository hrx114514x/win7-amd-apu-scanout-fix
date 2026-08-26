# Win7 AMD APU Scanout Fix

[简体中文](README.zh-CN.md)

Enables a visible hardware-accelerated Windows 7 desktop and Aero on some **Renoir / Lucienne AMD APUs**, fixing the white screen that appears when the legacy display driver takes over.

## Install

1. Download `Win7-AMD-APU-Fix-v1.0.0.exe` from [Releases](https://github.com/hrx114514x/win7-amd-apu-scanout-fix/releases/latest).
2. Run it and complete the normal AMD setup.
3. Restart Windows.

Installation follows the normal AMD display-driver workflow.

## Verified system

- Lenovo 82LM / Xiaoxin Air 14ALC 2021
- Ryzen 5 5500U / Lucienne
- `PCI\VEN_1002&DEV_164C&REV_C2`
- Windows 7 SP1 x64, 1920×1080 internal panel
- Basic desktop, hardware cursor, and Aero/DWM composition all working

The kernel fix was developed in this project. The release-driver signature was provided with help from [CanonKong](https://winraid.level1techs.com/u/canon-kong/summary).

## Screenshots

AMD Radeon Graphics loaded in Device Manager:

![AMD Radeon Graphics loaded in Windows 7 Device Manager](docs/images/verified-device-manager-display.png)

Device Manager overview on the verified laptop:

![Windows 7 Device Manager overview on Ryzen 5 5500U](docs/images/verified-device-manager-platform.png)

Windows 7 SP1 system page showing the Ryzen 5 5500U:

![Windows 7 SP1 running on AMD Ryzen 5 5500U](docs/images/verified-windows-7-system.png)

## Hardware scope

The patch does **not** check the CPU model, system vendor, subsystem ID, or device ID. The bundled INF includes:

- `DEV_1636`: Renoir;
- `DEV_164C`: Lucienne, including Ryzen 5000 models such as the verified Ryzen 5 5500U;
- `DEV_1638`: Cezanne, used by a number of Ryzen 5000U/H and Ryzen 5000G APUs.

All three installation paths use the same `27.20.20911.1001` KMD image, so these devices are candidates for the same runtime allocation fix. This is not a claim that every listed device has been verified: completed hardware verification currently covers only the 5500U system above. INF matching proves that the package can bind to a device, not that its panel/output path will work.

## What the patch changes

The legacy Windows 7 KMD places primary desktop surfaces in an aperture/GART segment that Lucienne cannot scan out correctly. The driver starts and the cursor may work, but the primary image is white. This patch selects large primary allocations by runtime semantics, prefers a CPU-visible local VRAM segment, and keeps the original path as fallback.

On the verified system, Aero alternates two `0x880000` primary surfaces between local-segment addresses `0xF400000000` and `0xF400880000`. See [technical notes](docs/technical.md) for the complete failure analysis, binary changes, field offsets, and runtime evidence. A [Chinese version](docs/technical.zh-CN.md) is also available.

## Build from source

The repository keeps the complete patcher and hook source. The source builder accepts the original Radeon iCafe 21.11.1 Windows 7 x64 APU `amdkmdag.sys`:

- version `27.20.20911.1001`;
- size `83,217,912` bytes;
- SHA-256 `78D27F147E866E3636DCF36E17CCF3D3CE665B2AEC6EEE358F877CD387EE652C`.

```powershell
python -m pip install -r requirements.txt
.\scripts\build.ps1 `
  -SourceDriver C:\path\to\original\amdkmdag.sys `
  -OutputDriver C:\path\to\amdkmdag-patched.sys
```

Source-built output is unsigned. End users should use the signed installer from Releases.

## License

Original project source is MIT-licensed. AMD driver components and other third-party material remain the property of their respective owners.
