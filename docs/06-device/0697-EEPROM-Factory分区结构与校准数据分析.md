# 0697 - EEPROM Factory 分区结构与校准数据分析（整合版）

> 对象: `ImmortalWrt.mtd2.factory (2).bin` (4MB, TL-7DR7230 v2)
> 方法: xxd dump + python struct解析 + 模板diff + 源码对照 + 启动日志交叉验证
> 最终更新: 2026-07-02
>
> 本文档已整合原四份补充（supplement 1-4）。
>
> **2026-07-02 第一轮更正（第十三节）**：第十节的"运行时覆盖"分析和第十二节的
> "删除 rtmp_ee_load_from_bin"修复，经源码复查和 5 份 factory 逐字节验证，
> **前提假设已被推翻**。`rtmp_nv_init` 因 MTD 分区名大小写不匹配（驱动硬编码
> `"Factory"` vs OpenWrt DTS `"factory"`）从未成功从 flash 读取工厂数据，
> `rtmp_ee_load_from_bin` 是驱动唯一的 EEPROM 数据来源。删除它将导致 WiFi
> 完全无校准数据。详见第十三节。
>
> **2026-07-02 第二轮更正（第十三节 13.2/13.3/13.5/13.7）**：第一轮更正中
> 对驱动加载文件路径的判断有误——搜索 `request_firmware` 无结果后错误得出
> "e2p 驱动不读取"的结论。实际 MTK 闭源驱动使用 `RtmpOSFileOpen` 做文件 I/O，
> `fgBinMode=TRUE` 路径返回 `/lib/firmware/e2p`。0696 实机诊断 CRC16=0x1234
> 确认 EEPROMImage 已包含工厂产线 ATE 校准数据。SKU BIN 文件（`MT7992_...bin`）
> 仅在 fgBinMode=FALSE 备用路径中使用。方案 A（覆盖 BIN 文件）基于错误前提，
> 已废弃。详见第十三节更正后的 13.2/13.3/13.5/13.7。
>
> 阅读路径：查数据布局 → 第一至九节。查运行时分析（注意第十/十二节前提已推翻，
> 第十三节含两轮更正）→ 第十至十三节。注意第十三节 13.2/13.3/13.5/13.7 已更正，
> 旧版"方案 A/B/C"中 A 和 C 已废弃。

---

## 一、分区三层布局

```
偏移                  大小      内容                        来源
────────────────────────────────────────────────────────────
0x000000-0x001DFF     ~7.5KB    MTK EEPROM Header          SDK模板
0x001E00-0x1DFFFF     ~1.87MB   全 0xFF                   DPD/Group Cal预留
0x1E0000-0x1E05AD     ~1.5KB    TP-Link M1CT ODM块        产线烧录
0x1E05AE-0x3FFFFF     ~2MB      全 0xFF                   未使用
```

模板文件: `package/mtk/drivers/mt_wifi7/src/bin/mt7992/rebb/MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` (7680B)

---

## 二、模板对比分析

模板与 factory bin 逐字节对比（前 7680 字节），发现 431 处差异，分为 8 类：

### A. CRC16 (0x01FE)
```
模板: 0000 → factory: 3412 (CRC16=0x1234 LE)
```
模板不包含 CRC。产线工具烧录后计算写入。

### B. 天线/射频微调 (0x0199, 0x019F, 0x01A7)
产线根据实际硬件微调天线 stream 配置。

### C. Per-Chain Gain 校准 (0x044D-0x0455)
gain 值单位约 0.5dB。各 chain 差异反映了 PA 实际增益不一致。

### D. 扩展天线配置 (0x0A30-0x0A39)
模板中天线配置为 2T 基础值，产线改为全 4T (0x06)。

### E. TX_DNL 校准 (0x0B00-0x0B13, 0x0B91-0x0BAA)
DNL (Differential Non-Linearity) = PA 非线性补偿。产线 ATE 测试写入。

### F. Per-Channel TX Delta (0x0F27-0x0F41)
TP-Link 将 5G 高频段 delta 下调约 5.5dB (0x1B→0x10, 0x1F→0x14)。

### G. iCal 目标偏移 (0x1251-0x1280)
`adie_def_7979` ee_kfree_def 的 eeprom merge 目标。产线写入部分基础值，
但缺少完整 iCal 数据（需从 efuse 加载，efuse 不可用）。

### H. TX Power 表 (0x1300-0x135C, 0x1400-0x1549, 0x1678-0x16B3)
最大差异区域——模板大部分为零，factory 有完整 per-rate per-chain 数据。

---

## 三、天线与射频配置

### 3.1 拆机验证

PCB 丝印:
```
5G 端口:  J55 J54 J53 J51 J2452(共用)
2.4G端口: J21 J22 J23      J2452(共用)
```

J2452 通过 diplexer 同时服务 2.4G T/R 和 5G RX (beamforming extra receive)。

总物理天线: 4(2.4G独占) + 4(5G独占) + 1(共用) = **8 根**

### 3.2 EEPROM 编码 (mt7992.h:87-121)

