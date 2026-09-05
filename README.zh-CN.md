# Win7 AMD APU 白屏修复

[English](README.md)

修复部分 AMD APU 在旧版 Windows 驱动接管后出现的白屏，恢复硬件加速桌面与 Aero。

## 安装

**纯 UEFI 不支持。需要 CSM／Legacy 初始化；FlashBootPro 不能替代这一步。**

1. 下载 [Win7-AMD-APU-Fix-v1.1.0.exe](https://github.com/hrx114514x/win7-amd-apu-scanout-fix/releases/download/v1.1.0/Win7-AMD-APU-Fix-v1.1.0.exe)。
2. 双击，按 AMD 安装向导完成安装。
3. 重启。

一键入口仅限 **Windows 7 x64**。沿用原 Radeon iCafe APU 底包，换入签名 amdkmdag.sys 30.0.13044.14002，不是整套 AMD 软件升级。不安装采集器，不开启测试模式。[旧版 v1.0.0](https://github.com/hrx114514x/win7-amd-apu-scanout-fix/releases/tag/v1.0.0) 保留。

## 已成功机器与剩余问题

| 机器 | 环境 | 当前结果 |
|---|---|---|
| 联想小新 Air 14ALC 2021／82LM，Ryzen 5 5500U（DEV_164C） | Win7 SP1 x64，Legacy Support＋UEFI First | Aero、1080p 桌面及低分辨率切换正常；当前 30.x 通用规则仍有登录／锁定白屏 |
| 零刻 Ryzen 7 5825U（DEV_15E7），Canon 测试 | Win8.1 x64，CSM，手动安装 | Aero、720p、1366×768 正常；测试者确认 1080p、1080p 100Hz 和登录界面正常 |

表中是项目实测与测试者反馈，不等于本 EXE 支持两种系统。5500U 登录修复对照版尚待验证，未作为通用版发布。4600G 有失败反馈；5850U／L14 蓝屏仍未解决。相同 CPU 或白屏外观不保证相同根因。

## 更新后的规则

旧版按 **4–32 MiB** 范围移动分配，会漏掉低分辨率 DWM 主表面，也可能误改模式切换对象。

当前规则在原 CreateAllocation 成功返回后识别七字段组合：

    Flags=0x18080  PrivateSize=0x2F8  Alignment=0x10000
    Preferred=3   Read=4   Write=4   Eviction=4

仅对该类主表面设 Preferred=1、Read|=1、Write|=1，并关闭旧尺寸兜底。实际桌面提交由 segment 3 转为 segment 1，不按 CPU 型号或分辨率写特例。

这解决了 5825U 的高分辨率切换。Win7 登录／锁定使用另一类 0x18081／0x1E4 表面，不能直接视为同一条已修复路径。

[完整原理与 A/B 证据](docs/technical.zh-CN.md) · [原 27.x Patch AE 文档](docs/technical-27x.zh-CN.md)

## 源码与安装范围

src/ 中原补丁生成器面向 27.20.20911.1001；30.x 规则见技术文档。回调地址和结构布局与 KMD 构建绑定，不能直接跨版本套用二进制补丁。

随包底包的 INF 绑定范围不变，包括 DEV_1636／DEV_164C／DEV_1638；其他设备 ID 需要对应 INF。INF 能安装不代表显示、锁屏或引导路径已验证。

修复与定位由本项目完成，签名由 [CanonKong](https://winraid.level1techs.com/u/canon-kong/summary) 协助。
自有源码采用 MIT License，AMD 等第三方组件权利归原权利人。
