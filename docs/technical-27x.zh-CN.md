# 归档：27.x Patch AE 技术原理

[English](technical-27x.md) · [当前 30.x 原理与现状](technical.zh-CN.md)

以下为 v1.0.0／27.x 历史记录，其中尺寸规则、地址与 hash 不适用于当前 30.x 发布。

本文说明这个补丁解决的具体故障、定位证据、二进制修改方式以及适用边界。它针对的是 AMD Windows 7 KMD 的主表面显存段选择，不是简单添加设备 ID。

## 1. 故障表现与边界

在实测的 Lucienne `DEV_164C` 上，旧版 Windows 7 驱动接管显示后会出现全白主画面，但硬件光标仍然可以正常显示和移动。现场证据逐步确认驱动已经能够：

- 识别并启动 GPU；
- 初始化内屏和显示时序；
- 运行 GFX、SDMA 与中断路径；
- 创建并更新桌面主表面；
- 使用独立的硬件光标平面。

对白屏时主表面 backing store 的采样也读到了正常变化的像素数据，而不是整块 `0xFF` 或空白缓冲区。因此故障不在“桌面没有渲染”，而在最后一步：显示引擎从错误的显存坐标读取主表面。

硬件光标属于独立平面，所以“白色主画面上仍有正常光标”并不矛盾。它恰好说明显示管线已经部分工作，而 primary plane 扫描输出失败。

## 2. 根因：segment 3 可以渲染，但不能正确扫描输出

Windows 7 的 VidMm 根据 KMD 在 `DxgkDdiCreateAllocation` 返回的 preferred/supported segment 信息放置分配。之后，`DxgkDdiSetVidPnSourceAddress` 把选中的 segment 和地址交给 KMD，用于编程 primary plane。

实机上与本补丁直接相关的两个 segment 是：

| 项目 | Segment 1 | Segment 3 |
| --- | --- | --- |
| 掩码 | `0x1` | `0x4` |
| 类型 | CPU 可见的本地显存段 | aperture/GART 路径 |
| 实机基址 | `0xF400000000` | 旧驱动默认使用的坐标 |
| Primary scanout | 正常 | 白屏 |

原驱动为主表面返回的 read/write supported mask 都只有 `0x4`，因此 VidMm 只能把它放到 segment 3。GPU 能够把桌面像素渲染进对应 backing store，但 Lucienne 的 DCN primary fetch 无法从旧 KMD 提交的这个 aperture/GART 坐标正确取图，于是面板看到全白。

补丁前后的数据流可以概括为：

```text
补丁前
GDI / DWM -> primary allocation -> segment 3 aperture/GART
                                      |
                                      +-> GFX 写入成功
                                      +-> DCN primary fetch 失败 -> 白屏

补丁后
GDI / DWM -> primary allocation -> segment 1 local
                                      |
                                      +-> GFX 写入成功
                                      +-> DCN primary fetch 正常 -> 可见桌面
```

## 3. 补丁实际改了什么

支持的基础文件是 Radeon iCafe 21.11.1 Windows 7 x64 APU 驱动：

- 文件版本：`27.20.20911.1001`
- 原始大小：`83,217,912` 字节
- 原始 SHA-256：`78D27F147E866E3636DCF36E17CCF3D3CE665B2AEC6EEE358F877CD387EE652C`
- PE ImageBase：`0x140000000`

生成器向 PE 末尾增加一个 `0x2000` 字节的可执行节 `.w7ad`，其中包含两个包装器：

1. `create_allocation_wrapper`：修改 allocation 的 segment 策略；
2. `setvidpn_capture_wrapper`：保留最后一次 SetVidPn 请求与计数，供开发阶段核对实际提交。

随后把原驱动注册回调时使用的两个函数指针改到新包装器：

| 注册位置 | 原回调 | 新目标 |
| --- | --- | --- |
| `0x140009BAE` | CreateAllocation `0x140029FE0` | 新节 `+0x000` |
| `0x140009CEE` | SetVidPnSourceAddress `0x14002F600` | 新节 `+0x200` |

包装器始终先调用原始 `CreateAllocation`。只有原函数成功后，才检查它返回的 allocation 记录。默认策略为：

```text
4 MiB <= Size <= 32 MiB
SupportedReadSegmentSet  包含 0x4
SupportedWriteSegmentSet 包含 0x4
```

命中后只改三个字段：

```text
record + 0x24  PreferredSegment       = 1
record + 0x28  SupportedReadSegments |= 0x1
record + 0x2C  SupportedWriteSegments|= 0x1
```

伪代码如下：

```c
status = OriginalCreateAllocation(device, args);
if (status >= 0) {
    for (allocation in args->Allocations) {
        if (allocation.Size >= 0x400000 &&
            allocation.Size <= 0x2000000 &&
            (allocation.ReadMask  & 0x4) != 0 &&
            (allocation.WriteMask & 0x4) != 0) {
            allocation.PreferredSegment = 1;
            allocation.ReadMask  |= 0x1;
            allocation.WriteMask |= 0x1;
        }
    }
}
return status;
```

这里没有删除 segment 3：原来的 `0x4` 仍被保留，掩码从 `0x4` 变成 `0x5`。也就是说 segment 1 被设为首选，原路径仍可作为 VidMm 的回退候选。