```
0x190=0x11: Band Select → B0=2.4G, B1=5G, B2=无
0x191=0x20: TX_B0(bit3:5)=4, Band2=无
0x192=0x05: TX_B1(bit0:2)=5, TX_B2=0
0x193=0x2c: RX_B0(bit0:2)=4, RX_B1(bit3:5)=1
0x194=0x20: RX_B2=0, Stream_B0(bit3:5)=4
0x195=0x04: Stream_B1(bit0:2)=4, Stream_B2=0
```

解码:
- B0 (2.4G): TX=4, RX=4, Stream=4 → **4T4R**
- B1 (5G): TX=5, Stream=4, RX_B1=1 → **4T5R**
  - TX_B1=5: 4 数据发射 + 1 beamforming sounding 端口
  - RX_B1=1 + Stream_B1=4 = 5R total
  - 第 5 条 RX 是 J2452 diplexer 共用

### 3.3 逻辑链 → 物理天线映射

```
2.4G TX(4): J21, J22, J23, J2452
2.4G RX(4): J21, J22, J23, J2452
5G  TX(4): J51, J53, J54, J55
5G  RX(5): J51, J53, J54, J55, J2452(共用)
```

---

## 四、Pre-Cal 与 DPD 状态

### 4.1 源码确认 (mt7992.h:273-281)

```c
#define PRECAL_INDICATION_BYTE 0x1A5

enum PRECAL_INDICATION_BIT_OFFSET {
    GROUP_PRECAL_INDN_BIT = 0,  // Group Cal
    GROUP5G_PRECAL_INDN_BIT,    // Group Cal 5G
    GROUP6G_PRECAL_INDN_BIT,    // Group Cal 6G
    DPD2G_PRECAL_INDN_BIT,      // DPD 2.4G
    DPD5G_PRECAL_INDN_BIT,      // DPD 5G
    DPD6G_PRECAL_INDN_BIT       // DPD 6G
};
```

Factory bin 0x1A5 = **0x00** → 全部 6 个 bit = 0。

`mt7992.c:568-570` 检查 `(doCal1 & (1 << DPD5G_PRECAL_INDN_BIT))` 等位，全零则走 DoCAL(0)。

### 4.2 DPD Channel Count 表 (0x0800-0x098F)

每 8 字节一个条目，49 个非零条目。LE32 解码值 0x20(32) 和 0x30(48)。

**之前误读为 flash offset 0x22000/0x23000——已推翻。**

0x20=32 对应 2.4G channel 数量，0x30=48 对应 5G channel 数量。
这是 **DPD channel count 表**，不是 flash 偏移。

### 4.3 结论

DPD 数据未烧录在 factory 分区中。iCal efuse 数据不可用 (`efuse_probe=0`)。
两种固件（闭源未硬编码 SKU 和 0621V2 硬编码 BE7200）表现完全一致：DPD 都不加载。

---

## 五、M1CT ODM 块 (0x1E0000)

### 5.1 块头

```
+0x00: "M1CT"                     Magic
+0x04: 0x0598 (1432)             Version
+0x06: 0x0001                    Flags
+0x08: 8C70A7AA07D4207F          Device UID (非 MAC/SN 派生, 6种哈希尝试失败)
+0x10: 699C64324502D82E          Unknown (同上)
```

### 5.2 TLV 链 (Big-Endian, 从 +0x18 开始)

| Type | Len | 偏移 | 内容 |
|------|-----|------|------|
| 0 | 6 | +0x1C | MAC = F8:CE:21:50:1A:97 |
| 1 | 8 | +0x26 | 全零 (WLAN MAC offset) |
| 2 | 20 | +0x32 | RSA/SHA 签名 |
| 3 | 16 | +0x4A | 密钥哈希 |
| 4 | 128 | +0x5E | 保留 |
| 5 | 256 | +0xE2 | 设备证书 ASCII hex (128B binary) |
| 6 | 192 | +0x1E6 | {} JSON 预留 |
| 7 | 512 | +0x2AA | {} JSON 预留 |
| 20 | 256 | +0x4AE | 保留 |

### 5.3 序列号

`125A044002621` 在 factory 分区中搜索了 8 种编码（ASCII/hex/reverse/null-terminated/子串），
全部未找到。可能在 `product-info` 分区或仅印刷在机身标签。

---

## 六、Chain-to-Band 推理

### 6.1 物理原理

| 因素 | 5G | 2.4G |
|------|-----|------|
| 自由空间损耗 | 比 2.4G 多 6-7dB | 低 |
| PA 天然增益 | 低 | 高 |
| 法规功率上限 | 20-33dBm (视子频段) | 20dBm (ETSI) |
| 所需 eeprom 补偿 | 正补偿拉高 | 压低 |

### 6.2 数据对比

```
Chain 0 @ 0x1300: 29 nonzero, -127 to +39 → -63.5 to +19.5 dB
Chain 1 @ 0x1340:  9 nonzero, -127 to -60 → -63.5 to -30.0 dB
Chain 2 @ 0x1380:  0 nonzero
Chain 3 @ 0x13C0:  0 nonzero
```

### 6.3 两种假设

**假设 A: Chain 0=2.4G, Chain 1=5G**
- Chain 0=+19dB → 2.4G 被拉高 19dB，不合理（法规限值，不应拉高）
- Chain 1=-30~-63dB → 5G 被大幅压低，不合理（需要补偿路径损耗）

