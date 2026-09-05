# 技术原理：30.x 元数据规则与跨机结果

[English](technical.md) · [原 27.x Patch AE 实现](technical-27x.zh-CN.md)

## 改动位置

当前研究基线为 amdkmdag.sys 30.0.13044.14002。原定位与 Patch AD/AE 基于 27.x；30.x 是后续移植，不能共用回调地址。

    CreateAllocation → 返回分配元数据 → 调整允许段／首选段
    → VidMm 放置分配 → SetVidPnSourceAddress(segment, address, handle)
    → 显示引擎扫描主表面

补丁调整分配策略，不是添加设备 ID，也不伪造模式协商成功。已测白屏路径的主表面落在 segment 3；改放 segment 1 后，桌面和 Aero 可见。光标是独立平面，因此仍可能在白屏上正常显示。

PrimaryAddress 必须结合 PrimarySegment 和 segment 描述解释，不能把 0xFF… 显示地址直接当作 CPU 物理地址读取。

## 七字段匹配替代尺寸兜底

原 4–32 MiB 规则在第一台 5500U 上有效，但存在两个问题：

- 1024×768 DWM 主表面约 0x310000，800×600 可为 0x240000，均低于 4 MiB。
- 1366×768 的其他分配也可能为 0x420000，进入旧规则范围，却不是 DWM 主表面。

30.x 两机桌面证据对应同一组合：

| 字段 | 原值 |
|---|---|
| Flags | 0x18080 |
| PrivateDriverDataSize | 0x2F8 |
| Alignment | 0x10000 |
| PreferredSegment | 3 |
| SupportedReadSegmentSet | 4 |
| SupportedWriteSegmentSet | 4 |
| EvictionSegmentSet | 4 |

    status = OriginalCreateAllocation(device, args);
    if (NT_SUCCESS(status)) {
        for_each_bounded_allocation(a) {
            if (a.Flags == 0x18080 && a.PrivateSize == 0x2F8 &&
                a.Alignment == 0x10000 && a.Preferred == 3 &&
                a.ReadMask == 4 && a.WriteMask == 4 && a.EvictionMask == 4) {
                a.Preferred = 1;
                a.ReadMask |= 1;
                a.WriteMask |= 1;
            }
        }
    }
    return status;

原 segment 3 仍保留在 Read/Write=5 中；不改 eviction mask、返回码、模式参数或 allocation flags。
匹配不读 CPU ID、分辨率或 private buffer 的宽高字段。实验包装器仍有每次最多64条、0.5–64 MiB 的遍历边界，不是无限尺寸支持。

## 5825U 的高分辨率为何之前不能切换

完整 Create 环形日志推翻了早先“1366对象根本没有创建”的判断。旧 reader 只导出后续被 Set 匹配的对象，缺失记录不能证明没有 Create。

| 1366×768 对象 | 大小 | v14 | v15 |
|---|---|---|---|
| CpuVisible＋Cached，Flags 0x5 | 0x420000 | 被尺寸兜底强制 | 保持原策略 |
| CpuVisible/Swizzled，Flags 0x18081 | 0x420000 | 被尺寸兜底强制 | 保持原策略 |
| DWM，Flags 0x18080／private 0x2F8 | 0x430000 | 未进入成功模式 | 七字段规则放入 segment 1 |

v15 只把 RVA 0x4D2917F 的 72 42 改为 EB 42，关闭尺寸兜底；七字段规则与遥测不变。
Canon 的 5825U 随后从1366×768 APPLY失败变成成功，CCD确认源模式并维持约9秒。
采集结束后，Canon另行确认1080p和1080p100Hz正常；这两项是测试者反馈，不声称已包含在该90秒日志中。

单字节对照支持“旧宽泛规则破坏了模式切换”的因果判断，但尚未分别确定移动0x5与0x18081各自触发的内部失败条件。

## Win7 登录／锁定为什么仍白

5500U 的120秒会话采样：

| 时刻 | 实际提交对象 | 结果 |
|---|---|---|
| 桌面 | 0x18080／0x2F8，segment 1 | 正常 |
| 第12.402秒锁定 | 0x18081／0x1E4，大小0x870000，segment 3 | 用户观察到白屏 |
| 第81.744秒回桌面 | 回到DWM对象，segment 1 | 恢复正常 |

锁定期间34次快照保持同一segment 3对象，分辨率和目标时序一直为1080p@60，Set返回成功。
这不是分辨率突然变化，也不能用“Aero正常”推导“登录界面正常”。

给5500U增加第二类匹配的v16仅是本机对照实验，尚未收到结果，未作为通用版推广。
Canon当前反馈登录正常；其早期v5曾因批量移动0x18081而黑屏，当前正常v15不动。

## 适用边界

- **纯 UEFI 不支持。** 5500U使用无VGA仲裁的FlashBootPro时曾有分辨率但无Aero，带仲裁出现Code43。扫描表面修复不等于补齐固件/VGA初始化。
- 成功环境：5500U／Win7／Legacy Support＋UEFI First；5825U／Win8.1／CSM。Win8.1手动安装成功不等于本一键EXE支持Win8.1。
- 4600G有失败反馈；5850U／L14蓝屏仍未解决。
- 相似APU可以沿元数据规则迁移，但仍依赖KMD布局、段定义、固件初始化与输出路径；同样白屏不保证同根因。

## 发布与源码

v1.1.0沿用原APU底包，替换为本次提供的签名30.x SYS；不修改签名文件，不安装用户态采集器。
src/中的原始生成器仍对应27.x；历史地址、eDP补丁和hash见[归档文档](technical-27x.zh-CN.md)。
一键包构建入口：[scripts/build_normal_installer.ps1](../scripts/build_normal_installer.ps1)。
