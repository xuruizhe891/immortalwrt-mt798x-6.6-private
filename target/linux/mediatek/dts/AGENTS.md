# AGENTS.md(target/linux/mediatek/dts/ 目录守卫)

> 本目录是板级设备树源文件(OpenWrt 的 `dts/` 约定目录), 构建产物是 dtb. 改动本目录任何文件前读本文件. 补丁与 files 层的机制见 `target/linux/mediatek/patches-6.6/AGENTS.md`; EEPROM 与 MAC 链路见 `package/mtk/drivers/mt_wifi7/AGENTS.md` 4.13; 板级设备树的 ECR 记录见 0802 仓 `docs/06-device/0601`.

**文档时效义务**：本文件及其中引用的文档，若与当次代码、构建产物或实机读数不符，即属过期。发现过期时，先向使用者说明过期处与当次证据，再重新阅读对应代码与产物，更新本文件及相关文档。修改后不提交，但必须修正；不得以「历史记录」「上次已验证」为由保留过期内容。

## 1. 三件板级 dts 与自包含架构

本目录的 7230 系列是三件: `mt7988d-tplink-tl-7dr7230-v1.dts`、`-v2.dts`、`-rev1.0-sp2.dts`. 架构是自包含两层:

- v2 `#include "…-v1.dts"`, 只覆盖 v1 的 LED 引脚极性与丝印标签;
- v1 `#include "mt7988a.dtsi"`(该 dtsi 在 `target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/`, 本目录没有副本);
- **没有中间 common 层**(早期三层架构的 common.dtsi 已废除, 别按旧文档找它).

`mt7988a.dtsi` 完全由本仓库控制(vanilla 6.6 的 mediatek dts 目录零个 mt7988 文件), 无上源基线风险; 它已固化六件补丁的内容(清单与纪律见 patches-6.6/AGENTS.md 第 3 节), 改它等同改补丁固化面.

## 2. 硬件配置面(v1/v2 固化的五项与消费方)

- **hnat 节点**: 判错: 以为 `mtketh-lan`/`lan2` 只读入存字符串、无下游消费——`IS_LAN`/`IS_LAN2` 宏在转发与多播路径使用这两个字段. 本板只覆盖 `mtketh-wan=wan` 与 `mtketh-ppd=eth0`(lan/lan2 沿用 `mt7988a.dtsi`); `mtketh-wan` 缺失即 probe 失败, `ppd` 是 PPD 设备选择链的第一候选.
- **pcie0**: 判错: 把 999-pcie-03/04/05 的 `wifi-reset-msleep`/`wifi-reset-gpios`/`wifi-deassert-msleep` 脉冲机制当成本板配置——本板未使用这三属性(补丁内 ECR-v11-010 注释标明该机制与 `mt7987a.dtsi` 配套). 本板复位走 `reset-gpios`(GPIO 7, ACTIVE_LOW)与 `pcie0_pins`, 链路宽度靠 `max-link-width = 2`; 将来启用脉冲机制时极性须与补丁的 gpiod 约定一致.
- **RT5190A PMIC** 保持轮询形态(中断行注释保留).
- **nvmem**: gmac0/gmac1 挂 `macaddr_factory_1e001c` 的 cell 0/1(以太网 MAC 走内核标准 nvmem 机制); WiFi 节点只挂 `eeprom_factory_0`(整镜像), **WiFi MAC 不走 dts**——由 `02_network` 提取 factory 0x1e001c 写 dat 链路(mt_wifi7/AGENTS.md 4.13).
- **reg 区间防重叠**: eth 第二区间 0x15400000 长度只能到 0x200000(收在 0x15600000 与 crypto 起点相接), 上游原值 0x380000 会让 crypto-safexcel probe 返回 -EBUSY(历史修复见提交 49b0e01689).

## 3. 双板差异(v1 与 v2 不要混)

v1 是 DDR4、v2 是 DDR3; v2 只覆盖 v1 的 LED 引脚极性与丝印. LED 的物理映射是降序(lan1 对 mt7530_dsa-0:03, 依次到 lan4 对 :00, wan 对 mdio-bus:0f), 与 rev1.0-sp2 的升序映射不同——那是不同硬件布局, 不是错误.

## 4. 验证方法(改 dts 后必跑)

1. cpp 展开加 dtc 编译, 全部引用标签(phandle)解析通过;
2. 涉及引脚组/节点增删时做 dtb 反汇编对照(语义等价的判据);
3. 注释与空白改动不进 dtb(产物字节对照验证);
4. 约束核对: reg 区间不重叠、共享中断(如 wbsys 与 crypto 的 GIC_SPI)、每个新属性 grep 消费方(写进 dts 的属性要有人读).

## 5. 注释与 ECR 形态

中文技术注释(Copyright 行保留原文). ECR 注释形态 `ECR-v11-XXX: 防什么/为何改, 技术机制`; 引用补丁时写明固化状态(「由补丁注入」的说法在固化后过时, 写「已固化进 files-6.6」). 编号体系与映射见 0601.