**假设 B: Chain 0=5G, Chain 1=2.4G**
- Chain 0=+19dB → 5G 补偿路径损耗 + 额外 margin，合理
- Chain 1=-30~-63dB → 2.4G 压低到法规限值，合理
- Chain 0 条目多 (29 vs 9) → 5G 有更多速率组合，合理

**结论: 假设 B 成立。Chain 0=5G baseline, Chain 1=2.4G baseline。**

### 6.4 重要修正

Chain baseline 值 + per-rate delta ≠ 绝对发射功率。
实际计算链: `寄存器 base_power + chain_baseline + per_rate_delta + per_channel_delta`
eeprom 只存储 offset/delta，base power 在 PA 寄存器或 efuse 中。

---

## 七、校准数据区

### 7.1 TX_DNL 校准 (0xAFC, 632B)

158 条目，每条目 4 字节 = 2×int16 (频率偏移 + DNL 值)。
2.4G DNL 约 -17, 5G DNL 约 -3 到 -10。

### 7.2 Per-Chain TX Power 基准 (0x1300-0x13FF)

4 chain × 64B，值域 -127 到 +39 (0.5dB 步进)。
双频设备只用了 Chain 0(5G) 和 Chain 1(2.4G)，Chain 2/3 留给 5G-high/6G。

### 7.3 Per-Rate TX Power Delta (0x1400-0x16B4)

~692 字节，每字节 0.5dB 步进，参考点 0xC0=0dB。
覆盖 legacy+HE+EHT 全部速率。5G 速率 per-rate 压低大于 2.4G。

**Factory-Specific Per-Chain Tuning (0x1670-0x16B4)**:
模板全零，factory 有 54 字节专有数据。per-chain per-rate 微调，产线 ATC 写入。

### 7.4 TSSI 温度补偿 (0x0DB0-0x0E96)

**之前误读为 IEEE 754 float (97.0)——已推翻。**

实际为 16-bit 定点格式（2 字节一个值，4 字节对齐）。
同一值重复两次（0x42C2=17090, 17090/512=33.4）。
精度约 1/512。per-chain per-temp 的 PA 增益温度补偿。

### 7.5 Per-Channel TX Delta (0x0F00-0x0FB0)

8-bit signed，每字节 0.5dB 步进。按频段组织：
- 2.4G: 小范围波动 (PA 频率响应平坦)
- 5G-low (36-64): -41 到 +20 (PA 效率差异大)
- 5G-high (149-165): -41 到 +21 (法规 + PA 特性)

### 7.6 功率等级表 (0x1BC0-0x1BD0, 32B)

**之前误读为"法规功率限制"和"4×U-NII 映射"——已修正。**

B0(2.4G) 和 B1(5G) 各 16 字节，**共享相同的结构**：

```
B0(2.4G): 15 127 127 127  17 17 16 12   0 127 127 0  17 12  0  0
B1(5G):   15 127 127 127  17 17 10 12   0 127 127 0  17 10  0  0
                               ^^                         ^^
                           DFS -6dB                  DFS -2dB
```

编码规则:
- 0x7F(127) = 全功率/无限制
- 0x00(0) = 禁用
- 其他值 = dBm 限制值

**两表只有 offset 6 和 offset 13 不同**:
- offset 6: B0=16dBm, B1=10dBm (差 6dB) → 5G DFS 降功率
- offset 13: B0=12dBm, B1=10dBm (差 2dB) → 5G 第二 DFS 点降功率

这是**共享的 16 级功率等级表**，不是频段映射表。每个信道通过驱动内部索引指向某级。

中国 5G DFS 要求（U-NII-2A CH52-64 和 U-NII-3 CH149-165）在 eeprom 中表现为
offset 6 和 offset 13 的 10dBm 保守值——CAC 60 秒监听和雷达检测期间的统一降功率策略。

2.4G 没有 DFS，offset 6=16dBm 和 offset 13=12dBm 来自不同 regulatory domain
（FCC/ETSI）的交集限制（如 ETSI CH12-13 功率限制 10-12dBm）。

### 7.7 其他表

**扩展天线配置 (0x0A30)**: 80/7F bitmask/complement 配对，per-chain 天线选择。

**TSSI 阈值 (0x0AB0)**: per-chain TSSI 上下限，0x80=-128=min, 0x12=18=max。

**Per-Chain Gain (0x16F0)**: 144B 模板数据，0.5dB 步进编码，per-chain 宽带增益补偿。

**0x1B90 信道索引 (32B)**: 
值域 10-17。不是法规表索引（含值 17 超出 16 范围）。
可能是 TSSI 校准条目索引或 DNL 频率组索引。源码中未找到直接解码逻辑。
**此项仍不确定。**

---

## 八、源码对照清单

### 8.1 明确定义的偏移

