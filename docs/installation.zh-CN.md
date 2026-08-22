# 安装

普通用户只需运行 Release 中的 `Win7-AMD-APU-Fix-v1.0.0.exe`，按 AMD 安装程序完成安装，然后重启 Windows。

安装包使用正常模式可加载的已签名修复驱动：

- 不要求 Test Mode；
- 不修改 BCD；
- 不要求手工替换 `amdkmdag.sys`；
- 不限制某一个 CPU 型号。

已验证机型为 Ryzen 5 5500U / Lucienne `DEV_164C`。Renoir `DEV_1636` 与其他使用同一驱动构建的 Lucienne 设备可以尝试。

如果安装后无法正常显示，进入安全模式，在设备管理器卸载 AMD 显示驱动。

从源码生成的 `amdkmdag.sys` 没有签名，只用于继续开发；普通用户应使用 Release 安装包。
