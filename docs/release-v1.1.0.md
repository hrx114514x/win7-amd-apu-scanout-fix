# v1.1.0 — 签名驱动一键安装包

下载 **Win7-AMD-APU-Fix-v1.1.0.exe**，双击后按 AMD 安装向导完成安装，再重启 Windows。

- 沿用 v1.0.0 的一键安装流程和 Radeon iCafe APU 底包。
- 换入本次提供的签名 `amdkmdag.sys 30.0.13044.14002`；SYS 不修改、不重签。
- 不安装实验采集器，不自动开启测试模式。
- **Windows 7 x64；需要 CSM／Legacy，纯 UEFI 不支持。**
- 保留 v1.0.0 旧发布。

当前规则按七字段元数据识别 DWM 主表面，优先放入 segment 1，关闭旧 4–32 MiB 尺寸兜底。

- 5500U／联想82LM／Win7：Aero及桌面模式正常；登录／锁定白屏仍在处理。
- 5825U／零刻／Canon的Win8.1手动测试：Aero、1080p及1080p100Hz成功，登录正常。本EXE不支持Win8.1。

[当前状态](https://github.com/hrx114514x/win7-amd-apu-scanout-fix/blob/main/README.zh-CN.md) · [技术原理](https://github.com/hrx114514x/win7-amd-apu-scanout-fix/blob/main/docs/technical.zh-CN.md)
