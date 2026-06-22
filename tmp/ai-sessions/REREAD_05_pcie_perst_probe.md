# REREAD_05：PCIe PERST、Coherent DMA 与 Probe 排查

> **日期**：2026-06-22
> **分支 / HEAD**：`tmp/v8.1-work` @ `0ec9a2e7`
> **依据**：`docs/05-research/MT7988_PCIe_DTS_Research.md`（第 1.4 节、第 3.1 节、第 3.2 节、第 4 节，行 100-115 / 170-202 / 203-230 / 231-295）
> **作用**：v8.1 实机首跑 MT7992 PCIe link up 失败时的快速排查储备。
> **与既有文档关系**：补 CODE_REVIEW 第 7.5 节（DTS WED + wbsys 禁用）、REREAD_01（接口名/调试手册）、REREAD_03（WED + WOCPU）所未覆盖的「PCIe 控制器 reset 时序 + DMA 一致性 + probe 失败现象学」。

---

## 1. PERST 100ms 补丁

**目的**：让 PERST# deassertion 之前留够 `TPVPERL = 100ms`（PCIe CEM spec 2.2.1），等下游设备的电源/参考时钟稳定，避免 link training 失败、配置空间访问异常、probe 超时。

**两个内核补丁**（路径：`target/linux/mediatek/patches-6.6/`）：

| 补丁 | 内核源文件 | 修改点 |
|------|------------|--------|
| `601-PCI-mediatek-Assert-PERST-for-100ms-for-power-and-cl.patch` | `drivers/pci/controller/pcie-mediatek.c` | `mtk_pcie_startup_port_v2()` 中 PHY/PE/PIPE/MAC reset 之前插入 `msleep(100)` |
| `611-pcie-mediatek-gen3-PERST-for-100ms.patch` | `drivers/pci/controller/pcie-mediatek-gen3.c` | reset 拆两步：先 deassert MAC/PHY/Bridge → `msleep(100)` → 再 deassert `PCIE_PE_RSTB` |

**为何 MT7992 需要**：MT7992 是 WiFi7 模组，电源域比 WiFi6 更复杂；PERST# 过早释放会让模组在参考时钟稳定前进入 link training，结果是 `lspci` 完全看不到设备、或能看到但 config space 全 0xff。Gen3 控制器路径（MT7988/7986）走 `611`，Gen2 路径（MT7622 等）走 `601`。TL-7DR7230 v2 走 `pcie0`（domain 0）+ MT7988-pcie 兼容链 → 实际生效的是 `611`。

---

## 2. Coherent DMA 补丁

**补丁**：`710-pci-pcie-mediatek-add-support-for-coherent-DMA.patch`
**内核源文件**：`drivers/pci/controller/pcie-mediatek.c`
**DTS 属性**：

```dts
dma-coherent;
mediatek,hifsys     = <&hifsys>;
mediatek,cci-control = <&cci_control2>;
```

**驱动行为**：`of_dma_is_coherent(node)` 为真时：

1. 通过 `mediatek,cci-control` 开启 CCI（Cache Coherent Interconnect），CPU 与 PCIe master 之间硬件 snoop，软件不再需要 `dma_sync_*` 刷 cache。
2. 通过 `mediatek,hifsys` 设置 `HIFSYS_DMA_AG_MAP_PCIE0/1`，把对应 PCIe 端口映射到强 snoop group。

**对 MT7992 的影响**：

- **性能**：高并发 WiFi7 流量（多 STA、MLO、大包）下，吞吐和 CPU 占用都依赖一致性 DMA；不开启时软件刷 cache 成为瓶颈。
- **正确性**：与 WED 卸载强相关。WED 从 PCIe master 旁路把包搬到 WO-CPU，如果一致性弱，CPU 看到的描述符可能滞后，出现 ring 卡死或包丢失。
- **当前状态**：MT7988A 通用 DTSI 的 `pcie0` 默认**没有** `dma-coherent`，本仓 TL-7DR7230 v2 DTS 也未补。可作为 v8.1 性能优化遗留项；首跑先不动，等 link up 稳定后再评估。

---

## 3. PCIe Probe 排查命令清单（按"先查 A 再查 B"排序）

**A. 先确认 PCIe 控制器是否起来 + 设备是否枚举**

```bash
lspci -nnk                                              # 看到 14c3:7992 即 MT7992 已枚举
lspci -tv                                               # 看 PCIe 树和 domain（应有 [0000:00]）
dmesg | grep -iE 'pcie|mtk_pcie|pci 0000'               # 控制器 probe 日志
```

**B. 控制器层面没问题再查 link 状态**

```bash
lspci -vv -s 00:00.0 | grep -iE 'LnkSta|LnkCap'         # 看协商速率/宽度（应为 Gen3 x2 或 x1）
cat /sys/kernel/debug/pci/0000:00:00.0/link 2>/dev/null
```

**C. link up 但驱动不 probe 时查 DTS 子节点**

