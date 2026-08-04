# 穿行测试（通用版）
> v29 — 2026-07-13 | 用已有知识库，不重新发明

## 你面对的代码库

**这个仓库不是标准 OpenWrt/Linux。WiFi 和硬件加速来自 MediaTek 有源码。**

| 你以为的 | 实际 |
|---------|------|
| WiFi 用 `iw` 或 `nl80211` | 用 `iwpriv`（私有 ioctl） |
| 配置改 `/etc/config/wireless` | 改 `.dat` 文件，UCI 到 dat 是单向的 |
| 驱动读 DTS 的 `nvmem-cells` | 闭源驱动不读这些 |
| 网络走 mac80211 标准路径 | 走 WED DMA 硬件搬运 |
| 驱动入口是 `module_platform_driver` | 纯 PCI probe |

**驱动堆叠顺序（从下到上）：**
```
mt_wifi_cmn.ko → mtk_warp.ko → mt_wifi.ko → mtk_hwifi.ko → mtk_pci.ko + mtk_wed.ko + mt7992.ko
```

**关键事实：**
- 没有 mac80211。不要在标准路径上分析。
- 同名文件有多个副本。mt7992.c 有4份。
- 驱动注释可能只针对 probe 阶段，运行态含义不同。
- 验证三层：文件存在 → 行号匹配 → 逻辑准确。

**验证方法：**
1. `grep -rn "函数名" package/mtk/drivers/` 定位文件
2. 确认是定义（有返回类型+参数列表）还是调用
3. 读函数体确认行为

## 已有知识库（必读）

**在开始分析前，先读这些文档，它们已经包含了你需要的逆向成果：**

1. `/home/rz/Openwrt Developer/0621V2-mt798x-6.6-mtwifi/docs/03-知识文档使用指南.md` — 心智模型
2. `/home/rz/Openwrt Developer/0621V2-mt798x-6.6-mtwifi/docs/05-research/` 下与你分析的文件相关的所有文档

**这些文档不是"参考"——它们是前人逆向90万行代码的成果。先读文档，再读代码。**

## 任务

对 `/home/rz/Openwrt Developer/0621V2-mt798x-6.6-mtwifi/package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c` 执行穿行测试。

### 步骤

1. **读已有知识**：读 0511（AP模块深度）第2.11节，里面已经有 ap_qload.c 的分析。先读这个。
2. **从业务入口出发**：找到 ap_qload.c 的业务入口（外部调用它的代码），理解它在系统中的位置。
3. **追踪关键路径**：只追有业务意义的调用链（如QBSS_LoadAlarm中发Deauth的路径），不追所有函数。
4. **每个异常记录**：函数+行号→异常类型→终点状态→业务影响。

### 产出

写入 `/home/rz/Openwrt Developer/0621V2-mt798x-6.6-mtwifi/tmp/ai-sessions/追溯库/ap_qload-v29-穿行测试报告.md`

```
## 已有知识库摘要（引用0511第2.11节结论）
## 业务入口分析
## 关键路径追踪（仅追有业务意义的调用链）
## 异常记录
## 汇总
```

## 边界条件

- 允许：读任何源码文件、读05-research文档、写产出文件
- 不允许：git操作、修改源码
