# Win7 AMD APU 扫描输出修复

[English](README.md)

让部分 **Renoir / Lucienne AMD APU** 在 Windows 7 下正常显示硬件加速桌面与 Aero，修复旧驱动接管后白屏的问题。

## 普通用户安装

1. 从 [Releases](https://github.com/hrx114514x/win7-amd-apu-scanout-fix/releases/latest) 下载 `Win7-AMD-APU-Fix-v1.0.0.exe`；
2. 双击运行，按 AMD 安装程序完成安装；
3. 重启 Windows。

安装过程与普通 AMD 显卡驱动相同。

## 已验证

- Lenovo 82LM / 小新 Air 14ALC 2021
- Ryzen 5 5500U / Lucienne
- `PCI\VEN_1002&DEV_164C&REV_C2`
- Windows 7 SP1 x64，1920×1080 内屏
- 基本桌面、硬件光标、Aero/DWM 透明合成均正常

内核修复由本项目实现，发布版驱动签名由 [CanonKong](https://winraid.level1techs.com/u/canon-kong/summary) 协助完成。

## 实机截图

设备管理器中的 AMD Radeon Graphics：

![Windows 7 设备管理器中的 AMD Radeon Graphics](docs/images/verified-device-manager-display.png)

实测笔记本的设备管理器概览：

![Ryzen 5 5500U Windows 7 设备管理器概览](docs/images/verified-device-manager-platform.png)

Windows 7 SP1 系统页面与 Ryzen 5 5500U：

![AMD Ryzen 5 5500U 运行 Windows 7 SP1](docs/images/verified-windows-7-system.png)

## 支持范围

补丁**不检查 CPU 型号、整机厂商、子系统 ID 或设备 ID**。随包 INF 包含：

- `DEV_1636`：Renoir；
- `DEV_164C`：Lucienne，包括已经验证的 Ryzen 5 5500U 等 Ryzen 5000 型号；
- `DEV_1638`：Cezanne，用于一批 Ryzen 5000U/H 与 Ryzen 5000G APU。

这三条安装路径使用同一个 `27.20.20911.1001` KMD，因此都是同一运行时 allocation 修复的候选设备。这并不代表列表中的设备都已经验证：当前只有上面的 5500U 实机完成验证。INF 能匹配只说明驱动包可以绑定设备，不保证内屏或外接输出路径一定正常。

## 修复原理

旧 Windows 7 KMD 把桌面主表面放到 Lucienne 上无法正确扫描输出的 aperture/GART segment，结果是驱动已启动、光标可动，但主画面全白。本补丁按分配语义把大尺寸主表面优先放到 CPU 可见的本地显存 segment，同时保留原路径作为回退。

实机日志中，Aero 的两个 `0x880000` 主表面能够在本地 segment 1 地址 `0xF400000000` 和 `0xF400880000` 之间稳定翻转。完整定位过程、二进制改动、字段偏移和运行证据见 [中文技术原理](docs/technical.zh-CN.md)；英文版见 [Technical notes](docs/technical.md)。

## 开发者从源码生成

仓库保留完整补丁器和钩子源码。源码生成器只接受原版 Radeon iCafe 21.11.1 Win7 x64 APU `amdkmdag.sys`：

- 版本：`27.20.20911.1001`
- 大小：`83,217,912` 字节
- SHA-256：`78D27F147E866E3636DCF36E17CCF3D3CE665B2AEC6EEE358F877CD387EE652C`

```powershell
python -m pip install -r requirements.txt
.\scripts\build.ps1 `
  -SourceDriver C:\path\to\original\amdkmdag.sys `
  -OutputDriver C:\path\to\amdkmdag-patched.sys
```

源码生成物未签名；普通用户直接使用 Release 安装包。

## 许可

本项目自有源码使用 MIT License。AMD 驱动及其他第三方组件的权利归各自权利人所有。