```bash
cat /proc/device-tree/soc/pcie@11300000/status          # 应为 "okay"
cat /proc/device-tree/soc/pcie@11300000/pcie@0,0/mt7992@0,0/status 2>/dev/null \
    || echo "no mt7992 child node"                      # 子节点缺失 → 驱动不匹配
```

**D. 驱动 probe 但 MAC/EEPROM 异常时查 nvmem**

```bash
cat /sys/bus/nvmem/devices/*1e001c*/nvmem | hexdump -C | head
cat /sys/class/net/{ra0,rai0}/address 2>/dev/null
ls -l /lib/firmware/e2p && hexdump -C /lib/firmware/e2p | head
```

**E. PERST GPIO / 物理层兜底**

```bash
cat /sys/kernel/debug/gpio | grep -iE 'pcie|perst'      # 应能看到 gpio7 被声明为 PCIe reset
dmesg | grep -iE 'mt7992|mt76|wifi7'                    # WiFi 驱动 probe 详细日志
dmesg | grep -i AER                                     # 链路抖动/电源不稳的告警
```

---

## 4. 常见 Probe 失败现象 → 根因 → 命令

| 现象 | 最可能根因 | 立即执行的命令 |
|------|-----------|----------------|
| `lspci` 完全空 | PERST GPIO 错（极性、编号、复用冲突）/ 时钟未出 / PHY 未初始化 / `pcie0` DTS `status` 非 `okay` | A 组 + `cat /proc/device-tree/.../status` + `cat /sys/kernel/debug/gpio` |
| `lspci` 有设备但 config space 全 `0xff` | PERST 100ms 不足（补丁 611 未应用）/ link training 失败 / 参考时钟抖动 | B 组 + `dmesg \| grep -i 'link.*up\|training'` |
| 设备枚举 OK，BAR 大小为 0 或不对齐 | DTS `ranges` 不对 / config space 写入失败 | `lspci -vv -s 00:00.0`（看 BAR 行）+ dmesg 中 `BAR` 警告 |
| `lspci` 有设备但 `mt_wifi7` 不加载 | DTS 缺 `mt7992@0,0` 子节点 / `compatible` 不匹配 / `nvmem-cells` 引用错 | C 组 |
| 驱动 probe 但 MAC 全 0/全 ff/随机 | `macaddr_factory_1e001c` 偏移错 / factory 分区未挂 / e2p 脚本失败 | D 组 |
| IRQ 抓不到（驱动卡在 request_irq） | `interrupt-map` 未覆盖 INT A/B/C/D / MSI 控制器 phandle 错 | `cat /proc/interrupts \| grep -i pcie` + `dmesg \| grep -i irq` |
| 高负载下 AER correctable error 暴增 | 电源/时钟不稳 / coherent DMA 未开导致软件刷 cache 跟不上 / PCB 走线问题 | E 组 + `lspci -vv -s 00:00.0 \| grep -A4 'Advanced Error'` |
| WiFi 起来但吞吐极低 / WED 卡 ring | `dma-coherent` 未开 / WED ring 与 cache 不同步 | 看 第 2 节，确认是否需要补 coherent DMA 补丁 |

---

## 5. wbsys 禁用的必要性

**背景**：`target/linux/mediatek/patches-6.6/9993.patch` 向 MT7988A 通用 DTSI 注入 `wbsys@18000000`（compatible = `"mediatek,wbsys"`），默认 `status = "okay"`。该节点会被 `pci_mediatek_rbus.c` **虚拟成一个 RBUS PCI host controller**，并在总线上扫描出一个假的 PCI 设备（默认 vendor:device = `14c3:7981`，即 SoC 内置的 WiFi6 wbsys）。

**TL-7DR7230 v2 必须禁用的 3 个理由**：

1. **设备不存在**：本机型 WiFi7 全部经由 PCIe0 外接 MT7992，没有用 SoC 内置 wbsys；保留启用会创建幽灵设备。
2. **资源/驱动冲突风险**：虚假的 `14c3:7981` 与真实的 `14c3:7992` 同处一个 mt_wifi7/mt76 兼容驱动域，可能在 `nvmem`、`mediatek,mtd-eeprom`、band 计数、firmware 加载路径上发生意外匹配（驱动以为有两块 WiFi 卡）。
3. **EEPROM 拉取错位**：wbsys 节点若也声明 `nvmem-cells = <&eeprom_factory_0>`，会与 MT7992 共享 factory 偏移 0，但二者 e2p 布局/MAC 偏移完全不同，引发 MAC 错乱或 calibration 失败。

**实施位置**：`target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi`

```dts
&wbsys {
    status = "disabled";
};
```

**维护提醒**：升级 patch 9993 / 移植到同平台其他 WiFi7-only 机型时，重新检查是否需要补这一禁用。CODE_REVIEW 第 7.5 节 已列入交叉检查项。

---

## 6. v8.1 实机首跑 PCIe 验证步骤（3-5 步快速判定 link up）