| 偏移 | 宏名称 | 源文件:行号 |
|------|--------|-------------|
| 0x04/0x0A | `EEPROM_BAND0/1_MAC0` | mt7992.h:75,79 |
| 0x190-0x195 | `EEPROM_ANTENNA_CFG_OFFSET_[0-5]` | mt7992.h:87-117 |
| 0x1A5 | `PRECAL_INDICATION_BYTE` | mt7992.h:273 |
| 0x308/0x380 | `TSSI_CAL_2G/5G_EEPROM_OFST` | mt7992.h:172-173 |
| 0xAFC | `TX_DNL_CAL_EEPROM_OFST` | mt7992.h:174 |
| 0x1830 | `RX_GAIN_CAL_EEPROM_OFST` | mt7992.h:175 |
| 0x1E00 | `CAL_PRE_CAL_SIZE_OFFSET` | mt7992.h:285 |

### 8.2 结构体

**_kfree_def** (mt_fmac.h:280-283): iCal efuse→eeprom 偏移映射。
**_prek_ee_info** (cmm_chip.h:846-886): DPD/Group Cal flash 偏移和大小。

### 8.3 可重现计算方法

| 分析项 | 原始hex | 计算 | 结果 |
|--------|---------|------|------|
| MAC(真实) | f8 ce 21 50 1a 97 | M1CT BE TLV Type0,Len6 | F8:CE:21:50:1A:97 |
| CRC16 | 34 12 | LE uint16 = 0x1234 | CRC16=0x1234 |
| 天线 TX_B0 | 0x20 | (0x20>>3)&0x7 = 4 | 4T |
| 天线 TX_B1 | 0x05 | 0x05&0x7 = 5 | 5端口(4T+sounding) |
| TX_DNL | f6 00 fd 00 | LE int16: 246, 253 | DNL offset pair |
| TSSI温度 | 42 c2 | 16-bit定点 17090/512 | 33.4 (参考值) |
| Per-rate delta | C8 | (0xC8-0xC0)×0.5 | +4.0dB |
| Per-rate delta | 81 | (0x81-0xC0)×0.5 | -31.5dB |
| Per-channel delta | D7 | signed int8: -41×0.5 | -20.5dB |
| Chain baseline | 26 | signed int8: 38×0.5 | +19.0dB |
| Chain baseline | 81 | signed int8: -127×0.5 | -63.5dB(禁用) |
| 功率等级 | 7F | 127 = 全功率 | 无限制 |
| 功率等级 | 0A | 10 = 10dBm | DFS降功率 |
| M1CT TLV | 00 06 | BE: type=0, len=6 | MAC TLV |

---

## 九、结论

### 9.1 存在的基础校准

| 校准项 | 位置 | 格式 | 覆盖范围 |
|--------|------|------|----------|
| TX_DNL | 0xAFC | 158 × int16对 | 2.4G+5G全频点 |
| Per-chain gain | 0x044D/0x16F0 | 0.5dB步进 | 4 chain |
| Per-rate TX delta | 0x1400 | 0.5dB步进, 692B | 全部速率 |
| Per-chain fine tuning | 0x1670 | 0.5dB步进, 68B | per-chain微调 |
| TSSI温度补偿 | 0x0DB0 | 16-bit定点 | per-chain per-temp |
| Per-channel delta | 0x0F00 | signed 8-bit ×0.5dB | 3频段组 |
| 功率等级表 | 0x1BC0 | 16级, 共享结构 | B0+B1共用 |

### 9.2 缺失的校准

| 校准项 | 原因 |
|--------|------|
| DPD Flatness | 未烧录 (0x1A5 bit=0, 预留区全0xFF) |
| iCal efuse merge | efuse_probe=0, 不可读 |
| TSSI (官方0x308/0x380) | 依赖iCal覆盖, 覆盖失败 |
| RX_GAIN (0x1830) | 依赖iCal覆盖 |
| Chain 2/3 baseline | 双频设备未使用 |

## 十、更新：运行时数据覆盖问题（v9.2 补正）— 注意：前提已被第十三节推翻

> **此节分析的前提假设"rtmp_nv_init 成功从 flash 读取工厂数据"已被 2026-07-02 源码复查推翻。**
> 真实情况：`ra_mtd_read_nm("Factory")` 因分区名大小写不匹配从未成功，
> `rtmp_ee_load_from_bin` 是唯一的 EEPROM 数据来源。正确分析见第十三节。
> 此节和第十一至十二节保留作为历史记录，不作为当前修复依据。

### 10.1 发现过程

启动日志交叉验证和三份 factory bin 逐字节对比（详见 0601-ECR 和 0521-DTS 深度）：

1. TTL 冷启动 MAC = `00:0c:43:26:60:10`（MTK 默认），正常启动 MAC = `f8:ce:21:50:1a:99`（用户 LuCI 手工设置）。两种场景的 eeprom 初始化日志完全一致。
2. ECR-v9.0-013 已确认：闭源驱动 0 次调用 `of_get_mac_address()`，DTS nvmem-cells 是死属性。**（此 ECR 已于 2026-07-03 撤回，DTS 节点 `band@0/1` 的 nvmem-cells 属性已一并删除）**
3. 工厂分区 SDK 模板 `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin`（7680 字节）与工厂数据逐字节对比，22 个校准区域中 10 个不同，其中 8 个含产线 ATE 烧录值。

