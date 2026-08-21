# Win7 AMD APU Local-Segment Scanout Fix

[简体中文](README.md)

An experimental patch generator that lets some **Renoir / Lucienne-class AMD APUs** try a visible hardware-accelerated Windows 7 desktop and Aero instead of ending at a white screen after the display driver loads.

This repository contains original patcher and hook source code. It does **not** contain an AMD driver, a pre-patched `amdkmdag.sys`, a signing certificate, a private key, or any Windows component. You must legally obtain the supported original driver and choose a valid Windows 7 kernel-driver signing/loading route for the generated file.

## Easiest way to use it

No Git, Python, WSL, or command line is required:

1. Download and extract [Win7-AMD-APU-Fix-Easy-v0.2.0.zip](https://github.com/hrx114514x/win7-amd-apu-scanout-fix/releases/download/v0.2.0/Win7-AMD-APU-Fix-Easy-v0.2.0.zip).
2. Run `Win7-AMD-APU-Patch-Builder.exe` on a Windows 10/11 machine.
3. Select the unmodified `amdkmdag.sys` from the Radeon iCafe 21.11.1 Windows 7 x64 APU package.
4. Click the build button. The tool creates `amdkmdag-patched-unsigned.sys` without modifying the original file.

The builder strictly verifies the source hash and safely stops on any unknown binary. Its output is an **unsigned kernel driver**. The patch does not check or require Test Mode. On Windows 7 x64 you may use your own test certificate with `TESTSIGNING`, a legitimate release signature whose chain is trusted by Windows 7 Code Integrity, or F8 “Disable Driver Signature Enforcement” for one temporary boot. Replace the driver offline and use only a clone, VHD, or spare installation with a working recovery path.

## Verified result

The complete visible desktop and Aero/DWM composition have been verified on:

- Lenovo 82LM / Xiaoxin Air 14ALC 2021;
- Ryzen 5 5500U / Lucienne, `PCI\VEN_1002&DEV_164C&REV_C2`;
- Windows 7 SP1 x64;
- 1920×1080 internal eDP panel.

The successful trace shows Aero alternating two `0x880000` primary surfaces between local segment 1 addresses `0xF400000000` and `0xF400880000`. Before this patch, the legacy KMD restricted the primary surface to segment 3 aperture/GART and produced a white scanout on this Lucienne system.

## Not locked to one CPU

The hook does not check a CPU model, PCI device ID, subsystem ID, or laptop vendor. It selects allocations by runtime semantics:

1. allocation size is within a configurable range, 4–32 MiB by default;
2. the original driver permits both source reads and writes;
3. a CPU-visible local segment is added to the supported mask and preferred while the original segment remains available as fallback.

Candidate devices using the same Renoir path in the supported driver's INF include:

- `DEV_1636`: multiple Renoir and Renoir AM4 revisions;
- `DEV_164C`: Lucienne revisions C1, C2, and C3.

Other APUs with the same memory-segment semantics and exact KMD build may be tested. This is **not** a claim that every Ryzen APU is supported.

## Required original driver

The current profile accepts exactly:

- Radeon iCafe 21.11.1 Windows 7 x64 APU `amdkmdag.sys`;
- file version `27.20.20911.1001`;
- size `83,217,912` bytes;
- SHA-256 `78D27F147E866E3636DCF36E17CCF3D3CE665B2AEC6EEE358F877CD387EE652C`.

Fixed virtual addresses and structure offsets are tied to this binary. The project deliberately has no force switch for unknown driver builds.

## Build from source

Requirements: Windows 10/11, PowerShell, Python 3 with `pefile`, and WSL with GNU binutils (the script defaults to `Ubuntu-24.04`).

```powershell
git clone https://github.com/hrx114514x/win7-amd-apu-scanout-fix.git
cd win7-amd-apu-scanout-fix
python -m pip install -r requirements.txt

.\scripts\build.ps1 `
  -SourceDriver C:\path\to\original\amdkmdag.sys `
  -OutputDriver C:\path\to\output\amdkmdag-patched.sys
```

The generated file is unsigned. The default build also preserves the firmware-programmed eDP state so that unsupported legacy DC cleanup does not blank a newer internal panel. See [the technical notes](docs/technical.md) for the implementation and evidence.

To build the portable GUI from source:

```powershell
python -m pip install -r requirements-gui.txt
.\scripts\build_gui.ps1
```

The executable is written to `dist\Win7-AMD-APU-Patch-Builder.exe`. The release binary is built from this open-source entry point and script.

## Installation and recovery

- Test only on a backed-up clone, VHD, or spare installation.
- Keep Basic VGA, Safe Mode, or another OS available as a recovery path.
- Never overwrite a display driver while it is loaded.
- Choose a valid Windows 7 x64 kernel-driver loading route. Test-signing is the easiest reproducible option, not a restriction imposed by the patch.
- Prepare a USB mouse on laptops; I2C touchpad support is unrelated to this display patch.

The detailed installation guide is currently available in Chinese: [installation and recovery](docs/installation.zh-CN.md).

## Reporting another system

Please open an issue following [CONTRIBUTING.md](CONTRIBUTING.md). Include the APU, complete GPU hardware ID, panel resolution, original and output driver SHA-256 values, and the visible behavior from driver takeover through desktop initialization. Both successes and failures are useful.

## License and disclaimer

Original source code in this repository is MIT-licensed. AMD, Microsoft, and all third-party components remain the property of their respective owners.

This is an experimental kernel-driver patch. It may cause white screens, corruption, crashes, data loss, or an unbootable system. You are responsible for recovery preparation and risk assessment. The project neither bypasses the original driver's license nor redistributes third-party binaries.
