# 安装与恢复

## 1. 适用现象

优先考虑同时满足以下特征的机器：

- Windows 7 能进入桌面或能在基本 VGA 下启动；
- 旧 AMD KMD 可以匹配并启动核显；
- 驱动接管后白屏、黑屏或主画面错误，但硬件光标可能仍正常；
- 原始 `amdkmdag.sys` SHA-256 与 README 中的支持 profile 完全一致。

如果连驱动加载、固件、PCI 资源或显示连接识别都失败，本补丁不是对应修复。

## 2. 必须准备的恢复条件

至少满足一种：

- 可丢弃的 Windows 7 VHD/克隆；
- 能从另一套 Windows 离线挂载并恢复 `amdkmdag.sys`；
- 安全模式或基本 VGA 启动可用；
- 已验证的自动恢复脚本。

保留原始驱动的离线副本。不要把第一次试验放在唯一系统上。

## 3. 生成补丁

```powershell
python -m pip install -r requirements.txt
.\scripts\build.ps1 `
  -SourceDriver C:\input\amdkmdag.sys `
  -OutputDriver C:\output\amdkmdag-patched.sys
```

生成器会拒绝错误哈希和错误 PE 布局，并输出结果 SHA-256。修改会使原始 AMD Authenticode 签名失效，因此输出文件是未签名状态，必须选择下述一种有效加载方式。

## 4. 驱动签名和加载方式

补丁生成器不检查、限制或修改 Windows 的测试模式。它只是移除了已经失效的 AMD 原签名并输出未签名文件；选择哪种合法加载方式由使用者决定。

Windows 7 x64 默认要求内核驱动具有可验证的签名，可选方式包括：

1. **测试证书 + 测试模式**：最容易自行完成，也适合持续测试。使用自己的测试证书签名，让实验 Win7 信任该证书，再启用 `TESTSIGNING`。副作用是桌面出现 Test Mode 水印。这是本项目的默认推荐路线，但不是补丁的强制条件。
2. **受 Windows 7 Code Integrity 信任的正式发布签名**：具备符合 Windows 7 要求的合法代码签名证书和签名链时，可以在正常模式加载，不需要 Test Mode。本项目不持有也不分发这种证书或私钥。
3. **启动时按 F8 选择“禁用驱动程序签名强制”**：只对本次启动有效，重启后失效，适合临时验证，不适合长期使用；PnP 安装阶段仍可能需要管理员确认。
4. **连接内核调试器**：开发调试环境可用，不是普通用户安装方案。

不要分享证书私钥，也不要从随机压缩包导入不受信任的根证书。本项目不要求第三方 DSE 绕过工具，也不会修改 EFI、引导加载器或系统 Code Integrity 文件。

微软官方依据：[Test Signing](https://learn.microsoft.com/windows-hardware/drivers/install/test-signing) 与 [Driver Signing Policy](https://learn.microsoft.com/windows-hardware/drivers/install/kernel-mode-code-signing-policy--windows-vista-and-later-)。

## 5. 离线部署

关闭目标 Windows 7 后，从另一套系统挂载其分区或 VHD：

1. 备份 `Windows\System32\drivers\amdkmdag.sys`；
2. 将签名后的补丁文件复制为同名文件；
3. 确认目标服务仍按需启动；
4. 确认文件系统不是 Dirty，再卸载镜像；
5. 第一次启动保持恢复路径可用。

不要在目标驱动正在运行时直接替换。

## 6. 第一次验证

观察以下顺序：

1. 驱动接管时内屏是否保持点亮；
2. 分辨率是否切换到原生值；
3. 基本主题桌面是否完整可见；
4. 窗口拖动是否正常；
5. 切换 Aero 后透明合成是否正常；
6. 保持运行数分钟，排除自动重启、花屏和显示恢复循环。

一次成功只能证明当前组合可用。请保留原始/补丁哈希、硬件 ID 和可见结果，提交到项目 Issue。

## 7. 回滚

若白屏或无法启动：

1. 使用安全模式、基本 VGA 或另一套系统启动；
2. 离线恢复备份的原始 `amdkmdag.sys`；
3. 必要时将 AMD 显示服务设为禁用，先恢复基本 VGA；
4. 检查目标卷是否 Dirty；异常断电后只修目标实验卷，不要误修其他磁盘。

本项目不会自动修改 EFI、BCD、BIOS 或分区。