### 10.2 模板 vs 工厂差异汇总

| 区域 | 偏移 | 模板 | 工厂 | 丢失的产线数据 |
|------|------|------|------|-------------|
| Per-chain gain | 0x044C | `86 83 82 80 00 90...` | `86 85 84 87 00 88...` | per-chain 增益微调 |
| TX_DNL | 0xAFC | 全零 | `F6 00 FD 00...` | PA 非线性补偿 |
| iCal目标 7979 | 0x124C | 几乎全零（3 非零） | 12 个非零值 | 校准基准值 |
| Per-channel TX delta | 0x0F00 | `1B 1B 1B 1F 1F 1F` | `10 10 10 14 14 14` | TP-Link 降 5G 高频段约 5.5dB |
| Per-chain TX baseline | 0x1300 | 仅 Chain 0/1 基线 | 完整 4 chain | Chain 2/3 功率基准 |
| Per-rate TX delta | 0x1400 | SDK 默认值 | 产线 ATE 全速率校准 | 全部速率 delta |
| Factory fine-tune | 0x1670 | 全零（54 字节） | 完整产线专有值 | per-chain per-rate 针对性微调 |
| 扩展天线 | 0x0A30 | `02 02 03`（2T） | `80 7F 06 06 06`（4T） | 天线流数映射 |

### 10.3 根因

驱动初始化顺序：

```
1. 驱动 probe → E2pAccessMode=2 (FLASH_MODE) → rtmp_nv_init → 从 flash 加载工厂数据到 EEPROMImage（通过）
2. hwifi_start → eFuse_init → efuse 为空 → rtmp_ee_load_from_bin → SDK 模板覆盖 EEPROMImage（失败）
3. NICReadEEPROMParameters → 从 EEPROMImage 读取 → 读到的是模板默认值，不是产线校准
```

`ee_efuse.c:1179` 的 `rtmp_ee_load_from_bin(pAd)` 调用是覆盖点。efuse 为空时，代码加载固件内置 `.bin` 模板"以便接口正常启动"，但这覆盖了第一步中已经正确加载的工厂数据。

### 10.4 对第九节结论的修正

第九节 9.1 表列出的校准数据**在工厂分区中存在，但在运行时被覆盖**。修正后的结论：

| 校准项 | 工厂分区有？ | 运行时用到？ | 说明 |
|--------|------------|------------|------|
| TX_DNL | 有 有 | 无 被覆盖 | 模板全零覆盖了产线 ATE 值 |
| Per-chain gain | 有 有 | 无 被覆盖 | 模板默认值覆盖 |
| Per-rate TX delta | 有 有 | 无 被覆盖 | 全部速率被替换为 SDK 默认 |
| Per-chain fine tuning | 有 有 | 无 被覆盖 | 54 字节产线专有数据全丢 |
| TSSI 温度补偿 | 有 有 | 有 可能幸存 | 该区域模板与工厂值恰好相同 |
| Per-channel delta | 有 有 | 无 被覆盖 | 5G 高频段 delta 被改回模板值 |
| 功率等级表 | 有 有 | 有 可能幸存 | 模板与工厂值相同 |

第九节 9.2 的"缺失的校准"（DPD、iCal、TSSI官方）不受本次覆盖影响，它们缺失的真正原因是未烧录/efuse 不可用，与模板加载无关。

---

## 十一、MAC 地址来龙去脉

### 11.1 为什么驱动读不到真 MAC

factory 分区中：
- eeprom 标准偏移 0x04：`00:0c:43:26:60:10` — 联发科 OUI 默认值，产线未覆写
- M1CT ODM 块偏移 0x1E001C：`f8:ce:21:50:1a:97` — TP-Link 产线烧录的真 MAC

闭源驱动只读取标准 eeprom 偏移 0x04/0x0A。DTS 节点 `band@0` 的 `nvmem-cells = <&macaddr_factory_1e001c 0>` 指向正确位置，但 ECR-v9.0-013 通过全文搜索确认：驱动全代码 0 次调用 `of_get_mac_address()`，该 DTS 属性对驱动是死属性。**（此 ECR 已于 2026-07-03 撤回，相应 DTS 节点 `band@0/1` 的 nvmem-cells 属性已一并删除）**

### 11.2 MAC 的实际来源

| 场景 | MAC 值 | 来源 |
|------|--------|------|
| 驱动默认 | `00:0c:43:26:60:10` | eeprom 偏移 0x04 |
| 用户 LuCI 设置 | `f8:ce:21:50:1a:99` | 用户手工写入 `/etc/config/wireless` |
| 02_network 自动分配 | `f8:ce:21:50:1a:99`（base+2） | 读 factory 0x1E001C → 计算 → 写 dat 文件 |

正常启动时用户设置过 LuCI，MAC 正确。TTL 冷启动时 LuCI 为空，02_network 的 7230 分配代码也不在 v9.1 固件编译范围（ECR-v9.0-012 已于 2026-07-03 撤回，代码删除），所以回退到驱动默认 MAC。

### 11.3 MAC 修复（两步）

