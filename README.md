# Win7 AMD APU Local-Segment Scanout Fix

[English](README.en.md)

让部分 **Renoir / Lucienne 同类 AMD APU** 在 Windows 7 下尝试获得可见的硬件加速桌面与 Aero，而不是只装上驱动后白屏。

本项目公开的是补丁生成器和钩子源码，**不包含 AMD 驱动、修改后的 `amdkmdag.sys`、证书、私钥或 Windows 文件**。使用者必须自行取得合法的原始驱动，并为生成物选择一种有效的 Windows 7 内核驱动签名/加载方式。

## 普通用户怎么用

不需要 Git、Python、WSL，也不用输入命令：

1. 下载并解压 [Win7-AMD-APU-Fix-Easy-v0.2.0.zip](https://github.com/hrx114514x/win7-amd-apu-scanout-fix/releases/download/v0.2.0/Win7-AMD-APU-Fix-Easy-v0.2.0.zip)；
2. 双击 `Win7-AMD-APU-Patch-Builder.exe`；
3. 选择 Radeon iCafe 21.11.1 Win7 x64 APU 包内的原版 `amdkmdag.sys`；
4. 点击“生成补丁驱动”。

程序会严格核对原文件，版本不匹配就安全停止，也不会覆盖原文件。生成物仍是**未签名内核驱动**；签名、离线替换和恢复准备见压缩包内的《普通用户使用说明》，完整细节见 [安装与恢复](docs/installation.zh-CN.md)。

## 已实现的结果

已在以下实机完成验证：

- Lenovo 82LM / 小新 Air 14ALC 2021
- Ryzen 5 5500U / Lucienne，`PCI\VEN_1002&DEV_164C&REV_C2`
- Windows 7 SP1 x64
- 1920×1080 内屏
- 基本主题正常
- Aero/DWM 透明合成正常
- 驱动接管后的硬件光标、主平面扫描输出及双缓冲翻转正常

成功日志显示，Aero 的两个 `0x880000` 主表面持续在本地 segment 1 地址 `0xF400000000` 和 `0xF400880000` 之间翻转。未修补时，旧 KMD 默认把主表面限制到 segment 3 aperture/GART，Lucienne 上会得到白屏。

## 不绑定某一个 CPU

补丁代码**不检查 CPU 型号、设备 ID、子系统 ID 或厂商机型**。它按以下运行时特征选择分配：

1. 大小位于可配置范围内，默认 4–32 MiB；
2. 原驱动同时允许从源 segment 读取和写入；
3. 将 CPU 可见本地 segment 加入支持掩码并设为首选，同时保留原 segment 作为回退。

已知原始驱动 INF 中使用同一 Renoir 路径的候选设备包括：

- `DEV_1636`：Renoir 与 Renoir AM4 的多个 revision；
- `DEV_164C`：Lucienne `REV_C1/C2/C3`。

其他使用同一显存段语义和同一 KMD 构建的 APU 可以试验。**这不是宣称所有 Ryzen APU 都已支持**：固定虚拟地址与结构偏移绑定到指定的驱动构建，未知二进制会被生成器拒绝，而不是冒险盲补。

## 支持的原始驱动

当前 profile 只接受：

- Radeon iCafe 21.11.1 Windows 7 x64 APU 包内 `amdkmdag.sys`
- 文件版本：`27.20.20911.1001`
- 文件大小：`83,217,912` 字节
- SHA-256：`78D27F147E866E3636DCF36E17CCF3D3CE665B2AEC6EEE358F877CD387EE652C`

项目不提供该文件或下载镜像。哈希不一致时请停止；不要对未知版本使用 `--force` 一类绕过方式，本项目也故意没有提供这种开关。

## 开发者从源码生成

要求：Windows 11/10、PowerShell、Python 3、`pefile`，以及装有 GNU binutils 的 WSL（默认 `Ubuntu-24.04`）。

```powershell
git clone https://github.com/hrx114514x/win7-amd-apu-scanout-fix.git
cd win7-amd-apu-scanout-fix
python -m pip install -r requirements.txt

.\scripts\build.ps1 `
  -SourceDriver C:\path\to\original\amdkmdag.sys `
  -OutputDriver C:\path\to\output\amdkmdag-patched.sys
```

输出文件是**未签名**驱动。补丁本身不检查或限制 Test Mode：你可以使用自己的测试证书和测试模式、符合 Windows 7 Code Integrity 要求的正式发布签名，或仅为单次临时验证在启动时按 F8 禁用签名强制。请仅在可恢复的 Windows 7 克隆、VHD 或备用系统中离线替换测试。

自定义分配范围和 segment：

```powershell
.\scripts\build.ps1 `
  -SourceDriver C:\path\to\original\amdkmdag.sys `
  -OutputDriver C:\path\to\output\amdkmdag-patched.sys `
  -MinAllocationSize 0x400000 `
  -MaxAllocationSize 0x2000000 `
  -LocalSegmentId 1 `
  -LocalSegmentMask 0x1 `
  -SourceSegmentMask 0x4
```

默认还会保留固件已经点亮的 eDP 状态，避免旧 DC 代码在启动时清理新平台内屏。仅在你有证据表明机器不需要它时才使用 `-NoPreserveFirmwareEdp`。

从源码编译便携图形界面：

```powershell
python -m pip install -r requirements-gui.txt
.\scripts\build_gui.ps1
```

输出为 `dist\Win7-AMD-APU-Patch-Builder.exe`。Release 里的便携版就是用这份开源入口和脚本构建的。

## 安装与恢复

请先阅读 [安装与恢复](docs/installation.zh-CN.md)。核心要求：

- 只在备份或克隆系统上试验；
- 保留基本 VGA/安全模式或另一套系统作为恢复路径；
- 不要在驱动已加载时直接覆盖；
- Windows 7 x64 必须采用一种有效的内核驱动加载方式；测试签名只是最容易复现的默认方案，不是补丁限制；
- 笔记本先准备 USB 鼠标，因为 I2C 触控板与本补丁无关。

## 原理与证据

完整的最小技术说明见 [技术说明](docs/technical.md)。成功路径不是简单加 INF：

- PnP 能识别设备；
- GFX、SDMA 和中断路径能运行；
- 主表面里已有真实桌面像素；
- 故障集中在 segment 3 aperture 的显示取数坐标；
- 将扫描输出表面优先放入 CPU 可见本地 segment 1 后，基本桌面与 Aero 均恢复。

## 报告其他机型结果

请按 [贡献说明](CONTRIBUTING.md) 提交 Issue。成功和失败都很有价值，至少附上 APU、完整 GPU Hardware ID、屏幕分辨率、原始/输出驱动 SHA-256，以及从驱动接管到桌面的可见现象。

## 许可与免责声明

本仓库自有源码使用 MIT License。AMD、Microsoft 及其他第三方组件仍归各自权利人所有。

这是实验性内核驱动补丁，可能导致白屏、花屏、崩溃、数据丢失或无法启动。你需要自行评估风险并准备恢复路径。本项目不绕过原始驱动许可，也不分发第三方二进制。

---

## English summary

This project builds an unsigned patch for one exact legacy Windows 7 AMD KMD. It prefers a CPU-visible local VRAM segment for large scanout/composition allocations that the legacy driver originally restricts to the aperture segment. The patch is selected by allocation semantics, not by CPU or PCI device ID. It is verified on a Ryzen 5 5500U/Lucienne laptop with both the basic desktop and Aero/DWM composition working. Renoir `DEV_1636` and Lucienne `DEV_164C` systems using the same supported driver build are invited to test with recovery precautions.