分配数量被限制为最多扫描 64 条，以避免损坏输入导致越界。最小/最大尺寸、local segment ID/mask 和 source mask 都是汇编期参数，不是硬编码的 CPU 型号判断。

## 4. 为什么基本桌面修好后，Aero 最初仍会白屏

第一版有效补丁只识别精确大小为 `0x870000` 的基本桌面主表面。它首次恢复了原生分辨率桌面，并记录到：

```text
原值：preferred=0, readMask=0x4, writeMask=0x4
新值：preferred=1, readMask=0x5, writeMask=0x5
提交：segment=1, address=0xF400000000
```

切换 Aero 后，DWM 创建的是 `0x880000` 双缓冲表面，精确尺寸规则没有命中，所以画面再次变白。

最终 Patch AE 不再识别某一个固定尺寸，而是使用“4–32 MiB 且原 read/write mask 都包含 segment 3”的分配语义。成功运行中记录到：

- 基本桌面主表面：`0x870000`；
- Aero 主表面：三块 `0x880000`；
- 实际使用 segment：1；
- 两个翻转地址：`0xF400000000`、`0xF400880000`；
- 180 秒记录内 SetVidPn 提交计数达到 1024；
- DWM 持续在两个本地表面之间翻转，画面与 Aero 均正常。

这组 A/B 结果同时证明了两点：segment 1 绕过方案本身有效；Aero 失败只是旧版过滤条件漏掉了 `0x880000` 表面。

## 5. eDP 状态保留

发布构建还包含一个独立的小修复：在 VA `0x141F95970` 把原入口字节 `48 89 4C 24 08` 改成 `C3 90 90 90 90`，让一段旧版启动清理函数直接返回。

实机对比表明，这段旧逻辑会提前关闭固件已经建立的内屏状态，表现为白屏之后背光熄灭。保留固件初始化的 eDP 状态，能让 KMD 完成自己的显示路径建立。这个修改解决的是内屏接管时序；segment 1 策略解决的是 primary surface 扫描地址，两者作用不同。

## 6. 为什么不按 CPU 或设备 ID 判断

钩子不读取 CPU 型号、整机厂商、subsystem ID、PCI device ID 或面板型号。它只根据 KMD 返回的 allocation 大小和 segment 能力做决定。

因此补丁逻辑并不只绑定 Ryzen 5 5500U。不过当前二进制生成器只接受一个精确的 `amdkmdag.sys` 构建，因为回调注册位置和内部结构偏移是版本相关的。要支持另一个 KMD 版本，需要为那个版本建立并审查新的二进制 profile，不能只删除 SHA-256 检查。

INF 包含 Renoir `DEV_1636`、Lucienne `DEV_164C` 和 Cezanne `DEV_1638` 三条安装路径。它们加载同一个 KMD 映像，但 Cezanne 有独立的 INF 设置段，运行时也可能选择不同的 ASIC 专用代码。因此这三个 ID 都可以作为语义 allocation 钩子的候选设备，但目前完成实机验证的仍只有 Lucienne `DEV_164C`。

## 7. 可复现性与文件对应关系

| 对象 | SHA-256 |
| --- | --- |
| 原始 `amdkmdag.sys` | `78D27F147E866E3636DCF36E17CCF3D3CE665B2AEC6EEE358F877CD387EE652C` |
| 发布版已签名修复 SYS | `76A43F0416918EE1C57A9A34EDD5FE527FE8C746B108D2E264259A7D91FCFC36` |
| 去除证书并规范化 PE 字段后的补丁代码 | `0352C59A99C422BE20DFCC55EEFFAAC5222A1C78956B59FB80A5451288C3E1FE` |
| v1.0.0 一键安装包 | `1EF4E4F35DA95116A9975BAF33FCB7B34643392E2C9CBF8ACAFB4D036352062D` |

发布版签名文件去除 Authenticode 证书表并规范化 PE checksum/security-directory 后，与已经实机证明成功的 Patch AE 代码逐字节相同。

源码对应关系：

- [`src/aero_local_segment_hooks.S`](../src/aero_local_segment_hooks.S)：CreateAllocation/SetVidPn 包装器和 segment 策略；
- [`src/patch_driver.py`](../src/patch_driver.py)：PE 校验、增加节、eDP 修改和回调重定向；
- [`scripts/build.ps1`](../scripts/build.ps1)：源码构建入口；
- [`tests/check_hook_blob.py`](../tests/check_hook_blob.py)：钩子结构与关键字段检查；
- [`scripts/build_normal_installer.ps1`](../scripts/build_normal_installer.ps1)：发布安装包构建。

## 8. 已验证结论

在 Lenovo 82LM / Ryzen 5 5500U / Lucienne `DEV_164C` / Windows 7 SP1 x64 / 1920×1080 eDP 内屏上：

- AMD KMD 正常接管设备；
- 主表面从 segment 3 改为 segment 1 后，基本桌面正常；
- 扩展过滤范围后，Aero/DWM 双缓冲扫描输出正常；
- 硬件光标、窗口移动和透明合成均可见。

这证明本项目修复的是旧版 KMD 与新一代 APU 显存段/扫描输出语义之间的具体不兼容，而不是靠 INF 强行识别设备。