**第一步（已实施）**：在 e2p 提取脚本中修补。`85_wifi_e2p`（preinit 主路径）和 `10-mt7992-e2p`（hotplug 备用路径）提取 e2p 后，从 factory 0x1E001C 读真 MAC，以二进制格式写入 e2p 标准偏移 0x04（band0，base+2）和 0x0A（band1，base+3）。

**第二步（已有，待编译）**：`02_network` 第 207-219 行已有 7230 v2 的 MAC 分配代码，从 factory 0x1E001C 读取真 MAC 写入 dat 文件的 `MacAddress_Default` 字段。该提交不在 v9.1 固件编译范围内，重新编译后自动生效。

两步互为补充：e2p 修补在驱动层生效（最早），02_network 在用户态生效（备用方案）。

---

## 十二、修复记录（注意：前提已被第十三节推翻，修复需回退）

### 12.1 ee_efuse.c — 删除模板覆盖

**文件**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/ee_efuse.c`（活动驱动）和 `package/mtk/drivers/mt_hwifi/src/mt_wifi/hw_ctrl/ee_efuse.c`（备用驱动）

**修改**：在 `eFuse_init` 函数中（第 1179 行），当 efuse 为空时跳过 `rtmp_ee_load_from_bin(pAd)` 调用，工厂数据保留在 EEPROMImage 中不被覆盖。`RtmpChipOpsEepromHook(pAd, E2P_BIN_MODE)` 仍执行，切换 eeread 到内存缓冲区。

**影响**：per-chain gain、TX_DNL、per-rate delta、factory fine-tune 等 8 个区域的产线 ATE 校准值从模板默认值恢复为工厂数据。预期改善各天线链路功率一致性和 MIMO 波束赋形性能。待编译验证。

### 12.2 e2p 提取脚本 — MAC 二进制修补

**文件**：
- `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p`（preinit 主路径）
- `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p`（hotplug 备用路径）

**修改**：e2p 提取完成后，从工厂 MTD 分区偏移 0x1E001C 读取 6 字节产线 MAC，计算 band0（base+2）和 band1（base+3），以 `printf \xNN` 转义 + `dd seek` 方式原位写入 e2p 二进制文件的偏移 0x04 和 0x0A。

### 12.3 待验证项

- 编译通过两个 `ee_efuse.c` 修改
- 刷机后验证：启动日志中 eeprom 加载路径、实际信号质量改善、噪声值是否正常
- iCal merge 仍会在空 efuse 时执行，可能用 0xFF 覆盖部分校准偏移——在修复校准数据基线后，该污染的独立修复留待后续

---

## 十三、2026-07-02 重大更正：第十二节修复的前提假设已被推翻

### 13.1 发现过程

用户指出：factory 分区是产线烧录的、出厂后只读数据。如果有厂家让消费设备驱动在运行时写入 factory 分区，那是灾难性的设计缺陷。用户提供了从 4 月 16 日到 7 月 2 日的 5 份 factory 分区完整镜像：

| 文件 | 时间 | MD5 | 大小 |
|------|------|-----|------|
| `ImmortalWrt.mtd2.factory.bin` | 4/16 | `dbe337fb74c7d9e06ca8abe01159c09b` | 4MB |
| `ImmortalWrt.mtd2.factory (1).bin` | 4/26 | 同上 | 4MB |
| `ImmortalWrt.mtd2.factory (2).bin` | 6/2 | 同上 | 4MB |
| `ImmortalWrt.mtd2.factory (3).bin` | 6/27 | 同上 | 4MB |
| `ImmortalWrt.mtd2.factory (4).bin` | 7/2 | 同上 | 4MB |

5 份镜像逐字节完全相同。factory 分区从未被驱动写入过，也从侧面证明驱动的 flash 写入路径从未生效。

### 13.2 第十节前提假设的错误

第十节声称的链路：

```
1. rtmp_nv_init → 从 flash 加载工厂数据到 EEPROMImage（通过）
2. eFuse_init → rtmp_ee_load_from_bin → SDK 模板覆盖（失败）
3. NICReadEEPROMParameters → 读到模板默认值
```

**步骤 1 从未成立**。原因：

- `ee_flash.c:103`：`ra_mtd_read_nm("Factory", _offset, _len, _ptr)` — 硬编码大写 `"Factory"`
- `mt7988d-tplink-tl-7dr-common.dtsi:287`：`label = "factory"` — 小写 `"factory"`
- Linux MTD 子系统分区名大小写敏感。`ra_mtd_read_nm("Factory")` 找不到匹配分区，返回错误
- `rtmp_nv_init` 分配 EEPROMImage 后先清零，flash 读取失败 → EEPROMImage 保持全零

**步骤 2 不是"覆盖者"，而是唯一的数据供应者**：

- `eFuse_init`（ee_efuse.c:1179）在 efuse 为空时调用 `rtmp_ee_load_from_bin(pAd)`
- `rtmp_ee_load_from_bin`（eeprom.c:1421-1500）中 `fgBinMode = TRUE`（硬编码），调用 `ops->get_bin_image_file`
- `mt7992_get_default_bin_image_file`（mt7992.c:3839-3849）fgBinMode=TRUE 分支：
  `get_dev_eeprom_binary(ad)` 返回 `"e2p"`（l1profile.dat EEPROM_name）
  → 返回路径 `/lib/firmware/e2p`
- `/lib/firmware/e2p` 由 preinit 脚本 85_wifi_e2p 从 factory MTD 提取（`head -c $((offset+size))`），大小 1427456 字节
- **2026-07-02 更正**：此前以为驱动加载的是 SKU BIN 文件（`MT7992_..._BE7200_iPAiLNA.bin`，7680B，CRC=0）。
  实机 `iwpriv ra0 e2p` dump 显示 CRC16=0x1234（工厂值），证明驱动通过 `RtmpOSFileOpen`
  （非 `request_firmware`）打开了 `/lib/firmware/e2p`，EEPROMImage 包含工厂产线 ATE 校准数据

### 13.3 真实的驱动初始化时序

```
1. physical_device.c:208 → E2pAccessMode = E2P_FLASH_MODE
2. eeprom.c:1287 → eeinit = rtmp_nv_init
3. rtmp_nv_init (ee_flash.c:480):
   - 分配 EEPROMImage
   - NdisZeroMemory → 全零
   - RtmpFlashRead → ra_mtd_read_nm("Factory") → 分区名不匹配 → 读失败
   - EEPROMImage 仍然是全零