> 假设刚刷入 v8.1 固件，串口/SSH 可登录。目标是用最少命令判定 MT7992 是否成功 link up + probe。

**Step 1 — 控制器起来了没**

```bash
dmesg | grep -iE 'mtk_pcie|pcie-mediatek' | head -20
```
期望看到 `pcie-mediatek-gen3 11300000.pcie: PCIe link up` 或等价信息；若出现 `link down` / `timeout` → 跳 第 4 节「lspci 完全空」行。

**Step 2 — 设备枚举到了没**

```bash
lspci -nnk
```
期望出现 `0000:00:00.0 ... [14c3:7992]` 或类似 MT7992 vendor:device；若空 → 检查 PERST GPIO + `pcie0` DTS `status`。

**Step 3 — link 协商速率正确**

```bash
lspci -vv -s 00:00.0 | grep -iE 'LnkSta|LnkCap'
```
期望 `LnkSta: Speed 8GT/s (ok), Width x2 (ok)`（Gen3 x2）；若 Speed/Width 降级 → 第 2 节 coherent DMA 暂不动，先查电源/时钟。

**Step 4 — 驱动 probe 成功 + 接口出现**

```bash
dmesg | grep -iE 'mt7992|mt7996|mt_wifi7' | head -20
ls /sys/class/net/ | grep -E '^(ra|rai|wlan|phy)'
```
期望看到 `mt7992` 驱动加载日志 + `ra0`/`rai0`/`wlan0`/`phy0` 出现。

**Step 5 — MAC 来自 factory（而非随机）**

```bash
cat /sys/class/net/ra0/address /sys/class/net/rai0/address 2>/dev/null
```
期望两个 MAC 来自 factory 分区偏移 `0x1e001c`，且 band1 = base + 1。若是 `00:00:00:*` 或 locally administered bit 置位（第二个 nibble 含 2/6/A/E）→ 第 4 节「MAC 随机」行，查 nvmem。

**5 步全过 → MT7992 PCIe + 驱动 probe 成功，可进入 WED/wifi7 数据路径验证（见 REREAD_03）。**

---

## 7. 与既有文档的差异点

| 文档 | 既有内容 | 本文新增 |
|------|----------|----------|
| **CODE_REVIEW 第 7.5 节** | DTS WED 节点交叉检查、wbsys 禁用结论 | wbsys 禁用的 3 条根因（设备不存在 / 驱动冲突 / EEPROM 错位）展开 |
| **REREAD_01**（接口名 + 调试手册） | `ra0`/`rai0` 命名、UCI 路径、通用调试 | PCIe 层专属命令链（lspci/link/AER/PERST GPIO） |
| **REREAD_03**（WED + WOCPU） | WED 数据路径、WOCPU 加载流程 | 在 WED 之下一层的 PCIe 物理 + DMA 一致性的必要前提；coherent DMA 与 WED ring 卡死的关联 |

本文聚焦「WED 之前的 PCIe 控制器与 reset/DMA 时序」，与上述三份文档没有内容重叠。

---

## 8. v8.1 首跑若 MT7992 不出现，按本报告排查顺序的 5 步候选

1. **`lspci -nnk` 是否有 14c3:7992** — 否则去 Step 2；是则跳 Step 4。
2. **`dmesg | grep -i pcie` 找控制器层错误** — 关注 `link.*down/timeout/training fail`。是 → 检查 PERST 100ms 补丁（`611`）是否打入 `build_dir/`，以及 PERST GPIO 极性。
3. **`cat /proc/device-tree/soc/pcie@11300000/status`** — 必须是 `okay`；若被设成 `disabled` → DTS overlay 没生效，回溯 `mt7988d-tplink-tl-7dr7230-v2.dts`。
4. **`cat /proc/device-tree/.../pcie@0,0/mt7992@0,0/status`** — link up 但驱动不 probe 时，子节点 / `compatible` / `nvmem-cells` 出错。
5. **`dmesg | grep -iE 'mt7992|mt76' + cat /sys/class/net/ra0/address`** — 驱动 probe + MAC 来自 factory；若 MAC 随机，查 `macaddr_factory_1e001c` 偏移与 factory 分区挂载（REREAD_01 已有调试链）。

---

## 9. 待后续验证 / 遗留项

- v8.1 首跑前**不建议**主动补 `dma-coherent`：先确认 link up + 基本吞吐，再决定是否引入 mt7622 风格的 coherent DMA + CCI 补丁。改这一项会牵动 hifsys/cci_control 两个新 phandle，属于侵入式改动。
- `pcie0_1_pins` 未声明 `pcie_wake_n0_0`，若将来需要 WoWLAN 唤醒，要在 pinctrl 里补 WAKE# 引脚 + DTS 加 `wake-gpios`。
- patch `9993` 注入的 wbsys 节点在未来上游同步时可能被刷新，每次拉上游后用 `git grep -n 'wbsys' target/linux/mediatek/dts/` 复核禁用是否仍在。