4. hwifi_start → eFuse_init (ee_efuse.c:1179):
   - efuse 为空
   - rtmp_ee_load_from_bin → RtmpOSFileOpen("/lib/firmware/e2p") → seek(0) → read(0x15c800)
   - EEPROMImage 现在有数据了（工厂产线 ATE 校准值）
5. NICReadEEPROMParameters → 解析 EEPROMImage → 得到工厂校准值
6. MtCmdEfusBufferModeSet → 将 EEPROMImage 发送给 WiFi 固件
```

> **2026-07-02 更正**：以上第 4 步此前错误描述为"从 BIN 文件加载 SDK 模板"。
> 实际代码路径：`rtmp_ee_load_from_bin` 硬编码 `fgBinMode=TRUE`，
> `mt7992_get_default_bin_image_file` 返回 `/lib/firmware/e2p`（非 SKU BIN 文件）。
> 0696 诊断报告实测 EEPROMImage CRC16=0x1234 确认为工厂数据。

### 13.4 第十二节修复的错误本质

第十二节修改了 `ee_efuse.c` 的 `eFuse_init` 函数（两驱动），当 efuse 为空时**跳过** `rtmp_ee_load_from_bin(pAd)` 调用。当时的理由：

> "工厂数据已由 rtmp_nv_init 在 FLASH_MODE 下加载到 EEPROMImage"

但 `rtmp_nv_init` 实际上加载失败（MTD 分区名大小写不匹配）。跳过 `rtmp_ee_load_from_bin` 后，EEPROMImage 从始至终保持全零状态。EEPROMImage 全零意味着：

- 没有天线配置（0x190-0x195 全零 → 驱动不知道几 T 几 R）
- 没有 TX 功率表（0x1300-0x16B4 全零 → 所有速率发射功率为零或未定义）
- 没有信道 delta（0x0F00 全零 → 频段间功率不一致）
- 没有 SKU 标识 → 可能导致固件加载失败
- **WiFi 大概率无法启动**

该修复**必须先回退**。

### 13.5 当前实际状态（2026-07-02 最终更正）

驱动已通过 `/lib/firmware/e2p`（`RtmpOSFileOpen`，非 `request_firmware`）读到了工厂数据。
EEPROMImage CRC16=0x1234（0696 实测），包含 TX_DNL、TSSI 温度补偿、per-chain gain、
per-rate delta、per-channel delta 等产线 ATE 校准值。

**当前待验证项**：
1. MAC 地址：e2p 偏移 0x04 仍是 MTK 默认值，85_wifi_e2p 的 MAC patch 需验证是否生效
2. **核心问题**：EEPROM 校准数据的驱动消费路径——详见第十四节

### 13.6 补充说明：为什么 factory 从未被写入

代码中有 `rtmp_ee_flash_write` 和 `rtmp_ee_flash_write_all`（ee_flash.c），它们通过 `ra_mtd_write_nm("Factory")` 写入 flash。这些路径：

1. 与读路径有相同的分区名大小写不匹配问题，写操作同样失败
2. 在产品设计中，这些写路径预留给产线 ATE 工具而非消费者设备

5 份不同时间点的 factory dump 全部一致，证明写入从未实际发生。这是正常的产品设计行为，不是 bug。

### 13.7 关键更正：/lib/firmware/e2p 是驱动的实际加载来源（2026-07-02）

**此前错误结论**：在对 `mt_wifi7/src` 全目录搜索 `request_firmware` 后，因结果为零，
得出了 `/lib/firmware/e2p` 驱动从不读取的错误结论。

**错误根因**：MTK 闭源驱动使用 `RtmpOSFileOpen`（非 Linux 标准 `request_firmware`）做文件 I/O。
搜索 `request_firmware` 找不到调用是正常的，不代表驱动不读文件。

**实际加载路径**（源码对照）：

1. `rtmp_ee_load_from_bin`（eeprom.c:1433）：`fgBinMode = TRUE`（硬编码）
2. `mt7992_get_default_bin_image_file`（mt7992.c:3839-3849）fgBinMode=TRUE 分支：
   - `get_dev_eeprom_binary(ad)` → `l1profile[dev].ee_info.bin_name` → `"e2p"`
   - 返回路径 `/lib/firmware/e2p`
3. `RtmpOSFileOpen("/lib/firmware/e2p", O_RDONLY, 0)` → 打开文件
4. `RtmpOSFileSeek(srcf, get_dev_eeprom_offset(pAd))` → seek 到偏移 0
5. `RtmpOSFileRead` → 读取工厂 EEPROM 数据到 EEPROMImage

**实机验证**（0696 诊断报告）：
- `iwpriv ra0 e2p` dump 7680 字节，CRC16=0x1234（工厂值，SDK 模板为 0x0000）
- 确认 EEPROMImage 包含工厂产线 ATE 校准数据
- `/lib/firmware/e2p` 文件存在（1427456 字节），magic=0x7992

**e2p 提取脚本的作用**：

三个脚本中，`85_wifi_e2p`（preinit 阶段，编号 85，早于内核模块加载）是唯一活跃路径：
- 从 factory MTD 提取 `offset+size` 字节 → `/lib/firmware/e2p`
- 从 M1CT 块（factory 0x1E001C）读取真 MAC，以二进制格式写入 e2p 偏移 0x04/0x0A
- 另外两个脚本（10-mt7992-e2p hotplug、wifi_e2p.init）因文件已存在而跳过，实际不触发

**驱动 EEPROMImage 的数据来源完整链路（更正后）**：
1. rtmp_nv_init (FLASH_MODE) → RtmpFlashRead → ra_mtd_read_nm("Factory") → 分区名不匹配 → 失败
2. eFuse_init → efuse 为空 → rtmp_ee_load_from_bin → RtmpOSFileOpen("/lib/firmware/e2p") → 工厂数据
3. EEPROMImage 包含工厂产线 ATE 校准值（CRC16=0x1234 实机确认）

---

## 十四、校准数据消费端分析（2026-07-02 最终确认）

### 14.1 核心问题

EEPROMImage 中有完整的工厂 ATE 校准数据，但 **host 驱动层面大量校准消费路径函数指针为 NULL**，数据在内存中未被 host 驱动实际使用。固件（N9/MCU 黑盒）是否直接从共享内存读取并使用，无法从日志验证。

### 14.2 驱动运行时各数据来源

| 功能 | 实际来源 | EEPROM 作用 |
|------|---------|------------|
| SKU 标识 | `mt7992_get_sku_decision()` 硬编码 BE7200 | 不读 EEPROM |
| 天线配置 (4T5R) | SKU dat 文件 / l1profile | EEPROM 0x190 有值但可能未被用 |
| 频段选择 | l1profile / SKU 决策 | 不依赖 EEPROM |
| MAC 地址 | LuCI `/etc/config/wireless` | EEPROM 0x04 是 MTK 默认值 |
| TX Power 百分比 | LuCI 用户设置 (80%/99%) | 不读 EEPROM dBm 值 |
| SKU 功率表 | `mt7992-sku.dat` 文件 | EEPROM 0x1300/0x1400 有值但消费路径可能为空 |

### 14.3 EEPROM 各校准区域消费状态

| 校准项 | EEPROM 偏移 | 在 EEPROMImage 中 | host 驱动消费 | 证据 |
|--------|------------|-------------------|-------------|------|
| TX_DNL | 0xAFC | 有 工厂值 | 未知 | `pa_lna_set` 等函数指针可能为 NULL |
| TSSI 温度补偿 | 0x0DB0 | 有 工厂值 | 未知 | `tssi_set` 可能为 NULL |
| Per-chain gain | 0x044C/0x16F0 | 有 工厂值 | 未知 | 同上 |
| Per-rate TX delta | 0x1400 | 有 工厂值 | 未知 | 同上 |
| Per-channel delta | 0x0F00 | 有 工厂值 | 未知 | 同上 |
| 逐信道功率 (Pwr0/1) | — | — | **确定未消费** | `read_chl_pwr=NULL`, Pwr0/1=0/0 |
| 天线配置 | 0x190 | 有 工厂值 | 可能未用 | 走 SKU dat 文件 |
| CRC16 | 0x01FE | 有 0x1234 | 驱动不校验 | 无 CRC 校验代码 |

### 14.4 结论

**已知事实**：
- EEPROMImage → `MtCmdEfusBufferModeSet` → 发送给 WiFi 固件（N9/MCU）
- host 驱动侧：`read_chl_pwr=NULL`（Pwr0/1=0/0 实锤），其他校准函数指针（`pa_lna_set`、`tssi_set` 等）状态待源码确认
- 固件侧：黑盒，无法从日志判断是否消费了 EEPROM 校准数据
- 公版 SDK 不等于原厂固件——TP-Link 可能在 NULL 函数指针处填了自己的实现

**不确定项**：
- 固件是否从共享内存（EEPROMImage）直接读取 TX_DNL、TSSI、per-rate delta 等校准值
- NULL 函数指针在原厂固件中是否有非空实现
