# MT7988A 寄存器手册中文翻译（Part 1）

- 源文档：MT7988A 官方寄存器手册 Part 1（PDF 第 4-1473 页），文本提取自 `tmp/7988A白皮书/寄存器手册文本/`（p1_ch01 / p1_ch02 / p1_ch03）
- 翻译约定：寄存器名、地址、位域、十六进制值、信号名、缩写保留英文原文；功能描述译为中文，关键术语保留英文括注
- 进度登记：已翻译至 PDF 第 450 页（2026-08-13，子代理轮次 3）

---

【PDF 第 4 页】

## 第 1 章 MCU 与总线架构（MCU and Bus Fabric）

### 1.1 内存映射（Memory Map）

#### 1.1.1 寄存器定义（Register Definition）

模块名（Module name）：`infracfg_ao`　基地址（Base address）：`+0x1000_1000`

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 10001000 | INFRASYS_RESERVED | 32 | Infrasys 保留寄存器 |
| 10001004 | INFRASYS_BUS_DCM_CTRL | 32 | Infrasys 总线 DCM 控制寄存器 |
| 10001008 | INFRASYS_MEM_DCM_CTRL | 32 | Infrasys 内存 MEM DCM 控制寄存器 |
| 10001010 | MODULE_CLK_SEL_0_SET | 32 | Infrasys 控制寄存器 - CKMUX 0 置位（set） |
| 10001014 | MODULE_CLK_SEL_0_CLR | 32 | Infrasys 控制寄存器 - CKMUX 0 清零（clear） |
| 10001018 | MODULE_CLK_SEL_0_STA | 32 | Infrasys 控制寄存器 - CKMUX 0 状态（status） |
| 10001020 | MODULE_CLK_SEL_1_SET | 32 | Infrasys 控制寄存器 - CKMUX 1 置位 |
| 10001024 | MODULE_CLK_SEL_1_CLR | 32 | Infrasys 控制寄存器 - CKMUX 1 清零 |
| 10001028 | MODULE_CLK_SEL_1_STA | 32 | Infrasys 控制寄存器 - CKMUX 1 状态 |
| 10001040 | MODULE_SW_CG_0_SET | 32 | Infrasys DCM 控制寄存器 - 软件时钟门控（Software CG）置位 |
| 10001044 | MODULE_SW_CG_0_CLR | 32 | Infrasys DCM 控制寄存器 - 软件 CG 清零 |
| 10001048 | MODULE_SW_CG_0_STA | 32 | Infrasys DCM 控制寄存器 - 软件 CG 状态 |
| 10001050 | MODULE_SW_CG_1_SET | 32 | Infrasys DCM 控制寄存器 - 软件 CG 置位 |
| 10001054 | MODULE_SW_CG_1_CLR | 32 | Infrasys DCM 控制寄存器 - 软件 CG 清零 |
| 10001058 | MODULE_SW_CG_1_STA | 32 | Infrasys DCM 控制寄存器 - 软件 CG 状态 |
| 10001060 | MODULE_SW_CG_2_SET | 32 | Infrasys DCM 控制寄存器 - 软件 CG 置位 |
| 10001064 | MODULE_SW_CG_2_CLR | 32 | Infrasys DCM 控制寄存器 - 软件 CG 清零 |
| 10001068 | MODULE_SW_CG_2_STA | 32 | Infrasys DCM 控制寄存器 - 软件 CG 状态 |
| 10001070 | INFRA_GLOBALCON_RST0_SET | 32 | Infrasys 常开域（Always-on）复位控制寄存器 |
| 10001074 | INFRA_GLOBALCON_RST0_CLR | 32 | Infrasys 常开域复位控制寄存器 |
| 10001078 | INFRA_GLOBALCON_RST0_STA | 32 | Infrasys 常开域复位控制寄存器 |
| 10001080 | INFRA_GLOBALCON_RST1_SET | 32 | Infrasys 常开域复位控制寄存器 |
| 10001084 | INFRA_GLOBALCON_RST1_CLR | 32 | Infrasys 常开域复位控制寄存器 |
| 10001088 | INFRA_GLOBALCON_RST1_STA | 32 | Infrasys 常开域复位控制寄存器 |
| 10001090 | INFRA_GLOBALCON_RST2_SET | 32 | Infrasys 常开域复位控制寄存器 |
| 10001094 | INFRA_GLOBALCON_RST2_CLR | 32 | Infrasys 常开域复位控制寄存器 |
| 10001098 | INFRA_GLOBALCON_RST2_STA | 32 | Infrasys 常开域复位控制寄存器 |
| 10001100 | INFRA_AO_SEC_CG_CON0 | 32 | Infra AO 时钟门控安全使能（CG security enable）控制 0 |
| 10001104 | INFRA_AO_SEC_CG_CON1 | 32 | Infra AO 时钟门控安全使能控制 1 |
| 10001108 | INFRA_AO_SEC_CG_CON2 | 32 | Infra AO 时钟门控安全使能控制 2 |
| 10001110 | INFRA_AO_SEC_RST_CON0 | 32 | Infra AO 复位安全使能（RST security enable）控制 0 |
| 10001114 | INFRA_AO_SEC_RST_CON1 | 32 | Infra AO 复位安全使能控制 1 |
| 10001118 | INFRA_AO_SEC_RST_CON2 | 32 | Infra AO 复位安全使能控制 2 |

> 提取说明：上表中 `INFRA_GLOBALCON_RST0/1/2_SET/CLR/STA` 九个寄存器在文本提取中名称被拆成两行（名称主体与 SET/CLR/STA 后缀分离，地址列错位），此处按原 PDF 语义对齐还原。页脚：Copyright 2023 © MediaTek Inc. 保留所有权利。未经授权，严禁复制或披露本文档（全部或部分）。

---

【PDF 第 5 页】

**寄存器：`INFRASYS_RESERVED`**　地址：`10001000`　功能：Infrasys 保留寄存器　复位值：`00000000`

位图（提取后重排）：

| 位（Bit） | 31:3 | 2 | 1 | 0 |
|---|---|---|---|---|
| 名称（Name） | reg_reserved | pcie_tmbist_clk_sel | tmbist_mbist_en | protect_set_mask_new |
| 类型（Type） | RW | RW | RW | RW |
| 复位值（Reset） | 0 | 0 | 0 | 0 |

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 31:3 | reg_reserved | 保留寄存器 |
| 2 | pcie_tmbist_clk_sel | PCIe 的 tmbist 时钟选择。0：正常时钟；1：选择 tmbist 250-MHz 时钟至 PCIe 内存 |
| 1 | tmbist_mbist_en | MSDC 的 tmbist 时钟选择。0：正常时钟；1：选择 tmbist 时钟至 msdc 内存 |
| 0 | protect_set_mask_new | rg_dramc_wer 寄存器的 protect_set_mask。0：禁用；1：使能 |

> 提取说明：本页位图中位 2、1、0 的名称列提取错位（`pcie_t tmbist_...` 拆行），按位描述表还原为 `pcie_tmbist_clk_sel`、`tmbist_mbist_en`、`protect_set_mask_new`。页脚版权行同第 4 页，不再重复。

---

【PDF 第 6 页】

**寄存器：`INFRASYS_BUS_DCM_CTRL`**　地址：`10001004`　功能：Infrasys 总线 DCM 控制寄存器　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 4 | rg_mempsrv_dis | 禁用内存保持模式（memory preserved mode）时钟门控。0：禁用；1：使能 |
| 3 | peri_dcm_rg_force_clkoff | 强制 peri DCM 时钟关闭。0：禁用；1：使能 |
| 2 | peri_dcm_rg_clkoff_en | 使能 peri DCM 时钟关闭。0：禁用；1：使能 |
| 1 | infra_dcm_rg_force_clkoff | 强制 infra DCM 时钟关闭。0：禁用；1：使能 |
| 0 | infra_dcm_rg_clkoff_en | 使能 infra DCM 时钟关闭。0：禁用；1：使能 |

> 提取说明：本页位图中位 4:0 的名称列提取错位（如 `peri_dc m_rg_f orce_cl...` 拆行），此处按位描述表对齐还原，位类型均为 RW，复位值均为 0。页脚版权行略。

---

【PDF 第 7 页】

**寄存器：`INFRASYS_MEM_DCM_CTRL`**　地址：`10001008`　功能：Infrasys 内存 MEM DCM 控制寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | reg_mem_dcm_ctrl | RW | 0 | 内存 DCM 控制寄存器 |

---

【PDF 第 8 页】

**寄存器：`MODULE_CLK_SEL_0_SET`**　地址：`10001010`　功能：Infrasys 控制寄存器 - CKMUX 0 置位（set）　复位值：`FFFFC7F0`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 31:30 | pwm8_ck_sel_set | 选择 PWM8 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 29:28 | pwm7_ck_sel_set | 选择 PWM7 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 27:26 | pwm6_ck_sel_set | 选择 PWM6 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 25:24 | pwm5_ck_sel_set | 选择 PWM5 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 23:22 | pwm4_ck_sel_set | 选择 PWM4 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 21:20 | pwm3_ck_sel_set | 选择 PWM3 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 19:18 | pwm2_ck_sel_set | 选择 PWM2 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 17:16 | pwm1_ck_sel_set | 选择 PWM1 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 15:14 | pwm_bck_sel_set | 选择 PWM BCLK 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 10 | rg_pcie_ref_ck_p3_cg_set | 设置 PCIe P3 REF CK 软件时钟门控（SWCG）。0：禁用（有时钟）；1：使能（无时钟） |
| 9 | rg_pcie_ref_ck_p2_cg_set | 设置 PCIe P2 REF CK SWCG。0：禁用（有时钟） |

> 说明：本页文本在 `rg_pcie_ref_ck_p2_cg_set` 的描述中途截断（PDF 页面换页），位 8:0 的描述位于下一页。位图中位 13:11 未显示名称，疑为保留位（原 PDF 如此）。复位值以页头 `FFFFC7F0` 为准（文本中位图 Reset 行与此值存在错位，以页头值为准）。

---

【PDF 第 9 页】

**寄存器：`MODULE_CLK_SEL_0_SET`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 9 | rg_pcie_ref_ck_p2_cg_set | （接上页）1：使能（无时钟） |
| 8 | rg_pcie_ref_ck_p1_cg_set | 设置 PCIe P1 REF CK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 7 | rg_pcie_ref_ck_cg_set | 设置 PCIe REF CK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 6 | spi2_ck_sel_set | 选择 SPI2 时钟。0：I2C 时钟；1：SPI 时钟 |
| 5 | spi1_ck_sel_set | 选择 SPI1 时钟。0：I2C 时钟；1：SPI 时钟 |
| 4 | spi0_ck_sel_set | 选择 SPI0 时钟。0：I2C 时钟；1：SPI 时钟 |
| 3 | dramc_f26m_sel_set | 选择 DRAMC 26-MHz 时钟分频。0：div 1；1：div 8 |
| 2 | uart2_ck_sel_set | 选择 UART 2 时钟。0：26-MHz；1：52-MHz |
| 1 | uart1_ck_sel_set | 选择 UART 1 时钟。0：26-MHz；1：52-MHz |
| 0 | uart0_ck_sel_set | 选择 UART 0 时钟。0：26-MHz；1：52-MHz |

---

【PDF 第 10 页】

**寄存器：`MODULE_CLK_SEL_0_CLR`**　地址：`10001014`　功能：Infrasys 控制寄存器 - CKMUX 0 清零（clear）　复位值：`FFFFC7F0`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 31:30 | pwm8_ck_sel_clr | 选择 PWM8 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 29:28 | pwm7_ck_sel_clr | 选择 PWM7 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 27:26 | pwm6_ck_sel_clr | 选择 PWM6 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 25:24 | pwm5_ck_sel_clr | 选择 PWM5 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 23:22 | pwm4_ck_sel_clr | 选择 PWM4 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 21:20 | pwm3_ck_sel_clr | 选择 PWM3 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 19:18 | pwm2_ck_sel_clr | 选择 PWM2 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 17:16 | pwm1_ck_sel_clr | 选择 PWM1 时钟。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 15:14 | pwm_bck_sel_clr | 选择 PWM BCLK。00：32-kHz；01：26-MHz；10：78-MHz；11：PWM |
| 10 | rg_pcie_ref_ck_p3_cg_clr | 设置 PCIe P3 REF CK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 9 | rg_pcie_ref_ck_p2_cg_clr | 设置 PCIe P2 REF CK SWCG。0：禁用（有时钟） |

> 说明：本页文本在 `rg_pcie_ref_ck_p2_cg_clr` 的描述中途截断（PDF 页面换页），位 8:0 的描述位于下一页。本寄存器为 `MODULE_CLK_SEL_0_SET` 的镜像清零寄存器（写 1 清零对应位），位布局相同。

---

【PDF 第 11 页】

**寄存器：`MODULE_CLK_SEL_0_CLR`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 9 | rg_pcie_ref_ck_p2_cg_clr | （接上页）1：使能（无时钟） |
| 8 | rg_pcie_ref_ck_p1_cg_clr | 设置 PCIe P1 REF CK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 7 | rg_pcie_ref_ck_cg_clr | 设置 PCIe REF CK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 6 | spi2_ck_sel_clr | 选择 SPI2 时钟。0：I2C 时钟；1：SPI 时钟 |
| 5 | spi1_ck_sel_clr | 选择 SPI1 时钟。0：I2C 时钟；1：SPI 时钟 |
| 4 | spi0_ck_sel_clr | 选择 SPI0 时钟。0：I2C 时钟；1：SPI 时钟 |
| 3 | dramc_f26m_sel_clr | 选择 DRAMC 26-MHz 时钟分频。0：div 1；1：div 8 |
| 2 | uart2_ck_sel_clr | 选择 UART 2 时钟。0：26-MHz；1：52-MHz |
| 1 | uart1_ck_sel_clr | 选择 UART 1 时钟。0：26-MHz；1：52-MHz |
| 0 | uart0_ck_sel_clr | 选择 UART 0 时钟。0：26-MHz；1：52-MHz |

---

【PDF 第 12 页】

**寄存器：`MODULE_CLK_SEL_0_STA`**　地址：`10001018`　功能：Infrasys 控制寄存器 - CKMUX 0 状态（status）　复位值：`FFFFC7F7`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 描述（Description） |
|---|---|---|---|
| 31:30 | pwm8_ck_sel | RO | （本页未给出描述，功能同 `MODULE_CLK_SEL_0_SET` 位 31:30） |
| 29:28 | pwm7_ck_sel | RO | （同上） |
| 27:26 | pwm6_ck_sel | RO | （同上） |
| 25:24 | pwm5_ck_sel | RO | （同上） |
| 23:22 | pwm4_ck_sel | RO | （同上） |
| 21:20 | pwm3_ck_sel | RO | （同上） |
| 19:18 | pwm2_ck_sel | RO | （同上） |
| 17:16 | pwm1_ck_sel | RO | （同上） |
| 15:14 | pwm_bck_sel | RO | （同上） |
| 10 | rg_pcie_ref_ck_p3_cg | RO | （同上） |
| 9 | rg_pcie_ref_ck_p2_cg | RO | （同上） |
| 8 | rg_pcie_ref_ck_p1_cg | RO | （同上） |
| 7 | rg_pcie_ref_ck_cg | RO | （同上） |
| 6 | spi2_ck_sel | RO | （同上） |
| 5 | spi1_ck_sel | RO | （同上） |
| 4 | spi0_ck_sel | RO | （同上） |
| 3 | dramc_f26m_sel | RO | （同上） |
| 2 | uart2_ck_sel | RO | （同上） |
| 1 | uart1_ck_sel | RO | （同上） |
| 0 | uart0_ck_sel | RO | （同上） |

> 说明：本页为只读（RO）状态寄存器，原 PDF 仅列出位名与类型、无位描述文本；此寄存器为 CKMUX 0 选择值的当前状态回读。位 13:11 在位图中无名称显示（原 PDF 如此），复位值以页头 `FFFFC7F7` 为准。

---

【PDF 第 13 页】

**寄存器：`MODULE_CLK_SEL_1_SET`**　地址：`10001020`　功能：Infrasys 控制寄存器 - CKMUX 1 置位（set）　复位值：`000000FF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:6 | pcie_tl_p3_ck_sel_set | WO | 1 | 选择 PCIe P3 TL 时钟。00：32-kHz；01：26-MHz；10：1'b0；11：pcie_tl_ck |
| 5:4 | pcie_tl_p2_ck_sel_set | WO | 1 | 选择 PCIe P2 TL 时钟。00：32-kHz；01：26-MHz；10：1'b0；11：pcie_tl_ck |
| 3:2 | pcie_tl_p1_ck_sel_set | WO | 1 | 选择 PCIe P1 TL 时钟。00：32-kHz；01：26-MHz；10：1'b0；11：pcie_tl_ck |
| 1:0 | pcie_tl_ck_sel_set | WO | 1 | 选择 PCIe P0 TL 时钟。00：32-kHz；01：26-MHz；10：1'b0；11：pcie_tl_ck |

> 说明：位图上部 31:16 为空（原 PDF 如此，无位定义）。页脚版权行略。

---

【PDF 第 14 页】

**寄存器：`MODULE_CLK_SEL_1_CLR`**　地址：`10001024`　功能：Infrasys 控制寄存器 - CKMUX 1 清零（clear）　复位值：`000000FF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:6 | pcie_tl_p3_ck_sel_clr | WO | 1 | 选择 PCIe P3 TL 时钟。00：32-kHz；01：26-MHz；10：1'b0；11：pcie_tl_ck |
| 5:4 | pcie_tl_p2_ck_sel_clr | WO | 1 | 选择 PCIe P2 TL 时钟。00：32-kHz；01：26-MHz；10：1'b0；11：pcie_tl_ck |
| 3:2 | pcie_tl_p1_ck_sel_clr | WO | 1 | 选择 PCIe P1 TL 时钟。00：32-kHz；01：26-MHz；10：1'b0；11：pcie_tl_ck |
| 1:0 | pcie_tl_ck_sel_clr | WO | 1 | 选择 PCIe P0 TL 时钟。00：32-kHz；01：26-MHz；10：1'b0；11：pcie_tl_ck |

**寄存器：`MODULE_CLK_SEL_1_STA`**　地址：`10001028`　功能：Infrasys 控制寄存器 - CKMUX 1 状态（status）　复位值：`000000FF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:6 | pcie_tl_p3_ck_sel | RO | 1 | 选择 PCIe P3 TL 时钟（本页无位描述文本，功能同 SET/CLR 版） |
| 5:4 | pcie_tl_p2_ck_sel | RO | 1 | 选择 PCIe P2 TL 时钟（同上） |
| 3:2 | pcie_tl_p1_ck_sel | RO | 1 | 选择 PCIe P1 TL 时钟（同上） |
| 1:0 | pcie_tl_ck_sel | RO | 1 | 选择 PCIe P0 TL 时钟（同上） |

---

【PDF 第 15 页】

**寄存器：`MODULE_SW_CG_0_SET`**　地址：`10001040`　功能：Infrasys DCM 控制寄存器 - 软件时钟门控（Software CG）置位　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 31 | trng_ck_cg_set | 设置 TRNG 软件时钟门控（SWCG）。0：禁用（有时钟）；1：使能（无时钟） |
| 30 | sej_13m_ck_cg_set | 设置 SEJ 13M SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 29 | sej_bclk_ck_cg_set | 设置 SEJ SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 28 | ap_dma_ck_cg_set | 设置 APDMA SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 27 | dbg_ck_cg_set | 设置 DBG SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 26 | dramc_26m_ck_cg_set | 设置 DRAMC 26M SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 25 | audio_engine2_ck_cg_set | 设置 AUDIO ENGINE2 SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 24 | audio_engine1_ck_cg_set | 设置 AUDIO ENGINE1 SWCG。0：禁用（有时钟） |

> 说明：本页文本在 `audio_engine1_ck_cg_set` 的描述中途截断（PDF 页面换页），位 23:0 的描述位于下一页。位图中位 23:20 无名称显示（原 PDF 如此，疑为保留位）；位 19:16 文本显示为 `audio_audio_ck_cg_set`（名称列拆行错位，以原 PDF 为准）。位 15:0 名称可见：audio_intbus_ck_cg_set(15)、audio_26m_ck_cg_set(14)、audio_bus_ck_cg_set(13)、cq_dma_bus_ck_cg_set(12)、cq_dma_fpc_ck_cg_set(11)、pwm8_ck_cg_set(10)、pwm7_ck_cg_set(9)、pwm6_ck_cg_set(8)、pwm5_ck_cg_set(7)、pwm4_ck_cg_set(6)、pwm3_ck_cg_set(5)、pwm2_ck_cg_set(4)、pwm1_ck_cg_set(3)、pwm_bclk_cg_set(2)、pwm_hclk_cg_set(1)、apxgpt_cg_set(0)，均为 WO、复位 0。

---

【PDF 第 16 页】

**寄存器：`MODULE_SW_CG_0_SET`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 24 | audio_engine1_ck_cg_set | （接上页）0：禁用（有时钟）；1：使能（无时钟） |
| 23:16 | audio_audio_ck_cg_set | 设置 AUDIO AUDIO SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 15 | audio_intbus_ck_cg_set | 设置 AUDIO INTBUS SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 14 | audio_26m_ck_cg_set | 设置 AUDIO 26M SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 13 | audio_bus_ck_cg_set | 设置 AUDIO BUS SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 12 | cq_dma_bus_ck_cg_set | 设置 CQDMA BUS SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 11 | cq_dma_fpc_ck_cg_set | 设置 CQDMA FPC SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 10 | pwm8_ck_cg_set | 设置 PWM8 SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 9 | pwm7_ck_cg_set | 设置 PWM7 SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 8 | pwm6_ck_cg_set | 设置 PWM6 SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 7 | pwm5_ck_cg_set | 设置 PWM5 SWCG。0：禁用（有时钟） |

> 说明：本页文本在 `pwm5_ck_cg_set` 的描述中途截断（PDF 页面换页），位 6:0 的描述位于下一页。页脚版权行略。

---

【PDF 第 17 页】

**寄存器：`MODULE_SW_CG_0_SET`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 6 | pwm4_ck_cg_set | 设置 PWM4 SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 5 | pwm3_ck_cg_set | 设置 PWM3 SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 4 | pwm2_ck_cg_set | 设置 PWM2 SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 3 | pwm1_ck_cg_set | 设置 PWM1 SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 2 | pwm_bclk_cg_set | 设置 PWM BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 1 | pwm_hclk_cg_set | 设置 PWM HCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 0 | apxgpt_cg_set | 设置 APXGPT SWCG。0：禁用（有时钟）；1：使能（无时钟） |

---

【PDF 第 18 页】

**寄存器：`MODULE_SW_CG_0_CLR`**　地址：`10001044`　功能：Infrasys DCM 控制寄存器 - 软件时钟门控（Software CG）清零　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 31 | trng_ck_cg_clr | 清除 TRNG SWCG。0：使能；1：禁用 |
| 30 | sej_13m_ck_cg_clr | 清除 SEJ 13M SWCG。0：使能；1：禁用 |
| 29 | sej_bclk_ck_cg_clr | 清除 SEJ SWCG。0：使能；1：禁用 |
| 28 | ap_dma_ck_cg_clr | 清除 APDMA SWCG。0：使能；1：禁用 |
| 27 | dbg_ck_cg_clr | 清除 DBG SWCG。0：使能；1：禁用 |
| 26 | dramc_26m_ck_cg_clr | 清除 DRAMC 26M SWCG。0：使能；1：禁用 |
| 25 | audio_engine2_ck_cg_clr | 清除 AUDIO ENGINE2 SWCG。0：使能；1：禁用 |
| 24 | audio_engine1_ck_cg_clr | 清除 AUDIO ENGINE1 SWCG。0：使能 |

> 说明：本页文本在 `audio_engine1_ck_cg_clr` 的描述中途截断（PDF 页面换页），位 23:0 的描述位于下一页。注意本 CLR 版位的描述与 SET 版相反（0：使能；1：禁用），系原文档原文如此。位图 23:20 无名称、位 23:16 为 audio_audio_ck_cg_clr、位 15:0 与 SET 版对应（audio_intbus/audio_26m/audio_bus/cq_dma_bus/cq_dma_fpc/pwm8..pwm1/pwm_bclk/pwm_hclk/apxgpt 的 *_ck_cg_clr），均为 WO、复位 0。

---

【PDF 第 19 页】

**寄存器：`MODULE_SW_CG_0_CLR`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 24 | audio_engine1_ck_cg_clr | （接上页）0：使能；1：禁用 |
| 23:16 | audio_audio_ck_cg_clr | 清除 AUDIO AUDIO SWCG。0：使能；1：禁用 |
| 15 | audio_intbus_ck_cg_clr | 清除 AUDIO INTBUS SWCG。0：使能；1：禁用 |
| 14 | audio_26m_ck_cg_clr | 清除 AUDIO 26M SWCG。0：使能；1：禁用 |
| 13 | audio_bus_ck_cg_clr | 清除 AUDIO BUS SWCG。0：使能；1：禁用 |
| 12 | cq_dma_bus_ck_cg_clr | 清除 CQDMA BUS SWCG。0：使能；1：禁用 |
| 11 | cq_dma_fpc_ck_cg_clr | 清除 CQDMA FPC SWCG。0：使能；1：禁用 |
| 10 | pwm8_ck_cg_clr | 清除 PWM8 SWCG。0：使能；1：禁用 |
| 9 | pwm7_ck_cg_clr | 清除 PWM7 SWCG。0：使能；1：禁用 |
| 8 | pwm6_ck_cg_clr | 清除 PWM6 SWCG。0：使能；1：禁用 |
| 7 | pwm5_ck_cg_clr | 清除 PWM5 SWCG。0：使能 |

> 说明：本页文本在 `pwm5_ck_cg_clr` 的描述中途截断（PDF 页面换页），位 6:0 的描述位于下一页。页脚版权行略。

---

【PDF 第 20 页】

**寄存器：`MODULE_SW_CG_0_CLR`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 6 | pwm4_ck_cg_clr | 清除 PWM4 SWCG。0：使能；1：禁用 |
| 5 | pwm3_ck_cg_clr | 清除 PWM3 SWCG。0：使能；1：禁用 |
| 4 | pwm2_ck_cg_clr | 清除 PWM2 SWCG。0：使能；1：禁用 |
| 3 | pwm1_ck_cg_clr | 清除 PWM1 SWCG。0：使能；1：禁用 |
| 2 | pwm_bclk_cg_clr | 清除 PWM BCLK SWCG。0：使能；1：禁用 |
| 1 | pwm_hclk_cg_clr | 清除 PWM HCLK SWCG。0：使能；1：禁用 |
| 0 | apxgpt_cg_clr | 清除 APXGPT SWCG。0：使能；1：禁用 |

---

【PDF 第 21 页】

**寄存器：`MODULE_SW_CG_0_STA`**　地址：`10001048`　功能：Infrasys DCM 控制寄存器 - 软件时钟门控（Software CG）状态　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 31 | trng_ck_cg_sta | TRNG SWCG 状态。0：使能；1：禁用 |
| 30 | sej_13m_ck_cg_sta | SEJ 13M SWCG 状态。0：使能；1：禁用 |
| 29 | sej_bclk_ck_cg_sta | SEJ SWCG 状态。0：使能；1：禁用 |
| 28 | ap_dma_ck_cg_sta | APDMA SWCG 状态。0：使能；1：禁用 |
| 27 | dbg_ck_cg_sta | DBG SWCG 状态。0：使能；1：禁用 |
| 26 | dramc_26m_ck_cg_sta | DRAMC 26M SWCG 状态。0：使能；1：禁用 |
| 25 | audio_engine2_ck_cg_sta | AUDIO ENGINE2 SWCG 状态。0：使能；1：禁用 |
| 24 | audio_engine1_ck_cg_sta | AUDIO ENGINE1 SWCG 状态。0：使能 |

> 说明：本页文本在 `audio_engine1_ck_cg_sta` 的描述中途截断（PDF 页面换页），位 23:0 的描述位于下一页。本页全部位类型为 RO，复位 0。

---

【PDF 第 22 页】

**寄存器：`MODULE_SW_CG_0_STA`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 24 | audio_engine1_ck_cg_sta | （接上页）0：使能；1：禁用 |
| 23:16 | audio_audio_ck_cg_sta | AUDIO AUDIO SWCG 状态。0：使能；1：禁用 |
| 15 | audio_intbus_ck_cg_sta | AUDIO INTBUS SWCG 状态。0：使能；1：禁用 |
| 14 | audio_26m_ck_cg_sta | AUDIO 26M SWCG 状态。0：使能；1：禁用 |
| 13 | audio_bus_ck_cg_sta | AUDIO BUS SWCG 状态。0：使能；1：禁用 |
| 12 | cq_dma_bus_ck_cg_sta | CQDMA BUS SWCG 状态。0：使能；1：禁用 |
| 11 | cq_dma_fpc_ck_cg_sta | CQDMA FPC SWCG 状态。0：使能；1：禁用 |
| 10 | pwm8_ck_cg_sta | PWM8 SWCG 状态。0：使能；1：禁用 |
| 9 | pwm7_ck_cg_sta | PWM7 SWCG 状态。0：使能；1：禁用 |
| 8 | pwm6_ck_cg_sta | PWM6 SWCG 状态。0：使能；1：禁用 |
| 7 | pwm5_ck_cg_sta | PWM5 SWCG 状态。0：使能 |

> 说明：本页文本在 `pwm5_ck_cg_sta` 的描述中途截断（PDF 页面换页），位 6:0 的描述位于下一页。页脚版权行略。

---

【PDF 第 23 页】

**寄存器：`MODULE_SW_CG_0_STA`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 6 | pwm4_ck_cg_sta | PWM4 SWCG 状态。0：使能；1：禁用 |
| 5 | pwm3_ck_cg_sta | PWM3 SWCG 状态。0：使能；1：禁用 |
| 4 | pwm2_ck_cg_sta | PWM2 SWCG 状态。0：使能；1：禁用 |
| 3 | pwm1_ck_cg_sta | PWM1 SWCG 状态。0：使能；1：禁用 |
| 2 | pwm_bclk_cg_sta | PWM BCLK SWCG 状态。0：使能；1：禁用 |
| 1 | pwm_hclk_cg_sta | PWM HCLK SWCG 状态。0：使能；1：禁用 |
| 0 | apxgpt_cg_sta | APXGPT SWCG 状态。0：使能；1：禁用 |

---

【PDF 第 24 页】

**寄存器：`MODULE_SW_CG_1_SET`**　地址：`10001050`　功能：Infrasys DCM 控制寄存器 - 软件时钟门控（Software CG）置位（第 1 组）　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 31 | i2c_x16w_pclk_ck_cg_p1_set | 设置 FBIST2FPC SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 30 | i2c_x16w_pclk_ck_cg_set | 设置 FBIST2FPC SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 29 | i2c_x16w_mclk_ck_cg_p1_set | 设置 FBIST2FPC SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 28 | i2c_x16w_mclk_ck_cg_set | 设置 FBIST2FPC SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 27 | fbist2fpc_ck_cg_set | 设置 FBIST2FPC SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 26 | cpum_ck_cg_set | 设置 FBIST2FPC SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 25 | msdc50_66m_ck_cg_set | 设置 FBIST2FPC SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 24 | msdc50_133m_ck_cg_set | 设置 CPUM SWCG。0：禁用（有时钟） |

> 说明一：本页文本在 `msdc50_133m_ck_cg_set` 的描述中途截断（PDF 页面换页），位 23:0 的描述位于下一页。
> 说明二：位 31、30、29、28、26、25 的描述文本均为 "Sets FBIST2FPC SWCG"（与位名不符），此系原 PDF 描述文本重复（复制粘贴错误，原文如此，翻译存疑），以位名含义为准。
> 说明三：位图 23:0 可见名称：fmsdc2_50_hclk_ck_cg_set(23)、fmsdc4_00_ck_cg_set(22)、spi2_hclk_ck_cg_set(19)（或含 _p1 变体，待下页位描述确认）、spi1_hclk_ck_cg_set、frtc_ck_cg_set、spi0_hclk_ck_cg_set(15)、spi2_bclk_ck_cg_set(14)、spi1_bclk_ck_cg_set(13)、spi0_bclk_ck_cg_set(12)、nfi_hclk_ck_cg_set(11)、nfi_ck_cg_set、spinfi_ck_cg_set、uart2/1/0_ck_cg_set、i2c_ck_cg_p1_set、i2c_ck_cg_set、therm_ck_cg_set，均为 WO、复位 0（具体位号以位描述表为准）。

---

【PDF 第 25 页】

**寄存器：`MODULE_SW_CG_1_SET`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 24 | msdc50_133m_ck_cg_set | （接上页）0：禁用（有时钟）；1：使能（无时钟） |
| 23 | fmsdc250_hclk_ck_cg_set | 设置 AUXADC FRC SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 22 | fmsdc400_ck_cg_set | 设置 AUXADC 26M SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 19 | frtc_ck_cg_set | 设置 FMSDC50 66M SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 17 | spi2_hclk_ck_cg_set | 设置 FMSDC50 HCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 16 | spi1_hclk_ck_cg_set | 设置 FMSDC50 SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 15 | spi0_hclk_ck_cg_set | 设置 FRTC SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 14 | spi2_bclk_ck_cg_set | 设置 SPI1 HCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 13 | spi1_bclk_ck_cg_set | 设置 SPI0 HCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 12 | spi0_bclk_ck_cg_set | 设置 SPI1 BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 11 | nfi_hclk_ck_cg_set | 设置 SPI0 BCLK SWCG。0：禁用（有时钟） |

> 提取质量报告：本页位描述文本与位名存在系统性错位（例如位 23 `fmsdc250_hclk_ck_cg_set` 的描述为 "Sets AUXADC FRC SWCG"、位 19 `frtc_ck_cg_set` 的描述为 "Sets FMSDC50 66M SWCG"），描述内容与位名含义对不上，疑为原 PDF 文档生成时的描述错位（原文如此，翻译存疑）。此处按原文本逐行如实翻译，未强行修正对应关系；位 20、18、10、9、8 的位名在本页文本中缺失（可能为保留位或提取缺失）。本页文本在 `nfi_hclk_ck_cg_set` 的描述中途截断，位 10:0 的描述位于下一页。

---

【PDF 第 26 页】

**寄存器：`MODULE_SW_CG_1_SET`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 10 | spinfi_ck_cg_set | 设置 NFI HCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 9 | nfi_ck_cg_set | 设置 SPINFI SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 5 | uart2_ck_cg_set | 设置 NFI SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 4 | uart1_ck_cg_set | 设置 UART2 SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 3 | uart0_ck_cg_set | 设置 UART1 SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 2 | i2c_ck_cg_p1_set | 设置 UART0 SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 1 | i2c_ck_cg_set | 设置 I2C SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 0 | therm_ck_cg_set | 设置 THERM SWCG。0：禁用（有时钟）；1：使能（无时钟） |

> 提取质量报告：本页位描述与位名同样存在系统性错位（如位 10 `spinfi_ck_cg_set` 描述为 "Sets NFI HCLK SWCG"、位 9 `nfi_ck_cg_set` 描述为 "Sets SPINFI SWCG"），位 1、0 的描述与位名相符。按原文本逐行如实翻译，未强行修正（原文如此，翻译存疑）。位 8、7、6 的位名在本页文本中缺失（可能为保留位或提取缺失）。

---

【PDF 第 27 页】

**寄存器：`MODULE_SW_CG_1_CLR`**　地址：`10001054`　功能：Infrasys DCM 控制寄存器 - 软件时钟门控（Software CG）清零（第 1 组）　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 31 | i2c_x16w_pclk_ck_cg_p1_clr | 清除 FBIST2FPC SWCG。0：使能；1：禁用 |
| 30 | i2c_x16w_pclk_ck_cg_clr | 清除 FBIST2FPC SWCG。0：使能；1：禁用 |
| 29 | i2c_x16w_mclk_ck_cg_p1_clr | 清除 FBIST2FPC SWCG。0：使能；1：禁用 |
| 28 | i2c_x16w_mclk_ck_cg_clr | 清除 FBIST2FPC SWCG。0：使能；1：禁用 |
| 27 | fbist2fpc_ck_cg_clr | 清除 FBIST2FPC SWCG。0：使能；1：禁用 |
| 26 | cpum_ck_cg_clr | 清除 FBIST2FPC SWCG。0：使能；1：禁用 |
| 25 | msdc50_66m_ck_cg_clr | 清除 CPUM SWCG。0：使能；1：禁用 |
| 24 | msdc50_133m_ck_cg_clr | 清除 AUXADC FRC SWCG。0：使能 |

> 说明一：本页文本在 `msdc50_133m_ck_cg_clr` 的描述中途截断（PDF 页面换页），位 23:0 的描述位于下一页。
> 说明二：与 `MODULE_SW_CG_1_SET` 相同，本页位描述文本与位名存在系统性错位（如位 26 `cpum_ck_cg_clr` 描述为 "Clears FBIST2FPC SWCG"、位 25 `msdc50_66m_ck_cg_clr` 描述为 "Clears CPUM SWCG"、位 24 描述为 "Clears AUXADC FRC SWCG"），按原文本如实翻译（原文如此，翻译存疑）。

---

【PDF 第 28 页】

**寄存器：`MODULE_SW_CG_1_CLR`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 24 | msdc50_133m_ck_cg_clr | （接上页）0：使能；1：禁用 |
| 23 | fmsdc250_hclk_ck_cg_clr | 清除 AUXADC 26M SWCG。0：使能；1：禁用 |
| 22 | fmsdc400_ck_cg_clr | 清除 FMSDC50 66M SWCG。0：使能；1：禁用 |
| 19 | frtc_ck_cg_clr | 清除 FMSDC50 133M SWCG。0：使能；1：禁用 |
| 17 | spi2_hclk_ck_cg_clr | 清除 FMSDC50 HCLK SWCG。0：使能；1：禁用 |
| 16 | spi1_hclk_ck_cg_clr | 清除 FMSDC50 SWCG。0：使能；1：禁用 |
| 15 | spi0_hclk_ck_cg_clr | 清除 FRTC SWCG。0：使能；1：禁用 |
| 14 | spi2_bclk_ck_cg_clr | 清除 SPI1 HCLK SWCG。0：使能；1：禁用 |
| 13 | spi1_bclk_ck_cg_clr | 清除 SPI0 HCLK SWCG。0：使能；1：禁用 |
| 12 | spi0_bclk_ck_cg_clr | 清除 SPI1 BCLK SWCG。0：使能；1：禁用 |
| 11 | nfi_hclk_ck_cg_clr | 清除 SPI0 BCLK SWCG。0：使能 |

> 说明：本页位描述与位名继续错位（原文如此，翻译存疑），按原文本如实翻译；文本在 `nfi_hclk_ck_cg_clr` 的描述中途截断，位 10:0 的描述位于下一页。

---

【PDF 第 29 页】

**寄存器：`MODULE_SW_CG_1_CLR`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 10 | spinfi_ck_cg_clr | 清除 NFI HCLK SWCG。0：使能；1：禁用 |
| 9 | nfi_ck_cg_clr | 清除 SPINFI SWCG。0：使能；1：禁用 |
| 5 | uart2_ck_cg_clr | 清除 NFI SWCG。0：使能；1：禁用 |
| 4 | uart1_ck_cg_clr | 清除 UART2 SWCG。0：使能；1：禁用 |
| 3 | uart0_ck_cg_clr | 清除 UART1 SWCG。0：使能；1：禁用 |
| 2 | i2c_ck_cg_p1_clr | 清除 UART0 SWCG。0：使能；1：禁用 |
| 1 | i2c_ck_cg_clr | 清除 I2C SWCG。0：使能；1：禁用 |
| 0 | therm_ck_cg_clr | 清除 THERM SWCG。0：使能；1：禁用 |

> 说明：本页位描述与位名继续错位（原文如此，翻译存疑），按原文本如实翻译；位 8、7、6 的位名在本页文本中缺失（可能为保留位或提取缺失）。

---

【PDF 第 30 页】

**寄存器：`MODULE_SW_CG_1_STA`**　地址：`10001058`　功能：Infrasys DCM 控制寄存器 - 软件时钟门控（Software CG）状态（第 1 组）　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 31 | i2c_x16w_pclk_ck_cg_p1_sta | FBIST2FPC SWCG 状态。0：使能；1：禁用 |
| 30 | i2c_x16w_pclk_ck_cg_sta | FBIST2FPC SWCG 状态。0：使能；1：禁用 |
| 29 | i2c_x16w_mclk_ck_cg_p1_sta | FBIST2FPC SWCG 状态。0：使能；1：禁用 |
| 28 | i2c_x16w_mclk_ck_cg_sta | FBIST2FPC SWCG 状态。0：使能；1：禁用 |
| 27 | fbist2fpc_ck_cg_sta | FBIST2FPC SWCG 状态。0：使能；1：禁用 |
| 26 | cpum_ck_cg_sta | FBIST2FPC SWCG 状态。0：使能；1：禁用 |
| 25 | msdc50_66m_ck_cg_sta | CPUM SWCG 状态。0：使能；1：禁用 |

> 说明：本页文本在 `msdc50_66m_ck_cg_sta` 的描述中途截断（PDF 页面换页），位 24:0 的描述位于下一页。与 SET/CLR 版相同，本页位描述文本与位名存在系统性错位（如位 26、25 的描述，原文如此，翻译存疑）。本页全部位类型为 RO，复位 0。

---

【PDF 第 31 页】

**寄存器：`MODULE_SW_CG_1_STA`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 24 | msdc50_133m_ck_cg_sta | AUXADC FRC SWCG 状态。0：使能；1：禁用 |
| 23 | fmsdc250_hclk_ck_cg_sta | AUXADC 26M SWCG 状态。0：使能；1：禁用 |
| 22 | fmsdc400_ck_cg_sta | FMSDC50 66M SWCG 状态。0：使能；1：禁用 |
| 19 | frtc_ck_cg_sta | FMSDC50 133M SWCG 状态。0：使能；1：禁用 |
| 17 | spi2_hclk_ck_cg_sta | FMSDC50 HCLK SWCG 状态。0：使能；1：禁用 |
| 16 | spi1_hclk_ck_cg_sta | FMSDC50 SWCG 状态。0：使能；1：禁用 |
| 15 | spi0_hclk_ck_cg_sta | FRTC SWCG 状态。0：使能；1：禁用 |
| 14 | spi2_bclk_ck_cg_sta | SPI1 HCLK SWCG 状态。0：使能；1：禁用 |
| 13 | spi1_bclk_ck_cg_sta | SPI0 HCLK SWCG 状态。0：使能；1：禁用 |
| 12 | spi0_bclk_ck_cg_sta | SPI1 BCLK SWCG 状态。0：使能；1：禁用 |
| 11 | nfi_hclk_ck_cg_sta | SPI0 BCLK SWCG 状态。0：使能 |

> 说明：本页位描述与位名继续错位（原文如此，翻译存疑），按原文本如实翻译；文本在 `nfi_hclk_ck_cg_sta` 的描述中途截断，位 10:0 的描述位于下一页。

---

【PDF 第 32 页】

**寄存器：`MODULE_SW_CG_1_STA`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 11 | nfi_hclk_ck_cg_sta | （接上页）1：禁用 |
| 10 | spinfi_ck_cg_sta | NFI HCLK SWCG 状态。0：使能；1：禁用 |
| 9 | nfi_ck_cg_sta | SPINFI SWCG 状态。0：使能；1：禁用 |
| 5 | uart2_ck_cg_sta | NFI SWCG 状态。0：使能；1：禁用 |
| 4 | uart1_ck_cg_sta | UART2 SWCG 状态。0：使能；1：禁用 |
| 3 | uart0_ck_cg_sta | UART1 SWCG 状态。0：使能；1：禁用 |
| 2 | i2c_ck_cg_p1_sta | UART0 SWCG 状态。0：使能；1：禁用 |
| 1 | i2c_ck_cg_sta | I2C SWCG 状态。0：使能；1：禁用 |
| 0 | therm_ck_cg_sta | THERM SWCG 状态。0：使能；1：禁用 |

> 说明：本页位描述与位名继续错位（原文如此，翻译存疑），按原文本如实翻译；位 8、7、6 的位名在本页文本中缺失（可能为保留位或提取缺失）。

---

【PDF 第 33 页】

**寄存器：`MODULE_SW_CG_2_SET`**　地址：`10001060`　功能：Infrasys DCM 控制寄存器 - 软件时钟门控（Software CG）置位（第 2 组）　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 31 | pcie_bclk_ck_cg_p3_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 30 | pcie_bclk_ck_cg_p2_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 29 | pcie_bclk_ck_cg_p1_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 28 | pcie_bclk_ck_cg_p0_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 27 | pcie_pipe_ck_cg_p3_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 26 | pcie_pipe_ck_cg_p2_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 25 | pcie_pipe_ck_cg_p1_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 24 | pcie_pipe_ck_cg_p0_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟） |

> 说明一：本页文本在 `pcie_pipe_ck_cg_p0_set` 的描述中途截断（PDF 页面换页），位 23:0 的描述位于下一页。
> 说明二：位 27-24 的 `pcie_pipe_*` 位名其描述文本均为 "Sets PCIe BCLK SWCG"，与位名不符，疑为描述错位（原文如此，翻译存疑），按原文本如实翻译。
> 说明三：位图 23:0 可见名称：pcie_tl_ck_cg_p3/p2/p1/p0_set(23:20)、ssusb_din_ck_cg_p1_set(19)、ssusb_din_ck_cg_set(18)、ssusb_scl_ck_cg_p1_set(17)、ssusb_scl_ck_cg_set(16)、ssusb_xhci_ck_cg_p1_set(15)、ssusb_xhci_ck_cg_set(14)、ssusb_utmi_ck_cg_p1_set(12)、ssusb_utmi_ck_cg_set(11)、ssusb_pipe_ck_cg_p1_set(10)、ssusb_pipe_ck_cg_set(9)、ssusb_frmcnt_ck_cg_p1_set(8)、ssusb_frmcnt_ck_cg_set(7)、ssusb_ref_ck_cg_p1_set(6)、ssusb_ref_ck_cg_set(5)、ssusb_ys_ck_cg_p1_set(4)、ssusb_ys_ck_cg_set(3)、ssusb_66m_ck_cg_p1_set(2)、ssusb_66m_ck_cg_set(1)、ssusb_133m_ck_cg_p1_set(0)，均为 WO、复位 0（具体位号以位描述表为准）。

---

【PDF 第 34 页】

**寄存器：`MODULE_SW_CG_2_SET`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 24 | pcie_pipe_ck_cg_p0_set | （接上页）0：禁用（有时钟）；1：使能（无时钟） |
| 23 | pcie_tl_ck_cg_p3_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 22 | pcie_tl_ck_cg_p2_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 21 | pcie_tl_ck_cg_p1_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 20 | pcie_tl_ck_cg_p0_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 19 | ssusb_sdin_ck_cg_p1_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 18 | ssusb_sdin_ck_cg_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 17 | ssusb_scl_ck_cg_p1_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 16 | ssusb_scl_ck_cg_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 15 | ssusb_xhci_ck_cg_p1_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 14 | ssusb_xhci_ck_cg_set | 设置 PCIe BCLK SWCG。0：禁用（有时钟） |

> 说明：本页位描述与位名继续错位（均为 "Sets PCIe BCLK SWCG"，与位名不符，原文如此，翻译存疑），按原文本如实翻译。本页位名表显示位 19、18 为 `ssusb_sdin_ck_cg_p1_set` / `ssusb_sdin_ck_cg_set`（第 33 页位图中显示为 `ssusb_din_*`，位名表与本页一致，以位描述表的 `ssusb_sdin` 为准）。文本在 `ssusb_xhci_ck_cg_set` 的描述中途截断，位 13:0 的描述位于下一页。

---

【PDF 第 35 页】

**寄存器：`MODULE_SW_CG_2_SET`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 13 | ssubs_utmi_ck_cg_p1_set | 设置 PCIe REF SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 12 | ssusb_utmi_ck_cg_set | 设置 PCIe PIPE SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 11 | ssubs_pipe_ck_cg_p1_set | 设置 PCIe TL SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 10 | ssubs_pipe_ck_cg_set | 设置 SSUSB SDIN SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 9 | ssusb_frmcnt_ck_cg_p1_set | 设置 SSUSB SCL SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 8 | ssusb_frmcnt_ck_cg_set | 设置 SSUSB XHCI SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 7 | ssusb_ref_ck_cg_p1_set | 设置 SSUSB UTMI 1P SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 6 | ssusb_ref_ck_cg_set | 设置 SSUSB UTMI SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 5 | ssubs_sys_ck_cg_p1_set | 设置 SSUSB PIPE SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 4 | ssubs_sys_ck_cg_set | 设置 SSUSB FRMCNT SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 3 | ssusb_66m_ck_cg_p1_set | 设置 SSUSB REF SWCG。0：禁用（有时钟） |

> 说明：本页位描述与位名继续错位（如位 10 `ssubs_pipe_ck_cg_set` 的描述为 "Sets SSUSB SDIN SWCG"、位 8 `ssusb_frmcnt_ck_cg_set` 的描述为 "Sets SSUSB XHCI SWCG"），描述整体前移错位（原文如此，翻译存疑），按原文本如实翻译。文本在 `ssusb_66m_ck_cg_p1_set` 的描述中途截断，位 2:0 的描述位于下一页。

---

【PDF 第 36 页】

**寄存器：`MODULE_SW_CG_2_SET`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 3 | ssusb_66m_ck_cg_p1_set | （接上页）1：使能（无时钟） |
| 2 | ssusb_66m_ck_cg_set | 设置 SSUSB SYS SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 1 | ssusb_133m_ck_cg_p1_set | 设置 SSUSB 66M SWCG。0：禁用（有时钟）；1：使能（无时钟） |
| 0 | ssusb_133m_ck_cg_set | 设置 SSUSB 133M SWCG。0：禁用（有时钟）；1：使能（无时钟） |

> 说明：位 2、1 的描述与位名错位（位 0 的描述与位名相符），按原文本如实翻译（原文如此，翻译存疑）。

---

【PDF 第 37 页】

**寄存器：`MODULE_SW_CG_2_CLR`**　地址：`10001064`　功能：Infrasys DCM 控制寄存器 - 软件时钟门控（Software CG）清零（第 2 组）　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 31 | pcie_bclk_ck_cg_p3_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 30 | pcie_bclk_ck_cg_p2_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 29 | pcie_bclk_ck_cg_p1_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 28 | pcie_bclk_ck_cg_p0_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 27 | pcie_pipe_ck_cg_p3_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 26 | pcie_pipe_ck_cg_p2_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 25 | pcie_pipe_ck_cg_p1_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 24 | pcie_pipe_ck_cg_p0_clr | 清除 PCIe BCLK SWCG。0：使能 |

> 说明一：本页文本在 `pcie_pipe_ck_cg_p0_clr` 的描述中途截断（PDF 页面换页），位 23:0 的描述位于下一页。
> 说明二：位 27-24 的描述与位名错位（均为 "Clears PCIe BCLK SWCG"，原文如此，翻译存疑），按原文本如实翻译。

---

【PDF 第 38 页】

**寄存器：`MODULE_SW_CG_2_CLR`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 24 | pcie_pipe_ck_cg_p0_clr | （接上页）0：使能；1：禁用 |
| 23 | pcie_tl_ck_cg_p3_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 22 | pcie_tl_ck_cg_p2_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 21 | pcie_tl_ck_cg_p1_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 20 | pcie_tl_ck_cg_p0_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 19 | ssusb_sdin_ck_cg_p1_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 18 | ssusb_sdin_ck_cg_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 17 | ssusb_scl_ck_cg_p1_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 16 | ssusb_scl_ck_cg_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 15 | ssusb_xhci_ck_cg_p1_clr | 清除 PCIe BCLK SWCG。0：使能；1：禁用 |
| 14 | ssusb_xhci_ck_cg_clr | 清除 PCIe BCLK SWCG。0：使能 |

> 说明：本页位描述与位名继续错位（均为 "Clears PCIe BCLK SWCG"，原文如此，翻译存疑），按原文本如实翻译；文本在 `ssusb_xhci_ck_cg_clr` 的描述中途截断，位 13:0 的描述位于下一页。

---

【PDF 第 39 页】

**寄存器：`MODULE_SW_CG_2_CLR`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 13 | ssubs_utmi_ck_cg_p1_clr | 清除 PCIe REF SWCG。0：使能；1：禁用 |
| 12 | ssusb_utmi_ck_cg_clr | 清除 PCIe PIPE SWCG。0：使能；1：禁用 |
| 11 | ssubs_pipe_ck_cg_p1_clr | 清除 PCIe TL SWCG。0：使能；1：禁用 |
| 10 | ssubs_pipe_ck_cg_clr | 清除 SSUSB SDIN SWCG。0：使能；1：禁用 |
| 9 | ssusb_frmcnt_ck_cg_p1_clr | 清除 SSUSB SCL SWCG。0：使能；1：禁用 |
| 8 | ssusb_frmcnt_ck_cg_clr | 清除 SSUSB XHCI SWCG。0：使能；1：禁用 |
| 7 | ssusb_ref_ck_cg_p1_clr | 清除 SSUSB UTMI 1P SWCG。0：使能；1：禁用 |
| 6 | ssusb_ref_ck_cg_clr | 清除 SSUSB UTMI SWCG。0：使能；1：禁用 |
| 5 | ssubs_sys_ck_cg_p1_clr | 清除 SSUSB PIPE SWCG。0：使能；1：禁用 |
| 4 | ssubs_sys_ck_cg_clr | 清除 SSUSB FRMCNT SWCG。0：使能；1：禁用 |
| 3 | ssusb_66m_ck_cg_p1_clr | 清除 SSUSB REF SWCG。0：使能 |

> 说明：本页位描述与位名继续错位（与 SET 版相同模式，原文如此，翻译存疑），按原文本如实翻译；文本在 `ssusb_66m_ck_cg_p1_clr` 的描述中途截断，位 2:0 的描述位于下一页。

---

【PDF 第 40 页】

**寄存器：`MODULE_SW_CG_2_CLR`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 3 | ssusb_66m_ck_cg_p1_clr | （接上页）1：禁用 |
| 2 | ssusb_66m_ck_cg_clr | 清除 SSUSB SYS SWCG。0：使能；1：禁用 |
| 1 | ssusb_133m_ck_cg_p1_clr | 清除 SSUSB 66M SWCG。0：使能；1：禁用 |
| 0 | ssusb_133m_ck_cg_clr | 清除 SSUSB 133M SWCG。0：使能；1：禁用 |

> 说明：位 2、1 的描述与位名错位（位 0 与位名相符），按原文本如实翻译（原文如此，翻译存疑）。

---

【PDF 第 41 页】

**寄存器：`MODULE_SW_CG_2_STA`**　地址：`10001068`　功能：Infrasys DCM 控制寄存器 - 软件时钟门控（Software CG）状态（第 2 组）　复位值：`FEE00000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 31 | pcie_bclk_ck_cg_p3_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 30 | pcie_bclk_ck_cg_p2_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 29 | pcie_bclk_ck_cg_p1_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 28 | pcie_bclk_ck_cg_p0_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 27 | pcie_pipe_ck_cg_p3_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 26 | pcie_pipe_ck_cg_p2_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 25 | pcie_pipe_ck_cg_p1_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 24 | pcie_pipe_ck_cg_p0_sta | SSUSB SDIN SWCG 状态。0：使能 |

> 说明一：本页文本在 `pcie_pipe_ck_cg_p0_sta` 的描述中途截断（PDF 页面换页），位 23:0 的描述位于下一页。
> 说明二：位 31-24 的描述均为 "SSUSB SDIN SWCG STA"，与位名（PCIe BCLK/PIPE）不符，描述错位（原文如此，翻译存疑），按原文本如实翻译。
> 说明三：本页全部位类型为 RO；复位值 `FEE00000`，位图 Reset 行与页头复位值一致（31:25=1、24=0、23:21=1、20:0=0）。

---

【PDF 第 42 页】

**寄存器：`MODULE_SW_CG_2_STA`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 24 | pcie_pipe_ck_cg_p0_sta | （接上页）0：使能；1：禁用 |
| 23 | pcie_tl_ck_cg_p3_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 22 | pcie_tl_ck_cg_p2_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 21 | pcie_tl_ck_cg_p1_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 20 | pcie_tl_ck_cg_p0_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 19 | ssusb_sdin_ck_cg_p1_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 18 | ssusb_sdin_ck_cg_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 17 | ssusb_scl_ck_cg_p1_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 16 | ssusb_scl_ck_cg_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 15 | ssusb_xhci_ck_cg_p1_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 14 | ssusb_xhci_ck_cg_sta | PCIe BCLK SWCG 状态。0：使能 |

> 说明：本页位描述与位名继续错位（位 19、18 的描述与位名相符，其余错位；原文如此，翻译存疑），按原文本如实翻译；文本在 `ssusb_xhci_ck_cg_sta` 的描述中途截断，位 13:0 的描述位于下一页。

---

【PDF 第 43 页】

**寄存器：`MODULE_SW_CG_2_STA`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 13 | ssubs_utmi_ck_cg_p1_sta | PCIe REF SWCG 状态。0：使能；1：禁用 |
| 12 | ssusb_utmi_ck_cg_sta | PCIe PIPE SWCG 状态。0：使能；1：禁用 |
| 11 | ssubs_pipe_ck_cg_p1_sta | PCIe TL SWCG 状态。0：使能；1：禁用 |
| 10 | ssubs_pipe_ck_cg_sta | SSUSB SDIN SWCG 状态。0：使能；1：禁用 |
| 9 | ssusb_frmcnt_ck_cg_p1_sta | SSUSB SCL SWCG 状态。0：使能；1：禁用 |
| 8 | ssusb_frmcnt_ck_cg_sta | SSUSB XHCI SWCG 状态。0：使能；1：禁用 |
| 7 | ssusb_ref_ck_cg_p1_sta | SSUSB UTMI 1P SWCG 状态。0：使能；1：禁用 |
| 6 | ssusb_ref_ck_cg_sta | SSUSB UTMI SWCG 状态。0：使能；1：禁用 |
| 5 | ssubs_sys_ck_cg_p1_sta | SSUSB PIPE SWCG 状态。0：使能；1：禁用 |
| 4 | ssubs_sys_ck_cg_sta | SSUSB FRMCNT SWCG 状态。0：使能；1：禁用 |
| 3 | ssusb_66m_ck_cg_p1_sta | SSUSB REF SWCG 状态。0：使能 |

> 说明：本页位描述与位名继续错位（原文如此，翻译存疑），按原文本如实翻译；文本在 `ssusb_66m_ck_cg_p1_sta` 的描述中途截断，位 2:0 的描述位于下一页。

---

【PDF 第 44 页】

**寄存器：`MODULE_SW_CG_2_STA`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 3 | ssusb_66m_ck_cg_p1_sta | （接上页）1：禁用 |
| 2 | ssusb_66m_ck_cg_sta | SSUSB SYS SWCG 状态。0：使能；1：禁用 |
| 1 | ssusb_133m_ck_cg_p1_sta | SSUSB 66M SWCG 状态。0：使能；1：禁用 |
| 0 | ssusb_133m_ck_cg_sta | SSUSB 133M SWCG 状态。0：使能；1：禁用 |

> 说明：位 2、1 的描述与位名错位（位 0 与位名相符），按原文本如实翻译（原文如此，翻译存疑）。

---

【PDF 第 45 页】

**寄存器：`INFRA_GLOBALCON_RST0_SET`**　地址：`10001070`　功能：Infrasys 常开域（Always-on）复位控制寄存器　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 17 | trng_swrst_set | 0：正常；1：使能复位 |
| 16 | sys_cirq_swrst_set | 0：正常；1：使能复位 |
| 15 | debugtop_swrst_set | 0：正常；1：使能复位 |
| 14 | cq_dma_swrst_set | 0：正常；1：使能复位 |
| 13 | audio_swrst_set | 0：正常；1：使能复位 |
| 12 | infra2conn_gals_mst_swrst_set | 0：正常；1：使能复位 |
| 11 | conn2infra_gals_slv_swrst_set | 0：正常；1：使能复位 |
| 10 | conn2emi_m1_gals_slv_swrst_set | 0：正常；1：使能复位 |
| 9 | conn2emi_m0_gals_slv_swrst_set | 0：正常；1：使能复位 |
| 8 | eip97_swrst_set | 0：正常；1：使能复位 |
| 7 | ssusb_swrst_set | 0：正常；1：使能复位 |

> 说明：本页文本在 `ssusb_swrst_set` 的描述处换页，位 6:0 的描述位于下一页。本页位类型均为 WO，复位 0。位图 6:0 可见名称：netsys2infra_gals_slv_swrst_set(6)、netsys2emi_m1_gals_slv_swrst_set(5)、netsys2emi_m0_gals_slv_swrst_set(4)、infra2netsys_gals_mst_swrst_set(3)、pextp_mac_swrst_set(2)、fake_emi1_swrst_set(1)、fake_emi0_swrst_set(0)。

---

【PDF 第 46 页】

**寄存器：`INFRA_GLOBALCON_RST0_SET`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 6 | pextp_mac_swrst_set | 0：正常；1：使能复位 |
| 5 | netsys2infra_gals_slv_swrst_set | 0：正常；1：使能复位 |
| 4 | netsys2emi_m1_gals_slv_swrst_set | 0：正常；1：使能复位 |
| 3 | netsys2emi_m0_gals_slv_swrst_set | 0：正常；1：使能复位 |
| 2 | infra2netsys_gals_mst_swrst_set | 0：正常；1：使能复位 |
| 1 | fake_emi1_swrst_set | 0：正常；1：使能复位 |
| 0 | fake_emi0_swrst_set | 0：正常；1：使能复位 |

> 提取说明：本页位 6:0 的位描述表位号与第 45 页位图的位号存在一位错位（位图：netsys2infra=6、pextp_mac=2；位描述表：pextp_mac=6、netsys2infra=5），此处以位描述表（正文）为准，位图仅作参考（以原 PDF 为准）。

---

【PDF 第 47 页】

**寄存器：`INFRA_GLOBALCON_RST0_CLR`**　地址：`10001074`　功能：Infrasys 常开域（Always-on）复位控制寄存器（清零）　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 17 | trng_swrst_clr | 0：正常；1：使能复位 |
| 16 | sys_cirq_swrst_clr | 0：正常；1：使能复位 |
| 15 | debugtop_swrst_clr | 0：正常；1：使能复位 |
| 14 | cq_dma_swrst_clr | 0：正常；1：使能复位 |
| 13 | audio_swrst_clr | 0：正常；1：使能复位 |
| 12 | infra2conn_gals_mst_swrst_clr | 0：正常；1：使能复位 |
| 11 | conn2infra_gals_slv_swrst_clr | 0：正常；1：使能复位 |
| 10 | conn2emi_m1_gals_slv_swrst_clr | 0：正常；1：使能复位 |
| 9 | conn2emi_m0_gals_slv_swrst_clr | 0：正常；1：使能复位 |
| 8 | eip97_swrst_clr | 0：正常；1：使能复位 |
| 7 | ssusb_swrst_clr | 0：正常；1：使能复位 |

> 说明：本页文本在 `ssusb_swrst_clr` 的描述处换页，位 6:0 的描述位于下一页。本页位类型均为 WO，复位 0；位布局与 `INFRA_GLOBALCON_RST0_SET` 相同（写 1 清零对应复位）。

---

【PDF 第 48 页】

**寄存器：`INFRA_GLOBALCON_RST0_CLR`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 6 | pextp_mac_swrst_clr | 0：正常；1：使能复位 |
| 5 | netsys2infra_gals_slv_swrst_clr | 0：正常；1：使能复位 |
| 4 | netsys2emi_m1_gals_slv_swrst_clr | 0：正常；1：使能复位 |
| 3 | netsys2emi_m0_gals_slv_swrst_clr | 0：正常；1：使能复位 |
| 2 | infra2netsys_gals_mst_swrst_clr | 0：正常；1：使能复位 |
| 1 | fake_emi1_swrst_clr | 0：正常；1：使能复位 |
| 0 | fake_emi0_swrst_clr | 0：正常；1：使能复位 |

> 说明：位号与位图的错位问题同 `INFRA_GLOBALCON_RST0_SET`（以位描述表为准）。

---

【PDF 第 49 页】

**寄存器：`INFRA_GLOBALCON_RST0_STA`**　地址：`10001078`　功能：Infrasys 常开域（Always-on）复位控制寄存器（状态）　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 17 | trng_swrst_sta | 0：正常；1：使能复位 |
| 16 | sys_cirq_swrst_sta | 0：正常；1：使能复位 |
| 15 | debugtop_swrst_sta | 0：正常；1：使能复位 |
| 14 | cq_dma_swrst_sta | 0：正常；1：使能复位 |
| 13 | audio_swrst_sta | 0：正常；1：使能复位 |
| 12 | infra2conn_gals_mst_swrst_sta | 0：正常；1：使能复位 |
| 11 | conn2infra_gals_slv_swrst_sta | 0：正常；1：使能复位 |
| 10 | conn2emi_m1_gals_slv_swrst_sta | 0：正常；1：使能复位 |
| 9 | conn2emi_m0_gals_slv_swrst_sta | 0：正常；1：使能复位 |
| 8 | eip97_swrst_sta | 0：正常；1：使能复位 |
| 7 | ssusb_swrst_sta | 0：正常；1：使能复位 |

> 说明：本页文本在 `ssusb_swrst_sta` 的描述处换页，位 6:0 的描述位于下一页。本页位类型均为 RO，复位 0。

---

【PDF 第 50 页】

**寄存器：`INFRA_GLOBALCON_RST0_STA`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 6 | pextp_mac_swrst_sta | 0：正常；1：使能复位 |
| 5 | netsys2infra_gals_slv_swrst_sta | 0：正常；1：使能复位 |
| 4 | netsys2emi_m1_gals_slv_swrst_sta | 0：正常；1：使能复位 |
| 3 | netsys2emi_m0_gals_slv_swrst_sta | 0：正常；1：使能复位 |
| 2 | infra2netsys_gals_mst_swrst_sta | 0：正常；1：使能复位 |
| 1 | fake_emi1_swrst_sta | 0：正常；1：使能复位 |
| 0 | fake_emi0_swrst_sta | 0：正常；1：使能复位 |

> 说明：位号与位图的错位问题同 `INFRA_GLOBALCON_RST0_SET`（以位描述表为准）。

---

【PDF 第 51 页】

**寄存器：`INFRA_GLOBALCON_RST1_SET`**　地址：`10001080`　功能：Infrasys 常开域（Always-on）复位控制寄存器（第 1 组置位）　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 14 | msdc0_swrst_set | 0：正常；1：使能复位 |
| 13 | i2c_pwr_gate_grst_set | 0：正常；1：使能复位 |
| 12 | spi2_swrst_set | 0：正常；1：使能复位 |
| 11 | auxadc_swrst_set | 0：正常；1：使能复位 |
| 10 | ptp_h_swrst_set | 0：正常；1：使能复位 |
| 9 | ptp_therm_swrst_set | 0：正常；1：使能复位 |
| 8 | ptp_swrst_set | 0：正常；1：使能复位 |
| 7 | uart2_swrst_set | 0：正常；1：使能复位 |
| 6 | uart1_swrst_set | 0：正常；1：使能复位 |
| 5 | uart0_swrst_set | 0：正常；1：使能复位 |
| 4 | spi1_swrst_set | 0：正常；1：使能复位 |
| 3 | spi0_swrst_set | 0：正常 |

> 说明：本页文本在 `spi0_swrst_set` 的描述处换页，位 2:0 的描述位于下一页。位类型均为 WO，复位 0。位图 2:0 可见名称：nfi_swrst_set(2)、i2c_swrst_set(1)、ap_dma_swrst_set(0)。

---

【PDF 第 52 页】

**寄存器：`INFRA_GLOBALCON_RST1_SET`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 3 | spi0_swrst_set | （接上页）1：使能复位 |
| 2 | nfi_swrst_set | 0：正常；1：使能复位 |
| 1 | i2c_swrst_set | 0：正常；1：使能复位 |
| 0 | ap_dma_swrst_set | 0：正常；1：使能复位 |

---

【PDF 第 53 页】

**寄存器：`INFRA_GLOBALCON_RST1_CLR`**　地址：`10001084`　功能：Infrasys 常开域（Always-on）复位控制寄存器（第 1 组清零）　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 14 | msdc0_swrst_clr | 0：正常；1：使能复位 |
| 13 | i2c_pwr_gate_grst_clr | 0：正常；1：使能复位 |
| 12 | spi2_swrst_clr | 0：正常；1：使能复位 |
| 11 | auxadc_swrst_clr | 0：正常；1：使能复位 |
| 10 | ptp_h_swrst_clr | 0：正常；1：使能复位 |
| 9 | ptp_therm_swrst_clr | 0：正常；1：使能复位 |
| 8 | ptp_swrst_clr | 0：正常；1：使能复位 |
| 7 | uart2_swrst_clr | 0：正常；1：使能复位 |
| 6 | uart1_swrst_clr | 0：正常；1：使能复位 |
| 5 | uart0_swrst_clr | 0：正常；1：使能复位 |
| 4 | spi1_swrst_clr | 0：正常；1：使能复位 |
| 3 | spi0_swrst_clr | 0：正常 |

> 说明：本页文本在 `spi0_swrst_clr` 的描述处换页，位 2:0 的描述位于下一页。位类型均为 WO，复位 0；位布局与 `INFRA_GLOBALCON_RST1_SET` 相同。

---

【PDF 第 54 页】

**寄存器：`INFRA_GLOBALCON_RST1_CLR`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 3 | spi0_swrst_clr | （接上页）1：使能复位 |
| 2 | nfi_swrst_clr | 0：正常；1：使能复位 |
| 1 | i2c_swrst_clr | 0：正常；1：使能复位 |
| 0 | ap_dma_swrst_clr | 0：正常；1：使能复位 |

---

【PDF 第 55 页】

**寄存器：`INFRA_GLOBALCON_RST1_STA`**　地址：`10001088`　功能：Infrasys 常开域（Always-on）复位控制寄存器（第 1 组状态）　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 14 | msdc0_swrst_sta | 0：正常；1：使能复位 |
| 13 | i2c_pwr_gate_grst_sta | 0：正常；1：使能复位 |
| 12 | spi2_swrst_sta | 0：正常；1：使能复位 |
| 11 | auxadc_swrst_sta | 0：正常；1：使能复位 |
| 10 | ptp_h_swrst_sta | 0：正常；1：使能复位 |
| 9 | ptp_therm_swrst_sta | 0：正常；1：使能复位 |
| 8 | ptp_swrst_sta | 0：正常；1：使能复位 |
| 7 | uart2_swrst_sta | 0：正常；1：使能复位 |
| 6 | uart1_swrst_sta | 0：正常；1：使能复位 |
| 5 | uart0_swrst_sta | 0：正常；1：使能复位 |
| 4 | spi1_swrst_sta | 0：正常；1：使能复位 |
| 3 | spi0_swrst_sta | 0：正常 |

> 说明：本页文本在 `spi0_swrst_sta` 的描述处换页，位 2:0 的描述位于下一页。位类型均为 RO，复位 0。

---

【PDF 第 56 页】

**寄存器：`INFRA_GLOBALCON_RST1_STA`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 3 | spi0_swrst_sta | （接上页）1：使能复位 |
| 2 | nfi_swrst_sta | 0：正常；1：使能复位 |
| 1 | i2c_swrst_sta | 0：正常；1：使能复位 |
| 0 | ap_dma_swrst_sta | 0：正常；1：使能复位 |

---

【PDF 第 57 页】

**寄存器：`INFRA_GLOBALCON_RST2_SET`**　地址：`10001090`　功能：Infrasys 常开域（Always-on）复位控制寄存器（第 2 组置位）　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 4 | pwm_swrst_set | 0：正常；1：使能复位 |
| 3 | debugtop_ao_swrst_set | 0：正常；1：使能复位 |
| 2 | apxgpt_swrst_set | 0：正常；1：使能复位 |
| 1 | infracfg_ao_mem_reg_swrst_set | 0：正常；1：使能复位 |
| 0 | ap_cirq_eint_swrst_set | 0：正常；1：使能复位 |

> 说明：位图名称列有拆行错位（如 `debugt op_ao_`、`infracfg _ao_m em_reg`、`ap_cirq _eint_s`），按位描述表还原。位类型均为 WO，复位 0。

---

【PDF 第 58 页】

**寄存器：`INFRA_GLOBALCON_RST2_CLR`**　地址：`10001094`　功能：Infrasys 常开域（Always-on）复位控制寄存器（第 2 组清零）　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 4 | pwm_swrst_clr | 0：正常；1：使能复位 |
| 3 | debugtop_ao_swrst_clr | 0：正常；1：使能复位 |
| 2 | apxgpt_swrst_clr | 0：正常；1：使能复位 |
| 1 | infracfg_ao_mem_reg_swrst_clr | 0：正常；1：使能复位 |
| 0 | ap_cirq_eint_swrst_clr | 0：正常；1：使能复位 |

> 说明：位类型均为 WO，复位 0；位布局与 `INFRA_GLOBALCON_RST2_SET` 相同。

---

【PDF 第 59 页】

**寄存器：`INFRA_GLOBALCON_RST2_STA`**　地址：`10001098`　功能：Infrasys 常开域（Always-on）复位控制寄存器（第 2 组状态）　复位值：`00000000`

位描述（Bit(s) Description）：

| 位（Bit(s)） | 名称（Name） | 描述（Description） |
|---|---|---|
| 4 | pwm_swrst_sta | 0：正常；1：使能复位 |
| 3 | debugtop_ao_swrst_sta | 0：正常；1：使能复位 |
| 2 | apxgpt_swrst_sta | 0：正常；1：使能复位 |
| 1 | infracfg_ao_mem_reg_swrst_sta | 0：正常；1：使能复位 |
| 0 | ap_cirq_eint_swrst_sta | 0：正常；1：使能复位 |

> 说明：位类型均为 RO，复位 0。

---

【PDF 第 60 页】

**寄存器：`INFRA_AO_SEC_CG_CON0`**　地址：`10001100`　功能：Infra AO 时钟门控安全使能（CG security enable）控制 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 描述（Description） |
|---|---|---|---|
| 31:0 | sw_cgen_sen_0 | WO | 模块 CG 0 的安全保护（Security protection for Module CG 0） |

**寄存器：`INFRA_AO_SEC_CG_CON1`**　地址：`10001104`　功能：Infra AO 时钟门控安全使能控制 1　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 描述（Description） |
|---|---|---|---|
| 31:0 | sw_cgen_sen_1 | WO | 模块 CG 1 的安全保护（Security protection for Module CG 1） |

**寄存器：`INFRA_AO_SEC_CG_CON2`**　地址：`10001108`　功能：Infra AO 时钟门控安全使能控制 2　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 描述（Description） |
|---|---|---|---|
| 31:0 | sw_cgen_sen_2 | WO | 模块 CG 2 的安全保护（Security protection for Module CG 2） |

---

【PDF 第 61 页】

**寄存器：`INFRA_AO_SEC_RST_CON0`**　地址：`10001110`　功能：Infra AO 复位安全使能（RST security enable）控制 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 描述（Description） |
|---|---|---|---|
| 31:0 | sw_rst_sen_0 | WO | 模块 RST 0 的安全保护（Security protection for Module RST 0） |

**寄存器：`INFRA_AO_SEC_RST_CON1`**　地址：`10001114`　功能：Infra AO 复位安全使能控制 1　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 描述（Description） |
|---|---|---|---|
| 31:0 | sw_rst_sen_1 | WO | 模块 RST 1 的安全保护（Security protection for Module RST 1） |

**寄存器：`INFRA_AO_SEC_RST_CON2`**　地址：`10001118`　功能：Infra AO 复位安全使能控制 2　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 描述（Description） |
|---|---|---|---|
| 31:0 | sw_rst_sen_2 | WO | 模块 RST 2 的安全保护（Security protection for Module RST 2） |

---

【PDF 第 62 页】

模块名（Module name）：`infracfg_ao_auto_gen_reg`　基地址（Base address）：`+0x1000_3000`

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 10003000 | EIP_DCM_IDLE | 32 | Infrasys EIP DCM 控制寄存器 |
| 10003004 | EIP_MBIST_PD_CTRL_0 | 32 | Infrasys EIP MBIST PD 控制寄存器 0 |
| 10003008 | EMI_APB_RX_CG_MASK | 32 | infra misc 寄存器 |
| 1000300C | EMI_MPU_APB_RX_CG_MASK | 32 | infra misc 寄存器 |
| 10003010 | EMI_MBIST_PD_CTRL_0 | 32 | EMI MBIST PD 控制 0 |
| 10003014 | EMI_MBIST_PD_CTRL_1 | 32 | EMI MBIST PD 控制 1 |
| 10003018 | PCIE_INTERRUPT_MUX_SEL | 32 | PCIe 中断多路选择（interrupt mux select）寄存器 |
| 1000301C | rg_pcie_irq_crtl | 32 | PCIe IRQ 控制寄存器（原文拼写为 crtl，保留原文） |
| 10003020 | PCIE_M_urgent | 32 | PCIe 主机（master）urgent |
| 10003024 | PCIE_M1_urgent | 32 | PCIe 主机 1 urgent |
| 10003028 | PCIE_M2_urgent | 32 | PCIe 主机 2 urgent |
| 1000302C | PCIE_M3_urgent | 32 | PCIe 主机 3 urgent |
| 10003030 | PEXTP_SRAM_PD_CTRL_0 | 32 | PCIe SRAM PD 控制 0 |
| 10003034 | PEXTP_SRAM_PD_CTRL_1 | 32 | PCIe SRAM PD 控制 1 |
| 10003038 | SSUSB_SRAM_PD_CTRL_0 | 32 | SSUSB SRAM PD 控制 0 |
| 1000303C | SSUSB_SRAM_PD_CTRL_1 | 32 | SSUSB SRAM PD 控制 1 |
| 10003040 | SSUSB_I2C_MODE_CTRL | 32 | SSUSB I2C 模式控制 |
| 10003044 | CQDMA_SRAM_PD_CTRL | 32 | CQDMA SRAM PD 控制 |
| 10003048 | SRAMROM_MEM_PD_CTRL | 32 | SRAMROM ROM/RAM 电源（power）控制 |
| 1000304C | SRAMROM_MISC | 32 | SRAMROM MISC 寄存器 |
| 10003050 | AUDIO_SRAM_PD_CTRL | 32 | 音频（Audio）SRAM PD 控制 |
| 10003054 | infra_ao_debug_mon_sel_0 | 32 | debug_mon_sel_0 |
| 10003058 | infra_ao_debug_mon_sel_1 | 32 | debug_mon_sel_1 |
| 1000305C | infra_ao_debug_mon_sel_2 | 32 | debug_mon_sel_2 |
| 10003060 | infra_ao_debug_mon_sel_3 | 32 | debug_mon_sel_3 |
| 10003064 | infra_ao_debug_mon_sel | 32 | infra_ao_debug_mon_sel |
| 10003068 | rg_delsel_0 | 32 | DESEL 0 |
| 1000306C | rg_delsel_1 | 32 | DESEL 1 |
| 10003070 | rg_delsel_2 | 32 | DESEL 2 |
| 10003074 | rg_delsel_3 | 32 | DESEL 3 |
| 10003078 | rg_delsel_4 | 32 | DESEL 4 |
| 1000307C | rg_delsel_5 | 32 | DESEL 5 |
| 10003080 | rg_delsel_6 | 32 | DESEL 6 |
| 10003084 | rg_delsel_7 | 32 | DESEL 7 |
| 10003088 | rg_delsel_8 | 32 | DESEL 8 |
| 1000308C | rg_delsel_9 | 32 | DESEL 9 |
| 10003090 | rg_delsel_10 | 32 | DESEL 10 |
| 10003094 | DBG_HUID_0 | 32 | （本页无功能描述，原 PDF 为空） |
| 10003098 | DBG_HUID_1 | 32 | （本页无功能描述，原 PDF 为空） |
| 1000309C | DBG_HUID_2 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030A0 | DBG_HUID_3 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030A4 | DBG_HUK_0 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030A8 | DBG_HUK_1 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030AC | DBG_HUK_2 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030B0 | DBG_HUK_3 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030B4 | DBG_HUK_4 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030B8 | DBG_HUK_5 | 32 | （本页无功能描述，原 PDF 为空） |

> 说明：本页为模块寄存器列表页，文本在 `DBG_HUK_5` 处换页，后续寄存器位于下一页。

---

【PDF 第 63 页】

模块名（Module name）：`infracfg_ao_auto_gen_reg`（寄存器列表继续）

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 100030BC | DBG_HUK_6 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030C0 | DBG_HUK_7 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030C4 | DBG_HWBDK | 32 | （本页无功能描述，原 PDF 为空） |
| 100030C8 | EFUSE_NETSYS_SRM_RP_0 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030CC | EFUSE_NETSYS_SRM_RP_1 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030D0 | EFUSE_NETSYS_SRM_RP_2 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030D4 | EFUSE_NETSYS_SRM_RP_3 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030D8 | EFUSE_INFRA_SRM_RP_0 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030DC | EFUSE_INFRA_SRM_RP_1 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030E0 | EFUSE_INFRA_SRM_RP_2 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030E4 | infra_debug_mon_out | 32 | （本页无功能描述，原 PDF 为空） |
| 100030E8 | tops2emi_gals_slpprot | 32 | （本页无功能描述，原 PDF 为空） |
| 100030EC | tops2emi_gals_slpprot_1 | 32 | （本页无功能描述，原 PDF 为空） |
| 100030F0 | tops2infra_gals_slpprot | 32 | （本页无功能描述，原 PDF 为空） |
| 100030F4 | infra2tops_gals_slpprot | 32 | （本页无功能描述，原 PDF 为空） |
| 100030F8 | infra2tops_npu_slpprot_en | 32 | （本页无功能描述，原 PDF 为空） |
| 100030FC | tops2infra_npu_slpprot_rdy | 32 | （本页无功能描述，原 PDF 为空） |
| 10003100 | master_addr_extension | 32 | 主机地址扩展（Master address extension） |
| 10003104 | CHN_EMI_MBIST_PD_CTRL_0 | 32 | reg_chn_emi_mbist_pd_0_CHA |
| 10003108 | CHN_EMI_MBIST_PD_CTRL_1 | 32 | reg_chn_emi_mbist_pd_1_CHA |
| 1000310C | hang_free_prot_infra_ao | 32 | hang_free_prot_infra_ao |
| 10003110 | hang_free_prot_infra_pd_0 | 32 | hang_free_prot_infra_pd_0 |
| 10003114 | hang_free_prot_infra_pd_1 | 32 | hang_free_prot_infra_pd_1 |
| 10003118 | hang_free_prot_peri_ao | 32 | hang_free_prot_peri_ao |
| 1000311C | hang_free_prot_peri_pd_0 | 32 | hang_free_prot_peri_pd_0 |
| 10003120 | hang_free_prot_peri_pd_1 | 32 | hang_free_prot_peri_pd_1 |

> 说明：本页文本在 `hang_free_prot_peri_pd_1` 处换页，后续寄存器位于下一页。

---

【PDF 第 64 页】

**寄存器：`EIP_DCM_IDLE`**　地址：`10003000`　功能：Infrasys EIP DCM 控制寄存器　复位值：`00000001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | eip_dcm_idle | RW | 1 | 使能 EIP DCM 空闲。0：禁用；1：使能 |

**寄存器：`EIP_MBIST_PD_CTRL_0`**　地址：`10003004`　功能：Infrasys EIP MBIST PD 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | eip_mbist_pd0_0 | RW | 0 | Infrasys EIP MBIST PD 控制寄存器位。0：禁用；1：使能 |

---

【PDF 第 65 页】

**寄存器：`EMI_APB_RX_CG_MASK`**　地址：`10003008`　功能：infra misc 寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | emi_apb_rx_cg_mask | RW | 0 | 用于 EMI APB RX 时钟门控掩码（cg mask）的 infra misc 寄存器。0：禁用；1：使能 |

**寄存器：`EMI_MPU_APB_RX_CG_MASK`**　地址：`1000300C`　功能：infra misc 寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | emi_mpu_apb_rx_cg_mask | RW | 0 | 用于 EMI mpu APB RX 时钟门控掩码（cg mask）的 infra misc 寄存器。0：禁用；1：使能 |

> 提取说明：第二个寄存器的名称在页头拆行显示为 `EMI_MPU_APB_RX_CG_MAS K`（K 单独成行），实际名称为 `EMI_MPU_APB_RX_CG_MASK`（与目录页一致）。

---

【PDF 第 66 页】

**寄存器：`EMI_MBIST_PD_CTRL_0`**　地址：`10003010`　功能：EMI MBIST PD 控制 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | emi_mbist_pd0_1 | RW | 0 | infra EMI MBIST 0 PD 控制寄存器。0：禁用；1：使能 |
| 0 | emi_mbist_pd0_0 | RW | 0 | infra EMI MBIST 0 PD 控制寄存器。0：禁用；1：使能 |

---

【PDF 第 67 页】

**寄存器：`EMI_MBIST_PD_CTRL_1`**　地址：`10003014`　功能：EMI MBIST PD 控制 1　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | emi_mbist_pd1_1 | RW | 0 | infra EMI MBIST 1 PD 控制寄存器。0：禁用；1：使能 |
| 0 | emi_mbist_pd1_0 | RW | 0 | infra EMI MBIST 1 PD 控制寄存器。0：禁用；1：使能 |

**寄存器：`PCIE_INTERRUPT_MUX_SEL`**　地址：`10003018`　功能：PCIe 中断多路选择（interrupt mux select）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | pcie_interrupt_mux_sel | RW | 0 | PCIe 中断多路选择信号。0：PCIe 原始中断信号；1：WED 处理后的中断信号 |

---

【PDF 第 68 页】

**寄存器：`rg_pcie_irq_crtl`**　地址：`1000301C`　功能：PCIe IRQ 控制寄存器（原文功能列拼写为 "PICe IRQ control register"，保留原文）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 2 | rg_pcie_irq_crtl_p3 | RW | 0 | 0：禁用 PCIe 桥接至 WED，发送 IRQ 至 GIC；1：使能 PCIe 桥接至 WED（原文 "bride" 疑为 "bridge" 拼写错误，译文按 bridge 理解） |
| 1 | rg_pcie_irq_crtl_p1 | RW | 0 | 同上 |
| 0 | rg_pcie_irq_crtl_p0 | RW | 0 | 同上 |

**寄存器：`PCIE_M_urgent`**　地址：`10003020`　功能：PCIe 主机（master）urgent　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | pcie_m_urgent | RW | 0 | 当大量事务（transactions）进入时 PCIe 发送 urgent 至 EMI。0：不发送 urgent 至 EMI；1：发送 urgent 至 EMI |

---

【PDF 第 69 页】

**寄存器：`PCIE_M1_urgent`**　地址：`10003024`　功能：PCIe 主机 1（master1）urgent　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | pcie_m1_urgent | RW | 0 | 当大量事务进入时 PCIe 发送 urgent 至 EMI。0：不发送 urgent 至 EMI；1：发送 urgent 至 EMI |

**寄存器：`PCIE_M2_urgent`**　地址：`10003028`　功能：PCIe 主机 2（master2）urgent　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | pcie_m2_urgent | RW | 0 | 当大量事务进入时 PCIe 发送 urgent 至 EMI。0：不发送 urgent 至 EMI；1：发送 urgent 至 EMI |

---

【PDF 第 70 页】

**寄存器：`PCIE_M3_urgent`**　地址：`1000302C`　功能：PCIe 主机 3（master3）urgent　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | pcie_m3_urgent | RW | 0 | 当大量事务进入时 PCIe 发送 urgent 至 EMI。0：不发送 urgent 至 EMI；1：发送 urgent 至 EMI |

**寄存器：`PEXTP_SRAM_PD_CTRL_0`**　地址：`10003030`　功能：PCIe SRAM PD 控制 0　复位值：`00FFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 23:0 | pcie_mem_pwr_off_0 | RW | 1（全位） | infra PCIe SRAM 0 PD 控制寄存器。0：上电（Power on）；1：断电（Power down） |

---

【PDF 第 71 页】

**寄存器：`PEXTP_SRAM_PD_CTRL_1`**　地址：`10003034`　功能：PCIe SRAM PD 控制 1　复位值：`00FFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 23:0 | pcie_mem_pwr_off_1 | RW | 1（全位） | infra PCIe SRAM 1 PD 控制寄存器。0：上电（Power on）；1：断电（Power down） |

**寄存器：`SSUSB_SRAM_PD_CTRL_0`**　地址：`10003038`　功能：SSUSB SRAM PD 控制 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 11:0 | ssusb_sram_pd_0 | RW | 0 | infra SSUSB SRAM 0 PD 控制寄存器。0：禁用；1：使能 |

---

【PDF 第 72 页】

**寄存器：`SSUSB_SRAM_PD_CTRL_1`**　地址：`1000303C`　功能：SSUSB SRAM PD 控制 1　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 11:0 | ssusb_sram_pd_1 | RW | 0 | infra SSUSB SRAM 1 PD 控制寄存器。0：禁用；1：使能 |

**寄存器：`SSUSB_I2C_MODE_CTRL`**　地址：`10003040`　功能：SSUSB I2C 模式控制　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | ssusb_i2c_mode_p1 | RW | 0 | SSUSB I2C 模式 p1 控制寄存器。0：禁用；1：使能 |
| 0 | ssusb_i2c_mode | RW | 0 | SSUSB I2C 模式控制寄存器。0：禁用；1：使能 |

---

【PDF 第 73 页】

**寄存器：`CQDMA_SRAM_PD_CTRL`**　地址：`10003044`　功能：CQDMA SRAM PD 控制　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | cqdma_sram_pd | RW | 0 | CQDMA SRAM 断电（power down）控制。0：上电（Power on）；1：断电（Power down） |

---

【PDF 第 74 页】

**寄存器：`SRAMROM_MEM_PD_CTRL`**　地址：`10003048`　功能：SRAMROM ROM/RAM 电源（power）控制　复位值：`00000300`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 10 | sramrom_ram_pd | RW | 0 | SRAMROM RAM 断电（power down）控制。0：上电（Power on）；1：断电（Power down） |
| 9 | sramrom_ram_slpb | RW | 1 | SRAMROM RAM 睡眠模式控制。0：使能睡眠模式；1：禁用睡眠模式 |
| 8 | sramrom_ram_isointb | RW | 1 | SRAMROM RAM 隔离（isolation）控制。0：使能隔离；1：禁用隔离 |
| 7:0 | sramrom_rom_pd | RW | 0 | SRAMROM ROM 断电控制。0：上电；1：断电 |

> 说明：复位值 `00000300` 与位 9:8 复位 1 一致。

---

【PDF 第 75 页】

**寄存器：`SRAMROM_MISC`**　地址：`1000304C`　功能：SRAMROM MISC 寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 2 | l2c_sram_early_response_enable | RW | 0 | L2C SRAM 提前响应（early response）特性控制。0：禁用 l2c_sram 写提前响应特性；1：使能 l2c_sram 写提前响应特性 |
| 1 | l2c_sram_pdn | RW | 0 | 当 L2C 断电时，置位此位以避免访问 L2C。0：L2C SRAM 上电时；1：L2C SRAM 断电时 |
| 0 | sramrom_cg_disable | RW | 0 | SRAMROM 自动时钟门控（auto clock gating）控制。0：自动时钟门控；1：禁用自动时钟门控 |

---

【PDF 第 76 页】

**寄存器：`AUDIO_SRAM_PD_CTRL`**　地址：`10003050`　功能：音频（Audio）SRAM PD 控制　复位值：`00000001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | audio_sram_pd | RW | 1 | AUDIO SRAM 断电（power down）控制。0：上电（Power on）；1：断电（Power down） |

**寄存器：`infra_ao_debug_mon_sel_0`**　地址：`10003054`　功能：debug_mon_sel_0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | infra_ao_debug_mon_sel_0 | RW | 0 | infra_ao_debug_mon_sel_0。0：默认（Default）；其他值：查表（Lookup table） |

---

【PDF 第 77 页】

**寄存器：`infra_ao_debug_mon_sel_1`**　地址：`10003058`　功能：debug_mon_sel_1　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | infra_ao_debug_mon_sel_1 | RW | 0 | infra_ao_debug_mon_sel_1。0：默认（Default）；其他值：查表（Lookup table） |

**寄存器：`infra_ao_debug_mon_sel_2`**　地址：`1000305C`　功能：debug_mon_sel_2　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | infra_ao_debug_mon_sel_2 | RW | 0 | infra_ao_debug_mon_sel_2。0：默认（Default）；其他值：查表（Lookup table） |

---

【PDF 第 78 页】

**寄存器：`infra_ao_debug_mon_sel_3`**　地址：`10003060`　功能：debug_mon_sel_3　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | infra_ao_debug_mon_sel_3 | RW | 0 | infra_ao_debug_mon_sel_3。0：默认（Default）；其他值：查表（Lookup table） |

**寄存器：`infra_ao_debug_mon_sel`**　地址：`10003064`　功能：infra_ao_debug_mon_sel　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:0 | infra_ao_debug_mon_sel | RW | 0 | infra_ao_debug_mon_sel。0：默认（Default）；其他值：查表（Lookup table） |

---

【PDF 第 79 页】

**寄存器：`rg_delsel_0`**　地址：`10003068`　功能：DESEL 0　复位值：`00100000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 20 | rg_use_default_delsel_0 | RW | 1 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |
| 19:0 | rg_delsel_0 | RW | 0 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |

> 说明：复位值 `00100000` 与位 20 复位 1 一致。

---

【PDF 第 80 页】

**寄存器：`rg_delsel_1`**　地址：`1000306C`　功能：DESEL 1　复位值：`00100000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 20 | rg_use_default_delsel_1 | RW | 1 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |
| 19:0 | rg_delsel_1 | RW | 0 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |

---

【PDF 第 81 页】

**寄存器：`rg_delsel_2`**　地址：`10003070`　功能：DESEL 2　复位值：`00100000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 20 | rg_use_default_delsel_2 | RW | 1 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |
| 19:0 | rg_delsel_2 | RW | 0 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |

---

【PDF 第 82 页】

**寄存器：`rg_delsel_3`**　地址：`10003074`　功能：DESEL 3　复位值：`00100000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 20 | rg_use_default_delsel_3 | RW | 1 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |
| 19:0 | rg_delsel_3 | RW | 0 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |

---

【PDF 第 83 页】

**寄存器：`rg_delsel_4`**　地址：`10003078`　功能：DESEL 4　复位值：`00100000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 20 | rg_use_default_delsel_4 | RW | 1 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |
| 19:0 | rg_delsel_4 | RW | 0 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |

---

【PDF 第 84 页】

**寄存器：`rg_delsel_5`**　地址：`1000307C`　功能：DESEL 5　复位值：`00100000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 20 | rg_use_default_delsel_5 | RW | 1 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |
| 19:0 | rg_delsel_5 | RW | 0 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |

---

【PDF 第 85 页】

**寄存器：`rg_delsel_6`**　地址：`10003080`　功能：DESEL 6　复位值：`00100000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 20 | rg_use_default_delsel_6 | RW | 1 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |
| 19:0 | rg_delsel_6 | RW | 0 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |

---

【PDF 第 86 页】

**寄存器：`rg_delsel_7`**　地址：`10003084`　功能：DESEL 7　复位值：`00100000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 20 | rg_use_default_delsel_7 | RW | 1 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |
| 19:0 | rg_delsel_7 | RW | 0 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |

---

【PDF 第 87 页】

**寄存器：`rg_delsel_8`**　地址：`10003088`　功能：DESEL 8　复位值：`00100000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 20 | rg_use_default_delsel_8 | RW | 1 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |
| 19:0 | rg_delsel_8 | RW | 0 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |

---

【PDF 第 88 页】

**寄存器：`rg_delsel_9`**　地址：`1000308C`　功能：DESEL 9　复位值：`00100000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 20 | rg_use_default_delsel_9 | RW | 1 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |
| 19:0 | rg_delsel_9 | RW | 0 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |

---

【PDF 第 89 页】

**寄存器：`rg_delsel_10`**　地址：`10003090`　功能：DESEL 10　复位值：`00100000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 20 | rg_use_default_delsel_10 | RW | 1 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |
| 19:0 | rg_delsel_10 | RW | 0 | MBIST 配置 SRAM delsel。0：禁用；1：使能 |

**寄存器：`DBG_HUID_0`**　地址：`10003094`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | dbg_huid_0 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：未烧写（Not blown）；1：已烧写（Blown） |

---

【PDF 第 90 页】

**寄存器：`DBG_HUID_1`**　地址：`10003098`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | dbg_huid_1 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：未烧写（Not blown）；1：已烧写（Blown） |

**寄存器：`DBG_HUID_2`**　地址：`1000309C`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | dbg_huid_2 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：未烧写（Not blown）；1：已烧写（Blown） |

---

【PDF 第 91 页】

**寄存器：`DBG_HUID_3`**　地址：`100030A0`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | dbg_huid_3 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：未烧写（Not blown）；1：已烧写（Blown） |

**寄存器：`DBG_HUK_0`**　地址：`100030A4`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | dbg_huk_0 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：未烧写（Not blown）；1：已烧写（Blown） |

---

【PDF 第 92 页】

**寄存器：`DBG_HUK_1`**　地址：`100030A8`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | dbg_huk_1 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：未烧写（Not blown）；1：已烧写（Blown） |

**寄存器：`DBG_HUK_2`**　地址：`100030AC`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | dbg_huk_2 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：未烧写（Not blown）；1：已烧写（Blown） |

---

【PDF 第 93 页】

**寄存器：`DBG_HUK_3`**　地址：`100030B0`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | dbg_huk_3 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：未烧写（Not blown）；1：已烧写（Blown） |

**寄存器：`DBG_HUK_4`**　地址：`100030B4`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | dbg_huk_4 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：未烧写（Not blown）；1：已烧写（Blown） |

---

【PDF 第 94 页】

**寄存器：`DBG_HUK_5`**　地址：`100030B8`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | dbg_huk_5 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：未烧写（Not blown）；1：已烧写（Blown） |

**寄存器：`DBG_HUK_6`**　地址：`100030BC`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | dbg_huk_6 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：未烧写（Not blown）；1：已烧写（Blown） |

---

【PDF 第 95 页】

**寄存器：`DBG_HUK_7`**　地址：`100030C0`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | dbg_huk_7 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：未烧写（Not blown）；1：已烧写（Blown） |

**寄存器：`DBG_HWBDK`**　地址：`100030C4`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | dbg_hwbdk_disable | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：未烧写（Not blown）；1：已烧写（Blown） |
| 0 | dbg_hwbdk_valid | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：未烧写（Not blown）；1：已烧写（Blown） |

---

【PDF 第 96 页】

**寄存器：`EFUSE_NETSYS_SRM_RP_0`**　地址：`100030C8`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | efuse_netsys_srm_rp_0 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：已烧写（Blown）；1：未烧写（Not blown） |

**寄存器：`EFUSE_NETSYS_SRM_RP_1`**　地址：`100030CC`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | efuse_netsys_srm_rp_1 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：已烧写（Blown）；1：未烧写（Not blown） |

> 说明：本寄存器描述中 0/1 的烧写含义与 `DBG_HUID/HUK` 系列相反（此处 0=Blown、1=Not blown），系原文档原文如此。

---

【PDF 第 97 页】

**寄存器：`EFUSE_NETSYS_SRM_RP_2`**　地址：`100030D0`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | efuse_netsys_srm_rp_2 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：已烧写（Blown）；1：未烧写（Not blown） |

**寄存器：`EFUSE_NETSYS_SRM_RP_3`**　地址：`100030D4`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:0 | efuse_netsys_srm_rp_3 | RO | 0 | 测试 eFuse s2p_rx 是否获取到值。0：已烧写（Blown）；1：未烧写（Not blown） |

---

【PDF 第 98 页】

**寄存器：`EFUSE_INFRA_SRM_RP_0`**　地址：`100030D8`　功能：（目录页无功能描述）　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | efuse_infra_srm_rp_0 | RO | 1（全位） | 测试 eFuse s2p_rx 是否获取到值。0：已烧写（Blown）；1：未烧写（Not blown） |

**寄存器：`EFUSE_INFRA_SRM_RP_1`**　地址：`100030DC`　功能：（目录页无功能描述）　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | efuse_infra_srm_rp_1 | RO | 1（全位） | 测试 eFuse s2p_rx 是否获取到值。0：已烧写（Blown）；1：未烧写（Not blown） |

---

【PDF 第 99 页】

**寄存器：`EFUSE_INFRA_SRM_RP_2`**　地址：`100030E0`　功能：（目录页无功能描述）　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | efuse_infra_srm_rp_2 | RO | 1（全位） | 测试 eFuse s2p_rx 是否获取到值。0：已烧写（Blown）；1：未烧写（Not blown） |

**寄存器：`infra_debug_mon_out`**　地址：`100030E4`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | infra_debug_mon_out | RO | 0 | infra_debug_mon_out。0：禁用（Disable）；其他值：查表（Lookup table） |

---

【PDF 第 100 页】

**寄存器：`tops2emi_gals_slpprot`**　地址：`100030E8`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 24 | tops2emi_gals_rx_slpprot_en_comb | RO | 0 | （本页无描述文本） |
| 20 | tops2emi_gals_rx_slpprot_rdy | RO | 0 | （本页无描述文本） |
| 18:16 | tops2emi_gals_rx_slpprot_en | RW | 0 | （本页无描述文本） |
| 4 | tops2emi_gals_tx_slpprot_rdy | RO | 0 | （本页无描述文本） |
| 2:0 | tops2emi_gals_tx_slpprot_en | RW | 0 | （本页无描述文本） |

> 提取说明：本页位图名称列拆行错位（如 `tops2e mi_gals _rx_slp prot_e n_com b` 等），按位描述表还原；本页位描述仅列出位名、无描述文本（原 PDF 如此）。位名语义：GALS 睡眠保护（slpprot）接收/发送方向的使能与就绪信号。

---

【PDF 第 101 页】

**寄存器：`tops2emi_gals_slpprot_1`**　地址：`100030EC`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 24 | tops2emi_gals_rx_slpprot_en_comb_1 | RO | 0 | （本页无描述文本） |
| 20 | tops2emi_gals_rx_slpprot_rdy_1 | RO | 0 | （本页无描述文本） |
| 18:16 | tops2emi_gals_rx_slpprot_en_1 | RW | 0 | （本页无描述文本） |
| 4 | tops2emi_gals_tx_slpprot_rdy_1 | RO | 0 | （本页无描述文本） |
| 2:0 | tops2emi_gals_tx_slpprot_en_1 | RW | 0 | （本页无描述文本） |

---

【PDF 第 102 页】

**寄存器：`tops2infra_gals_slpprot`**　地址：`100030F0`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 24 | tops2infra_gals_rx_slpprot_rdy | RO | 0 | （本页无描述文本） |
| 16 | tops2infra_gals_rx_slpprot_en | RW | 0 | （本页无描述文本） |
| 4 | tops2infra_gals_tx_slpprot_rdy | RO | 0 | （本页无描述文本） |
| 0 | tops2infra_gals_tx_slpprot_en | RW | 0 | （本页无描述文本） |

---

【PDF 第 103 页】

**寄存器：`infra2tops_gals_slpprot`**　地址：`100030F4`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 24 | infra2tops_gals_rx_slpprot_rdy | RO | 0 | （本页无描述文本） |
| 16 | infra2tops_gals_rx_slpprot_en | RW | 0 | （本页无描述文本） |
| 4 | infra2tops_gals_tx_slpprot_rdy | RO | 0 | （本页无描述文本） |
| 0 | infra2tops_gals_tx_slpprot_en | RW | 0 | （本页无描述文本） |

**寄存器：`infra2tops_npu_slpprot_en`**　地址：`100030F8`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 27:8 | infra2tops_npu_slpprot_en2 | RW | 0 | （本页无描述文本） |
| 5:0 | infra2tops_npu_slpprot_en1 | RW | 0 | （本页无描述文本） |

---

【PDF 第 104 页】

**寄存器：`tops2infra_npu_slpprot_rdy`**　地址：`100030FC`　功能：（目录页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 27:8 | tops2infra_npu_slpprot_rdy2 | RO | 0 | （本页无描述文本） |
| 5:0 | tops2infra_npu_slpprot_rdy1 | RO | 0 | （本页无描述文本） |

**寄存器：`master_addr_extension`**　地址：`10003100`　功能：主机地址扩展（Master address extension）　复位值：`00008000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | master_addr_extension | RW | 00008000 | （本页无描述文本） |

---

【PDF 第 105 页】

**寄存器：`CHN_EMI_MBIST_PD_CTRL_0`**　地址：`10003104`　功能：reg_chn_emi_mbist_pd_0_CHA　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | chn_emi_mbist_pd0_1 | RW | 0 | infra 通道（channel）EMI MBIST 0 PD 控制寄存器。0：禁用；1：使能 |
| 0 | chn_emi_mbist_pd0_0 | RW | 0 | infra 通道 EMI MBIST 0 PD 控制寄存器。0：禁用；1：使能 |

---

【PDF 第 106 页】

**寄存器：`CHN_EMI_MBIST_PD_CTRL_1`**　地址：`10003108`　功能：reg_chn_emi_mbist_pd_1_CHA　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | chn_emi_mbist_pd1_1 | RW | 0 | infra 通道（channel）EMI MBIST 1 PD 控制寄存器。0：禁用；1：使能 |
| 0 | chn_emi_mbist_pd1_0 | RW | 0 | infra 通道 EMI MBIST 1 PD 控制寄存器。0：禁用；1：使能 |

**寄存器：`hang_free_prot_infra_ao`**　地址：`1000310C`　功能：hang_free_prot_infra_ao　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | hang_free_prot_infra_ao | RW | 1（全位） | （本页无描述文本） |

---

【PDF 第 107 页】

**寄存器：`hang_free_prot_infra_pd_0`**　地址：`10003110`　功能：hang_free_prot_infra_pd_0　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | hang_free_prot_infra_pd_0 | RW | 1（全位） | （本页无描述文本） |

**寄存器：`hang_free_prot_infra_pd_1`**　地址：`10003114`　功能：hang_free_prot_infra_pd_1　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | hang_free_prot_infra_pd_1 | RW | 1（全位） | （本页无描述文本） |

**寄存器：`hang_free_prot_peri_ao`**　地址：`10003118`　功能：hang_free_prot_peri_ao　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | hang_free_prot_peri_ao | RW | 1（全位） | （本页无描述文本） |

---

【PDF 第 108 页】

**寄存器：`hang_free_prot_peri_pd_0`**　地址：`1000311C`　功能：hang_free_prot_peri_pd_0　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | hang_free_prot_peri_pd_0 | RW | 1（全位） | （本页无描述文本） |

**寄存器：`hang_free_prot_peri_pd_1`**　地址：`10003120`　功能：hang_free_prot_peri_pd_1　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | hang_free_prot_peri_pd_1 | RW | 1（全位） | （本页无描述文本） |

---

【PDF 第 109 页】

模块名（Module name）：`infracfg`　基地址（Base address）：`+0x1020_9000`

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 10209004 | INFRASYS_NETSYS_SLPPROT | 32 | netsys 相关 GALS 睡眠保护使能（sleep protect enable） |
| 10209008 | INFRASYS_NETSYS_BIST_CON_0 | 32 | netsys 相关 GALS BIST 控制寄存器 0 |
| 1020900C | INFRASYS_NETSYS_BIST_CON_1 | 32 | netsys 相关 GALS BIST 控制寄存器 1 |
| 10209010 | INFRASYS_NETSYS_BIST_CON_2 | 32 | netsys 相关 GALS BIST 控制寄存器 2 |
| 10209014 | INFRASYS_TOPS_SLPPROT | 32 | TOPS 相关 GALS 睡眠保护使能 |
| 10209018 | INFRASYS_TOPS_BIST_CON_0 | 32 | TOPS 相关 GALS BIST 控制寄存器 0 |
| 1020901C | INFRASYS_TOPS_BIST_CON_1 | 32 | TOPS 相关 GALS BIST 控制寄存器 1 |
| 10209020 | INFRASYS_TOPS_BIST_CON_2 | 32 | TOPS 相关 GALS BIST 控制寄存器 2 |
| 10209024 | TOPS2EMI0_GALS_DBG | 32 | TOP2EMI0 GALS 调试读（debug read） |
| 10209028 | TOPS2EMI1_GALS_DBG | 32 | TOP2EMI1 GALS 调试读 |
| 1020902C | TOPS2AP_GALS_DBG | 32 | TOP2INFRA GALS 调试读 |
| 10209030 | TOPS_GALS_SLV_CTL | 32 | TOP GALS 控制设置（control setting）寄存器 |
| 10209034 | INFRA2TOPS_GALS_DBG | 32 | INFRA2TOPS GALS 调试读 |
| 10209040 | INFRA2NETSYS_GALS_DBG | 32 | INFRA2NETSYS GALS 调试读 |
| 10209044 | INFRA2NETSYS_GALS_MST_CTL | 32 | NETSYS GALS 控制设置寄存器 |
| 10209048 | INFRA2TOPS_GALS_MST_CTL | 32 | TOPS GALS 控制设置寄存器 |
| 1020904C | NETSYS2INFRA_GALS_DBG | 32 | NETSYS2INFRA GALS 调试读 |
| 10209050 | NETSYS2EMI_GALS_DBG | 32 | NETSYS2EMI GALS 调试读 |
| 10209054 | NETSYS_GALS_SLV_CTL | 32 | NETSYS 从（slave）GALS 控制设置寄存器 |

> 提取说明：部分寄存器名称在文本中拆行（如 `INFRASYS_NETSYS_BIST_CON _0`），按语义还原。本页文本在 `NETSYS_GALS_SLV_CTL` 处换页，后续寄存器位于下一页。

---

【PDF 第 110 页】

**寄存器：`INFRASYS_NETSYS_SLPPROT`**　地址：`10209004`　功能：netsys 相关 GALS 睡眠保护使能　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 13 | netsys2emi_m1_gals_slpprot_rdy_tx | RO | 0 | netsys2emi_m1 GALS 睡眠保护（sleep protect）TX 就绪（ready） |
| 12 | netsys2emi_m1_gals_slpprot_rdy_rx | RO | 0 | netsys2emi_m1 GALS 睡眠保护 RX 就绪 |
| 11 | netsys2infra_gals_slpprot_rdy_tx | RO | 0 | netsys2infra GALS 睡眠保护 TX 就绪 |
| 10 | netsys2infra_gals_slpprot_rdy_rx | RO | 0 | netsys2infra GALS 睡眠保护 RX 就绪 |
| 9 | infra2netsys_gals_slpprot_rdy_tx | RO | 0 | infra2netsys GALS 睡眠保护 TX 就绪 |
| 8 | infra2netsys_gals_slpprot_rdy_rx | RO | 0 | infra2netsys GALS 睡眠保护 RX 就绪 |
| 5 | netsys2emi_m1_gals_slpprot_en_tx | RW | 0 | netsys2emi_m1 GALS 睡眠保护 TX 使能（enable） |
| 4 | netsys2emi_m1_gals_slpprot_en_rx | RW | 0 | netsys2emi_m1 GALS 睡眠保护 RX 使能 |
| 3 | netsys2infra_gals_slpprot_en_tx | RW | 0 | netsys2infra GALS 睡眠保护 TX 使能 |
| 2 | netsys2infra_gals_slpprot_en_rx | RW | 0 | netsys2infra GALS 睡眠保护 RX 使能 |
| 1 | infra2netsys_gals_slpprot_en_tx | RW | 0 | infra2netsys GALS 睡眠保护 TX 使能 |
| 0 | infra2netsys_gals_slpprot_en_rx | RW | 0 | infra2netsys GALS 睡眠保护 RX 使能 |

---

【PDF 第 111 页】

**寄存器：`INFRASYS_NETSYS_BIST_CON_0`**　地址：`10209008`　功能：netsys 相关 GALS BIST 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 12 | infra2netsys_bist_fail | RO | 0 | infra2netsys BIST 失败（fail） |
| 8 | infra2netsys_bist_done | RO | 0 | infra2netsys BIST 完成（done） |
| 0 | infra2netsys_bist_en | RW | 0 | infra2netsys BIST 使能（enable） |

**寄存器：`INFRASYS_NETSYS_BIST_CON_1`**　地址：`1020900C`　功能：netsys 相关 GALS BIST 控制寄存器 1　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | infra2netsys_bist_ctrl_1 | RW | 1（全位） | infra2netsys BIST 控制寄存器 1 |

---

【PDF 第 112 页】

**寄存器：`INFRASYS_NETSYS_BIST_CON_2`**　地址：`10209010`　功能：netsys 相关 GALS BIST 控制寄存器 2　复位值：`00003FFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 13:0 | infra2netsys_bist_ctrl_2 | RW | 1（全位） | infra2netsys BIST 控制寄存器 2 |

> 说明：复位值 `00003FFF` 与位 13:0 复位全 1 一致。

---

【PDF 第 113 页】

**寄存器：`INFRASYS_TOPS_SLPPROT`**　地址：`10209014`　功能：TOPS 相关 GALS 睡眠保护使能　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 13 | tops2emi_gals_slpprot_rdy_tx | RO | 0 | tops2emii_m1 GALS 睡眠保护 TX 就绪（原文描述拼写 tops2emii_m1，保留原文） |
| 12 | tops2emi_gals_slpprot_rdy_rx | RO | 0 | tops2emi_m1 GALS 睡眠保护 RX 就绪 |
| 11 | tops2infra_gals_slpprot_rdy_tx | RO | 0 | tops2infra GALS 睡眠保护 TX 就绪 |
| 10 | tops2infra_gals_slpprot_rdy_rx | RO | 0 | tops2infra GALS 睡眠保护 RX 就绪 |
| 9 | infra2tops_gals_slpprot_rdy_tx | RO | 0 | infra2tops GALS 睡眠保护 TX 就绪 |
| 8 | infra2tops_gals_slpprot_rdy_rx | RO | 0 | infra2tops GALS 睡眠保护 RX 就绪 |
| 5 | tops2emi_gals_slpprot_en_tx | RW | 0 | tops2emii_m1 GALS 睡眠保护 TX 使能（原文描述拼写 tops2emii_m1，保留原文） |
| 4 | tops2emi_gals_slpprot_en_rx | RW | 0 | tops2emi_m1 GALS 睡眠保护 RX 使能 |
| 3 | tops2infra_gals_slpprot_en_tx | RW | 0 | tops2infra GALS 睡眠保护 TX 使能 |
| 2 | tops2infra_gals_slpprot_en_rx | RW | 0 | tops2infra GALS 睡眠保护 RX 使能 |
| 1 | infra2tops_gals_slpprot_en_tx | RW | 0 | infra2tops GALS 睡眠保护 TX 使能 |
| 0 | infra2tops_gals_slpprot_en_rx | RW | 0 | infra2tops GALS 睡眠保护 RX 使能 |

---

【PDF 第 114 页】

**寄存器：`INFRASYS_TOPS_BIST_CON_0`**　地址：`10209018`　功能：TOPS 相关 GALS BIST 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 12 | infra2tops_bist_fail | RO | 0 | infra2tops BIST 失败（fail） |
| 8 | infra2tops_bist_done | RO | 0 | infra2tops BIST 完成（done） |
| 0 | infra2tops_bist_en | RW | 0 | infra2tops BIST 使能（enable） |

**寄存器：`INFRASYS_TOPS_BIST_CON_1`**　地址：`1020901C`　功能：TOPS 相关 GALS BIST 控制寄存器 1　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | infra2tops_bist_ctrl_1 | RW | 1（全位） | infra2tops BIST 控制寄存器 1 |

---

【PDF 第 115 页】

**寄存器：`INFRASYS_TOPS_BIST_CON_2`**　地址：`10209020`　功能：TOPS 相关 GALS BIST 控制寄存器 2　复位值：`0003FFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 17:0 | infra2tops_bist_ctrl_2 | RW | 1（全位） | infra2tops BIST 控制寄存器 2 |

**寄存器：`TOPS2EMI0_GALS_DBG`**　地址：`10209024`　功能：TOP2EMI0 GALS 调试读（debug read）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | tops2emi_gals_axi_dbg_slv | RO | 0 | TOP2EMI0 GALS 调试读数据 |

**寄存器：`TOPS2EMI1_GALS_DBG`**　地址：`10209028`　功能：TOP2EMI1 GALS 调试读　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | tops2emi1_gals_axi_dbg_slv | RO | 0 | TOP2EMI1 GALS 调试读数据 |

---

【PDF 第 116 页】

**寄存器：`TOPS2AP_GALS_DBG`**　地址：`1020902C`　功能：TOP2INFRA GALS 调试读（debug read）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | tops2infra_gals_axi_dbg_slv | RO | 0 | TOP2INFRA GALS 调试读 |

---

【PDF 第 117 页】

**寄存器：`TOPS_GALS_SLV_CTL`**　地址：`10209030`　功能：TOP GALS 控制设置（control setting）寄存器　复位值：`00100010`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | tops2infra_gals_slv_ctrl | RW | 00100010 | tops2infra GALS 从（slave）控制：`[1:0]` mst_sync_sel；`[3:2]` slv_sync_sel；`[4]` sample_sel；`[5]` reg_ar_fctrl_en；`[6]` reg_aw_fctrl_en；`[9:7]` wthre；`[15:10]` depth_val。另含 tops2emi GALS 从控制：`[17:16]` mst_sync_sel；`[19:18]` slv_sync_sel；`[20]` sample_sel；`[21]` reg_ar_fctrl_en；`[22]` reg_aw_fctrl_en；`[25:23]` wthre；`[31:26]` depth_val |

> 说明：本页位描述文本仅以位段说明形式给出（无逐位 0/1 含义），原样翻译。复位值 `00100010` 与位图 Reset 行（位 20、位 4 为 1）一致。

---

【PDF 第 118 页】

**寄存器：`INFRA2TOPS_GALS_DBG`**　地址：`10209034`　功能：INFRA2TOPS GALS 调试读（debug read）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | infra2tops_gals_mst_gals_axi_dbg_mst | RO | 0 | INFRA2TOPS GALS 调试读 |

**寄存器：`INFRA2NETSYS_GALS_DBG`**　地址：`10209040`　功能：INFRA2NETSYS GALS 调试读　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | infra2netsys_gals_mst_gals_axi_dbg_mst | RO | 0 | INFRA2NETSYS GALS 调试读 |

> 提取说明：第二个寄存器的位名在描述表中拆行（`infra2netsys_gals_mst_gals_axi_dbg_ms t`），按位图还原为 `infra2netsys_gals_mst_gals_axi_dbg_mst`。

---

【PDF 第 119 页】

**寄存器：`INFRA2NETSYS_GALS_MST_CTL`**　地址：`10209044`　功能：NETSYS GALS 控制设置（control setting）寄存器　复位值：`00000100`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 8:0 | infra2netsys_gals_mst_ctrl | RW | 00000100 | infra2netsys GALS 主（master）控制：`[1:0]` mst_sync_sel；`[3:2]` slv_sync_sel；`[5:4]` in_awflush_thre；`[7:6]` in_arflush_thre；`[8]` sample_sel |

**寄存器：`INFRA2TOPS_GALS_MST_CTL`**　地址：`10209048`　功能：TOPS GALS 控制设置寄存器　复位值：`00000100`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 8:0 | infra2tops_gals_mst_ctrl | RW | 00000100 | infra2tops GALS 主（master）控制：`[1:0]` mst_sync_sel；`[3:2]` slv_sync_sel；`[5:4]` in_awflush_thre；`[7:6]` in_arflush_thre；`[8]` sample_sel |

---

【PDF 第 120 页】

**寄存器：`NETSYS2INFRA_GALS_DBG`**　地址：`1020904C`　功能：NETSYS2INFRA GALS 调试读（debug read）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | netsys2emi_m0_gals_slv_gals_axi_dbg_slv | RO | 0 | TOP2INFRA GALS 调试读（本页描述文本如此，与位名 netsys2emi_m0 不符，疑为原 PDF 描述复制错误，原文如此，翻译存疑） |

**寄存器：`NETSYS2EMI_GALS_DBG`**　地址：`10209050`　功能：NETSYS2EMI GALS 调试读　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | netsys2infra_gals_slv_gals_axi_dbg_slv | RO | 0 | TOP2INFRA GALS 调试读（本页描述文本如此，与位名 netsys2infra 不符，疑为原 PDF 描述复制错误，原文如此，翻译存疑） |

---

【PDF 第 121 页】

**寄存器：`NETSYS_GALS_SLV_CTL`**　地址：`10209054`　功能：NETSYS 从（slave）GALS 控制设置寄存器　复位值：`00040100`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 21 | ro_netsys2infra_m0_gals_slv_rfifo_near_full | RO | 0 | ro_netsys2infra_m0_gals_slv_rfifo_near_full（netsys2infra m0 GALS 从接收 FIFO 接近满标志，位名即描述） |
| 20 | ro_netsys2emi_m0_gals_slv_rfifo_near_full | RO | 0 | ro_netsys2emi_m0_gals_slv_rfifo_near_full（netsys2emi m0 GALS 从接收 FIFO 接近满标志） |
| 19:0 | infra2netsys_gals_mst_ctrl | RW | 00040100 | infra2netsys GALS 从（slv）控制：`[1:0]` mst_sync_sel；`[3:2]` slv_sync_sel；`[7:4]` rfifo_thre；`[8]` sample_sel；`[9]` rfifo_near_full_en |

> 说明：位 21、20 的名称与描述文本相同（原 PDF 如此）。复位值 `00040100` 与位图 Reset 行（位 18、位 8 为 1）一致。

---

【PDF 第 122 页】

模块名（Module name）：`bcrm_FMEM_PDN_wrapper_u_bcrm_FMEM_PDN_bcrm`　基地址（Base address）：`+0x1A01_0000`

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1A010000 | INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL100_to_EMI_M0_S_DCM_PROT_ups_CTRL_0 | 32 | INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL100_to_EMI_M0_S_DCM_PROT_ups 控制寄存器 0 |
| 1A010004 | INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL100_to_EMI_M0_S_DCM_PROT_CTRL_0 | 32 | INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL100_to_EMI_M0_S_DCM_PROT 控制寄存器 0 |
| 1A010008 | INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL101_to_EMI_M1_S_DCM_PROT_ups_CTRL_0 | 32 | INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL101_to_EMI_M1_S_DCM_PROT_ups 控制寄存器 0 |
| 1A01000C | INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL101_to_EMI_M1_S_DCM_PROT_CTRL_0 | 32 | INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL101_to_EMI_M1_S_DCM_PROT 控制寄存器 0 |
| 1A010010 | INFRA_FMEM_M0M1_BUS_u_SL100_CTRL_0 | 32 | INFRA_FMEM_M0M1_BUS_u_SL100 控制寄存器 0 |
| 1A010014 | INFRA_FMEM_M0M1_BUS_u_SL101_CTRL_0 | 32 | INFRA_FMEM_M0M1_BUS_u_SL101 控制寄存器 0 |
| 1A010018 | INFRA_FMEM_M2_BUS_u_lnk_INFRA_FMEM_M2_BUS_MI30_to_EMI_M2_S_DCM_PROT_ups_CTRL_0 | 32 | INFRA_FMEM_M2_BUS_u_lnk_INFRA_FMEM_M2_BUS_MI30_to_EMI_M2_S_DCM_PROT_ups 控制寄存器 0 |
| 1A01001C | INFRA_FMEM_M2_BUS_u_lnk_INFRA_FMEM_M2_BUS_MI30_to_EMI_M2_S_DCM_PROT_CTRL_0 | 32 | INFRA_FMEM_M2_BUS_u_lnk_INFRA_FMEM_M2_BUS_MI30_to_EMI_M2_S_DCM_PROT 控制寄存器 0 |
| 1A010020 | INFRA_FMEM_M2_BUS_u_MI30_CTRL_0 | 32 | INFRA_FMEM_M2_BUS_u_MI30 控制寄存器 0 |
| 1A010024 | INFRA_FMEM_M4_BUS_u_lnk_INFRA_FMEM_M4_BUS_MISI8A_to_INFRA_FAXI_BUS_MISI1_ASYNC_CTRL_0 | 32 | INFRA_FMEM_M4_BUS_u_lnk_INFRA_FMEM_M4_BUS_MISI8A_to_INFRA_FAXI_BUS_MISI1_ASYNC 控制寄存器 0 |
| 1A010028 | INFRA_FMEM_M4_BUS_u_lnk_INFRA_FMEM_M4_BUS_MISI8B_to_EMI_M4_S_DCM_PROT_ups_CTRL_0 | 32 | INFRA_FMEM_M4_BUS_u_lnk_INFRA_FMEM_M4_BUS_MISI8B_to_EMI_M4_S_DCM_PROT_ups 控制寄存器 0 |
| 1A01002C | INFRA_FMEM_M4_BUS_u_lnk_INFRA_FMEM_M4_BUS_MISI8B_to_EMI_M4_S_DCM_PROT_CTRL_0 | 32 | INFRA_FMEM_M4_BUS_u_lnk_INFRA_FMEM_M4_BUS_MISI8B_to_EMI_M4_S_DCM_PROT 控制寄存器 0 |
| 1A010030 | INFRA_FMEM_M4_BUS_u_SL18_CTRL_0 | 32 | INFRA_FMEM_M4_BUS_u_SL18 控制寄存器 0 |
| 1A010034 | INFRA_FMEM_M4_BUS_u_SL44_CTRL_0 | 32 | INFRA_FMEM_M4_BUS_u_SL44 控制寄存器 0 |
| 1A010038 | INFRA_FMEM_M4_BUS_u_MISI8A_CTRL_0 | 32 | INFRA_FMEM_M4_BUS_u_MISI8A 控制寄存器 0 |
| 1A01003C | INFRA_FMEM_M4_BUS_u_MISI8B_CTRL_0 | 32 | INFRA_FMEM_M4_BUS_u_MISI8B 控制寄存器 0 |
| 1A010040 | INFRA_FMEM_M5_BUS_u_lnk_INFRA_FMEM_M5_BUS_MI60_to_EMI_M5_S_DCM_PROT_ups_CTRL_0 | 32 | INFRA_FMEM_M5_BUS_u_lnk_INFRA_FMEM_M5_BUS_MI60_to_EMI_M5_S_DCM_PROT_ups 控制寄存器 0 |

> 提取说明：本页寄存器名称超长，文本提取拆成多行（如 `INFRA_FMEM_M0M1_BUS_u _lnk_INFRA_FMEM_M0M1_B US_SL100...`），此处按语义拼合还原（以原 PDF 为准）。本页文本在 1A010040 处换页，后续寄存器位于下一页。

---

【PDF 第 123 页】

模块名（Module name）：`bcrm_FMEM_PDN_wrapper_u_bcrm_FMEM_PDN_bcrm`（寄存器列表继续）

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1A010044 | INFRA_FMEM_M5_BUS_u_lnk_INFRA_FMEM_M5_BUS_MI60_to_EMI_M5_S_DCM_PROT_CTRL_0 | 32 | INFRA_FMEM_M5_BUS_u_lnk_INFRA_FMEM_M5_BUS_MI60_to_EMI_M5_S_DCM_PROT 控制寄存器 0 |
| 1A010048 | INFRA_FMEM_M5_BUS_u_MI60_CTRL_0 | 32 | INFRA_FMEM_M5_BUS_u_MI60 控制寄存器 0 |
| 1A01004C | INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FAXI_BUS_AXI_UP_PERI_to_INFRA_FMEM_M6M7_BUS_SL07_ASYNC_CTRL_0 | 32 | INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FAXI_BUS_AXI_UP_PERI_to_INFRA_FMEM_M6M7_BUS_SL07_ASYNC 控制寄存器 0 |
| 1A010050 | INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL07_to_EMI_M7_S_DCM_PROT_ups_CTRL_0 | 32 | INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL07_to_EMI_M7_S_DCM_PROT_ups 控制寄存器 0 |
| 1A010054 | INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL07_to_EMI_M7_S_DCM_PROT_CTRL_0 | 32 | INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL07_to_EMI_M7_S_DCM_PROT 控制寄存器 0 |
| 1A010058 | INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL30_to_EMI_M6_S_DCM_PROT_ups_CTRL_0 | 32 | INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL30_to_EMI_M6_S_DCM_PROT_ups 控制寄存器 0 |
| 1A01005C | INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL30_to_EMI_M6_S_DCM_PROT_CTRL_0 | 32 | INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL30_to_EMI_M6_S_DCM_PROT 控制寄存器 0 |
| 1A010060 | INFRA_FMEM_M6M7_BUS_u_SL30_CTRL_0 | 32 | INFRA_FMEM_M6M7_BUS_u_SL30 控制寄存器 0 |
| 1A010064 | INFRA_FMEM_M6M7_BUS_u_SL07_CTRL_0 | 32 | INFRA_FMEM_M6M7_BUS_u_SL07 控制寄存器 0 |

> 提取说明：本页寄存器名称同样拆行严重（如 `INFRA_FMEM_M6M7_BUS_u _lnk_INFRA_FAXI_BUS_AXI_U P_PERI...`），按语义拼合还原（以原 PDF 为准）。本页文本在 1A010064 处换页，后续寄存器位于下一页。

---

【PDF 第 124 页】

**寄存器：`INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL100_to_EMI_M0_S_DCM_PROT_ups_CTRL_0`**　地址：`1A010000`　功能：INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL100_to_EMI_M0_S_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FMEM_M0M1_BUS__u_lnk_INFRA_FMEM_M0M1_BUS_SL100_to_EMI_M0_S_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本） |
| 0 | INFRA_FMEM_M0M1_BUS__u_lnk_INFRA_FMEM_M0M1_BUS_SL100_to_EMI_M0_S_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本） |

> 提取说明：本页寄存器名与位名均为超长名称，文本提取拆成多行（如位名 `INFRA_ FMEM_ M0M1 _BUS__...`），按位图与位描述表拼合还原。位名语义：该 DCM 保护（PROT）上行路径的 AXI 时钟门控使能（RW）与时钟门控状态（RO）。

---

【PDF 第 125 页】

**寄存器：`INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL100_to_EMI_M0_S_DCM_PROT_CTRL_0`**　地址：`1A010004`　功能：INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL100_to_EMI_M0_S_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FMEM_M0M1_BUS__u_lnk_INFRA_FMEM_M0M1_BUS_SL100_to_EMI_M0_S_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本） |
| 0 | INFRA_FMEM_M0M1_BUS__u_lnk_INFRA_FMEM_M0M1_BUS_SL100_to_EMI_M0_S_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本） |

---

【PDF 第 126 页】

**寄存器：`INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL101_to_EMI_M1_S_DCM_PROT_ups_CTRL_0`**　地址：`1A010008`　功能：INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL101_to_EMI_M1_S_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FMEM_M0M1_BUS__u_lnk_INFRA_FMEM_M0M1_BUS_SL101_to_EMI_M1_S_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本） |
| 0 | INFRA_FMEM_M0M1_BUS__u_lnk_INFRA_FMEM_M0M1_BUS_SL101_to_EMI_M1_S_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本） |

---

【PDF 第 127 页】

**寄存器：`INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL101_to_EMI_M1_S_DCM_PROT_CTRL_0`**　地址：`1A01000C`　功能：INFRA_FMEM_M0M1_BUS_u_lnk_INFRA_FMEM_M0M1_BUS_SL101_to_EMI_M1_S_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FMEM_M0M1_BUS__u_lnk_INFRA_FMEM_M0M1_BUS_SL101_to_EMI_M1_S_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本） |
| 0 | INFRA_FMEM_M0M1_BUS__u_lnk_INFRA_FMEM_M0M1_BUS_SL101_to_EMI_M1_S_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本） |

---

【PDF 第 128 页】

**寄存器：`INFRA_FMEM_M0M1_BUS_u_SL100_CTRL_0`**　地址：`1A010010`　功能：INFRA_FMEM_M0M1_BUS_u_SL100 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | INFRA_FMEM_M0M1_BUS__u_SL100__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2 | INFRA_FMEM_M0M1_BUS__u_SL100__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |
| 1:0 | INFRA_FMEM_M0M1_BUS__u_SL100__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |

---

【PDF 第 129 页】

**寄存器：`INFRA_FMEM_M0M1_BUS_u_SL101_CTRL_0`**　地址：`1A010014`　功能：INFRA_FMEM_M0M1_BUS_u_SL101 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | INFRA_FMEM_M0M1_BUS__u_SL101__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | INFRA_FMEM_M0M1_BUS__u_SL101__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | INFRA_FMEM_M0M1_BUS__u_SL101__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

> 说明：本寄存器位布局与 `1A010010`（SL100 版）不同（axi_idle_out 位置不同），以位描述表为准。

---

【PDF 第 130 页】

**寄存器：`INFRA_FMEM_M2_BUS_u_lnk_INFRA_FMEM_M2_BUS_MI30_to_EMI_M2_S_DCM_PROT_ups_CTRL_0`**　地址：`1A010018`　功能：INFRA_FMEM_M2_BUS_u_lnk_INFRA_FMEM_M2_BUS_MI30_to_EMI_M2_S_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FMEM_M2_BUS__u_lnk_INFRA_FMEM_M2_BUS_MI30_to_EMI_M2_S_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本） |
| 0 | INFRA_FMEM_M2_BUS__u_lnk_INFRA_FMEM_M2_BUS_MI30_to_EMI_M2_S_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本） |

---

【PDF 第 131 页】

**寄存器：`INFRA_FMEM_M2_BUS_u_lnk_INFRA_FMEM_M2_BUS_MI30_to_EMI_M2_S_DCM_PROT_CTRL_0`**　地址：`1A01001C`　功能：INFRA_FMEM_M2_BUS_u_lnk_INFRA_FMEM_M2_BUS_MI30_to_EMI_M2_S_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FMEM_M2_BUS__u_lnk_INFRA_FMEM_M2_BUS_MI30_to_EMI_M2_S_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本） |
| 0 | INFRA_FMEM_M2_BUS__u_lnk_INFRA_FMEM_M2_BUS_MI30_to_EMI_M2_S_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本） |

---

【PDF 第 132 页】

**寄存器：`INFRA_FMEM_M2_BUS_u_MI30_CTRL_0`**　地址：`1A010020`　功能：INFRA_FMEM_M2_BUS_u_MI30 控制寄存器 0　复位值：`0000001C`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 5 | INFRA_FMEM_M2_BUS__u_MI30__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 4 | INFRA_FMEM_M2_BUS__u_MI30__INFRA_FMEM_M2_BUS_u_MI30_mi_outstanding_extend_en | RW | 1 | （本页无描述文本；未完成事务扩展使能） |
| 3 | INFRA_FMEM_M2_BUS__u_MI30__INFRA_FMEM_M2_BUS_u_MI30_mi_qos_on | RW | 1 | （本页无描述文本；QoS 开启） |
| 2 | INFRA_FMEM_M2_BUS__u_MI30__INFRA_FMEM_M2_BUS_u_MI30_mi_ctrl_updated | RO | 1 | INFRA_FMEM_M2_BUS_u_MI30_mi 主接口控制信号更新状态（updated status） |
| 1 | INFRA_FMEM_M2_BUS__u_MI30__INFRA_FMEM_M2_BUS_u_MI30_mi_r_busy | RO | 0 | INFRA_FMEM_M2_BUS_u_MI30_mi 主接口读忙（read busy） |
| 0 | INFRA_FMEM_M2_BUS__u_MI30__INFRA_FMEM_M2_BUS_u_MI30_mi_w_busy | RO | 0 | INFRA_FMEM_M2_BUS_u_MI30_mi 主接口写忙（write busy） |

> 说明：位 5-3 本页无描述文本（原 PDF 如此），按位名语义括注；复位值 `0000001C` 与位图（位 4、3、2 复位 1）一致。

---

【PDF 第 133 页】

**寄存器：`INFRA_FMEM_M4_BUS_u_lnk_INFRA_FMEM_M4_BUS_MISI8A_to_INFRA_FAXI_BUS_MISI1_ASYNC_CTRL_0`**　地址：`1A010024`　功能：INFRA_FMEM_M4_BUS_u_lnk_INFRA_FMEM_M4_BUS_MISI8A_to_INFRA_FAXI_BUS_MISI1_ASYNC 控制寄存器 0　复位值：`000000FB`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 11:10 | INFRA_FMEM_M4_BUS__u_lnk_INFRA_FMEM_M4_BUS_MISI8A_to_INFRA_FAXI_BUS_MISI1_ASYNC__mst_sync_sel | RW | 0 | （本页无描述文本；主同步选择） |
| 9:8 | INFRA_FMEM_M4_BUS__u_lnk_INFRA_FMEM_M4_BUS_MISI8A_to_INFRA_FAXI_BUS_MISI1_ASYNC__slv_sync_sel | RW | 0 | （本页无描述文本；从同步选择） |
| 7:6 | INFRA_FMEM_M4_BUS__u_lnk_INFRA_FMEM_M4_BUS_MISI8A_to_INFRA_FAXI_BUS_MISI1_ASYNC__in_arflush_thre | RW | 1 | （本页无描述文本；读冲刷阈值） |
| 5:4 | INFRA_FMEM_M4_BUS__u_lnk_INFRA_FMEM_M4_BUS_MISI8A_to_INFRA_FAXI_BUS_MISI1_ASYNC__in_awflush_thre | RW | 1 | （本页无描述文本；写冲刷阈值） |
| 3 | INFRA_FMEM_M4_BUS__u_lnk_INFRA_FMEM_M4_BUS_MISI8A_to_INFRA_FAXI_BUS_MISI1_ASYNC__sample_sel | RW | 1 | （本页无描述文本；采样选择） |
| 2 | INFRA_FMEM_M4_BUS__u_lnk_INFRA_FMEM_M4_BUS_MISI8A_to_INFRA_FAXI_BUS_MISI1_ASYNC__sync_mode | RW | 0 | ASLICE 的同步模式切换（Sync mode switch for ASLICE） |
| 1 | INFRA_FMEM_M4_BUS__u_lnk_INFRA_FMEM_M4_BUS_MISI8A_to_INFRA_FAXI_BUS_MISI1_ASYNC__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

> 说明：本页文本在 `axi_idle_out` 处换页，位 0 的描述位于下一页。复位值 `000000FB` 与位图 Reset 行一致（位 7:3=1、2=0、1:0=1）。

---

【PDF 第 134 页】

**寄存器：`INFRA_FMEM_M4_BUS_u_lnk_INFRA_FMEM_M4_BUS_MISI8A_to_INFRA_FAXI_BUS_MISI1_ASYNC_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | INFRA_FMEM_M4_BUS__u_lnk_INFRA_FMEM_M4_BUS_MISI8A_to_INFRA_FAXI_BUS_MISI1_ASYNC__axi_idle_out_reg | RO | 1 | （本页无描述文本；AXI 空闲输出寄存器） |

---

【PDF 第 135 页】

**寄存器：`INFRA_FMEM_M4_BUS_u_lnk_INFRA_FMEM_M4_BUS_MISI8B_to_EMI_M4_S_DCM_PROT_ups_CTRL_0`**　地址：`1A010028`　功能：INFRA_FMEM_M4_BUS_u_lnk_INFRA_FMEM_M4_BUS_MISI8B_to_EMI_M4_S_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FMEM_M4_BUS__u_lnk_INFRA_FMEM_M4_BUS_MISI8B_to_EMI_M4_S_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本） |
| 0 | INFRA_FMEM_M4_BUS__u_lnk_INFRA_FMEM_M4_BUS_MISI8B_to_EMI_M4_S_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本） |

---

【PDF 第 136 页】

**寄存器：`INFRA_FMEM_M4_BUS_u_lnk_INFRA_FMEM_M4_BUS_MISI8B_to_EMI_M4_S_DCM_PROT_CTRL_0`**　地址：`1A01002C`　功能：INFRA_FMEM_M4_BUS_u_lnk_INFRA_FMEM_M4_BUS_MISI8B_to_EMI_M4_S_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FMEM_M4_BUS__u_lnk_INFRA_FMEM_M4_BUS_MISI8B_to_EMI_M4_S_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本） |
| 0 | INFRA_FMEM_M4_BUS__u_lnk_INFRA_FMEM_M4_BUS_MISI8B_to_EMI_M4_S_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本） |

---

【PDF 第 137 页】

**寄存器：`INFRA_FMEM_M4_BUS_u_SL18_CTRL_0`**　地址：`1A010030`　功能：INFRA_FMEM_M4_BUS_u_SL18 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | INFRA_FMEM_M4_BUS__u_SL18__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | INFRA_FMEM_M4_BUS__u_SL18__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | INFRA_FMEM_M4_BUS__u_SL18__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 138 页】

**寄存器：`INFRA_FMEM_M4_BUS_u_SL44_CTRL_0`**　地址：`1A010034`　功能：INFRA_FMEM_M4_BUS_u_SL44 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | INFRA_FMEM_M4_BUS__u_SL44__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | INFRA_FMEM_M4_BUS__u_SL44__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | INFRA_FMEM_M4_BUS__u_SL44__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 139 页】

**寄存器：`INFRA_FMEM_M4_BUS_u_MISI8A_CTRL_0`**　地址：`1A010038`　功能：INFRA_FMEM_M4_BUS_u_MISI8A 控制寄存器 0　复位值：`0001E001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 19 | INFRA_FMEM_M4_BUS__u_MISI8A__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 18 | INFRA_FMEM_M4_BUS__u_MISI8A__INFRA_FMEM_M4_BUS_u_MISI8A_si_ctrl_bypass | RW | 0 | 更新 SI 设置时绕过空闲检查（Bypasses idle check when updating SI setting） |
| 17 | INFRA_FMEM_M4_BUS__u_MISI8A__INFRA_FMEM_M4_BUS_u_MISI8A_si_outstanding_disable | RW | 0 | si_cabgen 从接口未完成（outstanding）能力禁用控制 |
| 16:15 | INFRA_FMEM_M4_BUS__u_MISI8A__INFRA_FMEM_M4_BUS_u_MISI8A_si_interleave_en | RW | 1 | INFRA_FMEM_M4_BUS_u_MISI8A_si 从接口读仲裁器交织（interleaving）功能使能控制 |
| 14:13 | INFRA_FMEM_M4_BUS__u_MISI8A__INFRA_FMEM_M4_BUS_u_MISI8A_si_way_en | RW | 1 | 控制 INFRA_FMEM_M4_BUS_u_MISI8A_si 各 way 的地址解码输出路径使能 |

> 说明：本页文本在 `si_way_en` 的描述处换页，位 12:0 的描述位于下一页。复位值 `0001E001` 对应位 16:13、位 0 复位 1。

---

【PDF 第 140 页】

**寄存器：`INFRA_FMEM_M4_BUS_u_MISI8A_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 12 | INFRA_FMEM_M4_BUS__u_MISI8A__INFRA_FMEM_M4_BUS_u_MISI8A_si_dfslv_set_wirq | RO | 0 | INFRA_FMEM_M4_BUS_u_MISI8A_si 从接口默认从（default slave）写 IRQ 状态 |
| 11 | INFRA_FMEM_M4_BUS__u_MISI8A__INFRA_FMEM_M4_BUS_u_MISI8A_si_dfslv_set_rirq | RO | 0 | 从接口默认从读 IRQ 状态 |
| 10:8 | INFRA_FMEM_M4_BUS__u_MISI8A__INFRA_FMEM_M4_BUS_u_MISI8A_si_b_chnl_sel | RO | 0 | 从接口当前写响应通道 way 选择（way selection） |
| 7 | INFRA_FMEM_M4_BUS__u_MISI8A__INFRA_FMEM_M4_BUS_u_MISI8A_si_set_bid_miss | RO | 0 | 从接口写响应 ID 缺失（missed）状态 |
| 6:4 | INFRA_FMEM_M4_BUS__u_MISI8A__INFRA_FMEM_M4_BUS_u_MISI8A_si_r_chnl_sel | RO | 0 | 从接口当前读通道 way 选择 |
| 3 | INFRA_FMEM_M4_BUS__u_MISI8A__INFRA_FMEM_M4_BUS_u_MISI8A_si_set_rid_miss | RO | 0 | 从接口读 ID 缺失状态 |
| 2 | INFRA_FMEM_M4_BUS__u_MISI8A__INFRA_FMEM_M4_BUS_u_MISI8A_si_rd_ot_busy | RO | 0 | 从接口读通道未完成（Outstanding）忙（Busy） |
| 1 | INFRA_FMEM_M4_BUS__u_MISI8A__INFRA_FMEM_M4_BUS_u_MISI8A_si_wr_ot_busy | RO | 0 | 从接口写通道未完成忙 |
| 0 | INFRA_FMEM_M4_BUS__u_MISI8A__INFRA_FMEM_M4_BUS_u_MISI8A_si_ctrl_updated | RO | 1 | 从接口控制信号更新（updated）状态 |

---

【PDF 第 141 页】

**寄存器：`INFRA_FMEM_M4_BUS_u_MISI8B_CTRL_0`**　地址：`1A01003C`　功能：INFRA_FMEM_M4_BUS_u_MISI8B 控制寄存器 0　复位值：`0000001C`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 5 | INFRA_FMEM_M4_BUS__u_MISI8B__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 4 | INFRA_FMEM_M4_BUS__u_MISI8B__INFRA_FMEM_M4_BUS_u_MISI8B_mi_outstanding_extend_en | RW | 1 | （本页无描述文本；未完成事务扩展使能） |
| 3 | INFRA_FMEM_M4_BUS__u_MISI8B__INFRA_FMEM_M4_BUS_u_MISI8B_mi_qos_on | RW | 1 | （本页无描述文本；QoS 开启） |
| 2 | INFRA_FMEM_M4_BUS__u_MISI8B__INFRA_FMEM_M4_BUS_u_MISI8B_mi_ctrl_updated | RO | 1 | INFRA_FMEM_M4_BUS_u_MISI8B_mi 主接口控制信号更新（updated）状态 |
| 1 | INFRA_FMEM_M4_BUS__u_MISI8B__INFRA_FMEM_M4_BUS_u_MISI8B_mi_r_busy | RO | 0 | INFRA_FMEM_M4_BUS_u_MISI8B_mi 主接口读忙（read busy） |
| 0 | INFRA_FMEM_M4_BUS__u_MISI8B__INFRA_FMEM_M4_BUS_u_MISI8B_mi_w_busy | RO | 0 | INFRA_FMEM_M4_BUS_u_MISI8B_mi 主接口写忙（write busy） |

---

【PDF 第 142 页】

**寄存器：`INFRA_FMEM_M5_BUS_u_lnk_INFRA_FMEM_M5_BUS_MI60_to_EMI_M5_S_DCM_PROT_ups_CTRL_0`**　地址：`1A010040`　功能：INFRA_FMEM_M5_BUS_u_lnk_INFRA_FMEM_M5_BUS_MI60_to_EMI_M5_S_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FMEM_M5_BUS__u_lnk_INFRA_FMEM_M5_BUS_MI60_to_EMI_M5_S_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本） |
| 0 | INFRA_FMEM_M5_BUS__u_lnk_INFRA_FMEM_M5_BUS_MI60_to_EMI_M5_S_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本） |

---

【PDF 第 143 页】

**寄存器：`INFRA_FMEM_M5_BUS_u_lnk_INFRA_FMEM_M5_BUS_MI60_to_EMI_M5_S_DCM_PROT_CTRL_0`**　地址：`1A010044`　功能：INFRA_FMEM_M5_BUS_u_lnk_INFRA_FMEM_M5_BUS_MI60_to_EMI_M5_S_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FMEM_M5_BUS__u_lnk_INFRA_FMEM_M5_BUS_MI60_to_EMI_M5_S_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本） |
| 0 | INFRA_FMEM_M5_BUS__u_lnk_INFRA_FMEM_M5_BUS_MI60_to_EMI_M5_S_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本） |

---

【PDF 第 144 页】

**寄存器：`INFRA_FMEM_M5_BUS_u_MI60_CTRL_0`**　地址：`1A010048`　功能：INFRA_FMEM_M5_BUS_u_MI60 控制寄存器 0　复位值：`0000001C`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 5 | INFRA_FMEM_M5_BUS__u_MI60__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 4 | INFRA_FMEM_M5_BUS__u_MI60__INFRA_FMEM_M5_BUS_u_MI60_mi_outstanding_extend_en | RW | 1 | （本页无描述文本；未完成事务扩展使能） |
| 3 | INFRA_FMEM_M5_BUS__u_MI60__INFRA_FMEM_M5_BUS_u_MI60_mi_qos_on | RW | 1 | （本页无描述文本；QoS 开启） |
| 2 | INFRA_FMEM_M5_BUS__u_MI60__INFRA_FMEM_M5_BUS_u_MI60_mi_ctrl_updated | RO | 1 | INFRA_FMEM_M5_BUS_u_MI60_mi 主接口控制信号更新（updated）状态 |
| 1 | INFRA_FMEM_M5_BUS__u_MI60__INFRA_FMEM_M5_BUS_u_MI60_mi_r_busy | RO | 0 | INFRA_FMEM_M5_BUS_u_MI60_mi 主接口读忙（read busy） |
| 0 | INFRA_FMEM_M5_BUS__u_MI60__INFRA_FMEM_M5_BUS_u_MI60_mi_w_busy | RO | 0 | INFRA_FMEM_M5_BUS_u_MI60_mi 主接口写忙（write busy） |

---

【PDF 第 145 页】

**寄存器：`INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FAXI_BUS_AXI_UP_PERI_to_INFRA_FMEM_M6M7_BUS_SL07_ASYNC_CTRL_0`**　地址：`1A01004C`　功能：INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FAXI_BUS_AXI_UP_PERI_to_INFRA_FMEM_M6M7_BUS_SL07_ASYNC 控制寄存器 0　复位值：`000000FB`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 11:10 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FAXI_BUS_AXI_UP_PERI_to_INFRA_FMEM_M6M7_BUS_SL07_ASYNC__mst_sync_sel | RW | 0 | （本页无描述文本；主同步选择） |
| 9:8 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FAXI_BUS_AXI_UP_PERI_to_INFRA_FMEM_M6M7_BUS_SL07_ASYNC__slv_sync_sel | RW | 0 | （本页无描述文本；从同步选择） |
| 7:6 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FAXI_BUS_AXI_UP_PERI_to_INFRA_FMEM_M6M7_BUS_SL07_ASYNC__in_arflush_thre | RW | 1 | （本页无描述文本；读冲刷阈值） |
| 5:4 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FAXI_BUS_AXI_UP_PERI_to_INFRA_FMEM_M6M7_BUS_SL07_ASYNC__in_awflush_thre | RW | 1 | （本页无描述文本；写冲刷阈值） |
| 3 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FAXI_BUS_AXI_UP_PERI_to_INFRA_FMEM_M6M7_BUS_SL07_ASYNC__sample_sel | RW | 1 | （本页无描述文本；采样选择） |

> 说明：本页文本在 `sample_sel` 处换页，位 2:0 的描述位于下一页（本寄存器位布局同 1A010024 型）。

---

【PDF 第 146 页】

**寄存器：`INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FAXI_BUS_AXI_UP_PERI_to_INFRA_FMEM_M6M7_BUS_SL07_ASYNC_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 3 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FAXI_BUS_AXI_UP_PERI_to_INFRA_FMEM_M6M7_BUS_SL07_ASYNC__sample_sel | RW | 1 | （本页无描述文本；采样选择） |
| 2 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FAXI_BUS_AXI_UP_PERI_to_INFRA_FMEM_M6M7_BUS_SL07_ASYNC__sync_mode | RW | 0 | ASLICE 的同步模式切换（Sync mode switch for ASLICE） |
| 1 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FAXI_BUS_AXI_UP_PERI_to_INFRA_FMEM_M6M7_BUS_SL07_ASYNC__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |
| 0 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FAXI_BUS_AXI_UP_PERI_to_INFRA_FMEM_M6M7_BUS_SL07_ASYNC__axi_idle_out_reg | RO | 1 | （本页无描述文本；AXI 空闲输出寄存器） |

---

【PDF 第 147 页】

**寄存器：`INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL07_to_EMI_M7_S_DCM_PROT_ups_CTRL_0`**　地址：`1A010050`　功能：INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL07_to_EMI_M7_S_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FMEM_M6M7_BUS_SL07_to_EMI_M7_S_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本） |
| 0 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FMEM_M6M7_BUS_SL07_to_EMI_M7_S_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本） |

---

【PDF 第 148 页】

**寄存器：`INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL07_to_EMI_M7_S_DCM_PROT_CTRL_0`**　地址：`1A010054`　功能：INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL07_to_EMI_M7_S_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FMEM_M6M7_BUS_SL07_to_EMI_M7_S_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本） |
| 0 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FMEM_M6M7_BUS_SL07_to_EMI_M7_S_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本） |

---

【PDF 第 149 页】

**寄存器：`INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL30_to_EMI_M6_S_DCM_PROT_ups_CTRL_0`**　地址：`1A010058`　功能：INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL30_to_EMI_M6_S_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FMEM_M6M7_BUS_SL30_to_EMI_M6_S_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本） |
| 0 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FMEM_M6M7_BUS_SL30_to_EMI_M6_S_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本） |

---

【PDF 第 150 页】

**寄存器：`INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL30_to_EMI_M6_S_DCM_PROT_CTRL_0`**　地址：`1A01005C`　功能：INFRA_FMEM_M6M7_BUS_u_lnk_INFRA_FMEM_M6M7_BUS_SL30_to_EMI_M6_S_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FMEM_M6M7_BUS_SL30_to_EMI_M6_S_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本） |
| 0 | INFRA_FMEM_M6M7_BUS__u_lnk_INFRA_FMEM_M6M7_BUS_SL30_to_EMI_M6_S_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本） |

---

【PDF 第 151 页】

**寄存器：`INFRA_FMEM_M6M7_BUS_u_SL30_CTRL_0`**　地址：`1A010060`　功能：INFRA_FMEM_M6M7_BUS_u_SL30 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | INFRA_FMEM_M6M7_BUS__u_SL30__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | INFRA_FMEM_M6M7_BUS__u_SL30__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | INFRA_FMEM_M6M7_BUS__u_SL30__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 152 页】

**寄存器：`INFRA_FMEM_M6M7_BUS_u_SL07_CTRL_0`**　地址：`1A010064`　功能：INFRA_FMEM_M6M7_BUS_u_SL07 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | INFRA_FMEM_M6M7_BUS__u_SL07__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | INFRA_FMEM_M6M7_BUS__u_SL07__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | INFRA_FMEM_M6M7_BUS__u_SL07__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 153 页】

模块名（Module name）：`bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO_bcrm`　基地址（Base address）：`+0x1A02_0000`

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1A020000 | bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_set_CTRL_0 | 32 | bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_set 控制寄存器 0 |
| 1A020004 | bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_clr_CTRL_0 | 32 | bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_clr 控制寄存器 0 |
| 1A020008 | bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_rw_CTRL_0 | 32 | bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_rw 控制寄存器 0 |
| 1A02000C | bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_ro_CTRL_0 | 32 | bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_ro 控制寄存器 0 |
| 1A020014 | VDNR_PWR_PROT_INFRA_PAR_BUS_u_spm_CTRL_0 | 32 | VDNR_PWR_PROT_INFRA_PAR_BUS_u_spm 控制寄存器 0 |
| 1A020018 | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_0 | 32 | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 0 |
| 1A02001C | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_1 | 32 | 同上，控制寄存器 1 |
| 1A020020 | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_2 | 32 | 同上，控制寄存器 2 |
| 1A020024 | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_3 | 32 | 同上，控制寄存器 3 |
| 1A020028 | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_4 | 32 | 同上，控制寄存器 4 |
| 1A02002C | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_5 | 32 | 同上，控制寄存器 5 |
| 1A020030 | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_6 | 32 | 同上，控制寄存器 6 |
| 1A020034 | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_7 | 32 | 同上，控制寄存器 7 |
| 1A020038 | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_8 | 32 | 同上，控制寄存器 8 |
| 1A02003C | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_9 | 32 | 同上，控制寄存器 9 |
| 1A020040 | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_10 | 32 | 同上，控制寄存器 10 |
| 1A020044 | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_11 | 32 | 同上，控制寄存器 11 |

> 提取说明：本页寄存器名称拆行严重（如 `bcrm_INFRA_AO_wrapper_u_ bcrm_INFRA_AO__bcrm_exte nded_bus_protect_set_CTRL_`），按语义拼合还原（以原 PDF 为准）。本页文本在 1A020044 处换页，后续寄存器位于下一页。

---

【PDF 第 154 页】

模块名（Module name）：`bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO_bcrm`（寄存器列表继续）

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1A020048 | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_12 | 32 | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 12 |
| 1A02004C | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_13 | 32 | 同上，控制寄存器 13 |
| 1A020050 | VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_14 | 32 | 同上，控制寄存器 14 |

> 说明：本页为列表页末尾，模块寄存器列表结束，下一页起为寄存器详细定义。

---

【PDF 第 155 页】

**寄存器：`bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_set_CTRL_0`**　地址：`1A020000`　功能：bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_set 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 8:4 | PERI_PAR_FAXI_BUS__u_MI11__prot_en | WO | 0 | （本页无描述文本；保护使能） |
| 3 | PERI_PAR_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_DCM_PROT__protect_en | WO | 0 | （本页无描述文本；保护使能） |
| 2:1 | PERI_QAXI_AHB_BUS__u_MI18__prot_en | WO | 0 | （本页无描述文本；保护使能） |
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_DCM_PROT__protect_en | WO | 0 | （本页无描述文本；保护使能） |

> 提取说明：本页位图名称列拆行错位（如 `PERI_P AR_FA XI_BUS __u_ln k_PERI _PAR_F...`），按位描述表还原。

---

【PDF 第 156 页】

**寄存器：`bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_clr_CTRL_0`**　地址：`1A020004`　功能：bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_clr 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 8:4 | PERI_PAR_FAXI_BUS__u_MI11__prot_en | WO | 0 | （本页无描述文本；保护使能） |
| 3 | PERI_PAR_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_DCM_PROT__protect_en | WO | 0 | （本页无描述文本；保护使能） |
| 2:1 | PERI_QAXI_AHB_BUS__u_MI18__prot_en | WO | 0 | （本页无描述文本；保护使能） |
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_DCM_PROT__protect_en | WO | 0 | （本页无描述文本；保护使能） |

> 说明：本寄存器为 `1A020000`（set 版）的镜像清零寄存器，位布局相同（写 1 清零对应保护位）。

---

【PDF 第 157 页】

**寄存器：`bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_rw_CTRL_0`**　地址：`1A020008`　功能：bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_rw 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 8:4 | PERI_PAR_FAXI_BUS__u_MI11__prot_en | RW | 0 | （本页无描述文本；保护使能） |
| 3 | PERI_PAR_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_DCM_PROT__protect_en | RW | 0 | （本页无描述文本；保护使能） |
| 2:1 | PERI_QAXI_AHB_BUS__u_MI18__prot_en | RW | 0 | （本页无描述文本；保护使能） |
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_DCM_PROT__protect_en | RW | 0 | （本页无描述文本；保护使能） |

> 说明：本寄存器为读写（RW）版（1A020000 为置位版、1A020004 为清零版），位布局相同。

---

【PDF 第 158 页】

**寄存器：`bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_ro_CTRL_0`**　地址：`1A02000C`　功能：bcrm_INFRA_AO_wrapper_u_bcrm_INFRA_AO__bcrm_extended_bus_protect_ro 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 8:4 | PERI_PAR_FAXI_BUS__u_MI11__prot_ready | RO | 0 | （本页无描述文本；保护就绪） |
| 3 | PERI_PAR_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_DCM_PROT__protect_ready | RO | 0 | （本页无描述文本；保护就绪） |
| 2:1 | PERI_QAXI_AHB_BUS__u_MI18__prot_ready | RO | 0 | （本页无描述文本；保护就绪） |
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_DCM_PROT__protect_ready | RO | 0 | （本页无描述文本；保护就绪） |

> 说明：本寄存器为只读（RO）状态版，位名后缀为 `prot_ready`（保护就绪），与前三个寄存器（set/clr/rw 的 `prot_en`）对应。

---

【PDF 第 159 页】

**寄存器：`VDNR_PWR_PROT_INFRA_PAR_BUS_u_spm_CTRL_0`**　地址：`1A020014`　功能：VDNR_PWR_PROT_INFRA_PAR_BUS_u_spm 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 9:8 | VDNR_PWR_PROT_INFRA_PAR_BUS__u_spm__rg_pwr_prot_en_i | RW | 0 | （本页无描述文本；电源保护使能输入） |
| 7:6 | VDNR_PWR_PROT_INFRA_PAR_BUS__u_spm__rg_pwr_prot_sw_i | RW | 0 | （本页无描述文本；电源保护开关输入） |
| 5 | VDNR_PWR_PROT_INFRA_PAR_BUS__u_spm__rg_pwr_prot_req_ext_o | RO | 0 | （本页无描述文本；电源保护外部请求输出） |
| 4:3 | VDNR_PWR_PROT_INFRA_PAR_BUS__u_spm__rg_pwr_prot_rdy_o | RO | 0 | （本页无描述文本；电源保护就绪输出） |
| 2:1 | VDNR_PWR_PROT_INFRA_PAR_BUS__u_spm__pwr_prot_en_o | RO | 0 | （本页无描述文本；电源保护使能输出） |
| 0 | VDNR_PWR_PROT_INFRA_PAR_BUS__u_spm__pwr_prot_ack_o | RO | 0 | （本页无描述文本；电源保护应答输出） |

> 提取说明：本页位图名称列拆行错位（如 `VDNR_ PWR_P ROT_IN FRA_P AR_BU S__u_s pm__rg_...`），按位描述表还原。位名语义按后缀括注（原 PDF 无描述文本）。

---

【PDF 第 160 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_0`**　地址：`1A020018`　功能：VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg8_clock_group_ctrl_pllck_sel_no_spm | RW | 0 | （本页无描述文本；时钟组 8 的 PLL 时钟选择（无 SPM 版本）） |
| 30 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg8_clock_group_ctrl_sc_axi_dcm_dis_en | RW | 0 | （本页无描述文本；时钟组 8 的 SC AXI DCM 禁用使能） |
| 29 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg7_clock_group_ctrl_pllck_sel_2_clk_rdy_on_dcm | RW | 0 | （本页无描述文本；时钟组 7 的 PLL 时钟选择 2（DCM 时钟就绪）） |

> 提取说明一：本页位图名称列拆行极其严重（每个位名拆成 6-7 个碎片行，如 `VDNR_ DCM_T OP_INF RA_PA R_BUS __u_IN FRA_P AR_BU S__rg_ ckg8_cl ock_gr oup_ct rl_pllck _sel_n o_spm` 实为 `VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg8_clock_group_ctrl_pllck_sel_no_spm`），按位描述表拼合。
> 提取说明二：位图 31:16 可见 `rg_ckg8/ckg7/ckg6/ckg5/ckg4/ckg3/ckg2/ckg1_clock_group_ctrl_pllck_sel_no_spm` 与 `..._sel_2_clk_rdy_on_dcm` 系列（RW）；15:0 可见 `rg_ckg3/ckg2/ckg1...` 系列与 `S__clk_rdy_on_dcm` 系列（RO）。本页文本在 `rg_ckg7_clock_group_ctrl_pllck_sel_2_clk_rdy_on_dcm` 的描述处换页，其余位描述位于下一页。

---

【PDF 第 161 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_0`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 28 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg7_clock_group_ctrl_pllck_sel_no_spm | RW | 0 | （本页无描述文本；时钟组 7 PLL 时钟选择（无 SPM 版）） |
| 27 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg7_clock_group_ctrl_sc_axi_dcm_dis_en | RW | 0 | （本页无描述文本；时钟组 7 SC AXI DCM 禁用使能） |
| 26 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg6_clock_group_ctrl_pllck_sel_2_clk_rdy_on_dcm | RW | 0 | （本页无描述文本；时钟组 6 PLL 时钟选择 2（DCM 时钟就绪）） |
| 25 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg6_clock_group_ctrl_pllck_sel_no_spm | RW | 0 | （本页无描述文本；时钟组 6 PLL 时钟选择（无 SPM 版）） |
| 24 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg6_clock_group_ctrl_sc_axi_dcm_dis_en | RW | 0 | （本页无描述文本；时钟组 6 SC AXI DCM 禁用使能） |
| 23 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg5_clock_group_ctrl_pllck_sel_2_clk_rdy_on_dcm | RW | 0 | （本页无描述文本；时钟组 5 PLL 时钟选择 2（DCM 时钟就绪）） |
| 22 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg5_clock_group_ctrl_pllck_sel_no_spm | RW | 0 | （本页无描述文本；时钟组 5 PLL 时钟选择（无 SPM 版）） |
| 21 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg5_clock_group_ctrl_sc_axi_dcm_dis_en | RW | 0 | （本页无描述文本；时钟组 5 SC AXI DCM 禁用使能） |
| 20 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg4_clock_group_ctrl_pllck_sel_2_clk_rdy_on_dcm | RW | 0 | （本页无描述文本；时钟组 4 PLL 时钟选择 2（DCM 时钟就绪）） |
| 19 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg4_clock_group_ctrl_pllck_sel_no_spm | RW | 0 | （本页无描述文本；时钟组 4 PLL 时钟选择（无 SPM 版）） |
| 18 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg4_clock_group_ctrl_sc_axi_dcm_dis_en | RW | 0 | （本页无描述文本；时钟组 4 SC AXI DCM 禁用使能） |
| 17 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg3_clock_group_ctrl_pllck_sel_2_clk_rdy_on_dcm | RW | 0 | （本页无描述文本；时钟组 3 PLL 时钟选择 2（DCM 时钟就绪）） |
| 16 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg3_clock_group_ctrl_pllck_sel_no_spm | RW | 0 | （本页无描述文本；时钟组 3 PLL 时钟选择（无 SPM 版）） |
| 15 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg3_clock_group_ctrl_sc_axi_dcm_dis_en | RW | 0 | （本页无描述文本；时钟组 3 SC AXI DCM 禁用使能） |
| 14 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg2_clock_group_ctrl_pllck_sel_2_clk_rdy_on_dcm | RW | 0 | （本页无描述文本；时钟组 2 PLL 时钟选择 2（DCM 时钟就绪）） |

> 说明：本页位描述仅为位名（无描述文本），按位名规律括注语义；文本在 `rg_ckg2_clock_group_ctrl_pllck_sel_2_clk_rdy_on_dcm` 处换页，位 13:0 的描述位于下一页。

---

【PDF 第 162 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 13 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg2_clock_group_ctrl_pllck_sel_no_spm | RW | 0 | （本页无描述文本；时钟组 2 PLL 时钟选择（无 SPM 版）） |
| 12 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg2_clock_group_ctrl_sc_axi_dcm_dis_en | RW | 0 | （本页无描述文本；时钟组 2 SC AXI DCM 禁用使能） |
| 11 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg1_clock_group_ctrl_pllck_sel_2_clk_rdy_on_dcm | RW | 0 | （本页无描述文本；时钟组 1 PLL 时钟选择 2（DCM 时钟就绪）） |
| 10 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg1_clock_group_ctrl_pllck_sel_no_spm | RW | 0 | （本页无描述文本；时钟组 1 PLL 时钟选择（无 SPM 版）） |
| 9 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg1_clock_group_ctrl_sc_axi_dcm_dis_en | RW | 0 | （本页无描述文本；时钟组 1 SC AXI DCM 禁用使能） |
| 8 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__clk_rdy_on_dcm_ck10 | RO | 0 | （本页无描述文本；时钟 10 的 DCM 时钟就绪） |
| 7 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__clk_rdy_on_dcm_ck9 | RO | 0 | （本页无描述文本；时钟 9 的 DCM 时钟就绪） |
| 6 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__clk_rdy_on_dcm_ck8 | RO | 0 | （本页无描述文本；时钟 8 的 DCM 时钟就绪） |
| 5 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__clk_rdy_on_dcm_ck7 | RO | 0 | （本页无描述文本；时钟 7 的 DCM 时钟就绪） |
| 4 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__clk_rdy_on_dcm_ck6 | RO | 0 | （本页无描述文本；时钟 6 的 DCM 时钟就绪） |
| 3 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__clk_rdy_on_dcm_ck5 | RO | 0 | （本页无描述文本；时钟 5 的 DCM 时钟就绪） |
| 2 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__clk_rdy_on_dcm_ck4 | RO | 0 | （本页无描述文本；时钟 4 的 DCM 时钟就绪） |
| 1 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__clk_rdy_on_dcm_ck3 | RO | 0 | （本页无描述文本；时钟 3 的 DCM 时钟就绪） |
| 0 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__clk_rdy_on_dcm_ck1 | RO | 0 | （本页无描述文本；时钟 1 的 DCM 时钟就绪） |

---

【PDF 第 163 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_1`**　地址：`1A02001C`　功能：VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 1　复位值：`10104404`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 28 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck1_dbc_ctrl_dbc_en | RW | 1 | （本页无描述文本；时钟 1 去抖控制使能） |
| 27:16 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck1_dbc_ctrl_dbc_num | RW | 0 | （本页无描述文本；时钟 1 去抖计数值） |
| 15:11 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck1_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 1 慢速（slow）频率选择） |
| 10:6 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck1_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 1 频率选择） |
| 5 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck1_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 1 强制开启） |

> 提取说明一：本页位图名称列拆行严重（位 28 `rg_ck1_dbc_ctrl_dbc_en` 拆成 7 行），按位描述表拼合还原。
> 提取说明二：位图 4:2 区域可见 `rg_ck1_ctrl_force_clkslow_on`、`rg_ck1_ctrl_force_clkoff`、`rg_ck1_ctrl_l_clkslow_en`（推测，待下页位描述确认）、位 1:0 区域可见 `rg_ckg8_clock_group_ctrl_pllck_sel_2_clk_rdy_on_dcm`。本页文本在 `rg_ck1_ctrl_force_on` 处换页，位 4:0 的描述位于下一页。复位值 `10104404` 以页头为准（位图 Reset 行与此值的对齐存在错位）。

---

【PDF 第 164 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_1`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck1_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 1 强制慢速时钟） |
| 3 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck1_ctrl_force_clkoff | RW | 1 | （本页无描述文本；时钟 1 强制关闭时钟） |
| 2 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck1_ctrl_clkslow_en | RW | 0 | （本页无描述文本；时钟 1 慢速时钟使能） |
| 1 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck1_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 1 关闭时钟使能） |
| 0 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ckg8_clock_group_ctrl_pllck_sel_2_clk_rdy_on_dcm | RW | 0 | （本页无描述文本；时钟组 8 PLL 时钟选择 2（DCM 时钟就绪）） |

> 说明：位描述表给出的位 3 复位值为 1，与页头复位值 `10104404`（位 3 为 0）不一致，疑为位图/描述表错位（以页头复位值为准；原 PDF 如此，翻译存疑）。

---

【PDF 第 165 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_2`**　地址：`1A020020`　功能：VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 2　复位值：`1012200F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 28:24 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck3_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 3 频率选择） |
| 23 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck3_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 3 强制开启） |
| 22 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck3_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 3 强制慢速时钟） |
| 21 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck3_ctrl_force_clkoff | RW | 0 | （本页无描述文本；时钟 3 强制关闭时钟） |
| 20 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck3_ctrl_clkslow_en | RW | 0 | （本页无描述文本；时钟 3 慢速时钟使能） |
| 19 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck3_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 3 关闭时钟使能） |

> 提取说明一：本页位图名称列拆行严重，按位描述表拼合还原。
> 提取说明二：位图 31:16 可见 `rg_ck3_ctrl_fsel/force_on/force_clkslow/force_clkoff/clkslow_en/clkoff_en`（28:19）及 `rg_ck2_ctrl_sfsel`；15:0 可见 `rg_ck2_ctrl_sfsel/fsel/force_on/force_clkslow/force_clkoff/clkslow_en/clkoff_en` 及 `rg_ck1_early_ctrl`（推测位号，待下页确认）。复位值 `1012200F` 以页头为准。本页文本在 `rg_ck3_ctrl_clkoff_en` 处换页，位 18:0 的描述位于下一页。

---

【PDF 第 166 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_2`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 18:14 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck2_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 2 慢速频率选择） |
| 13:9 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck2_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 2 频率选择） |
| 8 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck2_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 2 强制开启） |
| 7 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck2_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 2 强制慢速时钟） |
| 6 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck2_ctrl_force_clkoff | RW | 0 | （本页无描述文本；时钟 2 强制关闭时钟） |
| 5 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck2_ctrl_clkslow_en | RW | 1 | （本页无描述文本；时钟 2 慢速时钟使能） |
| 4 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck2_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 2 关闭时钟使能） |
| 3:0 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck1_early_ctrl | RW | F | （本页无描述文本；时钟 1 提前（early）控制） |

> 说明：复位值 `1012200F` 与位 28、20、17、13、5、3:0 复位 1 一致。

---

【PDF 第 167 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_3`**　地址：`1A020024`　功能：VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 3　复位值：`00020208`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 17 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck3_dbc_ctrl_dbc_en | RW | 1 | （本页无描述文本；时钟 3 去抖控制使能） |
| 16:5 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck3_dbc_ctrl_dbc_num | RW | 0 | （本页无描述文本；时钟 3 去抖计数值；位 9 复位为 1） |
| 4:0 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck3_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 3 慢速频率选择；位 3 复位为 1） |

> 说明：复位值 `00020208` 对应位 17、9、3 复位 1，与位图 Reset 行一致。

---

【PDF 第 168 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_4`**　地址：`1A020028`　功能：VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 4　复位值：`080BFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 27:23 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck4_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 4 频率选择） |
| 22 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck4_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 4 强制开启） |
| 21 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck4_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 4 强制慢速时钟） |
| 20 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck4_ctrl_force_clkoff | RW | 0 | （本页无描述文本；时钟 4 强制关闭时钟） |
| 19 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck4_ctrl_clkslow_en | RW | 1 | （本页无描述文本；时钟 4 慢速时钟使能） |
| 18 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck4_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 4 关闭时钟使能） |
| 17:0 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck3_early_ctrl | RW | 1（全位） | （本页无描述文本；时钟 3 提前（early）控制） |

> 说明：复位值 `080BFFFF` 对应位 27、19、17:0 复位 1，与位图 Reset 行一致。

---

【PDF 第 169 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_5`**　地址：`1A02002C`　功能：VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 5　复位值：`080A0208`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 27:23 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck5_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 5 频率选择） |
| 22 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck5_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 5 强制开启） |
| 21 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck5_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 5 强制慢速时钟） |
| 20 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck5_ctrl_force_clkoff | RW | 0 | （本页无描述文本；时钟 5 强制关闭时钟） |
| 19 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck5_ctrl_clkslow_en | RW | 1 | （本页无描述文本；时钟 5 慢速时钟使能） |
| 18 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck5_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 5 关闭时钟使能） |
| 17 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck4_dbc_ctrl_dbc_en | RW | 1 | （本页无描述文本；时钟 4 去抖控制使能） |
| 16:5 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck4_dbc_ctrl_dbc_num | RW | 0 | （本页无描述文本；时钟 4 去抖计数值；位 11、9 复位为 1） |
| 4:0 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck4_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 4 慢速频率选择；位 3 复位为 1） |

> 说明：复位值 `080A0208` 与位图 Reset 行一致。

---

【PDF 第 170 页】

（本页原 PDF 几乎为空白，仅有位描述表头 "Bit(s) Name Description"，无任何位描述内容；可能是寄存器 1A02002C 描述结束后的空白排版页。）

---

【PDF 第 171 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_6`**　地址：`1A020030`　功能：VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 6　复位值：`080A0208`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 27:23 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck6_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 6 频率选择） |
| 22 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck6_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 6 强制开启） |
| 21 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck6_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 6 强制慢速时钟） |
| 20 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck6_ctrl_force_clkoff | RW | 0 | （本页无描述文本；时钟 6 强制关闭时钟） |
| 19 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck6_ctrl_clkslow_en | RW | 1 | （本页无描述文本；时钟 6 慢速时钟使能） |
| 18 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck6_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 6 关闭时钟使能） |
| 17 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck5_dbc_ctrl_dbc_en | RW | 1 | （本页无描述文本；时钟 5 去抖控制使能） |
| 16:5 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck5_dbc_ctrl_dbc_num | RW | 0 | （本页无描述文本；时钟 5 去抖计数值；位 11、9 复位为 1） |
| 4:0 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck5_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 5 慢速频率选择；位 3 复位为 1） |

---

【PDF 第 172 页】

（本页原 PDF 几乎为空白，仅有位描述表头，无任何位描述内容；为寄存器 1A020030 描述结束后的空白排版页。）

---

【PDF 第 173 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_7`**　地址：`1A020034`　功能：VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 7　复位值：`080A0208`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 27:23 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck7_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 7 频率选择） |
| 22 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck7_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 7 强制开启） |
| 21 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck7_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 7 强制慢速时钟） |
| 20 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck7_ctrl_force_clkoff | RW | 0 | （本页无描述文本；时钟 7 强制关闭时钟） |
| 19 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck7_ctrl_clkslow_en | RW | 1 | （本页无描述文本；时钟 7 慢速时钟使能） |
| 18 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck7_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 7 关闭时钟使能） |
| 17 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck6_dbc_ctrl_dbc_en | RW | 1 | （本页无描述文本；时钟 6 去抖控制使能） |
| 16:5 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck6_dbc_ctrl_dbc_num | RW | 0 | （本页无描述文本；时钟 6 去抖计数值；位 11、9 复位为 1） |
| 4:0 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck6_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 6 慢速频率选择；位 3 复位为 1） |

---

【PDF 第 174 页】

（本页原 PDF 几乎为空白，仅有位描述表头，无任何位描述内容；为寄存器 1A020034 描述结束后的空白排版页。）

---

【PDF 第 175 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_8`**　地址：`1A020038`　功能：VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 8　复位值：`080A0208`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 27:23 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck8_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 8 频率选择） |
| 22 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck8_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 8 强制开启） |
| 21 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck8_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 8 强制慢速时钟） |
| 20 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck8_ctrl_force_clkoff | RW | 0 | （本页无描述文本；时钟 8 强制关闭时钟） |
| 19 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck8_ctrl_clkslow_en | RW | 1 | （本页无描述文本；时钟 8 慢速时钟使能） |
| 18 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck8_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 8 关闭时钟使能） |
| 17 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck7_dbc_ctrl_dbc_en | RW | 1 | （本页无描述文本；时钟 7 去抖控制使能） |
| 16:5 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck7_dbc_ctrl_dbc_num | RW | 0 | （本页无描述文本；时钟 7 去抖计数值；位 11、9 复位为 1） |
| 4:0 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck7_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 7 慢速频率选择；位 3 复位为 1） |

---

【PDF 第 176 页】

（本页原 PDF 几乎为空白，仅有位描述表头，无任何位描述内容；为寄存器 1A020038 描述结束后的空白排版页。）

---

【PDF 第 177 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_9`**　地址：`1A02003C`　功能：VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 9　复位值：`080A0208`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 27:23 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck9_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 9 频率选择） |
| 22 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck9_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 9 强制开启） |
| 21 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck9_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 9 强制慢速时钟） |
| 20 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck9_ctrl_force_clkoff | RW | 0 | （本页无描述文本；时钟 9 强制关闭时钟） |
| 19 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck9_ctrl_clkslow_en | RW | 1 | （本页无描述文本；时钟 9 慢速时钟使能） |
| 18 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck9_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 9 关闭时钟使能） |
| 17 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck8_dbc_ctrl_dbc_en | RW | 1 | （本页无描述文本；时钟 8 去抖控制使能） |
| 16:5 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck8_dbc_ctrl_dbc_num | RW | 0 | （本页无描述文本；时钟 8 去抖计数值；位 11、9 复位为 1） |
| 4:0 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck8_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 8 慢速频率选择；位 3 复位为 1） |

---

【PDF 第 178 页】

（本页原 PDF 几乎为空白，仅有位描述表头，无任何位描述内容；为寄存器 1A02003C 描述结束后的空白排版页。）

---

【PDF 第 179 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_10`**　地址：`1A020040`　功能：VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 10　复位值：`202E0208`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 29:25 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck10_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 10 频率选择） |
| 24 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck10_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 10 强制开启） |
| 23 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck10_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 10 强制慢速时钟） |
| 22 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck10_ctrl_force_clkoff | RW | 0 | （本页无描述文本；时钟 10 强制关闭时钟） |
| 21 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck10_ctrl_clkslow_en | RW | 1 | （本页无描述文本；时钟 10 慢速时钟使能） |
| 20 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck10_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 10 关闭时钟使能） |
| 19:18 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck9_early_ctrl | RW | 1 | （本页无描述文本；时钟 9 提前（early）控制） |
| 17 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck9_dbc_ctrl_dbc_en | RW | 1 | （本页无描述文本；时钟 9 去抖控制使能） |
| 16:5 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck9_dbc_ctrl_dbc_num | RW | 0 | （本页无描述文本；时钟 9 去抖计数值；位 13、11、9 复位为 1） |

> 说明：本页文本在 `rg_ck9_dbc_ctrl_dbc_num` 处换页，位 4:0 的描述位于下一页。复位值 `202E0208` 以页头为准。

---

【PDF 第 180 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_10`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:0 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck9_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 9 慢速频率选择；位 3 复位为 1） |

---

【PDF 第 181 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_11`**　地址：`1A020044`　功能：VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 11　复位值：`08020208`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 27:23 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck11_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 11 频率选择） |
| 22 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck11_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 11 强制开启） |
| 21 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck11_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 11 强制慢速时钟） |
| 20 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck11_ctrl_force_clkoff | RW | 0 | （本页无描述文本；时钟 11 强制关闭时钟） |
| 19 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck11_ctrl_clkslow_en | RW | 0 | （本页无描述文本；时钟 11 慢速时钟使能） |
| 18 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck11_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 11 关闭时钟使能） |
| 17 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck10_dbc_ctrl_dbc_en | RW | 1 | （本页无描述文本；时钟 10 去抖控制使能） |
| 16:5 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck10_dbc_ctrl_dbc_num | RW | 0 | （本页无描述文本；时钟 10 去抖计数值；位 9 复位为 1） |
| 4:0 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck10_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 10 慢速频率选择；位 3 复位为 1） |

---

【PDF 第 182 页】

（本页原 PDF 几乎为空白，仅有位描述表头，无任何位描述内容；为寄存器 1A020044 描述结束后的空白排版页。）

---

【PDF 第 183 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_12`**　地址：`1A020048`　功能：VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 12　复位值：`20044008`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 29:25 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck13_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 13 频率选择） |
| 24 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck13_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 13 强制开启） |
| 23 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck13_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 13 强制慢速时钟） |
| 22 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck13_ctrl_force_clkoff | RW | 0 | （本页无描述文本；时钟 13 强制关闭时钟） |
| 21 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck13_ctrl_clkslow_en | RW | 0 | （本页无描述文本；时钟 13 慢速时钟使能） |

> 提取说明：本页位图名称列拆行严重，按位描述表拼合还原。位图 31:16 可见 `rg_ck13_ctrl_fsel/force_on/force_clkslow/force_clkoff/clkslow_en`（29:21）及 `rg_ck12_ctrl_sfsel`（17:16）；15:0 可见 `rg_ck12_ctrl_sfsel/fsel/force_on/force_clkslow/force_clkoff/clkslow_en`（推测）及 `rg_ck11_ctrl_sfsel`（4:0）。复位值 `20044008` 以页头为准。本页文本在 `rg_ck13_ctrl_clkslow_en` 处换页，位 20:0 的描述位于下一页。

---

【PDF 第 184 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_12`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 20 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck13_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 13 关闭时钟使能） |
| 19:15 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck12_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 12 慢速频率选择；位 18 复位为 1） |
| 14:10 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck12_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 12 频率选择；位 14 复位为 1） |
| 9 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck12_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 12 强制开启） |
| 8 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck12_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 12 强制慢速时钟） |
| 7 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck12_ctrl_force_clkoff | RW | 0 | （本页无描述文本；时钟 12 强制关闭时钟） |
| 6 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck12_ctrl_clkslow_en | RW | 1 | （本页无描述文本；时钟 12 慢速时钟使能） |
| 5 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck12_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 12 关闭时钟使能） |
| 4:0 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck11_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 11 慢速频率选择；位 3 复位为 1） |

---

【PDF 第 185 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_13`**　地址：`1A02004C`　功能：VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 13　复位值：`20044008`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 29:25 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck15_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 15 频率选择） |
| 24 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck15_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 15 强制开启） |
| 23 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck15_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 15 强制慢速时钟） |
| 22 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck15_ctrl_force_clkoff | RW | 0 | （本页无描述文本；时钟 15 强制关闭时钟） |
| 21 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck15_ctrl_clkslow_en | RW | 0 | （本页无描述文本；时钟 15 慢速时钟使能） |

> 说明：本寄存器与 CTRL_12 同构（位布局相同，时钟编号对应 +2）。位图可见 `rg_ck14_ctrl_sfsel`（17:16）、`rg_ck14_ctrl_fsel`（14:10 区域）、`rg_ck13_ctrl_sfsel`（4:0）。本页文本在 `rg_ck15_ctrl_clkslow_en` 处换页，位 20:0 的描述位于下一页。

---

【PDF 第 186 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_13`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 20 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck15_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 15 关闭时钟使能） |
| 19:15 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck14_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 14 慢速频率选择；位 18 复位为 1） |
| 14:10 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck14_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 14 频率选择；位 14 复位为 1） |
| 9 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck14_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 14 强制开启） |
| 8 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck14_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 14 强制慢速时钟） |
| 7 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck14_ctrl_force_clkoff | RW | 0 | （本页无描述文本；时钟 14 强制关闭时钟） |
| 6 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck14_ctrl_clkslow_en | RW | 1 | （本页无描述文本；时钟 14 慢速时钟使能） |
| 5 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck14_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 14 关闭时钟使能） |
| 4:0 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck13_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 13 慢速频率选择；位 3 复位为 1） |

---

【PDF 第 187 页】

**寄存器：`VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS_CTRL_14`**　地址：`1A020050`　功能：VDNR_DCM_TOP_INFRA_PAR_BUS_u_INFRA_PAR_BUS 控制寄存器 14　复位值：`00044008`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 19:15 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck16_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 16 慢速频率选择；位 18 复位为 1） |
| 14:10 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck16_ctrl_fsel | RW | 0 | （本页无描述文本；时钟 16 频率选择；位 14 复位为 1） |
| 9 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck16_ctrl_force_on | RW | 0 | （本页无描述文本；时钟 16 强制开启） |
| 8 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck16_ctrl_force_clkslow | RW | 0 | （本页无描述文本；时钟 16 强制慢速时钟） |
| 7 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck16_ctrl_force_clkoff | RW | 0 | （本页无描述文本；时钟 16 强制关闭时钟） |
| 6 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck16_ctrl_clkslow_en | RW | 1 | （本页无描述文本；时钟 16 慢速时钟使能） |
| 5 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck16_ctrl_clkoff_en | RW | 0 | （本页无描述文本；时钟 16 关闭时钟使能） |
| 4:0 | VDNR_DCM_TOP_INFRA_PAR_BUS__u_INFRA_PAR_BUS__rg_ck15_ctrl_sfsel | RW | 0 | （本页无描述文本；时钟 15 慢速频率选择；位 3 复位为 1） |

---

【PDF 第 188 页】

模块名（Module name）：`bcrm_INFRA_PDN_wrapper_u_bcrm_INFRA_PDN_bcrm`　基地址（Base address）：`+0x1A03_0000`

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1A030000 | INFRA_FAXI_BUS_u_lnk_CQDMA_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE_CTRL_0 | 32 | INFRA_FAXI_BUS_u_lnk_CQDMA_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE 控制寄存器 0 |
| 1A030004 | INFRA_FAXI_BUS_u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_ups_CTRL_0 | 32 | INFRA_FAXI_BUS_u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_ups 控制寄存器 0 |
| 1A030008 | INFRA_FAXI_BUS_u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_CTRL_0 | 32 | INFRA_FAXI_BUS_u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_DCM_PROT 控制寄存器 0 |
| 1A03000C | INFRA_FAXI_BUS_u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE_CTRL_0 | 32 | INFRA_FAXI_BUS_u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE 控制寄存器 0 |
| 1A030010 | INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_SL20_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_ups_CTRL_0 | 32 | INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_SL20_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_ups 控制寄存器 0 |
| 1A030014 | INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_SL20_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_CTRL_0 | 32 | INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_SL20_to_INFRA_FAXI_BUS_MISI1_DCM_PROT 控制寄存器 0 |
| 1A030018 | INFRA_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0_CTRL_0 | 32 | INFRA_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0 控制寄存器 0 |
| 1A03001C | INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MISI7B_to_INFRA_FAXI_BUS_MISI0A_DCM_PROT_ups_CTRL_0 | 32 | INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MISI7B_to_INFRA_FAXI_BUS_MISI0A_DCM_PROT_ups 控制寄存器 0 |
| 1A030020 | INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MISI7B_to_INFRA_FAXI_BUS_MISI0A_DCM_PROT_CTRL_0 | 32 | INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MISI7B_to_INFRA_FAXI_BUS_MISI0A_DCM_PROT 控制寄存器 0 |
| 1A030024 | INFRA_FAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI3_to_INFRA_FAXI_BUS_MISI1_S2F_CTRL_0 | 32 | INFRA_FAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI3_to_INFRA_FAXI_BUS_MISI1_S2F 控制寄存器 0 |
| 1A030028 | INFRA_FAXI_BUS_u_MISI1_CTRL_0 | 32 | INFRA_FAXI_BUS_u_MISI1 控制寄存器 0 |
| 1A03002C | INFRA_FAXI_BUS_u_MISI1_1toN_added_CTRL_0 | 32 | INFRA_FAXI_BUS_u_MISI1_1toN_added 控制寄存器 0 |
| 1A030030 | INFRA_FAXI_BUS_u_MISI0A_CTRL_0 | 32 | INFRA_FAXI_BUS_u_MISI0A 控制寄存器 0 |
| 1A030034 | INFRA_FAXI_BUS_u_MISI0C_CTRL_0 | 32 | INFRA_FAXI_BUS_u_MISI0C 控制寄存器 0 |
| 1A030038 | INFRA_FAXI_BUS_u_MISI0C_CTRL_1 | 32 | INFRA_FAXI_BUS_u_MISI0C 控制寄存器 1 |
| 1A03003C | INFRA_FAXI_BUS_u_SL15_CTRL_0 | 32 | INFRA_FAXI_BUS_u_SL15 控制寄存器 0 |
| 1A030040 | INFRA_FAXI_BUS_u_SL3_CTRL_0 | 32 | INFRA_FAXI_BUS_u_SL3 控制寄存器 0 |
| 1A030044 | INFRA_FAXI_BUS_u_AXI_UP_PERI_CTRL_0 | 32 | INFRA_FAXI_BUS_u_AXI_UP_PERI 控制寄存器 0 |

> 提取说明：本页寄存器名称拆行严重（如 `INFRA_FAXI_BUS_u_lnk_CQD MA_M_to_INFRA_FAXI_BUS_ MISI1_AXI_QOS_REPLACE_CT RL_0`），按语义拼合还原（以原 PDF 为准）。本页文本在 1A030044 处换页，后续寄存器位于下一页。

---

【PDF 第 189 页】

模块名（Module name）：`bcrm_INFRA_PDN_wrapper_u_bcrm_INFRA_PDN_bcrm`（寄存器列表继续）

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1A030048 | INFRA_FAXI_BUS_u_SL19_CTRL_0 | 32 | INFRA_FAXI_BUS_u_SL19 控制寄存器 0 |
| 1A03004C | INFRA_FAXI_BUS_u_F2S_CTRL_0 | 32 | INFRA_FAXI_BUS_u_F2S 控制寄存器 0 |
| 1A030050 | INFRA_FAXI_BUS_u_APB2AXI_CTRL_0 | 32 | INFRA_FAXI_BUS_u_APB2AXI 控制寄存器 0 |
| 1A030054 | INFRA_FAXI_BUS_u_AXI_UP_DFD_CTRL_0 | 32 | INFRA_FAXI_BUS_u_AXI_UP_DFD 控制寄存器 0 |
| 1A030058 | INFRA_FAXI_BUS_u_SL20_CTRL_0 | 32 | INFRA_FAXI_BUS_u_SL20 控制寄存器 0 |
| 1A03005C | INFRA_FAXI_BUS_u_SL04_CTRL_0 | 32 | INFRA_FAXI_BUS_u_SL04 控制寄存器 0 |

> 说明：本页为列表页末尾，模块寄存器列表结束，下一页起为寄存器详细定义。

---

【PDF 第 190 页】

**寄存器：`INFRA_FAXI_BUS_u_lnk_CQDMA_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE_CTRL_0`**　地址：`1A030000`　功能：INFRA_FAXI_BUS_u_lnk_CQDMA_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:6 | INFRA_FAXI_BUS__u_lnk_CQDMA_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE__reg_arflush | RW | 0 | 用于替换 CQDMA_M 的 AXI 读冲刷（Read Flush）QoS |
| 5:4 | INFRA_FAXI_BUS__u_lnk_CQDMA_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE__reg_arultra | RW | 0 | 用于替换 CQDMA_M 的 AXI 读 Ultra QoS |
| 3:2 | INFRA_FAXI_BUS__u_lnk_CQDMA_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE__reg_awflush | RW | 0 | 用于替换 CQDMA_M 的 AXI 写冲刷（Write Flush）QoS |
| 1:0 | INFRA_FAXI_BUS__u_lnk_CQDMA_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE__reg_awultra | RW | 0 | 用于替换 CQDMA_M 的 AXI 写 Ultra QoS |

---

【PDF 第 191 页】

**寄存器：`INFRA_FAXI_BUS_u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_ups_CTRL_0`**　地址：`1A030004`　功能：INFRA_FAXI_BUS_u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FAXI_BUS__u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | INFRA_FAXI_BUS__u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 192 页】

**寄存器：`INFRA_FAXI_BUS_u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_CTRL_0`**　地址：`1A030008`　功能：INFRA_FAXI_BUS_u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FAXI_BUS__u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | INFRA_FAXI_BUS__u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 193 页】

**寄存器：`INFRA_FAXI_BUS_u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE_CTRL_0`**　地址：`1A03000C`　功能：INFRA_FAXI_BUS_u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:6 | INFRA_FAXI_BUS__u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE__reg_arflush | RW | 0 | 用于替换 DEBUG_M 的 AXI 读冲刷（Read Flush）QoS |
| 5:4 | INFRA_FAXI_BUS__u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE__reg_arultra | RW | 0 | 用于替换 DEBUG_M 的 AXI 读 Ultra QoS |
| 3:2 | INFRA_FAXI_BUS__u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE__reg_awflush | RW | 0 | 用于替换 DEBUG_M 的 AXI 写冲刷（Write Flush）QoS |
| 1:0 | INFRA_FAXI_BUS__u_lnk_DEBUG_M_to_INFRA_FAXI_BUS_MISI1_AXI_QOS_REPLACE__reg_awultra | RW | 0 | 用于替换 DEBUG_M 的 AXI 写 Ultra QoS |

---

【PDF 第 194 页】

**寄存器：`INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_SL20_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_ups_CTRL_0`**　地址：`1A030010`　功能：INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_SL20_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_SL20_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | INFRA_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_SL20_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 195 页】

**寄存器：`INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_SL20_to_INFRA_FAXI_BUS_MISI1_DCM_PROT_CTRL_0`**　地址：`1A030014`　功能：INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_SL20_to_INFRA_FAXI_BUS_MISI1_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_SL20_to_INFRA_FAXI_BUS_MISI1_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | INFRA_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_SL20_to_INFRA_FAXI_BUS_MISI1_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 196 页】

**寄存器：`INFRA_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0_CTRL_0`**　地址：`1A030018`　功能：INFRA_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0 控制寄存器 0　复位值：`00001801`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15 | INFRA_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 14 | INFRA_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0__axi_secure_ctrl_ctrl_bypass | RW | 0 | 更新 SI 设置时绕过空闲检查（Bypasses idle check when updating SI setting） |
| 13 | INFRA_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0__axi_secure_ctrl_outstanding_disable | RW | 1 | 从接口未完成（outstanding）能力禁用控制（Slave interface outstanding capability disable control） |
| 12 | INFRA_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0__axi_secure_ctrl_way_interleave_en | RW | 1 | 从接口读仲裁器交织（interleaving）功能使能控制 |
| 11 | INFRA_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0__axi_secure_ctrl_way_en | RW | 0 | 控制各 way 的地址解码输出路径使能（Control address decode output path enable of each way） |
| 10 | INFRA_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_wirq | RO | 0 | 从接口默认从写 IRQ 状态（Slave interface default slave write IRQ status） |

> 说明：本页文本在 `axi_secure_ctrl_set_wirq` 处换页，位 9:0 的描述位于下一页。复位值 `00001801` 对应位 13:12、位 0 复位 1。

---

【PDF 第 197 页】

**寄存器：`INFRA_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 9 | INFRA_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_rirq | RO | 0 | 从接口默认从读 IRQ 状态（Slave interface default slave read IRQ status） |
| 8:7 | INFRA_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0__axi_secure_ctrl_b_chnl_sel | RO | 0 | 从接口当前写响应通道 way 选择（Slave interface current write response channel way selection） |
| 6 | INFRA_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_bid_miss | RO | 0 | 从接口写响应 ID 缺失（missed）状态 |
| 5:4 | INFRA_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0__axi_secure_ctrl_r_chnl_sel | RO | 0 | 从接口当前读通道 way 选择 |
| 3 | INFRA_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_rid_miss | RO | 0 | 从接口读 ID 缺失状态 |
| 2 | INFRA_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0__axi_secure_ctrl_rd_ot_busy | RO | 0 | 从接口读通道未完成（Outstanding）忙（Busy） |
| 1 | INFRA_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0__axi_secure_ctrl_wr_ot_busy | RO | 0 | 从接口写通道未完成忙 |
| 0 | INFRA_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_NET_S_AXI_SECURE_CTRL0__axi_secure_ctrl_ctrl_updated | RO | 1 | 从接口控制信号更新（updated）状态 |

---

【PDF 第 198 页】

**寄存器：`INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MISI7B_to_INFRA_FAXI_BUS_MISI0A_DCM_PROT_ups_CTRL_0`**　地址：`1A03001C`　功能：INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MISI7B_to_INFRA_FAXI_BUS_MISI0A_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MISI7B_to_INFRA_FAXI_BUS_MISI0A_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | INFRA_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MISI7B_to_INFRA_FAXI_BUS_MISI0A_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 199 页】

**寄存器：`INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MISI7B_to_INFRA_FAXI_BUS_MISI0A_DCM_PROT_CTRL_0`**　地址：`1A030020`　功能：INFRA_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MISI7B_to_INFRA_FAXI_BUS_MISI0A_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | INFRA_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MISI7B_to_INFRA_FAXI_BUS_MISI0A_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | INFRA_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MISI7B_to_INFRA_FAXI_BUS_MISI0A_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 200 页】

**寄存器：`INFRA_FAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI3_to_INFRA_FAXI_BUS_MISI1_S2F_CTRL_0`**　地址：`1A030024`　功能：INFRA_FAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI3_to_INFRA_FAXI_BUS_MISI1_S2F 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | INFRA_FAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI3_to_INFRA_FAXI_BUS_MISI1_S2F__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | INFRA_FAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI3_to_INFRA_FAXI_BUS_MISI1_S2F__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | INFRA_FAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI3_to_INFRA_FAXI_BUS_MISI1_S2F__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 201 页】

**寄存器：`INFRA_FAXI_BUS_u_MISI1_CTRL_0`**　地址：`1A030028`　功能：INFRA_FAXI_BUS_u_MISI1 控制寄存器 0　复位值：`0000001C`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 5 | INFRA_FAXI_BUS__u_MISI1__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 4 | INFRA_FAXI_BUS__u_MISI1__INFRA_FAXI_BUS_u_MISI1_mi_outstanding_extend_en | RW | 1 | （本页无描述文本；未完成事务扩展使能） |
| 3 | INFRA_FAXI_BUS__u_MISI1__INFRA_FAXI_BUS_u_MISI1_mi_qos_on | RW | 1 | （本页无描述文本；QoS 开启） |
| 2 | INFRA_FAXI_BUS__u_MISI1__INFRA_FAXI_BUS_u_MISI1_mi_ctrl_updated | RO | 1 | INFRA_FAXI_BUS_u_MISI1_mi 主接口控制信号更新（updated）状态 |
| 1 | INFRA_FAXI_BUS__u_MISI1__INFRA_FAXI_BUS_u_MISI1_mi_r_busy | RO | 0 | INFRA_FAXI_BUS_u_MISI1_mi 主接口读忙（read busy） |
| 0 | INFRA_FAXI_BUS__u_MISI1__INFRA_FAXI_BUS_u_MISI1_mi_w_busy | RO | 0 | INFRA_FAXI_BUS_u_MISI1_mi 主接口写忙（write busy） |

---

【PDF 第 202 页】

**寄存器：`INFRA_FAXI_BUS_u_MISI1_1toN_added_CTRL_0`**　地址：`1A03002C`　功能：INFRA_FAXI_BUS_u_MISI1_1toN_added 控制寄存器 0　复位值：`0001E001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 19 | INFRA_FAXI_BUS__u_MISI1_1toN_added__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 18 | INFRA_FAXI_BUS__u_MISI1_1toN_added__INFRA_FAXI_BUS_u_MISI1_1toN_added_si_ctrl_bypass | RW | 0 | 更新 SI 设置时绕过空闲检查（Bypasses idle check when updating SI setting） |
| 17 | INFRA_FAXI_BUS__u_MISI1_1toN_added__INFRA_FAXI_BUS_u_MISI1_1toN_added_si_outstanding_disable | RW | 0 | si_cabgen 从接口未完成（outstanding）能力禁用控制 |
| 16:15 | INFRA_FAXI_BUS__u_MISI1_1toN_added__INFRA_FAXI_BUS_u_MISI1_1toN_added_si_way_interleave_en | RW | 1 | INFRA_FAXI_BUS_u_MISI1_1toN_added_si 从接口读仲裁器交织（interleaving）功能使能控制 |

> 说明：本页文本在 `si_way_interleave_en` 处换页，位 14:0 的描述位于下一页。复位值 `0001E001` 对应位 16:13、位 0 复位 1。

---

【PDF 第 203 页】

**寄存器：`INFRA_FAXI_BUS_u_MISI1_1toN_added_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 14:13 | INFRA_FAXI_BUS__u_MISI1_1toN_added__INFRA_FAXI_BUS_u_MISI1_1toN_added_si_way_en | RW | 1 | 控制 INFRA_FAXI_BUS_u_MISI1_1toN_added_si 各 way 的地址解码输出路径使能 |
| 12 | INFRA_FAXI_BUS__u_MISI1_1toN_added__INFRA_FAXI_BUS_u_MISI1_1toN_added_si_dfslv_set_wirq | RO | 0 | 从接口默认从写 IRQ 状态 |
| 11 | INFRA_FAXI_BUS__u_MISI1_1toN_added__INFRA_FAXI_BUS_u_MISI1_1toN_added_si_dfslv_set_rirq | RO | 0 | 从接口默认从读 IRQ 状态 |
| 10:8 | INFRA_FAXI_BUS__u_MISI1_1toN_added__INFRA_FAXI_BUS_u_MISI1_1toN_added_si_b_chnl_sel | RO | 0 | 从接口当前写响应通道 way 选择 |
| 7 | INFRA_FAXI_BUS__u_MISI1_1toN_added__INFRA_FAXI_BUS_u_MISI1_1toN_added_si_set_bid_miss | RO | 0 | 从接口写响应 ID 缺失（missed）状态 |
| 6:4 | INFRA_FAXI_BUS__u_MISI1_1toN_added__INFRA_FAXI_BUS_u_MISI1_1toN_added_si_r_chnl_sel | RO | 0 | 从接口当前读通道 way 选择 |
| 3 | INFRA_FAXI_BUS__u_MISI1_1toN_added__INFRA_FAXI_BUS_u_MISI1_1toN_added_si_set_rid_miss | RO | 0 | 从接口读 ID 缺失状态 |
| 2 | INFRA_FAXI_BUS__u_MISI1_1toN_added__INFRA_FAXI_BUS_u_MISI1_1toN_added_si_rd_ot_busy | RO | 0 | 从接口读通道未完成（Outstanding）忙（Busy） |
| 1 | INFRA_FAXI_BUS__u_MISI1_1toN_added__INFRA_FAXI_BUS_u_MISI1_1toN_added_si_wr_ot_busy | RO | 0 | 从接口写通道未完成忙 |
| 0 | INFRA_FAXI_BUS__u_MISI1_1toN_added__INFRA_FAXI_BUS_u_MISI1_1toN_added_si_ctrl_updated | RO | 1 | 从接口控制信号更新（updated）状态 |

---

【PDF 第 204 页】

**寄存器：`INFRA_FAXI_BUS_u_MISI0A_CTRL_0`**　地址：`1A030030`　功能：INFRA_FAXI_BUS_u_MISI0A 控制寄存器 0　复位值：`0000001C`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 5 | INFRA_FAXI_BUS__u_MISI0A__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 4 | INFRA_FAXI_BUS__u_MISI0A__INFRA_FAXI_BUS_u_MISI0A_mi_outstanding_extend_en | RW | 1 | （本页无描述文本；未完成事务扩展使能） |
| 3 | INFRA_FAXI_BUS__u_MISI0A__INFRA_FAXI_BUS_u_MISI0A_mi_qos_on | RW | 1 | （本页无描述文本；QoS 开启） |
| 2 | INFRA_FAXI_BUS__u_MISI0A__INFRA_FAXI_BUS_u_MISI0A_mi_ctrl_updated | RO | 1 | INFRA_FAXI_BUS_u_MISI0A_mi 主接口控制信号更新（updated）状态 |
| 1 | INFRA_FAXI_BUS__u_MISI0A__INFRA_FAXI_BUS_u_MISI0A_mi_r_busy | RO | 0 | INFRA_FAXI_BUS_u_MISI0A_mi 主接口读忙（read busy） |
| 0 | INFRA_FAXI_BUS__u_MISI0A__INFRA_FAXI_BUS_u_MISI0A_mi_w_busy | RO | 0 | INFRA_FAXI_BUS_u_MISI0A_mi 主接口写忙（write busy） |

---

【PDF 第 205 页】

**寄存器：`INFRA_FAXI_BUS_u_MISI0C_CTRL_0`**　地址：`1A030034`　功能：INFRA_FAXI_BUS_u_MISI0C 控制寄存器 0　复位值：`001FE001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 30:22 | INFRA_FAXI_BUS__u_MISI0C__INFRA_FAXI_BUS_u_MISI0C_si_b_chnl_sel | RO | 0 | INFRA_FAXI_BUS_u_MISI0C_si 从接口当前写响应通道 way 选择 |
| 21 | INFRA_FAXI_BUS__u_MISI0C__INFRA_FAXI_BUS_u_MISI0C_si_set_bid_miss | RO | 0 | INFRA_FAXI_BUS_u_MISI0C_si 从接口写响应 ID 缺失（missed）状态 |
| 20:13 | INFRA_FAXI_BUS__u_MISI0C__INFRA_FAXI_BUS_u_MISI0C_si_way_en | RW | 1（全位） | 控制 INFRA_FAXI_BUS_u_MISI0C_si 各 way 的地址解码输出路径使能 |
| 12:4 | INFRA_FAXI_BUS__u_MISI0C__INFRA_FAXI_BUS_u_MISI0C_si_r_chnl_sel | RO | 0 | INFRA_FAXI_BUS_u_MISI0C_si 从接口当前读通道 way 选择 |
| 3 | INFRA_FAXI_BUS__u_MISI0C__INFRA_FAXI_BUS_u_MISI0C_si_set_rid_miss | RO | 0 | INFRA_FAXI_BUS_u_MISI0C_si 从接口读 ID 缺失状态 |
| 2 | INFRA_FAXI_BUS__u_MISI0C__INFRA_FAXI_BUS_u_MISI0C_si_rd_ot_busy | RO | 0 | INFRA_FAXI_BUS_u_MISI0C_si 从接口读通道未完成（Outstanding）忙（Busy） |
| 1 | INFRA_FAXI_BUS__u_MISI0C__INFRA_FAXI_BUS_u_MISI0C_si_wr_ot_busy | RO | 0 | INFRA_FAXI_BUS_u_MISI0C_si 从接口写通道未完成忙 |
| 0 | INFRA_FAXI_BUS__u_MISI0C__INFRA_FAXI_BUS_u_MISI0C_si_ctrl_updated | RO | 1 | INFRA_FAXI_BUS_u_MISI0C_si 从接口控制信号更新（updated）状态 |

---

【PDF 第 206 页】

**寄存器：`INFRA_FAXI_BUS_u_MISI0C_CTRL_1`**　地址：`1A030038`　功能：INFRA_FAXI_BUS_u_MISI0C 控制寄存器 1　复位值：`000000FF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 12 | INFRA_FAXI_BUS__u_MISI0C__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 11 | INFRA_FAXI_BUS__u_MISI0C__INFRA_FAXI_BUS_u_MISI0C_si_ctrl_bypass | RW | 0 | 更新 SI 设置时绕过空闲检查（Bypasses idle check when updating SI setting） |
| 10 | INFRA_FAXI_BUS__u_MISI0C__INFRA_FAXI_BUS_u_MISI0C_si_dfslv_set_wirq | RO | 0 | INFRA_FAXI_BUS_u_MISI0C_si 从接口默认从写 IRQ 状态 |
| 9 | INFRA_FAXI_BUS__u_MISI0C__INFRA_FAXI_BUS_u_MISI0C_si_dfslv_set_rirq | RO | 0 | INFRA_FAXI_BUS_u_MISI0C_si 从接口默认从读 IRQ 状态 |
| 8 | INFRA_FAXI_BUS__u_MISI0C__INFRA_FAXI_BUS_u_MISI0C_si_outstanding_disable | RW | 0 | si_cabgen 从接口未完成（outstanding）能力禁用控制 |
| 7:0 | INFRA_FAXI_BUS__u_MISI0C__INFRA_FAXI_BUS_u_MISI0C_si_way_interleave_en | RW | 1（全位） | INFRA_FAXI_BUS_u_MISI0C_si 从接口读仲裁器交织（interleaving）功能使能控制 |

---

【PDF 第 207 页】

**寄存器：`INFRA_FAXI_BUS_u_SL15_CTRL_0`**　地址：`1A03003C`　功能：INFRA_FAXI_BUS_u_SL15 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | INFRA_FAXI_BUS__u_SL15__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | INFRA_FAXI_BUS__u_SL15__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | INFRA_FAXI_BUS__u_SL15__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 208 页】

**寄存器：`INFRA_FAXI_BUS_u_SL3_CTRL_0`**　地址：`1A030040`　功能：INFRA_FAXI_BUS_u_SL3 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | INFRA_FAXI_BUS__u_SL3__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | INFRA_FAXI_BUS__u_SL3__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | INFRA_FAXI_BUS__u_SL3__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 209 页】

**寄存器：`INFRA_FAXI_BUS_u_AXI_UP_PERI_CTRL_0`**　地址：`1A030044`　功能：INFRA_FAXI_BUS_u_AXI_UP_PERI 控制寄存器 0　复位值：`00000001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | INFRA_FAXI_BUS__u_AXI_UP_PERI__no_dummy_read_en | RW | 1 | 使能无空读（no dummy read） |

---

【PDF 第 210 页】

**寄存器：`INFRA_FAXI_BUS_u_SL19_CTRL_0`**　地址：`1A030048`　功能：INFRA_FAXI_BUS_u_SL19 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | INFRA_FAXI_BUS__u_SL19__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | INFRA_FAXI_BUS__u_SL19__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | INFRA_FAXI_BUS__u_SL19__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 211 页】

**寄存器：`INFRA_FAXI_BUS_u_F2S_CTRL_0`**　地址：`1A03004C`　功能：INFRA_FAXI_BUS_u_F2S 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | INFRA_FAXI_BUS__u_F2S__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | INFRA_FAXI_BUS__u_F2S__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | INFRA_FAXI_BUS__u_F2S__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 212 页】

**寄存器：`INFRA_FAXI_BUS_u_APB2AXI_CTRL_0`**　地址：`1A030050`　功能：INFRA_FAXI_BUS_u_APB2AXI 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | INFRA_FAXI_BUS__u_APB2AXI__other_sig | RW | 0 | （本页无描述文本） |

**寄存器：`INFRA_FAXI_BUS_u_AXI_UP_DFD_CTRL_0`**　地址：`1A030054`　功能：INFRA_FAXI_BUS_u_AXI_UP_DFD 控制寄存器 0　复位值：`00000001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | INFRA_FAXI_BUS__u_AXI_UP_DFD__no_dummy_read_en | RW | 1 | 使能无空读（no dummy read） |

---

【PDF 第 213 页】

**寄存器：`INFRA_FAXI_BUS_u_SL20_CTRL_0`**　地址：`1A030058`　功能：INFRA_FAXI_BUS_u_SL20 控制寄存器 0　复位值：`000000FB`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 11:10 | INFRA_FAXI_BUS__u_SL20__mst_sync_sel | RW | 0 | （本页无描述文本；主同步选择） |
| 9:8 | INFRA_FAXI_BUS__u_SL20__slv_sync_sel | RW | 0 | （本页无描述文本；从同步选择） |
| 7:6 | INFRA_FAXI_BUS__u_SL20__in_arflush_thre | RW | 1 | （本页无描述文本；读冲刷阈值） |
| 5:4 | INFRA_FAXI_BUS__u_SL20__in_awflush_thre | RW | 1 | （本页无描述文本；写冲刷阈值） |
| 3 | INFRA_FAXI_BUS__u_SL20__sample_sel | RW | 1 | （本页无描述文本；采样选择） |
| 2 | INFRA_FAXI_BUS__u_SL20__sync_mode | RW | 0 | ASLICE 的同步模式切换（Sync mode switch for ASLICE） |
| 1 | INFRA_FAXI_BUS__u_SL20__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |
| 0 | INFRA_FAXI_BUS__u_SL20__axi_idle_out_reg | RO | 1 | （本页无描述文本；AXI 空闲输出寄存器） |

---

【PDF 第 214 页】

**寄存器：`INFRA_FAXI_BUS_u_SL04_CTRL_0`**　地址：`1A03005C`　功能：INFRA_FAXI_BUS_u_SL04 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | INFRA_FAXI_BUS__u_SL04__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | INFRA_FAXI_BUS__u_SL04__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | INFRA_FAXI_BUS__u_SL04__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 215 页】

模块名（Module name）：`bcrm_PERI_AO_wrapper_u_bcrm_PERI_AO_bcrm`　基地址（Base address）：`+0x1A04_0000`

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1A040000 | PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_SGMII_SBUS0_S_ASYNC_CTRL_0 | 32 | PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_SGMII_SBUS0_S_ASYNC 控制寄存器 0 |
| 1A040004 | PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_SGMII_SBUS1_S_ASYNC_CTRL_0 | 32 | PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_SGMII_SBUS1_S_ASYNC 控制寄存器 0 |
| 1A040008 | PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_USXGMII_SBUS0_S_ASYNC_CTRL_0 | 32 | PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_USXGMII_SBUS0_S_ASYNC 控制寄存器 0 |
| 1A04000C | PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_USXGMII_SBUS1_S_ASYNC_CTRL_0 | 32 | PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_USXGMII_SBUS1_S_ASYNC 控制寄存器 0 |
| 1A040010 | PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_ETH2P5G_S_ASYNC_CTRL_0 | 32 | PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_ETH2P5G_S_ASYNC 控制寄存器 0 |
| 1A040014 | PERI_QAXI_AO_BUS_u_SI11_AXI2SBUS_added_CTRL_0 | 32 | PERI_QAXI_AO_BUS_u_SI11_AXI2SBUS_added 控制寄存器 0 |
| 1A040018 | PERI_QAXI_AO_BUS_u_SI11_CTRL_0 | 32 | PERI_QAXI_AO_BUS_u_SI11 控制寄存器 0 |
| 1A04001C | PERI_QAXI_AO_BUS_u_SI11_CTRL_1 | 32 | PERI_QAXI_AO_BUS_u_SI11 控制寄存器 1 |
| 1A040020 | PERI_QAXI_AO_BUS_u_SI11_CTRL_2 | 32 | PERI_QAXI_AO_BUS_u_SI11 控制寄存器 2 |
| 1A040024 | PERI_QAXI_AO_BUS_u_SI11_CTRL_3 | 32 | PERI_QAXI_AO_BUS_u_SI11 控制寄存器 3 |
| 1A040028 | PERI_QAXI_AO_BUS_u_SI11_CTRL_4 | 32 | PERI_QAXI_AO_BUS_u_SI11 控制寄存器 4 |
| 1A04002C | PERI_QAXI_AO_BUS_u_SI11_CTRL_5 | 32 | PERI_QAXI_AO_BUS_u_SI11 控制寄存器 5 |
| 1A040030 | PERI_QAXI_AO_BUS_u_SI13_CTRL_0 | 32 | PERI_QAXI_AO_BUS_u_SI13 控制寄存器 0 |
| 1A040034 | PERI_QAXI_AO_BUS_u_SI18_CTRL_0 | 32 | PERI_QAXI_AO_BUS_u_SI18 控制寄存器 0 |
| 1A040038 | PERI_QAXI_AO_BUS_u_SI18_CTRL_1 | 32 | PERI_QAXI_AO_BUS_u_SI18 控制寄存器 1 |
| 1A04003C | PERI_QAXI_AO_BUS_u_SI18_CTRL_2 | 32 | PERI_QAXI_AO_BUS_u_SI18 控制寄存器 2 |

> 提取说明：本页寄存器名称拆行严重（如 `PERI_QAXI_AO_BUS_u_lnk_P ERI_QAXI_AO_BUS_SI13_to_S GMII_SBUS0_S_ASYNC_CTRL_`），按语义拼合还原（以原 PDF 为准）。本页文本在 1A04003C 处换页，后续寄存器位于下一页。

---

【PDF 第 216 页】

**寄存器：`PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_SGMII_SBUS0_S_ASYNC_CTRL_0`**　地址：`1A040000`　功能：PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_SGMII_SBUS0_S_ASYNC 控制寄存器 0　复位值：`00000004`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 2 | PERI_QAXI_AO_BUS__u_lnk_PERI_QAXI_AO_BUS_SI13_to_SGMII_SBUS0_S_ASYNC__way_en | RW | 1 | （本页无描述文本；way 使能） |
| 1 | PERI_QAXI_AO_BUS__u_lnk_PERI_QAXI_AO_BUS_SI13_to_SGMII_SBUS0_S_ASYNC__early_en | RW | 0 | （本页无描述文本；提前（early）使能） |
| 0 | PERI_QAXI_AO_BUS__u_lnk_PERI_QAXI_AO_BUS_SI13_to_SGMII_SBUS0_S_ASYNC__ctrl_update | RO | 0 | （本页无描述文本；控制更新） |

---

【PDF 第 217 页】

**寄存器：`PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_SGMII_SBUS1_S_ASYNC_CTRL_0`**　地址：`1A040004`　功能：PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_SGMII_SBUS1_S_ASYNC 控制寄存器 0　复位值：`00000004`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 2 | PERI_QAXI_AO_BUS__u_lnk_PERI_QAXI_AO_BUS_SI13_to_SGMII_SBUS1_S_ASYNC__way_en | RW | 1 | （本页无描述文本；way 使能） |
| 1 | PERI_QAXI_AO_BUS__u_lnk_PERI_QAXI_AO_BUS_SI13_to_SGMII_SBUS1_S_ASYNC__early_en | RW | 0 | （本页无描述文本；提前（early）使能） |
| 0 | PERI_QAXI_AO_BUS__u_lnk_PERI_QAXI_AO_BUS_SI13_to_SGMII_SBUS1_S_ASYNC__ctrl_update | RO | 0 | （本页无描述文本；控制更新） |

---

【PDF 第 218 页】

**寄存器：`PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_USXGMII_SBUS0_S_ASYNC_CTRL_0`**　地址：`1A040008`　功能：PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_USXGMII_SBUS0_S_ASYNC 控制寄存器 0　复位值：`00000004`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 2 | PERI_QAXI_AO_BUS__u_lnk_PERI_QAXI_AO_BUS_SI13_to_USXGMII_SBUS0_S_ASYNC__way_en | RW | 1 | （本页无描述文本；way 使能） |
| 1 | PERI_QAXI_AO_BUS__u_lnk_PERI_QAXI_AO_BUS_SI13_to_USXGMII_SBUS0_S_ASYNC__early_en | RW | 0 | （本页无描述文本；提前（early）使能） |
| 0 | PERI_QAXI_AO_BUS__u_lnk_PERI_QAXI_AO_BUS_SI13_to_USXGMII_SBUS0_S_ASYNC__ctrl_update | RO | 0 | （本页无描述文本；控制更新） |

---

【PDF 第 219 页】

**寄存器：`PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_USXGMII_SBUS1_S_ASYNC_CTRL_0`**　地址：`1A04000C`　功能：PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_USXGMII_SBUS1_S_ASYNC 控制寄存器 0　复位值：`00000004`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 2 | PERI_QAXI_AO_BUS__u_lnk_PERI_QAXI_AO_BUS_SI13_to_USXGMII_SBUS1_S_ASYNC__way_en | RW | 1 | （本页无描述文本；way 使能） |
| 1 | PERI_QAXI_AO_BUS__u_lnk_PERI_QAXI_AO_BUS_SI13_to_USXGMII_SBUS1_S_ASYNC__early_en | RW | 0 | （本页无描述文本；提前（early）使能） |
| 0 | PERI_QAXI_AO_BUS__u_lnk_PERI_QAXI_AO_BUS_SI13_to_USXGMII_SBUS1_S_ASYNC__ctrl_update | RO | 0 | （本页无描述文本；控制更新） |

---

【PDF 第 220 页】

**寄存器：`PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_ETH2P5G_S_ASYNC_CTRL_0`**　地址：`1A040010`　功能：PERI_QAXI_AO_BUS_u_lnk_PERI_QAXI_AO_BUS_SI13_to_ETH2P5G_S_ASYNC 控制寄存器 0　复位值：`00000004`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 2 | PERI_QAXI_AO_BUS__u_lnk_PERI_QAXI_AO_BUS_SI13_to_ETH2P5G_S_ASYNC__way_en | RW | 1 | （本页无描述文本；way 使能） |
| 1 | PERI_QAXI_AO_BUS__u_lnk_PERI_QAXI_AO_BUS_SI13_to_ETH2P5G_S_ASYNC__early_en | RW | 0 | （本页无描述文本；提前（early）使能） |
| 0 | PERI_QAXI_AO_BUS__u_lnk_PERI_QAXI_AO_BUS_SI13_to_ETH2P5G_S_ASYNC__ctrl_update | RO | 0 | （本页无描述文本；控制更新） |

---

【PDF 第 221 页】

**寄存器：`PERI_QAXI_AO_BUS_u_SI11_AXI2SBUS_added_CTRL_0`**　地址：`1A040014`　功能：PERI_QAXI_AO_BUS_u_SI11_AXI2SBUS_added 控制寄存器 0　复位值：`00000004`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 2 | PERI_QAXI_AO_BUS__u_SI11_AXI2SBUS_added__enable_slv_err_resp | RW | 1 | （本页无描述文本；使能从错误响应） |
| 1:0 | PERI_QAXI_AO_BUS__u_SI11_AXI2SBUS_added__wfifo_threshold | RW | 0 | （本页无描述文本；写 FIFO 阈值） |

**寄存器：`PERI_QAXI_AO_BUS_u_SI11_CTRL_0`**　地址：`1A040018`　功能：PERI_QAXI_AO_BUS_u_SI11 控制寄存器 0　复位值：`00000001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | PERI_QAXI_AO_BUS__u_SI11__s2p_idle | RO | 1 | 空闲信号（与输入时钟域同步，Idle signal (Synchronous to Input Clock Domain)） |

---

【PDF 第 222 页】

**寄存器：`PERI_QAXI_AO_BUS_u_SI11_CTRL_1`**　地址：`1A04001C`　功能：PERI_QAXI_AO_BUS_u_SI11 控制寄存器 1　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | PERI_QAXI_AO_BUS__u_SI11__way_en_ready | RO | 1（全位） | （本页无描述文本；way 使能就绪） |

**寄存器：`PERI_QAXI_AO_BUS_u_SI11_CTRL_2`**　地址：`1A040020`　功能：PERI_QAXI_AO_BUS_u_SI11 控制寄存器 2　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | PERI_QAXI_AO_BUS__u_SI11__force_pready_high | RW | 0 | （本页无描述文本；强制 pready 为高） |

---

【PDF 第 223 页】

**寄存器：`PERI_QAXI_AO_BUS_u_SI11_CTRL_3`**　地址：`1A040024`　功能：PERI_QAXI_AO_BUS_u_SI11 控制寄存器 3　复位值：`00000001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | PERI_QAXI_AO_BUS__u_SI11__ctrl_update_status | RO | 1 | （本页无描述文本；控制更新状态） |

**寄存器：`PERI_QAXI_AO_BUS_u_SI11_CTRL_4`**　地址：`1A040028`　功能：PERI_QAXI_AO_BUS_u_SI11 控制寄存器 4　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | PERI_QAXI_AO_BUS__u_SI11__way_en | RW | 1（全位） | （本页无描述文本；way 使能） |

---

【PDF 第 224 页】

**寄存器：`PERI_QAXI_AO_BUS_u_SI11_CTRL_5`**　地址：`1A04002C`　功能：PERI_QAXI_AO_BUS_u_SI11 控制寄存器 5　复位值：`00000002`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_QAXI_AO_BUS__u_SI11__enable_slv_err_resp | RW | 1 | （本页无描述文本；使能从错误响应） |
| 0 | PERI_QAXI_AO_BUS__u_SI11__ctrl_bypass | RW | 0 | （本页无描述文本；控制旁路） |

---

【PDF 第 225 页】

**寄存器：`PERI_QAXI_AO_BUS_u_SI13_CTRL_0`**　地址：`1A040030`　功能：PERI_QAXI_AO_BUS_u_SI13 控制寄存器 0　复位值：`00000004`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 2 | PERI_QAXI_AO_BUS__u_SI13__enable_slv_err_resp | RW | 1 | （本页无描述文本；使能从错误响应） |
| 1:0 | PERI_QAXI_AO_BUS__u_SI13__wfifo_threshold | RW | 0 | （本页无描述文本；写 FIFO 阈值） |

---

【PDF 第 226 页】

**寄存器：`PERI_QAXI_AO_BUS_u_SI18_CTRL_0`**　地址：`1A040034`　功能：PERI_QAXI_AO_BUS_u_SI18 控制寄存器 0　复位值：`001FFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 20 | PERI_QAXI_AO_BUS__u_SI18__ctrl_update_status | RO | 1 | （本页无描述文本；控制更新状态） |
| 19:1 | PERI_QAXI_AO_BUS__u_SI18__way_en_ready | RO | 1（全位） | （本页无描述文本；way 使能就绪） |
| 0 | PERI_QAXI_AO_BUS__u_SI18__s2p_idle | RO | 1 | 空闲信号（与输入时钟域同步，Idle signal (Synchronous to Input Clock Domain)） |

---

【PDF 第 227 页】

**寄存器：`PERI_QAXI_AO_BUS_u_SI18_CTRL_1`**　地址：`1A040038`　功能：PERI_QAXI_AO_BUS_u_SI18 控制寄存器 1　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 18:0 | PERI_QAXI_AO_BUS__u_SI18__force_pready_high | RW | 0 | （本页无描述文本；强制 pready 为高） |

**寄存器：`PERI_QAXI_AO_BUS_u_SI18_CTRL_2`**　地址：`1A04003C`　功能：PERI_QAXI_AO_BUS_u_SI18 控制寄存器 2　复位值：`0017FFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 20 | PERI_QAXI_AO_BUS__u_SI18__enable_slv_err_resp | RW | 1 | （本页无描述文本；使能从错误响应） |
| 19 | PERI_QAXI_AO_BUS__u_SI18__ctrl_bypass | RW | 0 | （本页无描述文本；控制旁路） |
| 18:0 | PERI_QAXI_AO_BUS__u_SI18__way_en | RW | 1（全位） | （本页无描述文本；way 使能） |

---

【PDF 第 228 页】

模块名（Module name）：`bcrm_PERI_AO2_wrapper_u_bcrm_PERI_AO2_bcrm`　基地址（Base address）：`+0x1A05_0000`

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1A050000 | PERI_QAXI_AO_BUS_SUB2_u_lnk_PERI_QAXI_AO_BUS_SUB2_SI18B_to_DEBUG_CTRL_FMEM_AO_APB_S_ASYNC_CTRL_0 | 32 | PERI_QAXI_AO_BUS_SUB2_u_lnk_PERI_QAXI_AO_BUS_SUB2_SI18B_to_DEBUG_CTRL_FMEM_AO_APB_S_ASYNC 控制寄存器 0 |
| 1A050004 | PERI_QAXI_AO_BUS_SUB2_u_lnk_PERI_QAXI_AO_BUS_SUB2_SI18B_to_DEVICE_APC_FMEM_AO_APB_S_ASYNC_CTRL_0 | 32 | PERI_QAXI_AO_BUS_SUB2_u_lnk_PERI_QAXI_AO_BUS_SUB2_SI18B_to_DEVICE_APC_FMEM_AO_APB_S_ASYNC 控制寄存器 0 |
| 1A050008 | PERI_QAXI_AO_BUS_SUB2_u_SI18B_CTRL_0 | 32 | PERI_QAXI_AO_BUS_SUB2_u_SI18B 控制寄存器 0 |

> 说明：本页为列表页（模块仅 3 个寄存器），下一页起为寄存器详细定义。

---

【PDF 第 229 页】

**寄存器：`PERI_QAXI_AO_BUS_SUB2_u_lnk_PERI_QAXI_AO_BUS_SUB2_SI18B_to_DEBUG_CTRL_FMEM_AO_APB_S_ASYNC_CTRL_0`**　地址：`1A050000`　功能：PERI_QAXI_AO_BUS_SUB2_u_lnk_PERI_QAXI_AO_BUS_SUB2_SI18B_to_DEBUG_CTRL_FMEM_AO_APB_S_ASYNC 控制寄存器 0　复位值：`00000003`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_QAXI_AO_BUS_SUB2__u_lnk_PERI_QAXI_AO_BUS_SUB2_SI18B_to_DEBUG_CTRL_FMEM_AO_APB_S_ASYNC__rx_clock_cg_en | RW | 1 | （本页无描述文本；接收时钟门控使能） |
| 0 | PERI_QAXI_AO_BUS_SUB2__u_lnk_PERI_QAXI_AO_BUS_SUB2_SI18B_to_DEBUG_CTRL_FMEM_AO_APB_S_ASYNC__error_flag_en | RW | 1 | 使能错误标志（Enables error flag）。控制超时计数器（Controls time-out counter） |

---

【PDF 第 230 页】

**寄存器：`PERI_QAXI_AO_BUS_SUB2_u_lnk_PERI_QAXI_AO_BUS_SUB2_SI18B_to_DEVICE_APC_FMEM_AO_APB_S_ASYNC_CTRL_0`**　地址：`1A050004`　功能：PERI_QAXI_AO_BUS_SUB2_u_lnk_PERI_QAXI_AO_BUS_SUB2_SI18B_to_DEVICE_APC_FMEM_AO_APB_S_ASYNC 控制寄存器 0　复位值：`00000003`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_QAXI_AO_BUS_SUB2__u_lnk_PERI_QAXI_AO_BUS_SUB2_SI18B_to_DEVICE_APC_FMEM_AO_APB_S_ASYNC__rx_clock_cg_en | RW | 1 | （本页无描述文本；接收时钟门控使能） |
| 0 | PERI_QAXI_AO_BUS_SUB2__u_lnk_PERI_QAXI_AO_BUS_SUB2_SI18B_to_DEVICE_APC_FMEM_AO_APB_S_ASYNC__error_flag_en | RW | 1 | 使能错误标志（Enables error flag）。控制超时计数器（Controls time-out counter） |

---

【PDF 第 231 页】

**寄存器：`PERI_QAXI_AO_BUS_SUB2_u_SI18B_CTRL_0`**　地址：`1A050008`　功能：PERI_QAXI_AO_BUS_SUB2_u_SI18B 控制寄存器 0　复位值：`017F00FF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 24 | PERI_QAXI_AO_BUS_SUB2__u_SI18B__enable_slv_err_resp | RW | 1 | （本页无描述文本；使能从错误响应） |
| 23 | PERI_QAXI_AO_BUS_SUB2__u_SI18B__ctrl_bypass | RW | 0 | （本页无描述文本；控制旁路） |
| 22:16 | PERI_QAXI_AO_BUS_SUB2__u_SI18B__way_en | RW | 1（全位） | （本页无描述文本；way 使能） |
| 15 | PERI_QAXI_AO_BUS_SUB2__u_SI18B__ctrl_update_status | RO | 0 | （本页无描述文本；控制更新状态） |
| 14:8 | PERI_QAXI_AO_BUS_SUB2__u_SI18B__force_pready_high | RW | 0 | （本页无描述文本；强制 pready 为高） |
| 7:1 | PERI_QAXI_AO_BUS_SUB2__u_SI18B__way_en_ready | RO | 1（全位） | （本页无描述文本；way 使能就绪） |
| 0 | PERI_QAXI_AO_BUS_SUB2__u_SI18B__s2p_idle | RO | 1 | 空闲信号（与输入时钟域同步，Idle signal (Synchronous to Input Clock Domain)） |

---

【PDF 第 232 页】

模块名（Module name）：`bcrm_PERI_PAR_AO_wrapper_u_bcrm_PERI_PAR_AO_bcrm`　基地址（Base address）：`+0x1A06_0000`

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1A060000 | PERI_PAR_QAXI_AO_BUS_u_SI18C_CTRL_0 | 32 | PERI_PAR_QAXI_AO_BUS_u_SI18C 控制寄存器 0 |

> 说明：本页为列表页（模块仅 1 个寄存器），下一页起为寄存器详细定义。

---

【PDF 第 233 页】

**寄存器：`PERI_PAR_QAXI_AO_BUS_u_SI18C_CTRL_0`**　地址：`1A060000`　功能：PERI_PAR_QAXI_AO_BUS_u_SI18C 控制寄存器 0　复位值：`000017F8`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 12 | PERI_PAR_QAXI_AO_BUS__u_SI18C__enable_slv_err_resp | RW | 1 | （本页无描述文本；使能从错误响应） |
| 11 | PERI_PAR_QAXI_AO_BUS__u_SI18C__ctrl_bypass | RW | 0 | （本页无描述文本；控制旁路） |
| 10 | PERI_PAR_QAXI_AO_BUS__u_SI18C__ctrl_update_status | RO | 1 | （本页无描述文本；控制更新状态） |
| 9:7 | PERI_PAR_QAXI_AO_BUS__u_SI18C__way_en | RW | 1（全位） | （本页无描述文本；way 使能） |
| 6:4 | PERI_PAR_QAXI_AO_BUS__u_SI18C__way_en_ready | RO | 1（全位） | （本页无描述文本；way 使能就绪） |
| 3 | PERI_PAR_QAXI_AO_BUS__u_SI18C__s2p_idle | RO | 1 | 空闲信号（与输入时钟域同步，Idle signal (Synchronous to Input Clock Domain)） |
| 2:0 | PERI_PAR_QAXI_AO_BUS__u_SI18C__force_pready_high | RW | 0 | （本页无描述文本；强制 pready 为高） |

---

【PDF 第 234 页】

模块名（Module name）：`bcrm_PERI_PAR_PDN_wrapper_u_bcrm_PERI_PAR_PDN_bcrm`　基地址（Base address）：`+0x1A07_0000`

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1A070000 | PERI_PAR_QAXI_BUS_u_lnk_PERI_PAR_QAXI_BUS_SI22_to_MSDC0_S_S2F_CTRL_0 | 32 | PERI_PAR_QAXI_BUS_u_lnk_PERI_PAR_QAXI_BUS_SI22_to_MSDC0_S_S2F 控制寄存器 0 |
| 1A070004 | PERI_PAR_QAXI_BUS_u_lnk_PERI_PAR_QAXI_BUS_SI15_to_AUXADC_APB_S_ASYNC_CTRL_0 | 32 | PERI_PAR_QAXI_BUS_u_lnk_PERI_PAR_QAXI_BUS_SI15_to_AUXADC_APB_S_ASYNC 控制寄存器 0 |
| 1A070008 | PERI_PAR_QAXI_BUS_u_SI22_CTRL_0 | 32 | PERI_PAR_QAXI_BUS_u_SI22 控制寄存器 0 |
| 1A07000C | PERI_PAR_QAXI_BUS_u_SI15_CTRL_0 | 32 | PERI_PAR_QAXI_BUS_u_SI15 控制寄存器 0 |
| 1A070010 | PERI_PAR_QAXI_BUS_u_SI15_CTRL_1 | 32 | PERI_PAR_QAXI_BUS_u_SI15 控制寄存器 1 |
| 1A070014 | PERI_PAR_QAXI_BUS_u_SI15_CTRL_2 | 32 | PERI_PAR_QAXI_BUS_u_SI15 控制寄存器 2 |
| 1A070018 | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL45_DCM_PROT_ups_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL45_DCM_PROT_ups 控制寄存器 0 |
| 1A07001C | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL45_DCM_PROT_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL45_DCM_PROT 控制寄存器 0 |
| 1A070020 | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL46_DCM_PROT_ups_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL46_DCM_PROT_ups 控制寄存器 0 |
| 1A070024 | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL46_DCM_PROT_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL46_DCM_PROT 控制寄存器 0 |
| 1A070028 | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL47_DCM_PROT_ups_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL47_DCM_PROT_ups 控制寄存器 0 |
| 1A07002C | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL47_DCM_PROT_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL47_DCM_PROT 控制寄存器 0 |
| 1A070030 | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL48_DCM_PROT_ups_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL48_DCM_PROT_ups 控制寄存器 0 |
| 1A070034 | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL48_DCM_PROT_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL48_DCM_PROT 控制寄存器 0 |
| 1A070038 | PERI_PAR_FAXI_BUS_u_lnk_EMI_L2C_M_to_PERI_PAR_FAXI_BUS_MI14_ASYNC_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_EMI_L2C_M_to_PERI_PAR_FAXI_BUS_MI14_ASYNC 控制寄存器 0 |
| 1A07003C | PERI_PAR_FAXI_BUS_u_lnk_SPI0_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_SPI0_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE 控制寄存器 0 |

> 提取说明：本页寄存器名称拆行严重，按语义拼合还原（以原 PDF 为准）。本页文本在 1A07003C 处换页，后续寄存器位于下一页。

---

【PDF 第 235 页】

模块名（Module name）：`bcrm_PERI_PAR_PDN_wrapper_u_bcrm_PERI_PAR_PDN_bcrm`（寄存器列表继续）

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1A070040 | PERI_PAR_FAXI_BUS_u_lnk_SPI1_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_SPI1_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE 控制寄存器 0 |
| 1A070044 | PERI_PAR_FAXI_BUS_u_lnk_SPI2_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_SPI2_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE 控制寄存器 0 |
| 1A070048 | PERI_PAR_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_DCM_PROT_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_DCM_PROT 控制寄存器 0 |
| 1A07004C | PERI_PAR_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_AHB_S2AXI_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_AHB_S2AXI 控制寄存器 0 |
| 1A070050 | PERI_PAR_FAXI_BUS_u_lnk_NFI_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_NFI_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE 控制寄存器 0 |
| 1A070054 | PERI_PAR_FAXI_BUS_u_lnk_THERM_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_lnk_THERM_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE 控制寄存器 0 |
| 1A070058 | PERI_PAR_FAXI_BUS_u_MI14_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_MI14 控制寄存器 0 |
| 1A07005C | PERI_PAR_FAXI_BUS_u_SL20_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_SL20 控制寄存器 0 |
| 1A070060 | PERI_PAR_FAXI_BUS_u_SL45_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_SL45 控制寄存器 0 |
| 1A070064 | PERI_PAR_FAXI_BUS_u_SL46_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_SL46 控制寄存器 0 |
| 1A070068 | PERI_PAR_FAXI_BUS_u_SL47_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_SL47 控制寄存器 0 |
| 1A07006C | PERI_PAR_FAXI_BUS_u_SL48_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_SL48 控制寄存器 0 |
| 1A070070 | PERI_PAR_FAXI_BUS_u_MISI4A_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_MISI4A 控制寄存器 0 |
| 1A070074 | PERI_PAR_FAXI_BUS_u_ASL40_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_ASL40 控制寄存器 0 |
| 1A070078 | PERI_PAR_FAXI_BUS_u_MISI7B_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_MISI7B 控制寄存器 0 |
| 1A07007C | PERI_PAR_FAXI_BUS_u_MISI5A_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_MISI5A 控制寄存器 0 |
| 1A070080 | PERI_PAR_FAXI_BUS_u_ASL41_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_ASL41 控制寄存器 0 |
| 1A070084 | PERI_PAR_FAXI_BUS_u_MISI6A_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_MISI6A 控制寄存器 0 |
| 1A070088 | PERI_PAR_FAXI_BUS_u_ASL42_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_ASL42 控制寄存器 0 |
| 1A07008C | PERI_PAR_FAXI_BUS_u_MISI7A_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_MISI7A 控制寄存器 0 |
| 1A070090 | PERI_PAR_FAXI_BUS_u_ASL43_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_ASL43 控制寄存器 0 |

> 说明：本页文本在 1A070090 处换页，后续寄存器位于下一页。

---

【PDF 第 236 页】

模块名（Module name）：`bcrm_PERI_PAR_PDN_wrapper_u_bcrm_PERI_PAR_PDN_bcrm`（寄存器列表继续）

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1A070094 | PERI_PAR_FAXI_BUS_u_MI11_CTRL_0 | 32 | PERI_PAR_FAXI_BUS_u_MI11 控制寄存器 0 |
| 1A070098 | PERI_PAR_FAXI_BUS_u_MI11_CTRL_1 | 32 | PERI_PAR_FAXI_BUS_u_MI11 控制寄存器 1 |

> 说明：本页为列表页末尾，模块寄存器列表结束，下一页起为寄存器详细定义。

---

【PDF 第 237 页】

**寄存器：`PERI_PAR_QAXI_BUS_u_lnk_PERI_PAR_QAXI_BUS_SI22_to_MSDC0_S_S2F_CTRL_0`**　地址：`1A070000`　功能：PERI_PAR_QAXI_BUS_u_lnk_PERI_PAR_QAXI_BUS_SI22_to_MSDC0_S_S2F 控制寄存器 0　复位值：`00000020`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 5 | PERI_PAR_QAXI_BUS__u_lnk_PERI_PAR_QAXI_BUS_SI22_to_MSDC0_S_S2F__err_flag_en | RW | 1 | （本页无描述文本；错误标志使能） |
| 4:3 | PERI_PAR_QAXI_BUS__u_lnk_PERI_PAR_QAXI_BUS_SI22_to_MSDC0_S_S2F__ahb_flush_thre | RW | 0 | （本页无描述文本；AHB 冲刷阈值） |
| 2:1 | PERI_PAR_QAXI_BUS__u_lnk_PERI_PAR_QAXI_BUS_SI22_to_MSDC0_S_S2F__RG_FIFO_THRE | RW | 0 | （本页无描述文本；寄存器 FIFO 阈值） |
| 0 | PERI_PAR_QAXI_BUS__u_lnk_PERI_PAR_QAXI_BUS_SI22_to_MSDC0_S_S2F__postwrite_dis | RW | 0 | （本页无描述文本；禁止后写（post-write）） |

---

【PDF 第 238 页】

**寄存器：`PERI_PAR_QAXI_BUS_u_lnk_PERI_PAR_QAXI_BUS_SI15_to_AUXADC_APB_S_ASYNC_CTRL_0`**　地址：`1A070004`　功能：PERI_PAR_QAXI_BUS_u_lnk_PERI_PAR_QAXI_BUS_SI15_to_AUXADC_APB_S_ASYNC 控制寄存器 0　复位值：`00000003`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_PAR_QAXI_BUS__u_lnk_PERI_PAR_QAXI_BUS_SI15_to_AUXADC_APB_S_ASYNC__rx_clock_cg_en | RW | 1 | （本页无描述文本；接收时钟门控使能） |
| 0 | PERI_PAR_QAXI_BUS__u_lnk_PERI_PAR_QAXI_BUS_SI15_to_AUXADC_APB_S_ASYNC__error_flag_en | RW | 1 | 使能错误标志（Enables error flag）。控制超时计数器（Controls time-out counter） |

---

【PDF 第 239 页】

**寄存器：`PERI_PAR_QAXI_BUS_u_SI22_CTRL_0`**　地址：`1A070008`　功能：PERI_PAR_QAXI_BUS_u_SI22 控制寄存器 0　复位值：`0000007F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 6 | PERI_PAR_QAXI_BUS__u_SI22__error_flag_en | RW | 1 | （本页无描述文本；错误标志使能） |
| 5:1 | PERI_PAR_QAXI_BUS__u_SI22__reg_slave_way_en | RW | 1（全位） | （本页无描述文本；寄存器从 way 使能） |
| 0 | PERI_PAR_QAXI_BUS__u_SI22__ctrl_update_status | RO | 1 | （本页无描述文本；控制更新状态） |

---

【PDF 第 240 页】

**寄存器：`PERI_PAR_QAXI_BUS_u_SI15_CTRL_0`**　地址：`1A07000C`　功能：PERI_PAR_QAXI_BUS_u_SI15 控制寄存器 0　复位值：`0007FFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 18:1 | PERI_PAR_QAXI_BUS__u_SI15__way_en_ready | RO | 1（全位） | （本页无描述文本；way 使能就绪） |
| 0 | PERI_PAR_QAXI_BUS__u_SI15__s2p_idle | RO | 1 | 空闲信号（与输入时钟域同步，Idle signal (Synchronous to Input Clock Domain)） |

---

【PDF 第 241 页】

**寄存器：`PERI_PAR_QAXI_BUS_u_SI15_CTRL_1`**　地址：`1A070010`　功能：PERI_PAR_QAXI_BUS_u_SI15 控制寄存器 1　复位值：`00040000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 18 | PERI_PAR_QAXI_BUS__u_SI15__ctrl_update_status | RO | 1 | （本页无描述文本；控制更新状态） |
| 17:0 | PERI_PAR_QAXI_BUS__u_SI15__force_pready_high | RW | 0 | （本页无描述文本；强制 pready 为高） |

---

【PDF 第 242 页】

**寄存器：`PERI_PAR_QAXI_BUS_u_SI15_CTRL_2`**　地址：`1A070014`　功能：PERI_PAR_QAXI_BUS_u_SI15 控制寄存器 2　复位值：`000BFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 19 | PERI_PAR_QAXI_BUS__u_SI15__enable_slv_err_resp | RW | 1 | （本页无描述文本；使能从错误响应） |
| 18 | PERI_PAR_QAXI_BUS__u_SI15__ctrl_bypass | RW | 0 | （本页无描述文本；控制旁路） |
| 17:0 | PERI_PAR_QAXI_BUS__u_SI15__way_en | RW | 1（全位） | （本页无描述文本；way 使能） |

---

【PDF 第 243 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL45_DCM_PROT_ups_CTRL_0`**　地址：`1A070018`　功能：PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL45_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL45_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL45_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 244 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL45_DCM_PROT_CTRL_0`**　地址：`1A07001C`　功能：PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL45_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL45_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL45_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 245 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL46_DCM_PROT_ups_CTRL_0`**　地址：`1A070020`　功能：PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL46_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL46_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL46_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 246 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL46_DCM_PROT_CTRL_0`**　地址：`1A070024`　功能：PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL46_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL46_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL46_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 247 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL47_DCM_PROT_ups_CTRL_0`**　地址：`1A070028`　功能：PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL47_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL47_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL47_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 248 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL47_DCM_PROT_CTRL_0`**　地址：`1A07002C`　功能：PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL47_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL47_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL47_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 249 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL48_DCM_PROT_ups_CTRL_0`**　地址：`1A070030`　功能：PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL48_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL48_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL48_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 250 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL48_DCM_PROT_CTRL_0`**　地址：`1A070034`　功能：PERI_PAR_FAXI_BUS_u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL48_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL48_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | PERI_PAR_FAXI_BUS__u_lnk_INFRA_FAXI_BUS_MISI0C_to_PERI_PAR_FAXI_BUS_SL48_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 251 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_EMI_L2C_M_to_PERI_PAR_FAXI_BUS_MI14_ASYNC_CTRL_0`**　地址：`1A070038`　功能：PERI_PAR_FAXI_BUS_u_lnk_EMI_L2C_M_to_PERI_PAR_FAXI_BUS_MI14_ASYNC 控制寄存器 0　复位值：`000000FB`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 11:10 | PERI_PAR_FAXI_BUS__u_lnk_EMI_L2C_M_to_PERI_PAR_FAXI_BUS_MI14_ASYNC__mst_sync_sel | RW | 0 | （本页无描述文本；主同步选择） |
| 9:8 | PERI_PAR_FAXI_BUS__u_lnk_EMI_L2C_M_to_PERI_PAR_FAXI_BUS_MI14_ASYNC__slv_sync_sel | RW | 0 | （本页无描述文本；从同步选择） |
| 7:6 | PERI_PAR_FAXI_BUS__u_lnk_EMI_L2C_M_to_PERI_PAR_FAXI_BUS_MI14_ASYNC__in_arflush_thre | RW | 1 | （本页无描述文本；读冲刷阈值） |
| 5:4 | PERI_PAR_FAXI_BUS__u_lnk_EMI_L2C_M_to_PERI_PAR_FAXI_BUS_MI14_ASYNC__in_awflush_thre | RW | 1 | （本页无描述文本；写冲刷阈值） |
| 3 | PERI_PAR_FAXI_BUS__u_lnk_EMI_L2C_M_to_PERI_PAR_FAXI_BUS_MI14_ASYNC__sample_sel | RW | 1 | （本页无描述文本；采样选择） |
| 2 | PERI_PAR_FAXI_BUS__u_lnk_EMI_L2C_M_to_PERI_PAR_FAXI_BUS_MI14_ASYNC__sync_mode | RW | 0 | ASLICE 的同步模式切换（Sync mode switch for ASLICE） |
| 1 | PERI_PAR_FAXI_BUS__u_lnk_EMI_L2C_M_to_PERI_PAR_FAXI_BUS_MI14_ASYNC__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |
| 0 | PERI_PAR_FAXI_BUS__u_lnk_EMI_L2C_M_to_PERI_PAR_FAXI_BUS_MI14_ASYNC__axi_idle_out_reg | RO | 1 | （本页无描述文本；AXI 空闲输出寄存器） |

---

【PDF 第 252 页】

（本页原 PDF 几乎为空白，仅有位描述表头，无任何位描述内容；为寄存器 1A070038 描述结束后的空白排版页。）

---

【PDF 第 253 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_SPI0_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE_CTRL_0`**　地址：`1A07003C`　功能：PERI_PAR_FAXI_BUS_u_lnk_SPI0_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 3:2 | PERI_PAR_FAXI_BUS__u_lnk_SPI0_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE__reg_flush | RW | 0 | 用于替换 SPI0_M 的 AHBM 冲刷（Flush）QoS |
| 1:0 | PERI_PAR_FAXI_BUS__u_lnk_SPI0_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE__reg_ultra | RW | 0 | 用于替换 SPI0_M 的 AHBM Ultra QoS |

---

【PDF 第 254 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_SPI1_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE_CTRL_0`**　地址：`1A070040`　功能：PERI_PAR_FAXI_BUS_u_lnk_SPI1_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 3:2 | PERI_PAR_FAXI_BUS__u_lnk_SPI1_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE__reg_flush | RW | 0 | 用于替换 SPI1_M 的 AHBM 冲刷（Flush）QoS |
| 1:0 | PERI_PAR_FAXI_BUS__u_lnk_SPI1_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE__reg_ultra | RW | 0 | 用于替换 SPI1_M 的 AHBM Ultra QoS |

---

【PDF 第 255 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_SPI2_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE_CTRL_0`**　地址：`1A070044`　功能：PERI_PAR_FAXI_BUS_u_lnk_SPI2_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 3:2 | PERI_PAR_FAXI_BUS__u_lnk_SPI2_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE__reg_flush | RW | 0 | 用于替换 SPI2_M 的 AHBM 冲刷（Flush）QoS |
| 1:0 | PERI_PAR_FAXI_BUS__u_lnk_SPI2_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE__reg_ultra | RW | 0 | 用于替换 SPI2_M 的 AHBM Ultra QoS |

---

【PDF 第 256 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_DCM_PROT_CTRL_0`**　地址：`1A070048`　功能：PERI_PAR_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_DCM_PROT 控制寄存器 0　复位值：`00000001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 2 | PERI_PAR_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_DCM_PROT__rg_monitor_mode | RW | 0 | （本页无描述文本；监视器模式） |
| 1 | PERI_PAR_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_DCM_PROT__rg_cmd_cnt_clr | RW | 0 | （本页无描述文本；命令计数器清零） |
| 0 | PERI_PAR_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_DCM_PROT__error_flag_en | RW | 1 | （本页无描述文本；错误标志使能） |

---

【PDF 第 257 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_AHB_S2AXI_CTRL_0`**　地址：`1A07004C`　功能：PERI_PAR_FAXI_BUS_u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_AHB_S2AXI 控制寄存器 0　复位值：`000000F8`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 9:8 | PERI_PAR_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_AHB_S2AXI__hflush_thres | RW | 0 | （本页无描述文本；HFLUSH 阈值） |
| 7 | PERI_PAR_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_AHB_S2AXI__hsecur_en | RW | 1 | OPT（原文描述仅为 "OPT"，原样保留） |
| 6 | PERI_PAR_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_AHB_S2AXI__hbstrb_en | RW | 1 | （本页无描述文本；HBSTRB 使能） |
| 5 | PERI_PAR_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_AHB_S2AXI__buffer_en | RW | 1 | （本页无描述文本；缓冲使能） |
| 4 | PERI_PAR_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_AHB_S2AXI__merge_en | RW | 1 | （本页无描述文本；合并使能） |
| 3:1 | PERI_PAR_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_AHB_S2AXI__fifo_threshold | RW | 1 | （本页无描述文本；FIFO 阈值） |
| 0 | PERI_PAR_FAXI_BUS__u_lnk_PERI_PAR_FAXI_BUS_MI11_to_PERI_PAR_FAXI_BUS_MI14_AHB_S2AXI__read_ahead_bw | RW | 0 | （本页无描述文本；预读带宽） |

---

【PDF 第 258 页】

（本页上半部为 `1A07004C` 位描述结束后的空表头残留，无内容。）

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_NFI_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE_CTRL_0`**　地址：`1A070050`　功能：PERI_PAR_FAXI_BUS_u_lnk_NFI_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 3:2 | PERI_PAR_FAXI_BUS__u_lnk_NFI_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE__reg_flush | RW | 0 | 用于替换 NFI_M 的 AHBM 冲刷（Flush）QoS |
| 1:0 | PERI_PAR_FAXI_BUS__u_lnk_NFI_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE__reg_ultra | RW | 0 | 用于替换 NFI_M 的 AHBM Ultra QoS |

---

【PDF 第 259 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_lnk_THERM_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE_CTRL_0`**　地址：`1A070054`　功能：PERI_PAR_FAXI_BUS_u_lnk_THERM_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 3:2 | PERI_PAR_FAXI_BUS__u_lnk_THERM_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE__reg_flush | RW | 0 | 用于替换 THERM_M 的 AHBM 冲刷（Flush）QoS |
| 1:0 | PERI_PAR_FAXI_BUS__u_lnk_THERM_M_to_PERI_PAR_FAXI_BUS_MI11_AHB_M_QOS_REPLACE__reg_ultra | RW | 0 | 用于替换 THERM_M 的 AHBM Ultra QoS |

---

【PDF 第 260 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_MI14_CTRL_0`**　地址：`1A070058`　功能：PERI_PAR_FAXI_BUS_u_MI14 控制寄存器 0　复位值：`0000001C`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 5 | PERI_PAR_FAXI_BUS__u_MI14__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 4 | PERI_PAR_FAXI_BUS__u_MI14__PERI_PAR_FAXI_BUS_u_MI14_mi_outstanding_extend_en | RW | 1 | （本页无描述文本；未完成事务扩展使能） |
| 3 | PERI_PAR_FAXI_BUS__u_MI14__PERI_PAR_FAXI_BUS_u_MI14_mi_qos_on | RW | 1 | （本页无描述文本；QoS 开启） |
| 2 | PERI_PAR_FAXI_BUS__u_MI14__PERI_PAR_FAXI_BUS_u_MI14_mi_ctrl_updated | RO | 1 | PERI_PAR_FAXI_BUS_u_MI14_mi 主接口控制信号更新（updated）状态 |
| 1 | PERI_PAR_FAXI_BUS__u_MI14__PERI_PAR_FAXI_BUS_u_MI14_mi_r_busy | RO | 0 | PERI_PAR_FAXI_BUS_u_MI14_mi 主接口读忙（read busy） |
| 0 | PERI_PAR_FAXI_BUS__u_MI14__PERI_PAR_FAXI_BUS_u_MI14_mi_w_busy | RO | 0 | PERI_PAR_FAXI_BUS_u_MI14_mi 主接口写忙（write busy） |

---

【PDF 第 261 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_SL20_CTRL_0`**　地址：`1A07005C`　功能：PERI_PAR_FAXI_BUS_u_SL20 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | PERI_PAR_FAXI_BUS__u_SL20__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | PERI_PAR_FAXI_BUS__u_SL20__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | PERI_PAR_FAXI_BUS__u_SL20__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 262 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_SL45_CTRL_0`**　地址：`1A070060`　功能：PERI_PAR_FAXI_BUS_u_SL45 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | PERI_PAR_FAXI_BUS__u_SL45__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | PERI_PAR_FAXI_BUS__u_SL45__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | PERI_PAR_FAXI_BUS__u_SL45__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 263 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_SL46_CTRL_0`**　地址：`1A070064`　功能：PERI_PAR_FAXI_BUS_u_SL46 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | PERI_PAR_FAXI_BUS__u_SL46__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | PERI_PAR_FAXI_BUS__u_SL46__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | PERI_PAR_FAXI_BUS__u_SL46__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 264 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_SL47_CTRL_0`**　地址：`1A070068`　功能：PERI_PAR_FAXI_BUS_u_SL47 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | PERI_PAR_FAXI_BUS__u_SL47__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | PERI_PAR_FAXI_BUS__u_SL47__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | PERI_PAR_FAXI_BUS__u_SL47__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 265 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_SL48_CTRL_0`**　地址：`1A07006C`　功能：PERI_PAR_FAXI_BUS_u_SL48 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | PERI_PAR_FAXI_BUS__u_SL48__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | PERI_PAR_FAXI_BUS__u_SL48__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | PERI_PAR_FAXI_BUS__u_SL48__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 266 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_MISI4A_CTRL_0`**　地址：`1A070070`　功能：PERI_PAR_FAXI_BUS_u_MISI4A 控制寄存器 0　复位值：`0001E001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 19 | PERI_PAR_FAXI_BUS__u_MISI4A__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 18 | PERI_PAR_FAXI_BUS__u_MISI4A__PERI_PAR_FAXI_BUS_u_MISI4A_si_ctrl_bypass | RW | 0 | 更新 SI 设置时绕过空闲检查（Bypasses idle check when updating SI setting） |
| 17 | PERI_PAR_FAXI_BUS__u_MISI4A__PERI_PAR_FAXI_BUS_u_MISI4A_si_outstanding_disable | RW | 0 | si_cabgen 从接口未完成（outstanding）能力禁用控制 |
| 16:15 | PERI_PAR_FAXI_BUS__u_MISI4A__PERI_PAR_FAXI_BUS_u_MISI4A_si_way_interleave_en | RW | 1 | PERI_PAR_FAXI_BUS_u_MISI4A_si 从接口读仲裁器交织（interleaving）功能使能控制 |
| 14:13 | PERI_PAR_FAXI_BUS__u_MISI4A__PERI_PAR_FAXI_BUS_u_MISI4A_si_way_en | RW | 1 | 控制 PERI_PAR_FAXI_BUS_u_MISI4A_si 各 way 的地址解码输出路径使能 |
| 12 | PERI_PAR_FAXI_BUS__u_MISI4A__PERI_PAR_FAXI_BUS_u_MISI4A_si_dfslv_set_wirq | RO | 0 | PERI_PAR_FAXI_BUS_u_MISI4A_si 从接口默认从写 IRQ 状态 |

> 说明：本页文本在 `si_dfslv_set_wirq` 处换页，位 11:0 的描述位于下一页。复位值 `0001E001` 对应位 16:13、位 0 复位 1。

---

【PDF 第 267 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_MISI4A_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 11 | PERI_PAR_FAXI_BUS__u_MISI4A__PERI_PAR_FAXI_BUS_u_MISI4A_si_dfslv_set_rirq | RO | 0 | PERI_PAR_FAXI_BUS_u_MISI4A_si 从接口默认从读 IRQ 状态 |
| 10:8 | PERI_PAR_FAXI_BUS__u_MISI4A__PERI_PAR_FAXI_BUS_u_MISI4A_si_b_chnl_sel | RO | 0 | 从接口当前写响应通道 way 选择 |
| 7 | PERI_PAR_FAXI_BUS__u_MISI4A__PERI_PAR_FAXI_BUS_u_MISI4A_si_set_bid_miss | RO | 0 | 从接口写响应 ID 缺失（missed）状态 |
| 6:4 | PERI_PAR_FAXI_BUS__u_MISI4A__PERI_PAR_FAXI_BUS_u_MISI4A_si_r_chnl_sel | RO | 0 | 从接口当前读通道 way 选择 |
| 3 | PERI_PAR_FAXI_BUS__u_MISI4A__PERI_PAR_FAXI_BUS_u_MISI4A_si_set_rid_miss | RO | 0 | 从接口读 ID 缺失状态 |
| 2 | PERI_PAR_FAXI_BUS__u_MISI4A__PERI_PAR_FAXI_BUS_u_MISI4A_si_rd_ot_busy | RO | 0 | 从接口读通道未完成（Outstanding）忙（Busy） |
| 1 | PERI_PAR_FAXI_BUS__u_MISI4A__PERI_PAR_FAXI_BUS_u_MISI4A_si_wr_ot_busy | RO | 0 | 从接口写通道未完成忙 |
| 0 | PERI_PAR_FAXI_BUS__u_MISI4A__PERI_PAR_FAXI_BUS_u_MISI4A_si_ctrl_updated | RO | 1 | 从接口控制信号更新（updated）状态 |

---

【PDF 第 268 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_ASL40_CTRL_0`**　地址：`1A070074`　功能：PERI_PAR_FAXI_BUS_u_ASL40 控制寄存器 0　复位值：`000000FB`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 11:10 | PERI_PAR_FAXI_BUS__u_ASL40__mst_sync_sel | RW | 0 | （本页无描述文本；主同步选择） |
| 9:8 | PERI_PAR_FAXI_BUS__u_ASL40__slv_sync_sel | RW | 0 | （本页无描述文本；从同步选择） |
| 7:6 | PERI_PAR_FAXI_BUS__u_ASL40__in_arflush_thre | RW | 1 | （本页无描述文本；读冲刷阈值） |
| 5:4 | PERI_PAR_FAXI_BUS__u_ASL40__in_awflush_thre | RW | 1 | （本页无描述文本；写冲刷阈值） |
| 3 | PERI_PAR_FAXI_BUS__u_ASL40__sample_sel | RW | 1 | （本页无描述文本；采样选择） |
| 2 | PERI_PAR_FAXI_BUS__u_ASL40__sync_mode | RW | 0 | ASLICE 的同步模式切换（Sync mode switch for ASLICE） |
| 1 | PERI_PAR_FAXI_BUS__u_ASL40__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |
| 0 | PERI_PAR_FAXI_BUS__u_ASL40__axi_idle_out_reg | RO | 1 | （本页无描述文本；AXI 空闲输出寄存器） |

---

【PDF 第 269 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_MISI7B_CTRL_0`**　地址：`1A070078`　功能：PERI_PAR_FAXI_BUS_u_MISI7B 控制寄存器 0　复位值：`0000001C`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 5 | PERI_PAR_FAXI_BUS__u_MISI7B__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 4 | PERI_PAR_FAXI_BUS__u_MISI7B__PERI_PAR_FAXI_BUS_u_MISI7B_mi_outstanding_extend_en | RW | 1 | （本页无描述文本；未完成事务扩展使能） |
| 3 | PERI_PAR_FAXI_BUS__u_MISI7B__PERI_PAR_FAXI_BUS_u_MISI7B_mi_qos_on | RW | 1 | （本页无描述文本；QoS 开启） |
| 2 | PERI_PAR_FAXI_BUS__u_MISI7B__PERI_PAR_FAXI_BUS_u_MISI7B_mi_ctrl_updated | RO | 1 | PERI_PAR_FAXI_BUS_u_MISI7B_mi 主接口控制信号更新（updated）状态 |
| 1 | PERI_PAR_FAXI_BUS__u_MISI7B__PERI_PAR_FAXI_BUS_u_MISI7B_mi_r_busy | RO | 0 | PERI_PAR_FAXI_BUS_u_MISI7B_mi 主接口读忙（read busy） |
| 0 | PERI_PAR_FAXI_BUS__u_MISI7B__PERI_PAR_FAXI_BUS_u_MISI7B_mi_w_busy | RO | 0 | PERI_PAR_FAXI_BUS_u_MISI7B_mi 主接口写忙（write busy） |

---

【PDF 第 270 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_MISI5A_CTRL_0`**　地址：`1A07007C`　功能：PERI_PAR_FAXI_BUS_u_MISI5A 控制寄存器 0　复位值：`0001E001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 19 | PERI_PAR_FAXI_BUS__u_MISI5A__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 18 | PERI_PAR_FAXI_BUS__u_MISI5A__PERI_PAR_FAXI_BUS_u_MISI5A_si_ctrl_bypass | RW | 0 | 更新 SI 设置时绕过空闲检查（Bypasses idle check when updating SI setting） |
| 17 | PERI_PAR_FAXI_BUS__u_MISI5A__PERI_PAR_FAXI_BUS_u_MISI5A_si_outstanding_disable | RW | 0 | si_cabgen 从接口未完成（outstanding）能力禁用控制 |
| 16:15 | PERI_PAR_FAXI_BUS__u_MISI5A__PERI_PAR_FAXI_BUS_u_MISI5A_si_way_interleave_en | RW | 1 | PERI_PAR_FAXI_BUS_u_MISI5A_si 从接口读仲裁器交织（interleaving）功能使能控制 |
| 14:13 | PERI_PAR_FAXI_BUS__u_MISI5A__PERI_PAR_FAXI_BUS_u_MISI5A_si_way_en | RW | 1 | 控制 PERI_PAR_FAXI_BUS_u_MISI5A_si 各 way 的地址解码输出路径使能 |
| 12 | PERI_PAR_FAXI_BUS__u_MISI5A__PERI_PAR_FAXI_BUS_u_MISI5A_si_dfslv_set_wirq | RO | 0 | PERI_PAR_FAXI_BUS_u_MISI5A_si 从接口默认从写 IRQ 状态 |

> 说明：本页文本在 `si_dfslv_set_wirq` 处换页，位 11:0 的描述位于下一页（结构与 MISI4A 相同，下页按 MISI4A 模式对应）。复位值 `0001E001` 对应位 16:13、位 0 复位 1。

---

【PDF 第 271 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_MISI5A_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 11 | PERI_PAR_FAXI_BUS__u_MISI5A__PERI_PAR_FAXI_BUS_u_MISI5A_si_dfslv_set_rirq | RO | 0 | PERI_PAR_FAXI_BUS_u_MISI5A_si 从接口默认从读 IRQ 状态 |
| 10:8 | PERI_PAR_FAXI_BUS__u_MISI5A__PERI_PAR_FAXI_BUS_u_MISI5A_si_b_chnl_sel | RO | 0 | 从接口当前写响应通道 way 选择 |
| 7 | PERI_PAR_FAXI_BUS__u_MISI5A__PERI_PAR_FAXI_BUS_u_MISI5A_si_set_bid_miss | RO | 0 | 从接口写响应 ID 缺失（missed）状态 |
| 6:4 | PERI_PAR_FAXI_BUS__u_MISI5A__PERI_PAR_FAXI_BUS_u_MISI5A_si_r_chnl_sel | RO | 0 | 从接口当前读通道 way 选择 |
| 3 | PERI_PAR_FAXI_BUS__u_MISI5A__PERI_PAR_FAXI_BUS_u_MISI5A_si_set_rid_miss | RO | 0 | 从接口读 ID 缺失状态 |
| 2 | PERI_PAR_FAXI_BUS__u_MISI5A__PERI_PAR_FAXI_BUS_u_MISI5A_si_rd_ot_busy | RO | 0 | 从接口读通道未完成（Outstanding）忙（Busy） |
| 1 | PERI_PAR_FAXI_BUS__u_MISI5A__PERI_PAR_FAXI_BUS_u_MISI5A_si_wr_ot_busy | RO | 0 | 从接口写通道未完成忙 |
| 0 | PERI_PAR_FAXI_BUS__u_MISI5A__PERI_PAR_FAXI_BUS_u_MISI5A_si_ctrl_updated | RO | 1 | 从接口控制信号更新（updated）状态 |

---

【PDF 第 272 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_ASL41_CTRL_0`**　地址：`1A070080`　功能：PERI_PAR_FAXI_BUS_u_ASL41 控制寄存器 0　复位值：`000000FB`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 11:10 | PERI_PAR_FAXI_BUS__u_ASL41__mst_sync_sel | RW | 0 | （本页无描述文本；主同步选择） |
| 9:8 | PERI_PAR_FAXI_BUS__u_ASL41__slv_sync_sel | RW | 0 | （本页无描述文本；从同步选择） |
| 7:6 | PERI_PAR_FAXI_BUS__u_ASL41__in_arflush_thre | RW | 1 | （本页无描述文本；读冲刷阈值） |
| 5:4 | PERI_PAR_FAXI_BUS__u_ASL41__in_awflush_thre | RW | 1 | （本页无描述文本；写冲刷阈值） |
| 3 | PERI_PAR_FAXI_BUS__u_ASL41__sample_sel | RW | 1 | （本页无描述文本；采样选择） |
| 2 | PERI_PAR_FAXI_BUS__u_ASL41__sync_mode | RW | 0 | ASLICE 的同步模式切换（Sync mode switch for ASLICE） |
| 1 | PERI_PAR_FAXI_BUS__u_ASL41__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |
| 0 | PERI_PAR_FAXI_BUS__u_ASL41__axi_idle_out_reg | RO | 1 | （本页无描述文本；AXI 空闲输出寄存器） |

---

【PDF 第 273 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_MISI6A_CTRL_0`**　地址：`1A070084`　功能：PERI_PAR_FAXI_BUS_u_MISI6A 控制寄存器 0　复位值：`0001E001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 19 | PERI_PAR_FAXI_BUS__u_MISI6A__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 18 | PERI_PAR_FAXI_BUS__u_MISI6A__PERI_PAR_FAXI_BUS_u_MISI6A_si_ctrl_bypass | RW | 0 | 更新 SI 设置时绕过空闲检查（Bypasses idle check when updating SI setting） |
| 17 | PERI_PAR_FAXI_BUS__u_MISI6A__PERI_PAR_FAXI_BUS_u_MISI6A_si_outstanding_disable | RW | 0 | si_cabgen 从接口未完成（outstanding）能力禁用控制 |
| 16:15 | PERI_PAR_FAXI_BUS__u_MISI6A__PERI_PAR_FAXI_BUS_u_MISI6A_si_way_interleave_en | RW | 1 | PERI_PAR_FAXI_BUS_u_MISI6A_si 从接口读仲裁器交织（interleaving）功能使能控制 |
| 14:13 | PERI_PAR_FAXI_BUS__u_MISI6A__PERI_PAR_FAXI_BUS_u_MISI6A_si_way_en | RW | 1 | 控制 PERI_PAR_FAXI_BUS_u_MISI6A_si 各 way 的地址解码输出路径使能 |
| 12 | PERI_PAR_FAXI_BUS__u_MISI6A__PERI_PAR_FAXI_BUS_u_MISI6A_si_dfslv_set_wirq | RO | 0 | PERI_PAR_FAXI_BUS_u_MISI6A_si 从接口默认从写 IRQ 状态 |

> 说明：本页文本在 `si_dfslv_set_wirq` 处换页，位 11:0 的描述位于下一页（结构与 MISI4A 相同）。

---

【PDF 第 274 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_MISI6A_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 11 | PERI_PAR_FAXI_BUS__u_MISI6A__PERI_PAR_FAXI_BUS_u_MISI6A_si_dfslv_set_rirq | RO | 0 | PERI_PAR_FAXI_BUS_u_MISI6A_si 从接口默认从读 IRQ 状态 |
| 10:8 | PERI_PAR_FAXI_BUS__u_MISI6A__PERI_PAR_FAXI_BUS_u_MISI6A_si_b_chnl_sel | RO | 0 | 从接口当前写响应通道 way 选择 |
| 7 | PERI_PAR_FAXI_BUS__u_MISI6A__PERI_PAR_FAXI_BUS_u_MISI6A_si_set_bid_miss | RO | 0 | 从接口写响应 ID 缺失（missed）状态 |
| 6:4 | PERI_PAR_FAXI_BUS__u_MISI6A__PERI_PAR_FAXI_BUS_u_MISI6A_si_r_chnl_sel | RO | 0 | 从接口当前读通道 way 选择 |
| 3 | PERI_PAR_FAXI_BUS__u_MISI6A__PERI_PAR_FAXI_BUS_u_MISI6A_si_set_rid_miss | RO | 0 | 从接口读 ID 缺失状态 |
| 2 | PERI_PAR_FAXI_BUS__u_MISI6A__PERI_PAR_FAXI_BUS_u_MISI6A_si_rd_ot_busy | RO | 0 | 从接口读通道未完成（Outstanding）忙（Busy） |
| 1 | PERI_PAR_FAXI_BUS__u_MISI6A__PERI_PAR_FAXI_BUS_u_MISI6A_si_wr_ot_busy | RO | 0 | 从接口写通道未完成忙 |
| 0 | PERI_PAR_FAXI_BUS__u_MISI6A__PERI_PAR_FAXI_BUS_u_MISI6A_si_ctrl_updated | RO | 1 | 从接口控制信号更新（updated）状态 |

---

【PDF 第 275 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_ASL42_CTRL_0`**　地址：`1A070088`　功能：PERI_PAR_FAXI_BUS_u_ASL42 控制寄存器 0　复位值：`000000FB`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 11:10 | PERI_PAR_FAXI_BUS__u_ASL42__mst_sync_sel | RW | 0 | （本页无描述文本；主同步选择） |
| 9:8 | PERI_PAR_FAXI_BUS__u_ASL42__slv_sync_sel | RW | 0 | （本页无描述文本；从同步选择） |
| 7:6 | PERI_PAR_FAXI_BUS__u_ASL42__in_arflush_thre | RW | 1 | （本页无描述文本；读冲刷阈值） |
| 5:4 | PERI_PAR_FAXI_BUS__u_ASL42__in_awflush_thre | RW | 1 | （本页无描述文本；写冲刷阈值） |
| 3 | PERI_PAR_FAXI_BUS__u_ASL42__sample_sel | RW | 1 | （本页无描述文本；采样选择） |
| 2 | PERI_PAR_FAXI_BUS__u_ASL42__sync_mode | RW | 0 | ASLICE 的同步模式切换（Sync mode switch for ASLICE） |
| 1 | PERI_PAR_FAXI_BUS__u_ASL42__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |
| 0 | PERI_PAR_FAXI_BUS__u_ASL42__axi_idle_out_reg | RO | 1 | （本页无描述文本；AXI 空闲输出寄存器） |

---

【PDF 第 276 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_MISI7A_CTRL_0`**　地址：`1A07008C`　功能：PERI_PAR_FAXI_BUS_u_MISI7A 控制寄存器 0　复位值：`0001E001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 19 | PERI_PAR_FAXI_BUS__u_MISI7A__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 18 | PERI_PAR_FAXI_BUS__u_MISI7A__PERI_PAR_FAXI_BUS_u_MISI7A_si_ctrl_bypass | RW | 0 | 更新 SI 设置时绕过空闲检查（Bypasses idle check when updating SI setting） |
| 17 | PERI_PAR_FAXI_BUS__u_MISI7A__PERI_PAR_FAXI_BUS_u_MISI7A_si_outstanding_disable | RW | 0 | si_cabgen 从接口未完成（outstanding）能力禁用控制 |
| 16:15 | PERI_PAR_FAXI_BUS__u_MISI7A__PERI_PAR_FAXI_BUS_u_MISI7A_si_way_interleave_en | RW | 1 | PERI_PAR_FAXI_BUS_u_MISI7A_si 从接口读仲裁器交织（interleaving）功能使能控制 |
| 14:13 | PERI_PAR_FAXI_BUS__u_MISI7A__PERI_PAR_FAXI_BUS_u_MISI7A_si_way_en | RW | 1 | 控制 PERI_PAR_FAXI_BUS_u_MISI7A_si 各 way 的地址解码输出路径使能 |
| 12 | PERI_PAR_FAXI_BUS__u_MISI7A__PERI_PAR_FAXI_BUS_u_MISI7A_si_dfslv_set_wirq | RO | 0 | PERI_PAR_FAXI_BUS_u_MISI7A_si 从接口默认从写 IRQ 状态 |

> 说明：本页文本在 `si_dfslv_set_wirq` 处换页，位 11:0 的描述位于下一页（结构与 MISI4A 相同）。

---

【PDF 第 277 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_MISI7A_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 11 | PERI_PAR_FAXI_BUS__u_MISI7A__PERI_PAR_FAXI_BUS_u_MISI7A_si_dfslv_set_rirq | RO | 0 | PERI_PAR_FAXI_BUS_u_MISI7A_si 从接口默认从读 IRQ 状态 |
| 10:8 | PERI_PAR_FAXI_BUS__u_MISI7A__PERI_PAR_FAXI_BUS_u_MISI7A_si_b_chnl_sel | RO | 0 | 从接口当前写响应通道 way 选择 |
| 7 | PERI_PAR_FAXI_BUS__u_MISI7A__PERI_PAR_FAXI_BUS_u_MISI7A_si_set_bid_miss | RO | 0 | 从接口写响应 ID 缺失（missed）状态 |
| 6:4 | PERI_PAR_FAXI_BUS__u_MISI7A__PERI_PAR_FAXI_BUS_u_MISI7A_si_r_chnl_sel | RO | 0 | 从接口当前读通道 way 选择 |
| 3 | PERI_PAR_FAXI_BUS__u_MISI7A__PERI_PAR_FAXI_BUS_u_MISI7A_si_set_rid_miss | RO | 0 | 从接口读 ID 缺失状态 |
| 2 | PERI_PAR_FAXI_BUS__u_MISI7A__PERI_PAR_FAXI_BUS_u_MISI7A_si_rd_ot_busy | RO | 0 | 从接口读通道未完成（Outstanding）忙（Busy） |
| 1 | PERI_PAR_FAXI_BUS__u_MISI7A__PERI_PAR_FAXI_BUS_u_MISI7A_si_wr_ot_busy | RO | 0 | 从接口写通道未完成忙 |
| 0 | PERI_PAR_FAXI_BUS__u_MISI7A__PERI_PAR_FAXI_BUS_u_MISI7A_si_ctrl_updated | RO | 1 | 从接口控制信号更新（updated）状态 |

---

【PDF 第 278 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_ASL43_CTRL_0`**　地址：`1A070090`　功能：PERI_PAR_FAXI_BUS_u_ASL43 控制寄存器 0　复位值：`000000FB`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 11:10 | PERI_PAR_FAXI_BUS__u_ASL43__mst_sync_sel | RW | 0 | （本页无描述文本；主同步选择） |
| 9:8 | PERI_PAR_FAXI_BUS__u_ASL43__slv_sync_sel | RW | 0 | （本页无描述文本；从同步选择） |
| 7:6 | PERI_PAR_FAXI_BUS__u_ASL43__in_arflush_thre | RW | 1 | （本页无描述文本；读冲刷阈值） |
| 5:4 | PERI_PAR_FAXI_BUS__u_ASL43__in_awflush_thre | RW | 1 | （本页无描述文本；写冲刷阈值） |
| 3 | PERI_PAR_FAXI_BUS__u_ASL43__sample_sel | RW | 1 | （本页无描述文本；采样选择） |
| 2 | PERI_PAR_FAXI_BUS__u_ASL43__sync_mode | RW | 0 | ASLICE 的同步模式切换（Sync mode switch for ASLICE） |
| 1 | PERI_PAR_FAXI_BUS__u_ASL43__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |
| 0 | PERI_PAR_FAXI_BUS__u_ASL43__axi_idle_out_reg | RO | 1 | （本页无描述文本；AXI 空闲输出寄存器） |

---

【PDF 第 279 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_MI11_CTRL_0`**　地址：`1A070094`　功能：PERI_PAR_FAXI_BUS_u_MI11 控制寄存器 0　复位值：`00007FC1`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:27 | PERI_PAR_FAXI_BUS__u_MI11__reg_prot_mode | RW | 0 | （本页无描述文本；保护模式） |
| 26:19 | PERI_PAR_FAXI_BUS__u_MI11__reg_mas_lim_gnt_cnt | RW | 0 | （本页无描述文本；主机限制授权计数值） |
| 18 | PERI_PAR_FAXI_BUS__u_MI11__reg_gntcnt_sel | RW | 0 | （本页无描述文本；授权计数选择） |
| 17:16 | PERI_PAR_FAXI_BUS__u_MI11__reg_filter_len_sel | RW | 0 | （本页无描述文本；过滤长度选择） |
| 15 | PERI_PAR_FAXI_BUS__u_MI11__reg_bw_lim_en | RW | 0 | （本页无描述文本；带宽限制使能） |
| 14 | PERI_PAR_FAXI_BUS__u_MI11__reg_slave_way_en | RW | 1 | （本页无描述文本；从 way 使能） |
| 13:9 | PERI_PAR_FAXI_BUS__u_MI11__reg_master_req_en | RW | 1（全位） | （本页无描述文本；主机请求使能） |
| 8 | PERI_PAR_FAXI_BUS__u_MI11__ahb_bus_layer_idle | RO | 1 | （本页无描述文本；AHB 总线层空闲） |
| 7:6 | PERI_PAR_FAXI_BUS__u_MI11__ctrl_update_status | RO | 1 | （本页无描述文本；控制更新状态） |
| 5:0 | PERI_PAR_FAXI_BUS__u_MI11__hmaster_s | RO | 1 | （本页无描述文本；HMASTER 信号；位 0 复位为 1） |

---

【PDF 第 280 页】

**寄存器：`PERI_PAR_FAXI_BUS_u_MI11_CTRL_1`**　地址：`1A070098`　功能：PERI_PAR_FAXI_BUS_u_MI11 控制寄存器 1　复位值：`00000002`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_PAR_FAXI_BUS__u_MI11__error_flag_en | RW | 1 | （本页无描述文本；错误标志使能） |
| 0 | PERI_PAR_FAXI_BUS__u_MI11__reg_qos_en | RW | 0 | （本页无描述文本；QoS 使能） |

---

【PDF 第 281 页】

模块名（Module name）：`bcrm_PERI_PDN_wrapper_u_bcrm_PERI_PDN_bcrm`　基地址（Base address）：`+0x1A08_0000`

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1A080000 | PERI_QAXI_BUS_u_lnk_APDMA_EXT_M_to_PERI_QAXI_BUS_MISI3A_DCM_PROT_ups_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_APDMA_EXT_M_to_PERI_QAXI_BUS_MISI3A_DCM_PROT_ups 控制寄存器 0 |
| 1A080004 | PERI_QAXI_BUS_u_lnk_APDMA_EXT_M_to_PERI_QAXI_BUS_MISI3A_DCM_PROT_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_APDMA_EXT_M_to_PERI_QAXI_BUS_MISI3A_DCM_PROT 控制寄存器 0 |
| 1A080008 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_DCM_PROT_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_DCM_PROT 控制寄存器 0 |
| 1A08000C | PERI_QAXI_BUS_u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_AHB_S2AXI_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_AHB_S2AXI 控制寄存器 0 |
| 1A080010 | PERI_QAXI_BUS_u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_DCM_PROT_ups_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_DCM_PROT_ups 控制寄存器 0 |
| 1A080014 | PERI_QAXI_BUS_u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_DCM_PROT_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_DCM_PROT 控制寄存器 0 |
| 1A080018 | PERI_QAXI_BUS_u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_AXI_QOS_REPLACE_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_AXI_QOS_REPLACE 控制寄存器 0 |
| 1A08001C | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0 控制寄存器 0 |
| 1A080020 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI2AHB_S_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI2AHB_S 控制寄存器 0 |
| 1A080024 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0 控制寄存器 0 |
| 1A080028 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI2AHB_S_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI2AHB_S 控制寄存器 0 |
| 1A08002C | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0 控制寄存器 0 |
| 1A080030 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI2AHB_S_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI2AHB_S 控制寄存器 0 |
| 1A080034 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_PAR_QAXI_BUS_SI22_AXI2AHB_S_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_PAR_QAXI_BUS_SI22_AXI2AHB_S 控制寄存器 0 |
| 1A080038 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI11_AXI_PWR_PROT_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI11_AXI_PWR_PROT 控制寄存器 0 |

> 提取说明：本页寄存器名称拆行严重，按语义拼合还原（以原 PDF 为准）。本页文本在 1A080038 处换页，后续寄存器位于下一页。

---

【PDF 第 282 页】

模块名（Module name）：`bcrm_PERI_PDN_wrapper_u_bcrm_PERI_PDN_bcrm`（寄存器列表继续）

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1A08003C | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI13_AXI_PWR_PROT_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI13_AXI_PWR_PROT 控制寄存器 0 |
| 1A080040 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_SI12_to_DEBUGSYS_APB_S_SBUS2APB_CTRL_0 | 32 | PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_SI12_to_DEBUGSYS_APB_S_SBUS2APB 控制寄存器 0 |
| 1A080044 | PERI_QAXI_BUS_u_SL22_CTRL_0 | 32 | PERI_QAXI_BUS_u_SL22 控制寄存器 0 |
| 1A080048 | PERI_QAXI_BUS_u_MISI2A_CTRL_0 | 32 | PERI_QAXI_BUS_u_MISI2A 控制寄存器 0 |
| 1A08004C | PERI_QAXI_BUS_u_MISI3A_CTRL_0 | 32 | PERI_QAXI_BUS_u_MISI3A 控制寄存器 0 |
| 1A080050 | PERI_QAXI_BUS_u_MISI3_CTRL_0 | 32 | PERI_QAXI_BUS_u_MISI3 控制寄存器 0 |
| 1A080054 | PERI_QAXI_BUS_u_MISI2B_CTRL_0 | 32 | PERI_QAXI_BUS_u_MISI2B 控制寄存器 0 |
| 1A080058 | PERI_QAXI_BUS_u_MISI2B_CTRL_1 | 32 | PERI_QAXI_BUS_u_MISI2B 控制寄存器 1 |
| 1A08005C | PERI_QAXI_BUS_u_SI12_CTRL_0 | 32 | PERI_QAXI_BUS_u_SI12 控制寄存器 0 |
| 1A080060 | PERI_QAXI_BUS_u_SI19_CTRL_0 | 32 | PERI_QAXI_BUS_u_SI19 控制寄存器 0 |
| 1A080064 | PERI_QAXI_BUS_u_SI19_CTRL_1 | 32 | PERI_QAXI_BUS_u_SI19 控制寄存器 1 |
| 1A080068 | PERI_QAXI_AHB_BUS_u_lnk_PWM_M_to_PERI_QAXI_AHB_BUS_MI18_AHB_M_QOS_REPLACE_CTRL_0 | 32 | PERI_QAXI_AHB_BUS_u_lnk_PWM_M_to_PERI_QAXI_AHB_BUS_MI18_AHB_M_QOS_REPLACE 控制寄存器 0 |
| 1A08006C | PERI_QAXI_AHB_BUS_u_lnk_AUDIO_M_to_PERI_QAXI_AHB_BUS_MI18_AHB_M_QOS_REPLACE_CTRL_0 | 32 | PERI_QAXI_AHB_BUS_u_lnk_AUDIO_M_to_PERI_QAXI_AHB_BUS_MI18_AHB_M_QOS_REPLACE 控制寄存器 0 |
| 1A080070 | PERI_QAXI_AHB_BUS_u_MI18_CTRL_0 | 32 | PERI_QAXI_AHB_BUS_u_MI18 控制寄存器 0 |

> 说明：本页文本在 1A080070 处换页，后续寄存器位于下一页。

---

【PDF 第 283 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_APDMA_EXT_M_to_PERI_QAXI_BUS_MISI3A_DCM_PROT_ups_CTRL_0`**　地址：`1A080000`　功能：PERI_QAXI_BUS_u_lnk_APDMA_EXT_M_to_PERI_QAXI_BUS_MISI3A_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_QAXI_BUS__u_lnk_APDMA_EXT_M_to_PERI_QAXI_BUS_MISI3A_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | PERI_QAXI_BUS__u_lnk_APDMA_EXT_M_to_PERI_QAXI_BUS_MISI3A_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 284 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_APDMA_EXT_M_to_PERI_QAXI_BUS_MISI3A_DCM_PROT_CTRL_0`**　地址：`1A080004`　功能：PERI_QAXI_BUS_u_lnk_APDMA_EXT_M_to_PERI_QAXI_BUS_MISI3A_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_QAXI_BUS__u_lnk_APDMA_EXT_M_to_PERI_QAXI_BUS_MISI3A_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | PERI_QAXI_BUS__u_lnk_APDMA_EXT_M_to_PERI_QAXI_BUS_MISI3A_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 285 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_DCM_PROT_CTRL_0`**　地址：`1A080008`　功能：PERI_QAXI_BUS_u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_DCM_PROT 控制寄存器 0　复位值：`00000001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 2 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_DCM_PROT__rg_monitor_mode | RW | 0 | （本页无描述文本；监视器模式） |
| 1 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_DCM_PROT__rg_cmd_cnt_clr | RW | 0 | （本页无描述文本；命令计数器清零） |
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_DCM_PROT__error_flag_en | RW | 1 | （本页无描述文本；错误标志使能） |

---

【PDF 第 286 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_AHB_S2AXI_CTRL_0`**　地址：`1A08000C`　功能：PERI_QAXI_BUS_u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_AHB_S2AXI 控制寄存器 0　复位值：`000000F8`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 9:8 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_AHB_S2AXI__hflush_thres | RW | 0 | （本页无描述文本；HFLUSH 阈值） |
| 7 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_AHB_S2AXI__hsecur_en | RW | 1 | OPT（原文描述仅为 "OPT"，原样保留） |
| 6 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_AHB_S2AXI__hbstrb_en | RW | 1 | （本页无描述文本；HBSTRB 使能） |
| 5 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_AHB_S2AXI__buffer_en | RW | 1 | （本页无描述文本；缓冲使能） |
| 4 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_AHB_S2AXI__merge_en | RW | 1 | （本页无描述文本；合并使能） |
| 3:1 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_AHB_S2AXI__fifo_threshold | RW | 1 | （本页无描述文本；FIFO 阈值） |
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_AHB_BUS_MI18_to_PERI_QAXI_BUS_MISI3A_AHB_S2AXI__read_ahead_bw | RW | 0 | （本页无描述文本；预读带宽） |

---

【PDF 第 287 页】

（本页上半部为 `1A08000C` 位描述结束后的空表头残留，无内容。）

**寄存器：`PERI_QAXI_BUS_u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_DCM_PROT_ups_CTRL_0`**　地址：`1A080010`　功能：PERI_QAXI_BUS_u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_DCM_PROT_ups 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_QAXI_BUS__u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_DCM_PROT_ups__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | PERI_QAXI_BUS__u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_DCM_PROT_ups__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 288 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_DCM_PROT_CTRL_0`**　地址：`1A080014`　功能：PERI_QAXI_BUS_u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_DCM_PROT 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_QAXI_BUS__u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_DCM_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 0 | PERI_QAXI_BUS__u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_DCM_PROT__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |

---

【PDF 第 289 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_AXI_QOS_REPLACE_CTRL_0`**　地址：`1A080018`　功能：PERI_QAXI_BUS_u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_AXI_QOS_REPLACE 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:6 | PERI_QAXI_BUS__u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_AXI_QOS_REPLACE__reg_arflush | RW | 0 | 用于替换 APDMA_INT_M 的 AXI 读冲刷（Read Flush）QoS |
| 5:4 | PERI_QAXI_BUS__u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_AXI_QOS_REPLACE__reg_arultra | RW | 0 | 用于替换 APDMA_INT_M 的 AXI 读 Ultra QoS |
| 3:2 | PERI_QAXI_BUS__u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_AXI_QOS_REPLACE__reg_awflush | RW | 0 | 用于替换 APDMA_INT_M 的 AXI 写冲刷（Write Flush）QoS |
| 1:0 | PERI_QAXI_BUS__u_lnk_APDMA_INT_M_to_PERI_QAXI_BUS_MISI2A_AXI_QOS_REPLACE__reg_awultra | RW | 0 | 用于替换 APDMA_INT_M 的 AXI 写 Ultra QoS |

---

【PDF 第 290 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0_CTRL_0`**　地址：`1A08001C`　功能：PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0 控制寄存器 0　复位值：`00001801`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 14 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0__axi_secure_ctrl_ctrl_bypass | RW | 0 | 更新 SI 设置时绕过空闲检查（Bypasses idle check when updating SI setting） |
| 13 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0__axi_secure_ctrl_outstanding_disable | RW | 1 | 从接口未完成（outstanding）能力禁用控制 |
| 12 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0__axi_secure_ctrl_way_interleave_en | RW | 1 | 从接口读仲裁器交织（interleaving）功能使能控制 |
| 11 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0__axi_secure_ctrl_way_en | RW | 0 | 控制各 way 的地址解码输出路径使能 |
| 10 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_wirq | RO | 0 | 从接口默认从写 IRQ 状态 |

> 说明：本页文本在 `axi_secure_ctrl_set_wirq` 处换页，位 9:0 的描述位于下一页（结构与 1A030018 相同）。复位值 `00001801` 对应位 13:12、位 0 复位 1。

---

【PDF 第 291 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 9 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_rirq | RO | 0 | 从接口默认从读 IRQ 状态 |
| 8:7 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0__axi_secure_ctrl_b_chnl_sel | RO | 0 | 从接口当前写响应通道 way 选择 |
| 6 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_bid_miss | RO | 0 | 从接口写响应 ID 缺失（missed）状态 |
| 5:4 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0__axi_secure_ctrl_r_chnl_sel | RO | 0 | 从接口当前读通道 way 选择 |
| 3 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_rid_miss | RO | 0 | 从接口读 ID 缺失状态 |
| 2 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0__axi_secure_ctrl_rd_ot_busy | RO | 0 | 从接口读通道未完成（Outstanding）忙（Busy） |
| 1 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0__axi_secure_ctrl_wr_ot_busy | RO | 0 | 从接口写通道未完成忙 |
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI_SECURE_CTRL0__axi_secure_ctrl_ctrl_updated | RO | 1 | 从接口控制信号更新（updated）状态 |

---

【PDF 第 292 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI2AHB_S_CTRL_0`**　地址：`1A080020`　功能：PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI2AHB_S 控制寄存器 0　复位值：`00001FD5`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI2AHB_S__bypass_mode | RW | 0 | （本页无描述文本；旁路模式） |
| 14:13 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI2AHB_S__flush_thres | RW | 0 | （本页无描述文本；冲刷阈值） |
| 12:10 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI2AHB_S__arhburst | RW | 1（=7） | （本页无描述文本；AR HBURST） |
| 9:7 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI2AHB_S__awhburst | RW | 1（=7） | （本页无描述文本；AW HBURST） |
| 6 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI2AHB_S__armsk_b | RW | 1 | （本页无描述文本；AR 掩码（低有效）） |
| 5:3 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI2AHB_S__arthre | RW | 2 | （本页无描述文本；AR 阈值） |
| 2 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI2AHB_S__burst_en | RW | 1 | （本页无描述文本；突发使能） |
| 1 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI2AHB_S__buffer_en | RW | 0 | （本页无描述文本；缓冲使能） |

> 说明：本页文本在 `buffer_en` 处换页，位 0（`x2h_idle`，RO，复位 1）的描述位于下一页。复位值 `00001FD5` 以页头为准（arthre 复位为 2）。

---

【PDF 第 293 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI2AHB_S_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_AUDIO_S_AXI2AHB_S__x2h_idle | RO | 1 | （本页无描述文本；AXI 至 AHB 转换空闲） |

---

【PDF 第 294 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0_CTRL_0`**　地址：`1A080024`　功能：PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0 控制寄存器 0　复位值：`00001801`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 14 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0__axi_secure_ctrl_ctrl_bypass | RW | 0 | 更新 SI 设置时绕过空闲检查（Bypasses idle check when updating SI setting） |
| 13 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0__axi_secure_ctrl_outstanding_disable | RW | 1 | 从接口未完成（outstanding）能力禁用控制 |
| 12 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0__axi_secure_ctrl_way_interleave_en | RW | 1 | 从接口读仲裁器交织（interleaving）功能使能控制 |
| 11 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0__axi_secure_ctrl_way_en | RW | 0 | 控制各 way 的地址解码输出路径使能 |
| 10 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_wirq | RO | 0 | 从接口默认从写 IRQ 状态 |

> 说明：本页文本在 `axi_secure_ctrl_set_wirq` 处换页，位 9:0 的描述位于下一页（结构与 1A08001C 相同）。

---

【PDF 第 295 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 9 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_rirq | RO | 0 | 从接口默认从读 IRQ 状态 |
| 8:7 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0__axi_secure_ctrl_b_chnl_sel | RO | 0 | 从接口当前写响应通道 way 选择 |
| 6 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_bid_miss | RO | 0 | 从接口写响应 ID 缺失（missed）状态 |
| 5:4 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0__axi_secure_ctrl_r_chnl_sel | RO | 0 | 从接口当前读通道 way 选择 |
| 3 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_rid_miss | RO | 0 | 从接口读 ID 缺失状态 |
| 2 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0__axi_secure_ctrl_rd_ot_busy | RO | 0 | 从接口读通道未完成（Outstanding）忙（Busy） |
| 1 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0__axi_secure_ctrl_wr_ot_busy | RO | 0 | 从接口写通道未完成忙 |
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI_SECURE_CTRL0__axi_secure_ctrl_ctrl_updated | RO | 1 | 从接口控制信号更新（updated）状态 |

---

【PDF 第 296 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI2AHB_S_CTRL_0`**　地址：`1A080028`　功能：PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI2AHB_S 控制寄存器 0　复位值：`00001FD5`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI2AHB_S__bypass_mode | RW | 0 | （本页无描述文本；旁路模式） |
| 14:13 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI2AHB_S__flush_thres | RW | 0 | （本页无描述文本；冲刷阈值） |
| 12:10 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI2AHB_S__arhburst | RW | 1（=7） | （本页无描述文本；AR HBURST） |
| 9:7 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI2AHB_S__awhburst | RW | 1（=7） | （本页无描述文本；AW HBURST） |
| 6 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI2AHB_S__armsk_b | RW | 1 | （本页无描述文本；AR 掩码（低有效）） |
| 5:3 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI2AHB_S__arthre | RW | 2 | （本页无描述文本；AR 阈值） |
| 2 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI2AHB_S__burst_en | RW | 1 | （本页无描述文本；突发使能） |
| 1 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI2AHB_S__buffer_en | RW | 0 | （本页无描述文本；缓冲使能） |

> 说明：本页文本在 `buffer_en` 处换页，位 0（`x2h_idle`，RO，复位 1）的描述位于下一页。

---

【PDF 第 297 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI2AHB_S_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_S_AXI2AHB_S__x2h_idle | RO | 1 | （本页无描述文本；AXI 至 AHB 转换空闲） |

---

【PDF 第 298 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0_CTRL_0`**　地址：`1A08002C`　功能：PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0 控制寄存器 0　复位值：`00001801`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 14 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0__axi_secure_ctrl_ctrl_bypass | RW | 0 | 更新 SI 设置时绕过空闲检查（Bypasses idle check when updating SI setting） |
| 13 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0__axi_secure_ctrl_outstanding_disable | RW | 1 | 从接口未完成（outstanding）能力禁用控制 |
| 12 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0__axi_secure_ctrl_way_interleave_en | RW | 1 | 从接口读仲裁器交织（interleaving）功能使能控制 |
| 11 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0__axi_secure_ctrl_way_en | RW | 0 | 控制各 way 的地址解码输出路径使能 |
| 10 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_wirq | RO | 0 | 从接口默认从写 IRQ 状态 |

> 说明：本页文本在 `axi_secure_ctrl_set_wirq` 处换页，位 9:0 的描述位于下一页（结构与 1A08001C 相同）。

---

【PDF 第 299 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 9 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_rirq | RO | 0 | 从接口默认从读 IRQ 状态 |
| 8:7 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0__axi_secure_ctrl_b_chnl_sel | RO | 0 | 从接口当前写响应通道 way 选择 |
| 6 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_bid_miss | RO | 0 | 从接口写响应 ID 缺失（missed）状态 |
| 5:4 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0__axi_secure_ctrl_r_chnl_sel | RO | 0 | 从接口当前读通道 way 选择 |
| 3 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0__axi_secure_ctrl_set_rid_miss | RO | 0 | 从接口读 ID 缺失状态 |
| 2 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0__axi_secure_ctrl_rd_ot_busy | RO | 0 | 从接口读通道未完成（Outstanding）忙（Busy） |
| 1 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0__axi_secure_ctrl_wr_ot_busy | RO | 0 | 从接口写通道未完成忙 |
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI_SECURE_CTRL0__axi_secure_ctrl_ctrl_updated | RO | 1 | 从接口控制信号更新（updated）状态 |

---

【PDF 第 300 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI2AHB_S_CTRL_0`**　地址：`1A080030`　功能：PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI2AHB_S 控制寄存器 0　复位值：`00001FD5`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI2AHB_S__bypass_mode | RW | 0 | （本页无描述文本；旁路模式） |
| 14:13 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI2AHB_S__flush_thres | RW | 0 | （本页无描述文本；冲刷阈值） |
| 12:10 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI2AHB_S__arhburst | RW | 1（=7） | （本页无描述文本；AR HBURST） |
| 9:7 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI2AHB_S__awhburst | RW | 1（=7） | （本页无描述文本；AW HBURST） |
| 6 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI2AHB_S__armsk_b | RW | 1 | （本页无描述文本；AR 掩码（低有效）） |
| 5:3 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI2AHB_S__arthre | RW | 2 | （本页无描述文本；AR 阈值） |
| 2 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI2AHB_S__burst_en | RW | 1 | （本页无描述文本；突发使能） |
| 1 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI2AHB_S__buffer_en | RW | 0 | （本页无描述文本；缓冲使能） |

> 说明：本页文本在 `buffer_en` 处换页，位 0（`x2h_idle`，RO，复位 1）的描述位于下一页。

---

【PDF 第 301 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI2AHB_S_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_SSUSB_P1_S_AXI2AHB_S__x2h_idle | RO | 1 | （本页无描述文本；AXI 至 AHB 转换空闲） |

---

【PDF 第 302 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_PAR_QAXI_BUS_SI22_AXI2AHB_S_CTRL_0`**　地址：`1A080034`　功能：PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_PAR_QAXI_BUS_SI22_AXI2AHB_S 控制寄存器 0　复位值：`00001FD5`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_PAR_QAXI_BUS_SI22_AXI2AHB_S__bypass_mode | RW | 0 | （本页无描述文本；旁路模式） |
| 14:13 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_PAR_QAXI_BUS_SI22_AXI2AHB_S__flush_thres | RW | 0 | （本页无描述文本；冲刷阈值） |
| 12:10 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_PAR_QAXI_BUS_SI22_AXI2AHB_S__arhburst | RW | 1（=7） | （本页无描述文本；AR HBURST） |
| 9:7 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_PAR_QAXI_BUS_SI22_AXI2AHB_S__awhburst | RW | 1（=7） | （本页无描述文本；AW HBURST） |
| 6 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_PAR_QAXI_BUS_SI22_AXI2AHB_S__armsk_b | RW | 1 | （本页无描述文本；AR 掩码（低有效）） |
| 5:3 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_PAR_QAXI_BUS_SI22_AXI2AHB_S__arthre | RW | 2 | （本页无描述文本；AR 阈值） |
| 2 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_PAR_QAXI_BUS_SI22_AXI2AHB_S__burst_en | RW | 1 | （本页无描述文本；突发使能） |

> 说明：本页文本在 `burst_en` 处换页，位 1（`buffer_en`）、位 0（`x2h_idle`）的描述位于下一页。

---

【PDF 第 303 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_PAR_QAXI_BUS_SI22_AXI2AHB_S_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_PAR_QAXI_BUS_SI22_AXI2AHB_S__buffer_en | RW | 0 | （本页无描述文本；缓冲使能） |
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_PAR_QAXI_BUS_SI22_AXI2AHB_S__x2h_idle | RO | 1 | （本页无描述文本；AXI 至 AHB 转换空闲） |

---

【PDF 第 304 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI11_AXI_PWR_PROT_CTRL_0`**　地址：`1A080038`　功能：PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI11_AXI_PWR_PROT 控制寄存器 0　复位值：`00000005`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 3 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI11_AXI_PWR_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 2 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI11_AXI_PWR_PROT__error_flag_en | RW | 1 | （本页无描述文本；错误标志使能） |
| 1 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI11_AXI_PWR_PROT__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI11_AXI_PWR_PROT__protect_idle | RO | 1 | （本页无描述文本；保护空闲） |

---

【PDF 第 305 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI13_AXI_PWR_PROT_CTRL_0`**　地址：`1A08003C`　功能：PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI13_AXI_PWR_PROT 控制寄存器 0　复位值：`00000005`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 3 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI13_AXI_PWR_PROT__axi_clock_gated_en | RW | 0 | （本页无描述文本；AXI 时钟门控使能） |
| 2 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI13_AXI_PWR_PROT__error_flag_en | RW | 1 | （本页无描述文本；错误标志使能） |
| 1 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI13_AXI_PWR_PROT__axi_clock_gated | RO | 0 | （本页无描述文本；AXI 时钟门控状态） |
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_MISI2B_to_PERI_QAXI_AO_BUS_SI13_AXI_PWR_PROT__protect_idle | RO | 1 | （本页无描述文本；保护空闲） |

---

【PDF 第 306 页】

**寄存器：`PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_SI12_to_DEBUGSYS_APB_S_SBUS2APB_CTRL_0`**　地址：`1A080040`　功能：PERI_QAXI_BUS_u_lnk_PERI_QAXI_BUS_SI12_to_DEBUGSYS_APB_S_SBUS2APB 控制寄存器 0　复位值：`00000057`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 6 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_SI12_to_DEBUGSYS_APB_S_SBUS2APB__enable_slv_err_resp | RW | 1 | （本页无描述文本；使能从错误响应） |
| 5 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_SI12_to_DEBUGSYS_APB_S_SBUS2APB__ctrl_bypass | RW | 0 | （本页无描述文本；控制旁路） |
| 4 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_SI12_to_DEBUGSYS_APB_S_SBUS2APB__way_en | RW | 1 | （本页无描述文本；way 使能） |
| 3 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_SI12_to_DEBUGSYS_APB_S_SBUS2APB__force_pready_high | RW | 0 | （本页无描述文本；强制 pready 为高） |
| 2 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_SI12_to_DEBUGSYS_APB_S_SBUS2APB__ctrl_update_status | RO | 1 | （本页无描述文本；控制更新状态） |
| 1 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_SI12_to_DEBUGSYS_APB_S_SBUS2APB__way_en_ready | RO | 1 | （本页无描述文本；way 使能就绪） |
| 0 | PERI_QAXI_BUS__u_lnk_PERI_QAXI_BUS_SI12_to_DEBUGSYS_APB_S_SBUS2APB__s2p_idle | RO | 1 | 空闲信号（与输入时钟域同步，Idle Signal (Synchronous to Input Clock Domain)） |

---

【PDF 第 307 页】

**寄存器：`PERI_QAXI_BUS_u_SL22_CTRL_0`**　地址：`1A080044`　功能：PERI_QAXI_BUS_u_SL22 控制寄存器 0　复位值：`0000001F`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 4:3 | PERI_QAXI_BUS__u_SL22__in_arflush_thre | RW | 1 | （本页无描述文本；读（AR）冲刷阈值） |
| 2:1 | PERI_QAXI_BUS__u_SL22__in_awflush_thre | RW | 1 | （本页无描述文本；写（AW）冲刷阈值） |
| 0 | PERI_QAXI_BUS__u_SL22__axi_idle_out | RO | 1 | （本页无描述文本；AXI 空闲输出） |

---

【PDF 第 308 页】

**寄存器：`PERI_QAXI_BUS_u_MISI2A_CTRL_0`**　地址：`1A080048`　功能：PERI_QAXI_BUS_u_MISI2A 控制寄存器 0　复位值：`0000001C`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 5 | PERI_QAXI_BUS__u_MISI2A__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 4 | PERI_QAXI_BUS__u_MISI2A__PERI_QAXI_BUS_u_MISI2A_mi_outstanding_extend_en | RW | 1 | （本页无描述文本；未完成事务扩展使能） |
| 3 | PERI_QAXI_BUS__u_MISI2A__PERI_QAXI_BUS_u_MISI2A_mi_qos_on | RW | 1 | （本页无描述文本；QoS 开启） |
| 2 | PERI_QAXI_BUS__u_MISI2A__PERI_QAXI_BUS_u_MISI2A_mi_ctrl_updated | RO | 1 | PERI_QAXI_BUS_u_MISI2A_mi 主接口控制信号更新（updated）状态 |
| 1 | PERI_QAXI_BUS__u_MISI2A__PERI_QAXI_BUS_u_MISI2A_mi_r_busy | RO | 0 | PERI_QAXI_BUS_u_MISI2A_mi 主接口读忙（read busy） |
| 0 | PERI_QAXI_BUS__u_MISI2A__PERI_QAXI_BUS_u_MISI2A_mi_w_busy | RO | 0 | PERI_QAXI_BUS_u_MISI2A_mi 主接口写忙（write busy） |

---

【PDF 第 309 页】

**寄存器：`PERI_QAXI_BUS_u_MISI3A_CTRL_0`**　地址：`1A08004C`　功能：PERI_QAXI_BUS_u_MISI3A 控制寄存器 0　复位值：`0000001C`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 5 | PERI_QAXI_BUS__u_MISI3A__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 4 | PERI_QAXI_BUS__u_MISI3A__PERI_QAXI_BUS_u_MISI3A_mi_outstanding_extend_en | RW | 1 | （本页无描述文本；未完成事务扩展使能） |
| 3 | PERI_QAXI_BUS__u_MISI3A__PERI_QAXI_BUS_u_MISI3A_mi_qos_on | RW | 1 | （本页无描述文本；QoS 开启） |
| 2 | PERI_QAXI_BUS__u_MISI3A__PERI_QAXI_BUS_u_MISI3A_mi_ctrl_updated | RO | 1 | PERI_QAXI_BUS_u_MISI3A_mi 主接口控制信号更新（updated）状态 |
| 1 | PERI_QAXI_BUS__u_MISI3A__PERI_QAXI_BUS_u_MISI3A_mi_r_busy | RO | 0 | PERI_QAXI_BUS_u_MISI3A_mi 主接口读忙（read busy） |
| 0 | PERI_QAXI_BUS__u_MISI3A__PERI_QAXI_BUS_u_MISI3A_mi_w_busy | RO | 0 | PERI_QAXI_BUS_u_MISI3A_mi 主接口写忙（write busy） |

---

【PDF 第 310 页】

**寄存器：`PERI_QAXI_BUS_u_MISI3_CTRL_0`**　地址：`1A080050`　功能：PERI_QAXI_BUS_u_MISI3 控制寄存器 0　复位值：`0001E001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 19 | PERI_QAXI_BUS__u_MISI3__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 18 | PERI_QAXI_BUS__u_MISI3__PERI_QAXI_BUS_u_MISI3_si_ctrl_bypass | RW | 0 | 更新 SI 设置时绕过空闲检查（Bypasses idle check when updating SI setting） |
| 17 | PERI_QAXI_BUS__u_MISI3__PERI_QAXI_BUS_u_MISI3_si_outstanding_disable | RW | 0 | si_cabgen 从接口未完成（outstanding）能力禁用控制 |
| 16:15 | PERI_QAXI_BUS__u_MISI3__PERI_QAXI_BUS_u_MISI3_si_way_interleave_en | RW | 1 | PERI_QAXI_BUS_u_MISI3_si 从接口读仲裁器交织（interleaving）功能使能控制 |
| 14:13 | PERI_QAXI_BUS__u_MISI3__PERI_QAXI_BUS_u_MISI3_si_way_en | RW | 1 | 控制 PERI_QAXI_BUS_u_MISI3_si 各 way 的地址解码输出路径使能 |
| 12 | PERI_QAXI_BUS__u_MISI3__PERI_QAXI_BUS_u_MISI3_si_dfslv_set_wirq | RO | 0 | PERI_QAXI_BUS_u_MISI3_si 从接口默认从写 IRQ 状态 |
| 11 | PERI_QAXI_BUS__u_MISI3__PERI_QAXI_BUS_u_MISI3_si_dfslv_set_rirq | RO | 0 | 从接口默认从读 IRQ 状态 |
| 10:8 | PERI_QAXI_BUS__u_MISI3__PERI_QAXI_BUS_u_MISI3_si_b_chnl_sel | RO | 0 | 从接口当前写响应通道 way 选择 |
| 7 | PERI_QAXI_BUS__u_MISI3__PERI_QAXI_BUS_u_MISI3_si_set_bid_miss | RO | 0 | 从接口写响应 ID 缺失（missed）状态 |

> 说明：本页文本在 `si_set_bid_miss` 处换页，位 6:0 的描述位于下一页。

---

【PDF 第 311 页】

**寄存器：`PERI_QAXI_BUS_u_MISI3_CTRL_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 6:4 | PERI_QAXI_BUS__u_MISI3__PERI_QAXI_BUS_u_MISI3_si_r_chnl_sel | RO | 0 | PERI_QAXI_BUS_u_MISI3_si 从接口当前读通道 way 选择 |
| 3 | PERI_QAXI_BUS__u_MISI3__PERI_QAXI_BUS_u_MISI3_si_set_rid_miss | RO | 0 | 从接口读 ID 缺失状态 |
| 2 | PERI_QAXI_BUS__u_MISI3__PERI_QAXI_BUS_u_MISI3_si_rd_ot_busy | RO | 0 | 从接口读通道未完成（Outstanding）忙（Busy） |
| 1 | PERI_QAXI_BUS__u_MISI3__PERI_QAXI_BUS_u_MISI3_si_wr_ot_busy | RO | 0 | 从接口写通道未完成忙 |
| 0 | PERI_QAXI_BUS__u_MISI3__PERI_QAXI_BUS_u_MISI3_si_ctrl_updated | RO | 1 | 从接口控制信号更新（updated）状态 |

---

【PDF 第 312 页】

**寄存器：`PERI_QAXI_BUS_u_MISI2B_CTRL_0`**　地址：`1A080054`　功能：PERI_QAXI_BUS_u_MISI2B 控制寄存器 0　复位值：`00000001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 24 | PERI_QAXI_BUS__u_MISI2B__PERI_QAXI_BUS_u_MISI2B_si_dfslv_set_wirq | RO | 0 | PERI_QAXI_BUS_u_MISI2B_si 从接口默认从写 IRQ 状态 |
| 23 | PERI_QAXI_BUS__u_MISI2B__PERI_QAXI_BUS_u_MISI2B_si_dfslv_set_rirq | RO | 0 | 从接口默认从读 IRQ 状态 |
| 22:14 | PERI_QAXI_BUS__u_MISI2B__PERI_QAXI_BUS_u_MISI2B_si_b_chnl_sel | RO | 0 | 从接口当前写响应通道 way 选择 |
| 13 | PERI_QAXI_BUS__u_MISI2B__PERI_QAXI_BUS_u_MISI2B_si_set_bid_miss | RO | 0 | 从接口写响应 ID 缺失（missed）状态 |
| 12:4 | PERI_QAXI_BUS__u_MISI2B__PERI_QAXI_BUS_u_MISI2B_si_r_chnl_sel | RO | 0 | 从接口当前读通道 way 选择 |
| 3 | PERI_QAXI_BUS__u_MISI2B__PERI_QAXI_BUS_u_MISI2B_si_set_rid_miss | RO | 0 | 从接口读 ID 缺失状态 |
| 2 | PERI_QAXI_BUS__u_MISI2B__PERI_QAXI_BUS_u_MISI2B_si_rd_ot_busy | RO | 0 | 从接口读通道未完成（Outstanding）忙（Busy） |
| 1 | PERI_QAXI_BUS__u_MISI2B__PERI_QAXI_BUS_u_MISI2B_si_wr_ot_busy | RO | 0 | 从接口写通道未完成忙 |
| 0 | PERI_QAXI_BUS__u_MISI2B__PERI_QAXI_BUS_u_MISI2B_si_ctrl_updated | RO | 1 | 从接口控制信号更新（updated）状态 |

---

【PDF 第 313 页】

（本页上半部为 `1A080054` 位描述结束后的空表头残留，无内容。）

**寄存器：`PERI_QAXI_BUS_u_MISI2B_CTRL_1`**　地址：`1A080058`　功能：PERI_QAXI_BUS_u_MISI2B 控制寄存器 1　复位值：`0000FFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 18 | PERI_QAXI_BUS__u_MISI2B__cg_disable | RW | 0 | （本页无描述文本；时钟门控禁用） |
| 17 | PERI_QAXI_BUS__u_MISI2B__PERI_QAXI_BUS_u_MISI2B_si_ctrl_bypass | RW | 0 | 更新 SI 设置时绕过空闲检查（Bypasses idle check when updating SI setting） |
| 16 | PERI_QAXI_BUS__u_MISI2B__PERI_QAXI_BUS_u_MISI2B_si_outstanding_disable | RW | 0 | si_cabgen 从接口未完成（outstanding）能力禁用控制 |
| 15:8 | PERI_QAXI_BUS__u_MISI2B__PERI_QAXI_BUS_u_MISI2B_si_way_interleave_en | RW | 1（全位） | PERI_QAXI_BUS_u_MISI2B_si 从接口读仲裁器交织（interleaving）功能使能控制 |
| 7:0 | PERI_QAXI_BUS__u_MISI2B__PERI_QAXI_BUS_u_MISI2B_si_way_en | RW | 1（全位） | 控制 PERI_QAXI_BUS_u_MISI2B_si 各 way 的地址解码输出路径使能 |

---

【PDF 第 314 页】

**寄存器：`PERI_QAXI_BUS_u_SI12_CTRL_0`**　地址：`1A08005C`　功能：PERI_QAXI_BUS_u_SI12 控制寄存器 0　复位值：`00000004`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 2 | PERI_QAXI_BUS__u_SI12__enable_slv_err_resp | RW | 1 | （本页无描述文本；使能从错误响应） |
| 1:0 | PERI_QAXI_BUS__u_SI12__wfifo_threshold | RW | 0 | （本页无描述文本；写 FIFO 阈值） |

---

【PDF 第 315 页】

**寄存器：`PERI_QAXI_BUS_u_SI19_CTRL_0`**　地址：`1A080060`　功能：PERI_QAXI_BUS_u_SI19 控制寄存器 0　复位值：`0001FFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:17 | PERI_QAXI_BUS__u_SI19__force_pready_high | RW | 0 | （本页无描述文本；强制 pready 为高） |
| 16 | PERI_QAXI_BUS__u_SI19__ctrl_update_status | RO | 1 | （本页无描述文本；控制更新状态） |
| 15:1 | PERI_QAXI_BUS__u_SI19__way_en_ready | RO | 1（全位） | （本页无描述文本；way 使能就绪） |
| 0 | PERI_QAXI_BUS__u_SI19__s2p_idle | RO | 1 | 空闲信号（与输入时钟域同步，Idle Signal (Synchronous to Input Clock Domain)） |

---

【PDF 第 316 页】

**寄存器：`PERI_QAXI_BUS_u_SI19_CTRL_1`**　地址：`1A080064`　功能：PERI_QAXI_BUS_u_SI19 控制寄存器 1　复位值：`00017FFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 16 | PERI_QAXI_BUS__u_SI19__enable_slv_err_resp | RW | 1 | （本页无描述文本；使能从错误响应） |
| 15 | PERI_QAXI_BUS__u_SI19__ctrl_bypass | RW | 0 | （本页无描述文本；控制旁路） |
| 14:0 | PERI_QAXI_BUS__u_SI19__way_en | RW | 1（全位） | （本页无描述文本；way 使能） |

---

【PDF 第 317 页】

**寄存器：`PERI_QAXI_AHB_BUS_u_lnk_PWM_M_to_PERI_QAXI_AHB_BUS_MI18_AHB_M_QOS_REPLACE_CTRL_0`**　地址：`1A080068`　功能：PERI_QAXI_AHB_BUS_u_lnk_PWM_M_to_PERI_QAXI_AHB_BUS_MI18_AHB_M_QOS_REPLACE 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 3:2 | PERI_QAXI_AHB_BUS__u_lnk_PWM_M_to_PERI_QAXI_AHB_BUS_MI18_AHB_M_QOS_REPLACE__reg_flush | RW | 0 | 用于替换 PWM_M 的 AHBM 冲刷（Flush）QoS |
| 1:0 | PERI_QAXI_AHB_BUS__u_lnk_PWM_M_to_PERI_QAXI_AHB_BUS_MI18_AHB_M_QOS_REPLACE__reg_ultra | RW | 0 | 用于替换 PWM_M 的 AHBM Ultra QoS |

---

【PDF 第 318 页】

**寄存器：`PERI_QAXI_AHB_BUS_u_lnk_AUDIO_M_to_PERI_QAXI_AHB_BUS_MI18_AHB_M_QOS_REPLACE_CTRL_0`**　地址：`1A08006C`　功能：PERI_QAXI_AHB_BUS_u_lnk_AUDIO_M_to_PERI_QAXI_AHB_BUS_MI18_AHB_M_QOS_REPLACE 控制寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 3:2 | PERI_QAXI_AHB_BUS__u_lnk_AUDIO_M_to_PERI_QAXI_AHB_BUS_MI18_AHB_M_QOS_REPLACE__reg_flush | RW | 0 | 用于替换 AUDIO_M 的 AHBM 冲刷（Flush）QoS |
| 1:0 | PERI_QAXI_AHB_BUS__u_lnk_AUDIO_M_to_PERI_QAXI_AHB_BUS_MI18_AHB_M_QOS_REPLACE__reg_ultra | RW | 0 | 用于替换 AUDIO_M 的 AHBM Ultra QoS |

---

【PDF 第 319 页】

**寄存器：`PERI_QAXI_AHB_BUS_u_MI18_CTRL_0`**　地址：`1A080070`　功能：PERI_QAXI_AHB_BUS_u_MI18 控制寄存器 0　复位值：`010001F8`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 24 | PERI_QAXI_AHB_BUS__u_MI18__error_flag_en | RW | 1 | （本页无描述文本；错误标志使能） |
| 23 | PERI_QAXI_AHB_BUS__u_MI18__reg_qos_en | RW | 0 | （本页无描述文本；QoS 使能） |
| 22:21 | PERI_QAXI_AHB_BUS__u_MI18__reg_prot_mode | RW | 0 | （本页无描述文本；保护模式） |
| 20:13 | PERI_QAXI_AHB_BUS__u_MI18__reg_mas_lim_gnt_cnt | RW | 0 | （本页无描述文本；主机限制授权计数值） |
| 12 | PERI_QAXI_AHB_BUS__u_MI18__reg_gntcnt_sel | RW | 0 | （本页无描述文本；授权计数选择） |
| 11:10 | PERI_QAXI_AHB_BUS__u_MI18__reg_filter_len_sel | RW | 0 | （本页无描述文本；过滤长度选择） |
| 9 | PERI_QAXI_AHB_BUS__u_MI18__reg_bw_lim_en | RW | 0 | （本页无描述文本；带宽限制使能） |
| 8 | PERI_QAXI_AHB_BUS__u_MI18__reg_slave_way_en | RW | 1 | （本页无描述文本；从 way 使能） |
| 7:6 | PERI_QAXI_AHB_BUS__u_MI18__reg_master_req_en | RW | 1 | （本页无描述文本；主机请求使能） |
| 5 | PERI_QAXI_AHB_BUS__u_MI18__ahb_bus_layer_idle | RO | 1 | （本页无描述文本；AHB 总线层空闲） |
| 4:3 | PERI_QAXI_AHB_BUS__u_MI18__ctrl_update_status | RO | 1 | （本页无描述文本；控制更新状态） |
| 2:0 | PERI_QAXI_AHB_BUS__u_MI18__hmaster_s | RO | 0 | （本页无描述文本；HMASTER 信号） |

---

【PDF 第 320 页】

（本页原 PDF 几乎为空白，仅有位描述表头，无任何位描述内容；为寄存器 1A080070 描述结束后的空白排版页。）

---

【PDF 第 321 页】

模块名（Module name）：`bcrm_PERI_PDN2_wrapper_u_bcrm_PERI_PDN2_bcrm`　基地址（Base address）：`+0x1A09_0000`

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1A090000 | PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17_to_CQ_DMA_APB_S_S2F_CTRL_0 | 32 | PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17_to_CQ_DMA_APB_S_S2F 控制寄存器 0 |
| 1A090004 | PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17_to_INFRACFG_MEM_APB_S_ASYNC_CTRL_0 | 32 | PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17_to_INFRACFG_MEM_APB_S_ASYNC 控制寄存器 0 |
| 1A090008 | PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_EMI_FAKE_ENGINE_0_APB_S_ASYNC_CTRL_0 | 32 | PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_EMI_FAKE_ENGINE_0_APB_S_ASYNC 控制寄存器 0 |
| 1A09000C | PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_EMI_FAKE_ENGINE_1_APB_S_ASYNC_CTRL_0 | 32 | PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_EMI_FAKE_ENGINE_1_APB_S_ASYNC 控制寄存器 0 |
| 1A090010 | PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_BCRM_FMEM_PDN_APB_S_ASYNC_CTRL_0 | 32 | PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_BCRM_FMEM_PDN_APB_S_ASYNC 控制寄存器 0 |
| 1A090014 | PERI_QAXI_BUS_SUB2_u_SI12B_CTRL_0 | 32 | PERI_QAXI_BUS_SUB2_u_SI12B 控制寄存器 0 |
| 1A090018 | PERI_QAXI_BUS_SUB2_u_SI17_CTRL_0 | 32 | PERI_QAXI_BUS_SUB2_u_SI17 控制寄存器 0 |
| 1A09001C | PERI_QAXI_BUS_SUB2_u_SI17B_CTRL_0 | 32 | PERI_QAXI_BUS_SUB2_u_SI17B 控制寄存器 0 |

> 说明：本页为列表页（模块共 8 个寄存器，列表结束），下一页起为寄存器详细定义。

---

【PDF 第 322 页】

**寄存器：`PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17_to_CQ_DMA_APB_S_S2F_CTRL_0`**　地址：`1A090000`　功能：PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17_to_CQ_DMA_APB_S_S2F 控制寄存器 0　复位值：`00000003`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_QAXI_BUS_SUB2__u_lnk_PERI_QAXI_BUS_SUB2_SI17_to_CQ_DMA_APB_S_S2F__rx_clock_cg_en | RW | 1 | （本页无描述文本；接收时钟门控使能） |
| 0 | PERI_QAXI_BUS_SUB2__u_lnk_PERI_QAXI_BUS_SUB2_SI17_to_CQ_DMA_APB_S_S2F__error_flag_en | RW | 1 | 使能错误标志（Enables error flag）。控制超时计数器（Controls time-out counter） |

---

【PDF 第 323 页】

**寄存器：`PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17_to_INFRACFG_MEM_APB_S_ASYNC_CTRL_0`**　地址：`1A090004`　功能：PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17_to_INFRACFG_MEM_APB_S_ASYNC 控制寄存器 0　复位值：`00000003`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_QAXI_BUS_SUB2__u_lnk_PERI_QAXI_BUS_SUB2_SI17_to_INFRACFG_MEM_APB_S_ASYNC__rx_clock_cg_en | RW | 1 | （本页无描述文本；接收时钟门控使能） |
| 0 | PERI_QAXI_BUS_SUB2__u_lnk_PERI_QAXI_BUS_SUB2_SI17_to_INFRACFG_MEM_APB_S_ASYNC__error_flag_en | RW | 1 | 使能错误标志（Enables error flag）。控制超时计数器（Controls time-out counter） |

---

【PDF 第 324 页】

**寄存器：`PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_EMI_FAKE_ENGINE_0_APB_S_ASYNC_CTRL_0`**　地址：`1A090008`　功能：PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_EMI_FAKE_ENGINE_0_APB_S_ASYNC 控制寄存器 0　复位值：`00000003`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_QAXI_BUS_SUB2__u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_EMI_FAKE_ENGINE_0_APB_S_ASYNC__rx_clock_cg_en | RW | 1 | （本页无描述文本；接收时钟门控使能） |
| 0 | PERI_QAXI_BUS_SUB2__u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_EMI_FAKE_ENGINE_0_APB_S_ASYNC__error_flag_en | RW | 1 | 使能错误标志（Enables error flag）。控制超时计数器（Controls time-out counter） |

---

【PDF 第 325 页】

**寄存器：`PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_EMI_FAKE_ENGINE_1_APB_S_ASYNC_CTRL_0`**　地址：`1A09000C`　功能：PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_EMI_FAKE_ENGINE_1_APB_S_ASYNC 控制寄存器 0　复位值：`00000003`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_QAXI_BUS_SUB2__u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_EMI_FAKE_ENGINE_1_APB_S_ASYNC__rx_clock_cg_en | RW | 1 | （本页无描述文本；接收时钟门控使能） |
| 0 | PERI_QAXI_BUS_SUB2__u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_EMI_FAKE_ENGINE_1_APB_S_ASYNC__error_flag_en | RW | 1 | 使能错误标志（Enables error flag）。控制超时计数器（Controls time-out counter） |

---

【PDF 第 326 页】

**寄存器：`PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_BCRM_FMEM_PDN_APB_S_ASYNC_CTRL_0`**　地址：`1A090010`　功能：PERI_QAXI_BUS_SUB2_u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_BCRM_FMEM_PDN_APB_S_ASYNC 控制寄存器 0　复位值：`00000003`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 1 | PERI_QAXI_BUS_SUB2__u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_BCRM_FMEM_PDN_APB_S_ASYNC__rx_clock_cg_en | RW | 1 | （本页无描述文本；接收时钟门控使能） |
| 0 | PERI_QAXI_BUS_SUB2__u_lnk_PERI_QAXI_BUS_SUB2_SI17B_to_BCRM_FMEM_PDN_APB_S_ASYNC__error_flag_en | RW | 1 | 使能错误标志（Enables error flag）。控制超时计数器（Controls time-out counter） |

---

【PDF 第 327 页】

**寄存器：`PERI_QAXI_BUS_SUB2_u_SI12B_CTRL_0`**　地址：`1A090014`　功能：PERI_QAXI_BUS_SUB2_u_SI12B 控制寄存器 0　复位值：`00000004`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 2 | PERI_QAXI_BUS_SUB2__u_SI12B__enable_slv_err_resp | RW | 1 | （本页无描述文本；使能从错误响应） |
| 1:0 | PERI_QAXI_BUS_SUB2__u_SI12B__wfifo_threshold | RW | 0 | （本页无描述文本；写 FIFO 阈值） |

---

【PDF 第 328 页】

**寄存器：`PERI_QAXI_BUS_SUB2_u_SI17_CTRL_0`**　地址：`1A090018`　功能：PERI_QAXI_BUS_SUB2_u_SI17 控制寄存器 0　复位值：`0BFC03FF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 27 | PERI_QAXI_BUS_SUB2__u_SI17__enable_slv_err_resp | RW | 1 | （本页无描述文本；使能从错误响应） |
| 26 | PERI_QAXI_BUS_SUB2__u_SI17__ctrl_bypass | RW | 0 | （本页无描述文本；控制旁路） |
| 25:18 | PERI_QAXI_BUS_SUB2__u_SI17__way_en | RW | 1（全位） | （本页无描述文本；way 使能） |
| 17:10 | PERI_QAXI_BUS_SUB2__u_SI17__force_pready_high | RW | 0 | （本页无描述文本；强制 pready 为高） |
| 9 | PERI_QAXI_BUS_SUB2__u_SI17__ctrl_update_status | RO | 1 | （本页无描述文本；控制更新状态） |
| 8:1 | PERI_QAXI_BUS_SUB2__u_SI17__way_en_ready | RO | 1（全位） | （本页无描述文本；way 使能就绪） |
| 0 | PERI_QAXI_BUS_SUB2__u_SI17__s2p_idle | RO | 1 | 空闲信号（与输入时钟域同步，Idle signal (Synchronous to Input Clock Domain)） |

---

【PDF 第 329 页】

**寄存器：`PERI_QAXI_BUS_SUB2_u_SI17B_CTRL_0`**　地址：`1A09001C`　功能：PERI_QAXI_BUS_SUB2_u_SI17B 控制寄存器 0　复位值：`0BFC03FF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 27 | PERI_QAXI_BUS_SUB2__u_SI17B__enable_slv_err_resp | RW | 1 | （本页无描述文本；使能从错误响应） |
| 26 | PERI_QAXI_BUS_SUB2__u_SI17B__ctrl_bypass | RW | 0 | （本页无描述文本；控制旁路） |
| 25:18 | PERI_QAXI_BUS_SUB2__u_SI17B__way_en | RW | 1（全位） | （本页无描述文本；way 使能） |
| 17:10 | PERI_QAXI_BUS_SUB2__u_SI17B__force_pready_high | RW | 0 | （本页无描述文本；强制 pready 为高） |
| 9 | PERI_QAXI_BUS_SUB2__u_SI17B__ctrl_update_status | RO | 1 | （本页无描述文本；控制更新状态） |
| 8:1 | PERI_QAXI_BUS_SUB2__u_SI17B__way_en_ready | RO | 1（全位） | （本页无描述文本；way 使能就绪） |
| 0 | PERI_QAXI_BUS_SUB2__u_SI17B__s2p_idle | RO | 1 | 空闲信号（与输入时钟域同步，Idle signal (Synchronous to Input Clock Domain)） |

---

【PDF 第 330 页】

## 1.2 外部中断控制器（External Interrupt Controller）

### 1.2.1 寄存器定义（Register Definition）

模块名（Module name）：`ap_cirq_eint`　基地址（Base address）：`+0x1000_B000`

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1000B000 | EINT_STA0 | 32 | 外部中断状态寄存器 |
| 1000B004 | EINT_STA1 | 32 | 外部中断状态寄存器 |
| 1000B008 | EINT_STA2 | 32 | 外部中断状态寄存器 |
| 1000B040 | EINT_ACK0 | 32 | 外部中断应答（acknowledge）寄存器 |
| 1000B044 | EINT_ACK1 | 32 | 外部中断应答寄存器 |
| 1000B048 | EINT_ACK2 | 32 | 外部中断应答寄存器 |
| 1000B080 | EINT_MASK0 | 32 | 外部中断掩码（mask）寄存器 |
| 1000B084 | EINT_MASK1 | 32 | 外部中断掩码寄存器 |
| 1000B088 | EINT_MASK2 | 32 | 外部中断掩码寄存器 |
| 1000B0C0 | EINT_MASK_SET0 | 32 | 外部中断掩码置位（set）寄存器 |
| 1000B0C4 | EINT_MASK_SET1 | 32 | 外部中断掩码置位寄存器 |
| 1000B0C8 | EINT_MASK_SET2 | 32 | 外部中断掩码置位寄存器 |
| 1000B100 | EINT_MASK_CLR0 | 32 | 外部中断掩码清零（clear）寄存器 |
| 1000B104 | EINT_MASK_CLR1 | 32 | 外部中断掩码清零寄存器 |
| 1000B108 | EINT_MASK_CLR2 | 32 | 外部中断掩码清零寄存器 |
| 1000B140 | EINT_SENS0 | 32 | 外部中断灵敏度（sensitivity）寄存器 |
| 1000B144 | EINT_SENS1 | 32 | 外部中断灵敏度寄存器 |
| 1000B148 | EINT_SENS2 | 32 | 外部中断灵敏度寄存器 |
| 1000B180 | EINT_SENS_SET0 | 32 | 外部中断灵敏度置位寄存器 |
| 1000B184 | EINT_SENS_SET1 | 32 | 外部中断灵敏度置位寄存器 |
| 1000B188 | EINT_SENS_SET2 | 32 | 外部中断灵敏度置位寄存器 |
| 1000B1C0 | EINT_SENS_CLR0 | 32 | 外部中断灵敏度清零寄存器 |
| 1000B1C4 | EINT_SENS_CLR1 | 32 | 外部中断灵敏度清零寄存器 |
| 1000B1C8 | EINT_SENS_CLR2 | 32 | 外部中断灵敏度清零寄存器 |
| 1000B200 | EINT_SOFT0 | 32 | 软件中断（Software interrupt）寄存器 |
| 1000B204 | EINT_SOFT1 | 32 | 软件中断寄存器 |
| 1000B208 | EINT_SOFT2 | 32 | 软件中断寄存器 |
| 1000B240 | EINT_SOFT_SET0 | 32 | 软件中断置位寄存器 |
| 1000B244 | EINT_SOFT_SET1 | 32 | 软件中断置位寄存器 |
| 1000B248 | EINT_SOFT_SET2 | 32 | 软件中断置位寄存器 |
| 1000B280 | EINT_SOFT_CLR0 | 32 | 软件中断清零寄存器 |
| 1000B284 | EINT_SOFT_CLR1 | 32 | 软件中断清零寄存器 |
| 1000B288 | EINT_SOFT_CLR2 | 32 | 软件中断清零寄存器 |
| 1000B300 | EINT_POL0 | 32 | 外部中断极性（polarity）寄存器 |
| 1000B304 | EINT_POL1 | 32 | 外部中断极性寄存器 |
| 1000B308 | EINT_POL2 | 32 | 外部中断极性寄存器 |
| 1000B340 | EINT_POL_SET0 | 32 | 外部中断极性置位寄存器 |
| 1000B344 | EINT_POL_SET1 | 32 | 外部中断极性置位寄存器 |
| 1000B348 | EINT_POL_SET2 | 32 | 外部中断极性置位寄存器 |
| 1000B380 | EINT_POL_CLR0 | 32 | 外部中断极性清零寄存器 |
| 1000B384 | EINT_POL_CLR1 | 32 | 外部中断极性清零寄存器 |
| 1000B388 | EINT_POL_CLR2 | 32 | 外部中断极性清零寄存器 |
| 1000B400 | EINT_D0EN0 | 32 | 域 0（Domain 0）外部中断使能控制寄存器 |

> 说明：本页文本在 1000B400 处换页，后续寄存器位于下一页。

---

【PDF 第 331 页】

模块名（Module name）：`ap_cirq_eint`（寄存器列表继续）

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 1000B404 | EINT_D0EN1 | 32 | 域 0（Domain 0）外部中断使能控制寄存器 |
| 1000B408 | EINT_D0EN2 | 32 | 域 0 外部中断使能控制寄存器 |
| 1000B500 | EINT_DBNC_3_0 | 32 | 外部中断去抖（debounce）控制寄存器 |
| 1000B600 | EINT_DBNC_SET_3_0 | 32 | 外部中断去抖控制寄存器（置位） |
| 1000B700 | EINT_DBNC_CLR_3_0 | 32 | 外部中断去抖控制寄存器（清零） |
| 1000B800 | EINT_EVENT_MASK0 | 32 | 外部中断事件掩码寄存器 |
| 1000B840 | EINT_EVENT_MASK_SET0 | 32 | 外部中断事件掩码置位寄存器 |
| 1000B880 | EINT_EVENT_MASK_CLR0 | 32 | 外部中断事件掩码清零寄存器 |
| 1000B900 | DEINT_CON0 | 32 | 直连（Directly-coupled）EINT 控制寄存器 |
| 1000B940 | DEINT_SEL0 | 32 | 直连 EINT 选择寄存器 |
| 1000B980 | DEINT_SEL_SET0 | 32 | 直连 EINT 选择置位寄存器 |
| 1000B9C0 | DEINT_SEL_CLR0 | 32 | 直连 EINT 选择清零寄存器 |
| 1000B9F0 | EINT_EEVT | 32 | EINT 唤醒事件（wake-up event）状态寄存器 |
| 1000BA00 | EINT_RAW_STA0 | 32 | 外部中断原始（raw）状态寄存器 |
| 1000BA04 | EINT_RAW_STA1 | 32 | 外部中断原始状态寄存器 |
| 1000BA08 | EINT_RAW_STA2 | 32 | 外部中断原始状态寄存器 |
| 1000BC00 | EINT_SYNC_EN0 | 32 | 外部中断同步使能寄存器 |
| 1000BD00 | EINT_SYNC_EN_SET_0 | 32 | 外部中断同步使能置位寄存器 |
| 1000BE00 | EINT_SYNC_EN_CLR_0 | 32 | 外部中断同步使能清零寄存器 |
| 1000BF00 | FPGA_EMUL_0 | 32 | FPGA 仿真（emulation）寄存器 0 |
| 1000BB00 | SECURE_EINT_EN0 | 32 | 安全（Secure）EINT 使能 |
| 1000BB10 | SECURE_DIR_EINT_EN | 32 | 安全直连 EINT 使能 |
| 1000BB20 | DCM_ON | 32 | DCM 使能 |
| 1000BB30 | SECURE_STATUS | 32 | 安全状态（Secure status） |
| 1000BC20 | EINT_SYS_TIMER_LATCH_CTRL | 32 | EINT 系统定时器锁存（latch）控制 |
| 1000BC24 | EINT_SYS_TIMER_LATCH0_L | 32 | EINT 系统定时器锁存 0 - 低（low） |
| 1000BC28 | EINT_SYS_TIMER_LATCH0_H | 32 | EINT 系统定时器锁存 0 - 高（high） |
| 1000BC2C | EINT_SYS_TIMER_LATCH1_L | 32 | EINT 系统定时器锁存 1 - 低 |
| 1000BC30 | EINT_SYS_TIMER_LATCH1_H | 32 | EINT 系统定时器锁存 1 - 高 |
| 1000BC34 | EINT_SYS_TIMER_LATCH2_L | 32 | EINT 系统定时器锁存 2 - 低 |
| 1000BC38 | EINT_SYS_TIMER_LATCH2_H | 32 | EINT 系统定时器锁存 2 - 高 |
| 1000BD20 | EINT_SYS_TIMER_IRQ_SRC_SEL_0 | 32 | EINT 系统定时器 IRQ 源（SRC）选择 |
| 1000B504 | EINT_DBNC_7_4 | 32 | 外部中断去抖控制寄存器 |
| 1000B604 | EINT_DBNC_SET_7_4 | 32 | 外部中断去抖控制寄存器（置位） |
| 1000B704 | EINT_DBNC_CLR_7_4 | 32 | 外部中断去抖控制寄存器（清零） |
| 1000B508 | EINT_DBNC_B_8 | 32 | 外部中断去抖控制寄存器 |
| 1000B608 | EINT_DBNC_SET_B_8 | 32 | 外部中断去抖控制寄存器（置位） |
| 1000B708 | EINT_DBNC_CLR_B_8 | 32 | 外部中断去抖控制寄存器（清零） |
| 1000B50C | EINT_DBNC_F_C | 32 | 外部中断去抖控制寄存器 |
| 1000B60C | EINT_DBNC_SET_F_C | 32 | 外部中断去抖控制寄存器（置位） |
| 1000B70C | EINT_DBNC_CLR_F_C | 32 | 外部中断去抖控制寄存器（清零） |

> 提取说明：`EINT_SYS_TIMER_LATCH_CTRL` 与 `EINT_SYS_TIMER_IRQ_SRC_SEL_0` 的名称在文本中拆行，按语义还原。本页文本在 1000B70C 处换页，后续寄存器位于下一页。

---

【PDF 第 332 页】

**寄存器：`EINT_STA0`**　地址：`1000B000`　功能：外部中断状态寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_PEND | RO | 0 | 每个位指示对应的外部中断状态。读为 1 表示中断挂起（pending） |

**寄存器：`EINT_STA1`**　地址：`1000B004`　功能：外部中断状态寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_PEND | RO | 0 | 每个位指示对应的外部中断状态。读为 1 表示中断挂起（pending） |

---

【PDF 第 333 页】

**寄存器：`EINT_STA2`**　地址：`1000B008`　功能：外部中断状态寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_PEND | RO | 0 | 每个位指示对应的外部中断状态。读为 1 表示中断挂起（pending） |

**寄存器：`EINT_ACK0`**　地址：`1000B040`　功能：外部中断应答（acknowledge）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_ACK | WO | 0 | 写 1 到指定位以应答（acknowledge）对应的外部中断 |

---

【PDF 第 334 页】

**寄存器：`EINT_ACK1`**　地址：`1000B044`　功能：外部中断应答（acknowledge）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_ACK | WO | 0 | 写 1 到指定位以应答（acknowledge）对应的外部中断 |

**寄存器：`EINT_ACK2`**　地址：`1000B048`　功能：外部中断应答寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_ACK | WO | 0 | 写 1 到指定位以应答（acknowledge）对应的外部中断 |

---

【PDF 第 335 页】

**寄存器：`EINT_MASK0`**　地址：`1000B080`　功能：外部中断掩码（mask）寄存器　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_MASK | RO | 1（全位） | 外部中断掩码值 |

**寄存器：`EINT_MASK1`**　地址：`1000B084`　功能：外部中断掩码寄存器　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_MASK | RO | 1（全位） | 外部中断掩码值 |

---

【PDF 第 336 页】

**寄存器：`EINT_MASK2`**　地址：`1000B088`　功能：外部中断掩码（mask）寄存器　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_MASK | RO | 1（全位） | 外部中断掩码值 |

**寄存器：`EINT_MASK_SET0`**　地址：`1000B0C0`　功能：外部中断掩码置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_MASK_SET | WO | 0 | 写 1 到指定位以置位对应外部中断的掩码 |

---

【PDF 第 337 页】

**寄存器：`EINT_MASK_SET1`**　地址：`1000B0C4`　功能：外部中断掩码置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_MASK_SET | WO | 0 | 写 1 到指定位以置位对应外部中断的掩码 |

**寄存器：`EINT_MASK_SET2`**　地址：`1000B0C8`　功能：外部中断掩码置位寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_MASK_SET | WO | 0 | 写 1 到指定位以置位对应外部中断的掩码 |

---

【PDF 第 338 页】

**寄存器：`EINT_MASK_CLR0`**　地址：`1000B100`　功能：外部中断掩码清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_MASK_CLR | WO | 0 | 写 1 到指定位以清零对应外部中断的掩码 |

**寄存器：`EINT_MASK_CLR1`**　地址：`1000B104`　功能：外部中断掩码清零寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_MASK_CLR | WO | 0 | 写 1 到指定位以清零对应外部中断的掩码 |

---

【PDF 第 339 页】

**寄存器：`EINT_MASK_CLR2`**　地址：`1000B108`　功能：外部中断掩码清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_MASK_CLR | WO | 0 | 写 1 到指定位以清零对应外部中断的掩码 |

**寄存器：`EINT_SENS0`**　地址：`1000B140`　功能：外部中断灵敏度（sensitivity）寄存器　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SENS | RO | 1（全位） | 外部中断灵敏度值 |

---

【PDF 第 340 页】

**寄存器：`EINT_SENS1`**　地址：`1000B144`　功能：外部中断灵敏度（sensitivity）寄存器　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SENS | RO | 1（全位） | 外部中断灵敏度值 |

**寄存器：`EINT_SENS2`**　地址：`1000B148`　功能：外部中断灵敏度寄存器　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SENS | RO | 1（全位） | 外部中断灵敏度值 |

---

【PDF 第 341 页】

**寄存器：`EINT_SENS_SET0`**　地址：`1000B180`　功能：外部中断灵敏度置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SENS_SET | WO | 0 | 写 1 到指定位以置位对应外部中断的灵敏度 |

**寄存器：`EINT_SENS_SET1`**　地址：`1000B184`　功能：外部中断灵敏度置位寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SENS_SET | WO | 0 | 写 1 到指定位以置位对应外部中断的灵敏度 |

---

【PDF 第 342 页】

**寄存器：`EINT_SENS_SET2`**　地址：`1000B188`　功能：外部中断灵敏度置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SENS_SET | WO | 0 | 写 1 到指定位以置位对应外部中断的灵敏度 |

**寄存器：`EINT_SENS_CLR0`**　地址：`1000B1C0`　功能：外部中断灵敏度清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SENS_CLR | WO | 0 | 写 1 到指定位以清零对应外部中断的灵敏度 |

---

【PDF 第 343 页】

**寄存器：`EINT_SENS_CLR1`**　地址：`1000B1C4`　功能：外部中断灵敏度清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SENS_CLR | WO | 0 | 写 1 到指定位以清零对应外部中断的灵敏度 |

**寄存器：`EINT_SENS_CLR2`**　地址：`1000B1C8`　功能：外部中断灵敏度清零寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SENS_CLR | WO | 0 | 写 1 到指定位以清零对应外部中断的灵敏度 |

---

【PDF 第 344 页】

**寄存器：`EINT_SOFT0`**　地址：`1000B200`　功能：软件中断（Software interrupt）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SOFT | RO | 0 | 软件中断值 |

**寄存器：`EINT_SOFT1`**　地址：`1000B204`　功能：软件中断寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SOFT | RO | 0 | 软件中断值 |

---

【PDF 第 345 页】

**寄存器：`EINT_SOFT2`**　地址：`1000B208`　功能：软件中断（Software interrupt）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SOFT | RO | 0 | 软件中断值 |

**寄存器：`EINT_SOFT_SET0`**　地址：`1000B240`　功能：软件中断置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SOFT_SET | WO | 0 | 写 1 到指定位以置位对应的软件中断 |

---

【PDF 第 346 页】

**寄存器：`EINT_SOFT_SET1`**　地址：`1000B244`　功能：软件中断置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SOFT_SET | WO | 0 | 写 1 到指定位以置位对应的软件中断 |

**寄存器：`EINT_SOFT_SET2`**　地址：`1000B248`　功能：软件中断置位寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SOFT_SET | WO | 0 | 写 1 到指定位以置位对应的软件中断 |

---

【PDF 第 347 页】

**寄存器：`EINT_SOFT_CLR0`**　地址：`1000B280`　功能：软件中断清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SOFT_CLR | WO | 0 | 写 1 到指定位以清零对应的软件中断 |

**寄存器：`EINT_SOFT_CLR1`**　地址：`1000B284`　功能：软件中断清零寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SOFT_CLR | WO | 0 | 写 1 到指定位以清零对应的软件中断 |

---

【PDF 第 348 页】

**寄存器：`EINT_SOFT_CLR2`**　地址：`1000B288`　功能：软件中断清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_SOFT_CLR | WO | 0 | 写 1 到指定位以清零对应的软件中断 |

**寄存器：`EINT_POL0`**　地址：`1000B300`　功能：外部中断极性（polarity）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_POL | RO | 0 | 外部中断极性值 |

---

【PDF 第 349 页】

**寄存器：`EINT_POL1`**　地址：`1000B304`　功能：外部中断极性（polarity）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_POL | RO | 0 | 外部中断极性值 |

**寄存器：`EINT_POL2`**　地址：`1000B308`　功能：外部中断极性寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_POL | RO | 0 | 外部中断极性值 |

---

【PDF 第 350 页】

**寄存器：`EINT_POL_SET0`**　地址：`1000B340`　功能：外部中断极性置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_POL_SET | WO | 0 | 写 1 到指定位以置位对应外部中断的极性 |

**寄存器：`EINT_POL_SET1`**　地址：`1000B344`　功能：外部中断极性置位寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_POL_SET | WO | 0 | 写 1 到指定位以置位对应外部中断的极性 |

---

【PDF 第 351 页】

**寄存器：`EINT_POL_SET2`**　地址：`1000B348`　功能：外部中断极性置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_POL_SET | WO | 0 | 写 1 到指定位以置位对应外部中断的极性 |

**寄存器：`EINT_POL_CLR0`**　地址：`1000B380`　功能：外部中断极性清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_POL_CLR | WO | 0 | 写 1 到指定位以清零对应外部中断的极性 |

---

【PDF 第 352 页】

**寄存器：`EINT_POL_CLR1`**　地址：`1000B384`　功能：外部中断极性清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_POL_CLR | WO | 0 | 写 1 到指定位以清零对应外部中断的极性 |

**寄存器：`EINT_POL_CLR2`**　地址：`1000B388`　功能：外部中断极性清零寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_POL_CLR | WO | 0 | 写 1 到指定位以清零对应外部中断的极性 |

---

【PDF 第 353 页】

**寄存器：`EINT_D0EN0`**　地址：`1000B400`　功能：域 0（Domain 0）外部中断使能控制寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_D0EN | RW | 0 | 写 1 到指定位以使能域 0 中对应的软件外部中断 |

**寄存器：`EINT_D0EN1`**　地址：`1000B404`　功能：域 0 外部中断使能控制寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_D0EN | RW | 0 | 写 1 到指定位以使能域 0 中对应的软件外部中断 |

---

【PDF 第 354 页】

**寄存器：`EINT_D0EN2`**　地址：`1000B408`　功能：域 0（Domain 0）外部中断使能控制寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_D0EN | RW | 0 | 写 1 到指定位以使能域 0 中对应的软件外部中断 |

---

【PDF 第 355 页】

**寄存器：`EINT_DBNC_3_0`**　地址：`1000B500`　功能：外部中断去抖（debounce）控制寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:28 | DBNC_SETTING3 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 25 | DBNC_RST3 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 24 | EN3 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 23:20 | DBNC_SETTING2 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms |

> 说明：本页文本在 `DBNC_SETTING2` 的描述中途截断（PDF 页面换页），其余位（DBNC_RST2/EN2/DBNC_SETTING1/DBNC_RST1/EN1/DBNC_SETTING0/DBNC_RST0/EN0）的描述位于下一页。位图可见位 19:16 为 DBNC_RST2/EN2、15:12 为 DBNC_SETTING1、9 为 DBNC_RST1、8 为 EN1、7:4 为 DBNC_SETTING0、位 1 为 DBNC_RST0、位 0 为 EN0（RO，复位 0）。

---

【PDF 第 356 页】

**寄存器：`EINT_DBNC_3_0`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 23:20 | DBNC_SETTING2 | RO | 0 | （接上页）0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 17 | DBNC_RST2 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 16 | EN2 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 15:12 | DBNC_SETTING1 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 9 | DBNC_RST1 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 8 | EN1 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 7:4 | DBNC_SETTING0 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms |

> 说明：本页文本在 `DBNC_SETTING0` 的描述中途截断（PDF 页面换页），位 1（DBNC_RST0）、位 0（EN0）的描述位于下一页。

---

【PDF 第 357 页】

**寄存器：`EINT_DBNC_3_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:4 | DBNC_SETTING0 | RO | 0 | （接上页）0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 1 | DBNC_RST0 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 0 | EN0 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |

---

【PDF 第 358 页】

**寄存器：`EINT_DBNC_SET_3_0`**　地址：`1000B600`　功能：外部中断去抖（debounce）控制寄存器（置位版）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:28 | DBNC_SETTING_SET3 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 25 | DBNC_RST_SET3 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 24 | EN_SET3 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 23:20 | DBNC_SETTING_SET2 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms |

> 说明：本页文本在 `DBNC_SETTING_SET2` 的描述中途截断（PDF 页面换页），其余位的描述位于下一页（结构与 `EINT_DBNC_3_0` 相同，后缀 SET、类型 WO）。

---

【PDF 第 359 页】

**寄存器：`EINT_DBNC_SET_3_0`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 23:20 | DBNC_SETTING_SET2 | WO | 0 | （接上页）0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 17 | DBNC_RST_SET2 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 16 | EN_SET2 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 15:12 | DBNC_SETTING_SET1 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 9 | DBNC_RST_SET1 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 8 | EN_SET1 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 7:4 | DBNC_SETTING_SET0 | WO | 0 | 去抖设置（Debounce setting） |

> 说明：本页文本在 `DBNC_SETTING_SET0` 的描述处换页，位 1（DBNC_RST_SET0）、位 0（EN_SET0）的描述位于下一页。

---

【PDF 第 360 页】

**寄存器：`EINT_DBNC_SET_3_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:4 | DBNC_SETTING_SET0 | WO | 0 | （接上页）0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 1 | DBNC_RST_SET0 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 0 | EN_SET0 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |

---

【PDF 第 361 页】

**寄存器：`EINT_DBNC_CLR_3_0`**　地址：`1000B700`　功能：外部中断去抖（debounce）控制寄存器（清零版）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:28 | DBNC_SETTING_CLR_CLR3 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 25 | DBNC_RST3 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 24 | EN_CLR3 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 23:20 | DBNC_SETTING_CLR_CLR2 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms |

> 说明：本页文本在 `DBNC_SETTING_CLR_CLR2` 的描述中途截断（PDF 页面换页），其余位的描述位于下一页（结构与 `EINT_DBNC_SET_3_0` 相同，后缀 CLR）。位名中 CLR 重复（如 DBNC_SETTING_CLR_CLR3）系原 PDF 原文如此。

---

【PDF 第 362 页】

**寄存器：`EINT_DBNC_CLR_3_0`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 23:20 | DBNC_SETTING_CLR_CLR2 | WO | 0 | （接上页）0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 17 | DBNC_RST2 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 16 | EN_CLR2 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 15:12 | DBNC_SETTING_CLR_CLR1 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 9 | DBNC_RST1 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 8 | EN_CLR1 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 7:4 | DBNC_SETTING_CLR_CLR0 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms |

> 说明：本页文本在 `DBNC_SETTING_CLR_CLR0` 的描述中途截断（PDF 页面换页），位 1（DBNC_RST0）、位 0（EN_CLR0）的描述位于下一页。

---

【PDF 第 363 页】

**寄存器：`EINT_DBNC_CLR_3_0`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:4 | DBNC_SETTING_CLR_CLR0 | WO | 0 | （接上页）0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 1 | DBNC_RST0 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 0 | EN_CLR0 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |

**寄存器：`EINT_EVENT_MASK0`**　地址：`1000B800`　功能：外部中断事件掩码（event mask）寄存器　复位值：`FFFFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_EVENT_MASK | RO | 1（全位） | 外部中断事件掩码值 |

---

【PDF 第 364 页】

**寄存器：`EINT_EVENT_MASK_SET0`**　地址：`1000B840`　功能：外部中断事件掩码置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_EVENT_MASK_SET | WO | 0 | 写 1 到指定位以置位对应外部中断的事件掩码 |

**寄存器：`EINT_EVENT_MASK_CLR0`**　地址：`1000B880`　功能：外部中断事件掩码清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_EVENT_MASK_CLR | WO | 0 | 写 1 到任一位以清零对应外部中断的事件掩码 |

---

【PDF 第 365 页】

**寄存器：`DEINT_CON0`**　地址：`1000B900`　功能：直连（Directly-coupled）EINT 控制寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 3:0 | DEINT_CON | RW | 0 | 控制直连（Directly-coupled）EINT。0：禁用；1：使能 |

**寄存器：`DEINT_SEL0`**　地址：`1000B940`　功能：直连 EINT 选择寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:24 | DEINT_SEL3 | RO | 0 | 选择直连（Directly-coupled）EINT3。#：EINT 编号 |
| 23:16 | DEINT_SEL2 | RO | 0 | 选择直连 EINT2。#：EINT 编号 |
| 15:8 | DEINT_SEL1 | RO | 0 | 选择直连 EINT1。#：EINT 编号 |
| 7:0 | DEINT_SEL0 | RO | 0 | 选择直连 EINT0。#：EINT 编号 |

---

【PDF 第 366 页】

**寄存器：`DEINT_SEL_SET0`**　地址：`1000B980`　功能：直连（Directly-coupled）EINT 选择置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:24 | DEINT_SEL3 | WO | 0 | 设置直连 EINT3 选择。#：EINT 编号 |
| 23:16 | DEINT_SEL2 | WO | 0 | 设置直连 EINT2 选择。#：EINT 编号 |
| 15:8 | DEINT_SEL1 | WO | 0 | 设置直连 EINT1 选择。#：EINT 编号 |
| 7:0 | DEINT_SEL0 | WO | 0 | 设置直连 EINT0 选择。#：EINT 编号 |

---

【PDF 第 367 页】

**寄存器：`DEINT_SEL_CLR0`**　地址：`1000B9C0`　功能：直连（Directly-coupled）EINT 选择清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:24 | DEINT_SEL3 | WO | 0 | 清除直连 EINT3 选择。#：EINT 编号 |
| 23:16 | DEINT_SEL2 | WO | 0 | 清除直连 EINT2 选择。#：EINT 编号 |
| 15:8 | DEINT_SEL1 | WO | 0 | 清除直连 EINT1 选择。#：EINT 编号 |
| 7:0 | DEINT_SEL0 | WO | 0 | 清除直连 EINT0 选择。#：EINT 编号 |

---

【PDF 第 368 页】

**寄存器：`EINT_EEVT`**　地址：`1000B9F0`　功能：EINT 唤醒事件（wake-up event）状态寄存器　复位值：`00000001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | EINT_EEVT | RO | 1 | EINT 唤醒事件状态 |

**寄存器：`EINT_RAW_STA0`**　地址：`1000BA00`　功能：外部中断原始（raw）状态寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_RAW_PEND | RO | 0 | 每个位指示对应的外部中断状态。读为 1 表示中断挂起（pending），无论是否被掩码（masked） |

---

【PDF 第 369 页】

**寄存器：`EINT_RAW_STA1`**　地址：`1000BA04`　功能：外部中断原始（raw）状态寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_RAW_PEND | RO | 0 | 每个位指示对应的外部中断状态。读为 1 表示中断挂起（pending），无论是否被掩码（masked） |

**寄存器：`EINT_RAW_STA2`**　地址：`1000BA08`　功能：外部中断原始状态寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | EINT_RAW_PEND | RO | 0 | 每个位指示对应的外部中断状态。读为 1 表示中断挂起（pending），无论是否被掩码（masked） |

---

【PDF 第 370 页】

**寄存器：`EINT_SYNC_EN0`**　地址：`1000BC00`　功能：外部中断同步使能（sync enable）寄存器　复位值：`03FFFFFF`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | SYNC_EN0 | RO | 03FFFFFF | 外部中断同步使能。如果该寄存器为 0，表示无法接收中断。位 Y 控制 y\*4+3:y\*4 的 EINT。0：禁用同步；1：使能同步 |

**寄存器：`EINT_SYNC_EN_SET_0`**　地址：`1000BD00`　功能：外部中断同步使能置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | SYNC_EN_SET_0 | WO | 0 | 将 EN0 置为 1。0：禁用；1：使能 |

---

【PDF 第 371 页】

**寄存器：`EINT_SYNC_EN_CLR_0`**　地址：`1000BE00`　功能：外部中断同步使能清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | SYNC_EN_CLR_0 | WO | 0 | 将 EN0 置为 1（描述文本与 SET 版相同，原 PDF 如此）。0：禁用；1：使能 |

**寄存器：`FPGA_EMUL_0`**　地址：`1000BF00`　功能：FPGA 仿真（emulation）寄存器 0　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | FPGA_EMUL | RW | 0 | 仿真 IO 焊盘（Emulates IO pads） |

---

【PDF 第 372 页】

**寄存器：`SECURE_EINT_EN0`**　地址：`1000BB00`　功能：安全（Secure）EINT 使能　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | secure_en | RW | 0 | 控制 EINT 15 至 0 是否处于安全路径（secure path） |

**寄存器：`SECURE_DIR_EINT_EN`**　地址：`1000BB10`　功能：安全直连（Secure direct）EINT 使能　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 3:0 | direct_secure_en | RW | 0 | 控制直连 IRQ 3 至 0 是否处于安全路径（secure path） |

---

【PDF 第 373 页】

**寄存器：`DCM_ON`**　地址：`1000BB20`　功能：DCM 使能　复位值：`00000001`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 0 | dcm_on | RW | 1 | 使能 DCM |

**寄存器：`SECURE_STATUS`**　地址：`1000BB30`　功能：安全状态（Secure status）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | secure_status | RO | 0 | 与状态（status）含义相同。仅在使能安全 EINT 且发生中断时为 1 |

---

【PDF 第 374 页】

**寄存器：`EINT_SYS_TIMER_LATCH_CTRL`**　地址：`1000BC20`　功能：EINT 系统定时器锁存（latch）控制　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 23:16 | SYS_TIMER_LATCH_CTRL2 | RW | 0 | 选择要锁存为锁存 2（latch 2）的 EINT |
| 15:8 | SYS_TIMER_LATCH_CTRL1 | RW | 0 | 选择要锁存为锁存 1（latch 1）的 EINT |
| 7:0 | SYS_TIMER_LATCH_CTRL0 | RW | 0 | 选择要锁存为锁存 0（latch 0）的 EINT |

**寄存器：`EINT_SYS_TIMER_LATCH0_L`**　地址：`1000BC24`　功能：EINT 系统定时器锁存 0 - 低（low）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | SYS_TIMER_LATCH0_L | RO | 0 | 锁存 0 最低有效位（Latch 0 LSB） |

---

【PDF 第 375 页】

**寄存器：`EINT_SYS_TIMER_LATCH0_H`**　地址：`1000BC28`　功能：EINT 系统定时器锁存 0 - 高（high）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | SYS_TIMER_LATCH0_H | RO | 0 | 锁存 0 最高有效位（Latch 0 MSB） |

**寄存器：`EINT_SYS_TIMER_LATCH1_L`**　地址：`1000BC2C`　功能：EINT 系统定时器锁存 1 - 低（low）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | SYS_TIMER_LATCH1_L | RO | 0 | 锁存 1 最低有效位（Latch 1 LSB） |

**寄存器：`EINT_SYS_TIMER_LATCH1_H`**　地址：`1000BC30`　功能：EINT 系统定时器锁存 1 - 高（high）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | SYS_TIMER_LATCH1_H | RO | 0 | 锁存 1 最高有效位（Latch 1 MSB） |

---

【PDF 第 376 页】

**寄存器：`EINT_SYS_TIMER_LATCH2_L`**　地址：`1000BC34`　功能：EINT 系统定时器锁存 2 - 低（low）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | SYS_TIMER_LATCH2_L | RO | 0 | 锁存 2 最低有效位（Latch 2 LSB） |

**寄存器：`EINT_SYS_TIMER_LATCH2_H`**　地址：`1000BC38`　功能：EINT 系统定时器锁存 2 - 高（high）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | SYS_TIMER_LATCH2_H | RO | 0 | 锁存 2 最高有效位（Latch 2 MSB） |

---

【PDF 第 377 页】

**寄存器：`EINT_SYS_TIMER_IRQ_SRC_SEL_0`**　地址：`1000BD20`　功能：EINT 系统定时器 IRQ 源（SRC）选择　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | SYS_TIMER_IRQ_SRC_SEL | RW | 0 | 配置锁存系统定时器时 EINT 为电平（level）或边沿（edge）。0：电平；1：边沿 |

---

【PDF 第 378 页】

**寄存器：`EINT_DBNC_7_4`**　地址：`1000B504`　功能：外部中断去抖（debounce）控制寄存器（对应 EINT 7-4）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:28 | DBNC_SETTING3 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 25 | DBNC_RST3 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 24 | EN3 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 23:20 | DBNC_SETTING2 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms |

> 说明：本页文本在 `DBNC_SETTING2` 的描述中途截断（PDF 页面换页），其余位的描述位于下一页。本寄存器位布局与 `EINT_DBNC_3_0` 完全相同（对应 EINT 7-4 的去抖控制）。

---

【PDF 第 379 页】

**寄存器：`EINT_DBNC_7_4`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 23:20 | DBNC_SETTING2 | RO | 0 | （接上页）0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 17 | DBNC_RST2 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 16 | EN2 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 15:12 | DBNC_SETTING1 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 9 | DBNC_RST1 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 8 | EN1 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 7:4 | DBNC_SETTING0 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms |

> 说明：本页文本在 `DBNC_SETTING0` 的描述中途截断（PDF 页面换页），位 1（DBNC_RST0）、位 0（EN0）的描述位于下一页。

---

【PDF 第 380 页】

**寄存器：`EINT_DBNC_7_4`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:4 | DBNC_SETTING0 | RO | 0 | （接上页）0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 1 | DBNC_RST0 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 0 | EN0 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |

---

【PDF 第 381 页】

**寄存器：`EINT_DBNC_SET_7_4`**　地址：`1000B604`　功能：外部中断去抖（debounce）控制寄存器（置位版，对应 EINT 7-4）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:28 | DBNC_SETTING_SET3 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 25 | DBNC_RST_SET3 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 24 | EN_SET3 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 23:20 | DBNC_SETTING_SET2 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms |

> 说明：本页文本在 `DBNC_SETTING_SET2` 的描述中途截断（PDF 页面换页），其余位的描述位于下一页（结构与 `EINT_DBNC_SET_3_0` 完全相同）。

---

【PDF 第 382 页】

**寄存器：`EINT_DBNC_SET_7_4`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 23:20 | DBNC_SETTING_SET2 | WO | 0 | （接上页）0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 17 | DBNC_RST_SET2 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 16 | EN_SET2 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 15:12 | DBNC_SETTING_SET1 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 9 | DBNC_RST_SET1 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 8 | EN_SET1 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 7:4 | DBNC_SETTING_SET0 | WO | 0 | 去抖设置（Debounce setting） |

> 说明：本页文本在 `DBNC_SETTING_SET0` 的描述处换页，位 1（DBNC_RST_SET0）、位 0（EN_SET0）的描述位于下一页。

---

【PDF 第 383 页】

**寄存器：`EINT_DBNC_SET_7_4`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:4 | DBNC_SETTING_SET0 | WO | 0 | （接上页）0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 1 | DBNC_RST_SET0 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 0 | EN_SET0 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |

---

【PDF 第 384 页】

**寄存器：`EINT_DBNC_CLR_7_4`**　地址：`1000B704`　功能：外部中断去抖（debounce）控制寄存器（清零版，对应 EINT 7-4）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:28 | DBNC_SETTING_CLR_CLR3 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 25 | DBNC_RST3 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 24 | EN_CLR3 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 23:20 | DBNC_SETTING_CLR_CLR2 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms |

> 说明：本页文本在 `DBNC_SETTING_CLR_CLR2` 的描述中途截断（PDF 页面换页），其余位的描述位于下一页（结构与 `EINT_DBNC_CLR_3_0` 完全相同）。

---

【PDF 第 385 页】

**寄存器：`EINT_DBNC_CLR_7_4`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 23:20 | DBNC_SETTING_CLR_CLR2 | WO | 0 | （接上页）0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 17 | DBNC_RST2 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 16 | EN_CLR2 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 15:12 | DBNC_SETTING_CLR_CLR1 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 9 | DBNC_RST1 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 8 | EN_CLR1 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 7:4 | DBNC_SETTING_CLR_CLR0 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms |

> 说明：本页文本在 `DBNC_SETTING_CLR_CLR0` 的描述中途截断（PDF 页面换页），位 1（DBNC_RST0）、位 0（EN_CLR0）的描述位于下一页。

---

【PDF 第 386 页】

**寄存器：`EINT_DBNC_CLR_7_4`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:4 | DBNC_SETTING_CLR_CLR0 | WO | 0 | （接上页）0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 1 | DBNC_RST0 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 0 | EN_CLR0 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |

---

【PDF 第 387 页】

**寄存器：`EINT_DBNC_B_8`**　地址：`1000B508`　功能：外部中断去抖（debounce）控制寄存器（对应 EINT B-8）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:28 | DBNC_SETTING3 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 25 | DBNC_RST3 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 24 | EN3 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 23:20 | DBNC_SETTING2 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms |

> 说明：本页文本在 `DBNC_SETTING2` 的描述中途截断（PDF 页面换页），其余位的描述位于下一页（位布局与 `EINT_DBNC_3_0` 相同）。

---

【PDF 第 388 页】

**寄存器：`EINT_DBNC_B_8`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 23:20 | DBNC_SETTING2 | RO | 0 | （接上页）0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 17 | DBNC_RST2 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 16 | EN2 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 15:12 | DBNC_SETTING1 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 9 | DBNC_RST1 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 8 | EN1 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 7:4 | DBNC_SETTING0 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms |

> 说明：本页文本在 `DBNC_SETTING0` 的描述中途截断（PDF 页面换页），位 1（DBNC_RST0）、位 0（EN0）的描述位于下一页。

---

【PDF 第 389 页】

**寄存器：`EINT_DBNC_B_8`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:4 | DBNC_SETTING0 | RO | 0 | （接上页）0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 1 | DBNC_RST0 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 0 | EN0 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |

---

【PDF 第 390 页】

**寄存器：`EINT_DBNC_SET_B_8`**　地址：`1000B608`　功能：外部中断去抖（debounce）控制寄存器（置位版，对应 EINT B-8）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:28 | DBNC_SETTING_SET3 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 25 | DBNC_RST_SET3 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 24 | EN_SET3 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 23:20 | DBNC_SETTING_SET2 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms |

> 说明：本页文本在 `DBNC_SETTING_SET2` 的描述中途截断（PDF 页面换页），其余位的描述位于下一页（结构与 `EINT_DBNC_SET_3_0` 相同）。

---

【PDF 第 391 页】

**寄存器：`EINT_DBNC_SET_B_8`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 23:20 | DBNC_SETTING_SET2 | WO | 0 | （接上页）0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 17 | DBNC_RST_SET2 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 16 | EN_SET2 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 15:12 | DBNC_SETTING_SET1 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 9 | DBNC_RST_SET1 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 8 | EN_SET1 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 7:4 | DBNC_SETTING_SET0 | WO | 0 | 去抖设置（Debounce setting） |

> 说明：本页文本在 `DBNC_SETTING_SET0` 的描述处换页，位 1（DBNC_RST_SET0）、位 0（EN_SET0）的描述位于下一页。

---

【PDF 第 392 页】

**寄存器：`EINT_DBNC_SET_B_8`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:4 | DBNC_SETTING_SET0 | WO | 0 | （接上页）0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 1 | DBNC_RST_SET0 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 0 | EN_SET0 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |

---

【PDF 第 393 页】

**寄存器：`EINT_DBNC_CLR_B_8`**　地址：`1000B708`　功能：外部中断去抖（debounce）控制寄存器（清零版，对应 EINT B-8）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:28 | DBNC_SETTING_CLR_CLR3 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 25 | DBNC_RST3 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 24 | EN_CLR3 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 23:20 | DBNC_SETTING_CLR_CLR2 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms |

> 说明：本页文本在 `DBNC_SETTING_CLR_CLR2` 的描述中途截断（PDF 页面换页），其余位的描述位于下一页（结构与 `EINT_DBNC_CLR_3_0` 相同）。

---

【PDF 第 394 页】

**寄存器：`EINT_DBNC_CLR_B_8`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 23:20 | DBNC_SETTING_CLR_CLR2 | WO | 0 | （接上页）0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 17 | DBNC_RST2 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 16 | EN_CLR2 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 15:12 | DBNC_SETTING_CLR_CLR1 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 9 | DBNC_RST1 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 8 | EN_CLR1 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 7:4 | DBNC_SETTING_CLR_CLR0 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms |

> 说明：本页文本在 `DBNC_SETTING_CLR_CLR0` 的描述中途截断（PDF 页面换页），位 1（DBNC_RST0）、位 0（EN_CLR0）的描述位于下一页。

---

【PDF 第 395 页】

**寄存器：`EINT_DBNC_CLR_B_8`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:4 | DBNC_SETTING_CLR_CLR0 | WO | 0 | （接上页）0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 1 | DBNC_RST0 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 0 | EN_CLR0 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |

---

【PDF 第 396 页】

**寄存器：`EINT_DBNC_F_C`**　地址：`1000B50C`　功能：外部中断去抖（debounce）控制寄存器（对应 EINT F-C）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:28 | DBNC_SETTING3 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 25 | DBNC_RST3 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 24 | EN3 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 23:20 | DBNC_SETTING2 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms |

> 说明：本页文本在 `DBNC_SETTING2` 的描述中途截断（PDF 页面换页），其余位的描述位于下一页（位布局与 `EINT_DBNC_3_0` 相同）。

---

【PDF 第 397 页】

**寄存器：`EINT_DBNC_F_C`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 23:20 | DBNC_SETTING2 | RO | 0 | （接上页）0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 17 | DBNC_RST2 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 16 | EN2 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 15:12 | DBNC_SETTING1 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 9 | DBNC_RST1 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 8 | EN1 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 7:4 | DBNC_SETTING0 | RO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms |

> 说明：本页文本在 `DBNC_SETTING0` 的描述中途截断（PDF 页面换页），位 1（DBNC_RST0）、位 0（EN0）的描述位于下一页。

---

【PDF 第 398 页】

**寄存器：`EINT_DBNC_F_C`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:4 | DBNC_SETTING0 | RO | 0 | （接上页）0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 1 | DBNC_RST0 | RO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 0 | EN0 | RO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |

---

【PDF 第 399 页】

**寄存器：`EINT_DBNC_SET_F_C`**　地址：`1000B60C`　功能：外部中断去抖（debounce）控制寄存器（置位版，对应 EINT F-C）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:28 | DBNC_SETTING_SET3 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 25 | DBNC_RST_SET3 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 24 | EN_SET3 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 23:20 | DBNC_SETTING_SET2 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms |

> 说明：本页文本在 `DBNC_SETTING_SET2` 的描述中途截断（PDF 页面换页），其余位的描述位于下一页（结构与 `EINT_DBNC_SET_3_0` 相同）。

---

【PDF 第 400 页】

**寄存器：`EINT_DBNC_SET_F_C`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 23:20 | DBNC_SETTING_SET2 | WO | 0 | （接上页）0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 17 | DBNC_RST_SET2 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 16 | EN_SET2 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 15:12 | DBNC_SETTING_SET1 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 9 | DBNC_RST_SET1 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 8 | EN_SET1 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 7:4 | DBNC_SETTING_SET0 | WO | 0 | 去抖设置（Debounce setting） |

> 说明：本页文本在 `DBNC_SETTING_SET0` 的描述处换页，位 1（DBNC_RST_SET0）、位 0（EN_SET0）的描述位于下一页。

---

【PDF 第 401 页】

**寄存器：`EINT_DBNC_SET_F_C`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:4 | DBNC_SETTING_SET0 | WO | 0 | （接上页）0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 1 | DBNC_RST_SET0 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 0 | EN_SET0 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |

---

【PDF 第 402 页】

**寄存器：`EINT_DBNC_CLR_F_C`**　地址：`1000B70C`　功能：外部中断去抖（debounce）控制寄存器（清零版，对应 EINT F-C）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:28 | DBNC_SETTING_CLR_CLR3 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 25 | DBNC_RST3 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 24 | EN_CLR3 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 23:20 | DBNC_SETTING_CLR_CLR2 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms |

> 说明：本页文本在 `DBNC_SETTING_CLR_CLR2` 的描述中途截断（PDF 页面换页），其余位的描述位于下一页（结构与 `EINT_DBNC_CLR_3_0` 相同）。

---

【PDF 第 403 页】

**寄存器：`EINT_DBNC_CLR_F_C`**（接上一页，位描述继续）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 23:20 | DBNC_SETTING_CLR_CLR2 | WO | 0 | （接上页）0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 17 | DBNC_RST2 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 16 | EN_CLR2 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 15:12 | DBNC_SETTING_CLR_CLR1 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms；0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 9 | DBNC_RST1 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 8 | EN_CLR1 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |
| 7:4 | DBNC_SETTING_CLR_CLR0 | WO | 0 | 去抖设置（Debounce setting）。0000：0.125 ms |

> 说明：本页文本在 `DBNC_SETTING_CLR_CLR0` 的描述中途截断（PDF 页面换页），位 1（DBNC_RST0）、位 0（EN_CLR0）的描述位于下一页。

---

【PDF 第 404 页】

**寄存器：`EINT_DBNC_CLR_F_C`**（接上一页，位描述结尾）

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 7:4 | DBNC_SETTING_CLR_CLR0 | WO | 0 | （接上页）0001：0.25 ms；0010：0.5 ms；0011：1 ms；0100：16 ms；0101：32 ms；0110：64 ms；0111：128 ms；1000：256 ms；1001：512 ms；其他值：0.5 ms |
| 1 | DBNC_RST0 | WO | 0 | 复位去抖计数器（Resets debounce counter）。0：负（Negative）；1：正（Positive） |
| 0 | EN_CLR0 | WO | 0 | 使能去抖功能（Enables debounce function）。0：禁用；1：使能 |

---

【PDF 第 405 页】

## 1.3 系统中断控制器（System Interrupt Controller）

### 1.3.1 寄存器定义（Register Definition）

模块名（Module name）：`sys_cirq`　基地址（Base address）：`+0x1020_4000`

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 10204000 | CIRQ_STA0 | 32 | 系统 CIRQ 状态寄存器 |
| 10204004 | CIRQ_STA1 | 32 | 系统 CIRQ 状态寄存器 |
| 10204008 | CIRQ_STA2 | 32 | 系统 CIRQ 状态寄存器 |
| 1020400C | CIRQ_STA3 | 32 | 系统 CIRQ 状态寄存器 |
| 10204010 | CIRQ_STA4 | 32 | 系统 CIRQ 状态寄存器 |
| 10204014 | CIRQ_STA5 | 32 | 系统 CIRQ 状态寄存器 |
| 10204018 | CIRQ_STA6 | 32 | 系统 CIRQ 状态寄存器 |
| 1020401C | CIRQ_STA7 | 32 | 系统 CIRQ 状态寄存器 |
| 10204080 | CIRQ_ACK0 | 32 | 系统 CIRQ 应答（acknowledge）寄存器 |
| 10204084 | CIRQ_ACK1 | 32 | 系统 CIRQ 应答寄存器 |
| 10204088 | CIRQ_ACK2 | 32 | 系统 CIRQ 应答寄存器 |
| 1020408C | CIRQ_ACK3 | 32 | 系统 CIRQ 应答寄存器 |
| 10204090 | CIRQ_ACK4 | 32 | 系统 CIRQ 应答寄存器 |
| 10204094 | CIRQ_ACK5 | 32 | 系统 CIRQ 应答寄存器 |
| 10204098 | CIRQ_ACK6 | 32 | 系统 CIRQ 应答寄存器 |
| 1020409C | CIRQ_ACK7 | 32 | 系统 CIRQ 应答寄存器 |
| 10204100 | CIRQ_MASK0 | 32 | 系统 CIRQ 掩码（mask）寄存器 |
| 10204104 | CIRQ_MASK1 | 32 | 系统 CIRQ 掩码寄存器 |
| 10204108 | CIRQ_MASK2 | 32 | 系统 CIRQ 掩码寄存器 |
| 1020410C | CIRQ_MASK3 | 32 | 系统 CIRQ 掩码寄存器 |
| 10204110 | CIRQ_MASK4 | 32 | 系统 CIRQ 掩码寄存器 |
| 10204114 | CIRQ_MASK5 | 32 | 系统 CIRQ 掩码寄存器 |
| 10204118 | CIRQ_MASK6 | 32 | 系统 CIRQ 掩码寄存器 |
| 1020411C | CIRQ_MASK7 | 32 | 系统 CIRQ 掩码寄存器 |
| 10204180 | CIRQ_MASK_SET0 | 32 | 系统 CIRQ 掩码置位（set）寄存器 |
| 10204184 | CIRQ_MASK_SET1 | 32 | 系统 CIRQ 掩码置位寄存器 |
| 10204188 | CIRQ_MASK_SET2 | 32 | 系统 CIRQ 掩码置位寄存器 |
| 1020418C | CIRQ_MASK_SET3 | 32 | 系统 CIRQ 掩码置位寄存器 |
| 10204190 | CIRQ_MASK_SET4 | 32 | 系统 CIRQ 掩码置位寄存器 |
| 10204194 | CIRQ_MASK_SET5 | 32 | 系统 CIRQ 掩码置位寄存器 |
| 10204198 | CIRQ_MASK_SET6 | 32 | 系统 CIRQ 掩码置位寄存器 |
| 1020419C | CIRQ_MASK_SET7 | 32 | 系统 CIRQ 掩码置位寄存器 |
| 10204200 | CIRQ_MASK_CLR0 | 32 | 系统 CIRQ 掩码清零（clear）寄存器（原文功能列写为 "mask set register"，疑为原 PDF 复制错误） |
| 10204204 | CIRQ_MASK_CLR1 | 32 | 系统 CIRQ 掩码清零寄存器（原文功能列写为 "mask set register"，疑为原 PDF 复制错误） |
| 10204208 | CIRQ_MASK_CLR2 | 32 | 系统 CIRQ 掩码清零寄存器（同上） |
| 1020420C | CIRQ_MASK_CLR3 | 32 | 系统 CIRQ 掩码清零寄存器（同上） |
| 10204210 | CIRQ_MASK_CLR4 | 32 | 系统 CIRQ 掩码清零寄存器（同上） |
| 10204214 | CIRQ_MASK_CLR5 | 32 | 系统 CIRQ 掩码清零寄存器（同上） |
| 10204218 | CIRQ_MASK_CLR6 | 32 | 系统 CIRQ 掩码清零寄存器（同上） |
| 1020421C | CIRQ_MASK_CLR7 | 32 | 系统 CIRQ 掩码清零寄存器（同上） |
| 10204280 | CIRQ_SENS0 | 32 | 系统 CIRQ 灵敏度（sensitivity）寄存器 |
| 10204284 | CIRQ_SENS1 | 32 | 系统 CIRQ 灵敏度寄存器 |
| 10204288 | CIRQ_SENS2 | 32 | 系统 CIRQ 灵敏度寄存器 |
| 1020428C | CIRQ_SENS3 | 32 | 系统 CIRQ 灵敏度寄存器 |

> 说明：本页文本在 1020428C 处换页，后续寄存器位于下一页。

---

【PDF 第 406 页】

模块名（Module name）：`sys_cirq`（寄存器列表继续）

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 10204290 | CIRQ_SENS4 | 32 | 系统 CIRQ 灵敏度（sensitivity）寄存器 |
| 10204294 | CIRQ_SENS5 | 32 | 系统 CIRQ 灵敏度寄存器 |
| 10204298 | CIRQ_SENS6 | 32 | 系统 CIRQ 灵敏度寄存器 |
| 1020429C | CIRQ_SENS7 | 32 | 系统 CIRQ 灵敏度寄存器 |
| 10204300 | CIRQ_SENS_SET0 | 32 | 系统 CIRQ 灵敏度置位（set）寄存器 |
| 10204304 | CIRQ_SENS_SET1 | 32 | 系统 CIRQ 灵敏度置位寄存器 |
| 10204308 | CIRQ_SENS_SET2 | 32 | 系统 CIRQ 灵敏度置位寄存器 |
| 1020430C | CIRQ_SENS_SET3 | 32 | 系统 CIRQ 灵敏度置位寄存器 |
| 10204310 | CIRQ_SENS_SET4 | 32 | 系统 CIRQ 灵敏度置位寄存器 |
| 10204314 | CIRQ_SENS_SET5 | 32 | 系统 CIRQ 灵敏度置位寄存器 |
| 10204318 | CIRQ_SENS_SET6 | 32 | 系统 CIRQ 灵敏度置位寄存器 |
| 1020431C | CIRQ_SENS_SET7 | 32 | 系统 CIRQ 灵敏度置位寄存器 |
| 10204380 | CIRQ_SENS_CLR0 | 32 | 系统 CIRQ 灵敏度清零（clear）寄存器 |
| 10204384 | CIRQ_SENS_CLR1 | 32 | 系统 CIRQ 灵敏度清零寄存器 |
| 10204388 | CIRQ_SENS_CLR2 | 32 | 系统 CIRQ 灵敏度清零寄存器 |
| 1020438C | CIRQ_SENS_CLR3 | 32 | 系统 CIRQ 灵敏度清零寄存器 |
| 10204390 | CIRQ_SENS_CLR4 | 32 | 系统 CIRQ 灵敏度清零寄存器 |
| 10204394 | CIRQ_SENS_CLR5 | 32 | 系统 CIRQ 灵敏度清零寄存器 |
| 10204398 | CIRQ_SENS_CLR6 | 32 | 系统 CIRQ 灵敏度清零寄存器 |
| 1020439C | CIRQ_SENS_CLR7 | 32 | 系统 CIRQ 灵敏度清零寄存器 |
| 10204400 | CIRQ_POL0 | 32 | 外部中断极性（polarity）寄存器（原文功能列如此，疑为原 PDF 复制错误，应为系统 CIRQ 极性） |
| 10204404 | CIRQ_POL1 | 32 | 外部中断极性寄存器（同上） |
| 10204408 | CIRQ_POL2 | 32 | 外部中断极性寄存器（同上） |
| 1020440C | CIRQ_POL3 | 32 | 外部中断极性寄存器（同上） |
| 10204410 | CIRQ_POL4 | 32 | 外部中断极性寄存器（同上） |
| 10204414 | CIRQ_POL5 | 32 | 外部中断极性寄存器（同上） |
| 10204418 | CIRQ_POL6 | 32 | 外部中断极性寄存器（同上） |
| 1020441C | CIRQ_POL7 | 32 | 外部中断极性寄存器（同上） |
| 10204480 | CIRQ_POL_SET0 | 32 | 外部中断极性置位（set）寄存器（同上） |
| 10204484 | CIRQ_POL_SET1 | 32 | 外部中断极性置位寄存器（同上） |
| 10204488 | CIRQ_POL_SET2 | 32 | 外部中断极性置位寄存器（同上） |
| 1020448C | CIRQ_POL_SET3 | 32 | 外部中断极性置位寄存器（同上） |
| 10204490 | CIRQ_POL_SET4 | 32 | 外部中断极性置位寄存器（同上） |
| 10204494 | CIRQ_POL_SET5 | 32 | 外部中断极性置位寄存器（同上） |
| 10204498 | CIRQ_POL_SET6 | 32 | 外部中断极性置位寄存器（同上） |
| 1020449C | CIRQ_POL_SET7 | 32 | 外部中断极性置位寄存器（同上） |
| 10204500 | CIRQ_POL_CLR0 | 32 | 外部中断极性清零（clear）寄存器（同上） |
| 10204504 | CIRQ_POL_CLR1 | 32 | 外部中断极性清零寄存器（同上） |
| 10204508 | CIRQ_POL_CLR2 | 32 | 外部中断极性清零寄存器（同上） |
| 1020450C | CIRQ_POL_CLR3 | 32 | 外部中断极性清零寄存器（同上） |
| 10204510 | CIRQ_POL_CLR4 | 32 | 外部中断极性清零寄存器（同上） |
| 10204514 | CIRQ_POL_CLR5 | 32 | 外部中断极性清零寄存器（同上） |
| 10204518 | CIRQ_POL_CLR6 | 32 | 外部中断极性清零寄存器（同上） |
| 1020451C | CIRQ_POL_CLR7 | 32 | 外部中断极性清零寄存器（同上） |
| 10204600 | CIRQ_CON | 32 | 系统 CIRQ 控制寄存器 |
| 10204604 | CIRQ_VERSION | 32 | SYS_CIRQ 的 IP 版本 |
| 10204608 | CIRQ_EDGE_OFLW | 32 | （本页无功能描述，原 PDF 为空） |
| 1020460C | CIRQ_DEFCONF | 32 | 延迟功能（Defer function）控制寄存器 |
| 10204680 | CIRQ_GROP00 | 32 | 中断的定时器组（Timer group）设置 |

> 说明：本页文本在 10204680 处换页，后续寄存器位于下一页。

---

【PDF 第 407 页】

模块名（Module name）：`sys_cirq`（寄存器列表继续）

| 地址（Address） | 名称（Name） | 位宽（Width） | 寄存器功能（Register Function） |
|---|---|---|---|
| 10204684 | CIRQ_GROP01 | 32 | 中断的定时器组（Timer group）设置 |
| 10204688 | CIRQ_GROP02 | 32 | 中断的定时器组设置 |
| 1020468C | CIRQ_GROP03 | 32 | 中断的定时器组设置 |
| 10204690 | CIRQ_GROP04 | 32 | 中断的定时器组设置 |
| 10204694 | CIRQ_GROP05 | 32 | 中断的定时器组设置 |
| 10204698 | CIRQ_GROP06 | 32 | 中断的定时器组设置 |
| 1020469C | CIRQ_GROP07 | 32 | 中断的定时器组设置 |
| 102046A0 | CIRQ_GROP08 | 32 | 中断的定时器组设置 |
| 102046A4 | CIRQ_GROP09 | 32 | 中断的定时器组设置 |
| 102046A8 | CIRQ_GROP10 | 32 | 中断的定时器组设置 |
| 102046AC | CIRQ_GROP11 | 32 | 中断的定时器组设置 |
| 102046B0 | CIRQ_GROP12 | 32 | 中断的定时器组设置 |
| 102046B4 | CIRQ_GROP13 | 32 | 中断的定时器组设置 |
| 102046B8 | CIRQ_GROP14 | 32 | 中断的定时器组设置 |
| 102046BC | CIRQ_GROP15 | 32 | 中断的定时器组设置 |
| 102046C0 | CIRQ_GROP16 | 32 | 中断的定时器组设置 |
| 102046C4 | CIRQ_GROP17 | 32 | 中断的定时器组设置 |
| 102046C8 | CIRQ_GROP18 | 32 | 中断的定时器组设置 |
| 102046CC | CIRQ_GROP19 | 32 | 中断的定时器组设置 |
| 102046D0 | CIRQ_GROP20 | 32 | 中断的定时器组设置 |
| 102046D4 | CIRQ_GROP21 | 32 | 中断的定时器组设置 |
| 102046D8 | CIRQ_GROP22 | 32 | 中断的定时器组设置 |
| 102046DC | CIRQ_GROP23 | 32 | 中断的定时器组设置 |
| 102046E0 | CIRQ_GROP24 | 32 | 中断的定时器组设置 |
| 102046E4 | CIRQ_GROP25 | 32 | 中断的定时器组设置 |
| 102046E8 | CIRQ_GROP26 | 32 | 中断的定时器组设置 |
| 102046EC | CIRQ_GROP27 | 32 | 中断的定时器组设置 |
| 102046F0 | CIRQ_GROP28 | 32 | 中断的定时器组设置 |
| 102046F4 | CIRQ_GROP29 | 32 | 中断的定时器组设置 |
| 102046F8 | CIRQ_GROP30 | 32 | 中断的定时器组设置 |
| 102046FC | CIRQ_GROP31 | 32 | 中断的定时器组设置 |
| 10204700 | CIRQ_GROP32 | 32 | 中断的定时器组设置 |
| 10204704 | CIRQ_GROP33 | 32 | 中断的定时器组设置 |
| 10204708 | CIRQ_GROP34 | 32 | 中断的定时器组设置 |
| 10204880 | LATCH_OF_CIRQ_STATUS_NEXT0 | 32 | CIRQ_STATUS_NEXT 的锁存（Latch of CORQ_STATUS_NEXT，原文描述如此，疑为 CORQ 拼写错误，应为 CIRQ） |
| 10204884 | LATCH_OF_CIRQ_STATUS_NEXT1 | 32 | 同上 |
| 10204888 | LATCH_OF_CIRQ_STATUS_NEXT2 | 32 | 同上 |
| 1020488C | LATCH_OF_CIRQ_STATUS_NEXT3 | 32 | 同上 |
| 10204890 | LATCH_OF_CIRQ_STATUS_NEXT4 | 32 | 同上 |
| 10204894 | LATCH_OF_CIRQ_STATUS_NEXT5 | 32 | 同上 |
| 10204898 | LATCH_OF_CIRQ_STATUS_NEXT6 | 32 | 同上 |
| 1020489C | LATCH_OF_CIRQ_STATUS_NEXT7 | 32 | 同上 |

> 提取说明：`LATCH_OF_CIRQ_STATUS_NEXT0-7` 的名称与功能列在文本中拆行，按语义还原；功能描述中的 "CORQ_STATUS_NEXT" 疑为原 PDF 拼写错误（应为 CIRQ）。本页文本在 1020489C 处换页，后续寄存器位于下一页。

---

【PDF 第 408 页】

**寄存器：`CIRQ_STA0`**　地址：`10204000`　功能：系统 CIRQ 状态寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_STA0 | RO | 0 | 读为 1 表示对应的系统 CIRQ 挂起（pending） |

**寄存器：`CIRQ_STA1`**　地址：`10204004`　功能：系统 CIRQ 状态寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_STA1 | RO | 0 | 读为 1 表示对应的系统 CIRQ 挂起（pending） |

**寄存器：`CIRQ_STA2`**　地址：`10204008`　功能：系统 CIRQ 状态寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_STA2 | RO | 0 | 读为 1 表示对应的系统 CIRQ 挂起（pending） |

---

【PDF 第 409 页】

**寄存器：`CIRQ_STA3`**　地址：`1020400C`　功能：系统 CIRQ 状态寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_STA3 | RO | 0 | 读为 1 表示对应的系统 CIRQ 挂起（pending） |

**寄存器：`CIRQ_STA4`**　地址：`10204010`　功能：系统 CIRQ 状态寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_STA4 | RO | 0 | 读为 1 表示对应的系统 CIRQ 挂起（pending） |

---

【PDF 第 410 页】

**寄存器：`CIRQ_STA5`**　地址：`10204014`　功能：系统 CIRQ 状态寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_STA5 | RO | 0 | 读为 1 表示对应的系统 CIRQ 挂起（pending） |

**寄存器：`CIRQ_STA6`**　地址：`10204018`　功能：系统 CIRQ 状态寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_STA6 | RO | 0 | 读为 1 表示对应的系统 CIRQ 挂起（pending） |

---

【PDF 第 411 页】

**寄存器：`CIRQ_STA7`**　地址：`1020401C`　功能：系统 CIRQ 状态寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | CIRQ_STA7 | RO | 0 | 读为 1 表示对应的系统 CIRQ 挂起（pending）。注：本寄存器仅 16 位有效（位 31:16 无定义，原 PDF 如此） |

**寄存器：`CIRQ_ACK0`**　地址：`10204080`　功能：系统 CIRQ 应答（acknowledge）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_ACK0 | WO | 0 | 写 1 到指定位以应答（acknowledge）对应的系统 CIRQ |

---

【PDF 第 412 页】

**寄存器：`CIRQ_ACK1`**　地址：`10204084`　功能：系统 CIRQ 应答（acknowledge）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_ACK1 | WO | 0 | 写 1 到指定位以应答（acknowledge）对应的系统 CIRQ |

**寄存器：`CIRQ_ACK2`**　地址：`10204088`　功能：系统 CIRQ 应答寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_ACK2 | WO | 0 | 写 1 到指定位以应答（acknowledge）对应的系统 CIRQ |

---

【PDF 第 413 页】

**寄存器：`CIRQ_ACK3`**　地址：`1020408C`　功能：系统 CIRQ 应答（acknowledge）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_ACK3 | WO | 0 | 写 1 到指定位以应答（acknowledge）对应的系统 CIRQ |

**寄存器：`CIRQ_ACK4`**　地址：`10204090`　功能：系统 CIRQ 应答寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_ACK4 | WO | 0 | 写 1 到指定位以应答（acknowledge）对应的系统 CIRQ |

---

【PDF 第 414 页】

**寄存器：`CIRQ_ACK5`**　地址：`10204094`　功能：系统 CIRQ 应答（acknowledge）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_ACK5 | WO | 0 | 写 1 到指定位以应答（acknowledge）对应的系统 CIRQ |

**寄存器：`CIRQ_ACK6`**　地址：`10204098`　功能：系统 CIRQ 应答寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_ACK6 | WO | 0 | 写 1 到指定位以应答（acknowledge）对应的系统 CIRQ |

---

【PDF 第 415 页】

**寄存器：`CIRQ_ACK7`**　地址：`1020409C`　功能：系统 CIRQ 应答（acknowledge）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | CIRQ_ACK7 | WO | 0 | 写 1 到指定位以应答（acknowledge）对应的系统 CIRQ。注：本寄存器仅 16 位有效（位 31:16 无定义，原 PDF 如此） |

**寄存器：`CIRQ_MASK0`**　地址：`10204100`　功能：系统 CIRQ 掩码（mask）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK0 | RO | 0 | 系统 CIRQ 掩码值 |

---

【PDF 第 416 页】

**寄存器：`CIRQ_MASK1`**　地址：`10204104`　功能：系统 CIRQ 掩码（mask）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK1 | RO | 0 | 系统 CIRQ 掩码值 |

**寄存器：`CIRQ_MASK2`**　地址：`10204108`　功能：系统 CIRQ 掩码寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK2 | RO | 0 | 系统 CIRQ 掩码值 |

---

【PDF 第 417 页】

**寄存器：`CIRQ_MASK3`**　地址：`1020410C`　功能：系统 CIRQ 掩码（mask）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK3 | RO | 0 | 系统 CIRQ 掩码值 |

**寄存器：`CIRQ_MASK4`**　地址：`10204110`　功能：系统 CIRQ 掩码寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK4 | RO | 0 | 系统 CIRQ 掩码值 |

---

【PDF 第 418 页】

**寄存器：`CIRQ_MASK5`**　地址：`10204114`　功能：系统 CIRQ 掩码（mask）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK5 | RO | 0 | 系统 CIRQ 掩码值 |

**寄存器：`CIRQ_MASK6`**　地址：`10204118`　功能：系统 CIRQ 掩码寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK6 | RO | 0 | 系统 CIRQ 掩码值 |

---

【PDF 第 419 页】

**寄存器：`CIRQ_MASK7`**　地址：`1020411C`　功能：系统 CIRQ 掩码（mask）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | CIRQ_MASK7 | RO | 0 | 系统 CIRQ 掩码值。注：本寄存器仅 16 位有效（位 31:16 无定义，原 PDF 如此） |

**寄存器：`CIRQ_MASK_SET0`**　地址：`10204180`　功能：系统 CIRQ 掩码置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK_SET0 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的掩码 |

---

【PDF 第 420 页】

**寄存器：`CIRQ_MASK_SET1`**　地址：`10204184`　功能：系统 CIRQ 掩码置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK_SET1 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的掩码 |

**寄存器：`CIRQ_MASK_SET2`**　地址：`10204188`　功能：系统 CIRQ 掩码置位寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK_SET2 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的掩码 |

---

【PDF 第 421 页】

**寄存器：`CIRQ_MASK_SET3`**　地址：`1020418C`　功能：系统 CIRQ 掩码置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK_SET3 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的掩码 |

**寄存器：`CIRQ_MASK_SET4`**　地址：`10204190`　功能：系统 CIRQ 掩码置位寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK_SET4 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的掩码 |

---

【PDF 第 422 页】

**寄存器：`CIRQ_MASK_SET5`**　地址：`10204194`　功能：系统 CIRQ 掩码置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK_SET5 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的掩码 |

**寄存器：`CIRQ_MASK_SET6`**　地址：`10204198`　功能：系统 CIRQ 掩码置位寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK_SET6 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的掩码 |

---

【PDF 第 423 页】

**寄存器：`CIRQ_MASK_SET7`**　地址：`1020419C`　功能：系统 CIRQ 掩码置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | CIRQ_MASK_SET7 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的掩码。注：本寄存器仅 16 位有效（位 31:16 无定义，原 PDF 如此） |

**寄存器：`CIRQ_MASK_CLR0`**　地址：`10204200`　功能：系统 CIRQ 掩码清零（clear）寄存器（原文功能列写为 "mask set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK_CLR0 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的掩码 |

---

【PDF 第 424 页】

**寄存器：`CIRQ_MASK_CLR1`**　地址：`10204204`　功能：系统 CIRQ 掩码清零（clear）寄存器（原文功能列写为 "mask set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK_CLR1 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的掩码 |

**寄存器：`CIRQ_MASK_CLR2`**　地址：`10204208`　功能：系统 CIRQ 掩码清零寄存器（原文功能列写为 "mask set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK_CLR2 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的掩码 |

---

【PDF 第 425 页】

**寄存器：`CIRQ_MASK_CLR3`**　地址：`1020420C`　功能：系统 CIRQ 掩码清零（clear）寄存器（原文功能列写为 "mask set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK_CLR3 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的掩码 |

**寄存器：`CIRQ_MASK_CLR4`**　地址：`10204210`　功能：系统 CIRQ 掩码清零寄存器（原文功能列写为 "mask set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK_CLR4 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的掩码 |

---

【PDF 第 426 页】

**寄存器：`CIRQ_MASK_CLR5`**　地址：`10204214`　功能：系统 CIRQ 掩码清零（clear）寄存器（原文功能列写为 "mask set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK_CLR5 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的掩码 |

**寄存器：`CIRQ_MASK_CLR6`**　地址：`10204218`　功能：系统 CIRQ 掩码清零寄存器（原文功能列写为 "mask set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_MASK_CLR6 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的掩码 |

---

【PDF 第 427 页】

**寄存器：`CIRQ_MASK_CLR7`**　地址：`1020421C`　功能：系统 CIRQ 掩码清零（clear）寄存器（原文功能列写为 "mask set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | CIRQ_MASK_CLR7 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的掩码。注：本寄存器仅 16 位有效（位 31:16 无定义，原 PDF 如此） |

**寄存器：`CIRQ_SENS0`**　地址：`10204280`　功能：系统 CIRQ 灵敏度（sensitivity）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS0 | RO | 0 | 系统 CIRQ 灵敏度值 |

---

【PDF 第 428 页】

**寄存器：`CIRQ_SENS1`**　地址：`10204284`　功能：系统 CIRQ 灵敏度（sensitivity）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS1 | RO | 0 | 系统 CIRQ 灵敏度值 |

**寄存器：`CIRQ_SENS2`**　地址：`10204288`　功能：系统 CIRQ 灵敏度寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS2 | RO | 0 | 系统 CIRQ 灵敏度值 |

---

【PDF 第 429 页】

**寄存器：`CIRQ_SENS3`**　地址：`1020428C`　功能：系统 CIRQ 灵敏度（sensitivity）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS3 | RO | 0 | 系统 CIRQ 灵敏度值 |

**寄存器：`CIRQ_SENS4`**　地址：`10204290`　功能：系统 CIRQ 灵敏度寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS4 | RO | 0 | 系统 CIRQ 灵敏度值 |

---

【PDF 第 430 页】

**寄存器：`CIRQ_SENS5`**　地址：`10204294`　功能：系统 CIRQ 灵敏度（sensitivity）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS5 | RO | 0 | 系统 CIRQ 灵敏度值 |

**寄存器：`CIRQ_SENS6`**　地址：`10204298`　功能：系统 CIRQ 灵敏度寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS6 | RO | 0 | 系统 CIRQ 灵敏度值 |

---

【PDF 第 431 页】

**寄存器：`CIRQ_SENS7`**　地址：`1020429C`　功能：系统 CIRQ 灵敏度（sensitivity）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | CIRQ_SENS7 | RO | 0 | 系统 CIRQ 灵敏度值。注：本寄存器仅 16 位有效（位 31:16 无定义，原 PDF 如此） |

**寄存器：`CIRQ_SENS_SET0`**　地址：`10204300`　功能：系统 CIRQ 灵敏度置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS_SET0 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的灵敏度 |

---

【PDF 第 432 页】

**寄存器：`CIRQ_SENS_SET1`**　地址：`10204304`　功能：系统 CIRQ 灵敏度置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS_SET1 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的灵敏度 |

**寄存器：`CIRQ_SENS_SET2`**　地址：`10204308`　功能：系统 CIRQ 灵敏度置位寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS_SET2 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的灵敏度 |

---

【PDF 第 433 页】

**寄存器：`CIRQ_SENS_SET3`**　地址：`1020430C`　功能：系统 CIRQ 灵敏度置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS_SET3 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的灵敏度 |

**寄存器：`CIRQ_SENS_SET4`**　地址：`10204310`　功能：系统 CIRQ 灵敏度置位寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS_SET4 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的灵敏度 |

---

【PDF 第 434 页】

**寄存器：`CIRQ_SENS_SET5`**　地址：`10204314`　功能：系统 CIRQ 灵敏度置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS_SET5 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的灵敏度 |

**寄存器：`CIRQ_SENS_SET6`**　地址：`10204318`　功能：系统 CIRQ 灵敏度置位寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS_SET6 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的灵敏度 |

---

【PDF 第 435 页】

**寄存器：`CIRQ_SENS_SET7`**　地址：`1020431C`　功能：系统 CIRQ 灵敏度置位（set）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | CIRQ_SENS_SET7 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的灵敏度。注：本寄存器仅 16 位有效（位 31:16 无定义，原 PDF 如此） |

**寄存器：`CIRQ_SENS_CLR0`**　地址：`10204380`　功能：系统 CIRQ 灵敏度清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS_CLR0 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的灵敏度 |

---

【PDF 第 436 页】

**寄存器：`CIRQ_SENS_CLR1`**　地址：`10204384`　功能：系统 CIRQ 灵敏度清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS_CLR1 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的灵敏度 |

**寄存器：`CIRQ_SENS_CLR2`**　地址：`10204388`　功能：系统 CIRQ 灵敏度清零寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS_CLR2 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的灵敏度 |

---

【PDF 第 437 页】

**寄存器：`CIRQ_SENS_CLR3`**　地址：`1020438C`　功能：系统 CIRQ 灵敏度清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS_CLR3 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的灵敏度 |

**寄存器：`CIRQ_SENS_CLR4`**　地址：`10204390`　功能：系统 CIRQ 灵敏度清零寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS_CLR4 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的灵敏度 |

---

【PDF 第 438 页】

**寄存器：`CIRQ_SENS_CLR5`**　地址：`10204394`　功能：系统 CIRQ 灵敏度清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS_CLR5 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的灵敏度 |

**寄存器：`CIRQ_SENS_CLR6`**　地址：`10204398`　功能：系统 CIRQ 灵敏度清零寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_SENS_CLR6 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的灵敏度 |

---

【PDF 第 439 页】

**寄存器：`CIRQ_SENS_CLR7`**　地址：`1020439C`　功能：系统 CIRQ 灵敏度清零（clear）寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | CIRQ_SENS_CLR7 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的灵敏度。注：本寄存器仅 16 位有效（位 31:16 无定义，原 PDF 如此） |

**寄存器：`CIRQ_POL0`**　地址：`10204400`　功能：系统 CIRQ 极性（polarity）寄存器（原文功能列写为 "External interrupt polarity register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL0 | RO | 0 | 系统 CIRQ 极性值 |

---

【PDF 第 440 页】

**寄存器：`CIRQ_POL1`**　地址：`10204404`　功能：系统 CIRQ 极性（polarity）寄存器（原文功能列写为 "External interrupt polarity register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL1 | RO | 0 | 系统 CIRQ 极性值 |

**寄存器：`CIRQ_POL2`**　地址：`10204408`　功能：系统 CIRQ 极性寄存器（原文功能列写为 "External interrupt polarity register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL2 | RO | 0 | 系统 CIRQ 极性值 |

---

【PDF 第 441 页】

**寄存器：`CIRQ_POL3`**　地址：`1020440C`　功能：系统 CIRQ 极性（polarity）寄存器（原文功能列写为 "External interrupt polarity register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL3 | RO | 0 | 系统 CIRQ 极性值 |

**寄存器：`CIRQ_POL4`**　地址：`10204410`　功能：系统 CIRQ 极性寄存器（原文功能列写为 "External interrupt polarity register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL4 | RO | 0 | 系统 CIRQ 极性值 |

---

【PDF 第 442 页】

**寄存器：`CIRQ_POL5`**　地址：`10204414`　功能：系统 CIRQ 极性（polarity）寄存器（原文功能列写为 "External interrupt polarity register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL5 | RO | 0 | 系统 CIRQ 极性值 |

**寄存器：`CIRQ_POL6`**　地址：`10204418`　功能：系统 CIRQ 极性寄存器（原文功能列写为 "External interrupt polarity register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL6 | RO | 0 | 系统 CIRQ 极性值 |

---

【PDF 第 443 页】

**寄存器：`CIRQ_POL7`**　地址：`1020441C`　功能：系统 CIRQ 极性（polarity）寄存器（原文功能列写为 "External interrupt polarity register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | CIRQ_POL7 | RO | 0 | 系统 CIRQ 极性值。注：本寄存器仅 16 位有效（位 31:16 无定义，原 PDF 如此） |

**寄存器：`CIRQ_POL_SET0`**　地址：`10204480`　功能：系统 CIRQ 极性置位（set）寄存器（原文功能列写为 "External interrupt polarity set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL_SET0 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的极性 |

---

【PDF 第 444 页】

**寄存器：`CIRQ_POL_SET1`**　地址：`10204484`　功能：系统 CIRQ 极性置位（set）寄存器（原文功能列写为 "External interrupt polarity set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL_SET1 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的极性 |

**寄存器：`CIRQ_POL_SET2`**　地址：`10204488`　功能：系统 CIRQ 极性置位寄存器（原文功能列写为 "External interrupt polarity set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL_SET2 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的极性 |

---

【PDF 第 445 页】

**寄存器：`CIRQ_POL_SET3`**　地址：`1020448C`　功能：系统 CIRQ 极性置位（set）寄存器（原文功能列写为 "External interrupt polarity set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL_SET3 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的极性 |

**寄存器：`CIRQ_POL_SET4`**　地址：`10204490`　功能：系统 CIRQ 极性置位寄存器（原文功能列写为 "External interrupt polarity set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL_SET4 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的极性 |

---

【PDF 第 446 页】

**寄存器：`CIRQ_POL_SET5`**　地址：`10204494`　功能：系统 CIRQ 极性置位（set）寄存器（原文功能列写为 "External interrupt polarity set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL_SET5 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的极性 |

**寄存器：`CIRQ_POL_SET6`**　地址：`10204498`　功能：系统 CIRQ 极性置位寄存器（原文功能列写为 "External interrupt polarity set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL_SET6 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的极性 |

---

【PDF 第 447 页】

**寄存器：`CIRQ_POL_SET7`**　地址：`1020449C`　功能：系统 CIRQ 极性置位（set）寄存器（原文功能列写为 "External interrupt polarity set register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | CIRQ_POL_SET7 | WO | 0 | 写 1 到指定位以置位对应系统 CIRQ 的极性。注：本寄存器仅 16 位有效（位 31:16 无定义，原 PDF 如此） |

**寄存器：`CIRQ_POL_CLR0`**　地址：`10204500`　功能：系统 CIRQ 极性清零（clear）寄存器（原文功能列写为 "External interrupt polarity clear register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL_CLR0 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的极性 |

---

【PDF 第 448 页】

**寄存器：`CIRQ_POL_CLR1`**　地址：`10204504`　功能：系统 CIRQ 极性清零（clear）寄存器（原文功能列写为 "External interrupt polarity clear register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL_CLR1 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的极性 |

**寄存器：`CIRQ_POL_CLR2`**　地址：`10204508`　功能：系统 CIRQ 极性清零寄存器（原文功能列写为 "External interrupt polarity clear register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL_CLR2 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的极性 |

---

【PDF 第 449 页】

**寄存器：`CIRQ_POL_CLR3`**　地址：`1020450C`　功能：系统 CIRQ 极性清零（clear）寄存器（原文功能列写为 "External interrupt polarity clear register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL_CLR3 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的极性 |

**寄存器：`CIRQ_POL_CLR4`**　地址：`10204510`　功能：系统 CIRQ 极性清零寄存器（原文功能列写为 "External interrupt polarity clear register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL_CLR4 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的极性 |

---

【PDF 第 450 页】

**寄存器：`CIRQ_POL_CLR5`**　地址：`10204514`　功能：系统 CIRQ 极性清零（clear）寄存器（原文功能列写为 "External interrupt polarity clear register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL_CLR5 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的极性 |

**寄存器：`CIRQ_POL_CLR6`**　地址：`10204518`　功能：系统 CIRQ 极性清零寄存器（原文功能列写为 "External interrupt polarity clear register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_POL_CLR6 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的极性 |

---

【PDF 第 451 页】

**寄存器：`CIRQ_POL_CLR7`**　地址：`1020451C`　功能：系统 CIRQ 极性清零（clear）寄存器（原文功能列写为 "External interrupt polarity clear register"，疑为原 PDF 复制错误）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | CIRQ_POL_CLR7 | WO | 0 | 写 1 到指定位以清零对应系统 CIRQ 的极性。注：本寄存器仅 16 位有效（位 31:16 无定义，原 PDF 如此） |

**寄存器：`CIRQ_CON`**　地址：`10204600`　功能：系统 CIRQ 控制寄存器　复位值：`80100170`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31 | CIRQ_EVENT_B | RO | 1 | 指示 sys_cirq_irq_b 被触发（triggered） |
| 20 | SW_RESET_B | WO | 1 | 软件复位（Software resets）CIRQ_POL、CIRQ_SENS 和 CIRQ_MASK |
| 16:12 | CIRQ_WIDTH_CNT | RO | 0 | 冲刷（flush）后 CIRQ 的第 N 个额外周期（extra cycle） |
| 8:4 | CIRQ_WIDTH_EXTEND | RW | 1 | 冲刷（flush）后 CIRQ 所需的额外周期（extra cycles）数 |
| 3 | CIRQ_FLUSH_BUSY | RO | 1 | 指示冲刷（flush）正在被服务（serviced）中 |
| 2 | CIRQ_FLUSH | WO | 0 | 冲刷（Flushes）挂起的中断 |
| 1 | CIRQ_EDGE_ONLY | RW | 0 | 设置仅边沿（edge-only）模式。仅记录边沿触发（edge-triggered）的中断 |
| 0 | CIRQ_EN | RW | 0 | 系统 CIRQ 控制器的使能位（Enable bit） |

---

【PDF 第 452 页】

**寄存器：`CIRQ_VERSION`**　地址：`10204604`　功能：SYS_CIRQ 的 IP 版本　复位值：`00000200`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 15:0 | CIRQ_VERSION | RO | 0x200 | SYS_CIRQ 的硬件版本（Hardware version） |

**寄存器：`CIRQ_EDGE_OFLW`**　地址：`10204608`　功能：（列表页无功能描述）　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 31:0 | CIRQ_EDGE_OFLW | RO | 0 | （本页无描述文本；位名语义为边沿（edge）溢出（overflow）） |

---

【PDF 第 453 页】

**寄存器：`CIRQ_DEFCONF`**　地址：`1020460C`　功能：延迟功能（Defer function）控制寄存器　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 2 | DIS_CIRQ_IRQ | RW | 0 | 0：使能；1：禁用 |
| 1 | DIS_CIRQ_EVENT_B | RW | 0 | 0：使能；1：禁用 |
| 0 | CIRQ_BUS_SEL | RW | 0 | 0：原始总线（Org bus）；1：延迟总线（Defer bus） |

---

【PDF 第 454 页】

**寄存器：`CIRQ_GROP00`**　地址：`10204680`　功能：中断的定时器组（Timer group）设置　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 30:28 | CIRQ_GRP_INT7 | RW | 0 | 组 0（Group 0） |
| 26:24 | CIRQ_GRP_INT6 | RW | 0 | 组 0（Group 0） |
| 22:20 | CIRQ_GRP_INT5 | RW | 0 | 组 0（Group 0） |
| 18:16 | CIRQ_GRP_INT4 | RW | 0 | 组 0（Group 0） |
| 14:12 | CIRQ_GRP_INT3 | RW | 0 | 组 0（Group 0） |
| 10:8 | CIRQ_GRP_INT2 | RW | 0 | 组 0（Group 0） |
| 6:4 | CIRQ_GRP_INT1 | RW | 0 | 组 0（Group 0） |
| 2:0 | CIRQ_GRP_INT0 | RW | 0 | 组 0（Group 0） |

---

【PDF 第 455 页】

**寄存器：`CIRQ_GROP01`**　地址：`10204684`　功能：中断的定时器组（Timer group）设置　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 30:28 | CIRQ_GRP_INT15 | RW | 0 | 组 1（Group 1） |
| 26:24 | CIRQ_GRP_INT14 | RW | 0 | 组 1（Group 1） |
| 22:20 | CIRQ_GRP_INT13 | RW | 0 | 组 1（Group 1） |
| 18:16 | CIRQ_GRP_INT12 | RW | 0 | 组 1（Group 1） |
| 14:12 | CIRQ_GRP_INT11 | RW | 0 | 组 1（Group 1） |
| 10:8 | CIRQ_GRP_INT10 | RW | 0 | 组 1（Group 1） |
| 6:4 | CIRQ_GRP_INT9 | RW | 0 | 组 1（Group 1） |
| 2:0 | CIRQ_GRP_INT8 | RW | 0 | 组 1（Group 1） |

---

【PDF 第 456 页】

**寄存器：`CIRQ_GROP02`**　地址：`10204688`　功能：中断的定时器组（Timer group）设置　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 30:28 | CIRQ_GRP_INT23 | RW | 0 | 组 2（Group 2） |
| 26:24 | CIRQ_GRP_INT22 | RW | 0 | 组 2（Group 2） |
| 22:20 | CIRQ_GRP_INT21 | RW | 0 | 组 2（Group 2） |
| 18:16 | CIRQ_GRP_INT20 | RW | 0 | 组 2（Group 2） |
| 14:12 | CIRQ_GRP_INT19 | RW | 0 | 组 2（Group 2） |
| 10:8 | CIRQ_GRP_INT18 | RW | 0 | 组 2（Group 2） |
| 6:4 | CIRQ_GRP_INT17 | RW | 0 | 组 2（Group 2） |
| 2:0 | CIRQ_GRP_INT16 | RW | 0 | 组 2（Group 2） |

---

【PDF 第 457 页】

**寄存器：`CIRQ_GROP03`**　地址：`1020468C`　功能：中断的定时器组（Timer group）设置　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 30:28 | CIRQ_GRP_INT31 | RW | 0 | 组 3（Group 3） |
| 26:24 | CIRQ_GRP_INT30 | RW | 0 | 组 3（Group 3） |
| 22:20 | CIRQ_GRP_INT29 | RW | 0 | 组 3（Group 3） |
| 18:16 | CIRQ_GRP_INT28 | RW | 0 | 组 3（Group 3） |
| 14:12 | CIRQ_GRP_INT27 | RW | 0 | 组 3（Group 3） |
| 10:8 | CIRQ_GRP_INT26 | RW | 0 | 组 3（Group 3） |
| 6:4 | CIRQ_GRP_INT25 | RW | 0 | 组 3（Group 3） |
| 2:0 | CIRQ_GRP_INT24 | RW | 0 | 组 3（Group 3） |

---

【PDF 第 458 页】

**寄存器：`CIRQ_GROP04`**　地址：`10204690`　功能：中断的定时器组（Timer group）设置　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 30:28 | CIRQ_GRP_INT39 | RW | 0 | 组 4（Group 4） |
| 26:24 | CIRQ_GRP_INT38 | RW | 0 | 组 4（Group 4） |
| 22:20 | CIRQ_GRP_INT37 | RW | 0 | 组 4（Group 4） |
| 18:16 | CIRQ_GRP_INT36 | RW | 0 | 组 4（Group 4） |
| 14:12 | CIRQ_GRP_INT35 | RW | 0 | 组 4（Group 4） |
| 10:8 | CIRQ_GRP_INT34 | RW | 0 | 组 4（Group 4） |
| 6:4 | CIRQ_GRP_INT33 | RW | 0 | 组 4（Group 4） |
| 2:0 | CIRQ_GRP_INT32 | RW | 0 | 组 4（Group 4） |

---

【PDF 第 459 页】

**寄存器：`CIRQ_GROP05`**　地址：`10204694`　功能：中断的定时器组（Timer group）设置　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 30:28 | CIRQ_GRP_INT47 | RW | 0 | 组 5（Group 5） |
| 26:24 | CIRQ_GRP_INT46 | RW | 0 | 组 5（Group 5） |
| 22:20 | CIRQ_GRP_INT45 | RW | 0 | 组 5（Group 5） |
| 18:16 | CIRQ_GRP_INT44 | RW | 0 | 组 5（Group 5） |
| 14:12 | CIRQ_GRP_INT43 | RW | 0 | 组 5（Group 5） |
| 10:8 | CIRQ_GRP_INT42 | RW | 0 | 组 5（Group 5） |
| 6:4 | CIRQ_GRP_INT41 | RW | 0 | 组 5（Group 5） |
| 2:0 | CIRQ_GRP_INT40 | RW | 0 | 组 5（Group 5） |

---

【PDF 第 460 页】

**寄存器：`CIRQ_GROP06`**　地址：`10204698`　功能：中断的定时器组（Timer group）设置　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 30:28 | CIRQ_GRP_INT55 | RW | 0 | 组 6（Group 6） |
| 26:24 | CIRQ_GRP_INT54 | RW | 0 | 组 6（Group 6） |
| 22:20 | CIRQ_GRP_INT53 | RW | 0 | 组 6（Group 6） |
| 18:16 | CIRQ_GRP_INT52 | RW | 0 | 组 6（Group 6） |
| 14:12 | CIRQ_GRP_INT51 | RW | 0 | 组 6（Group 6） |
| 10:8 | CIRQ_GRP_INT50 | RW | 0 | 组 6（Group 6） |
| 6:4 | CIRQ_GRP_INT49 | RW | 0 | 组 6（Group 6） |
| 2:0 | CIRQ_GRP_INT48 | RW | 0 | 组 6（Group 6） |

---

【PDF 第 461 页】

**寄存器：`CIRQ_GROP07`**　地址：`1020469C`　功能：中断的定时器组（Timer group）设置　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 30:28 | CIRQ_GRP_INT63 | RW | 0 | 组 7（Group 7） |
| 26:24 | CIRQ_GRP_INT62 | RW | 0 | 组 7（Group 7） |
| 22:20 | CIRQ_GRP_INT61 | RW | 0 | 组 7（Group 7） |
| 18:16 | CIRQ_GRP_INT60 | RW | 0 | 组 7（Group 7） |
| 14:12 | CIRQ_GRP_INT59 | RW | 0 | 组 7（Group 7） |
| 10:8 | CIRQ_GRP_INT58 | RW | 0 | 组 7（Group 7） |
| 6:4 | CIRQ_GRP_INT57 | RW | 0 | 组 7（Group 7） |
| 2:0 | CIRQ_GRP_INT56 | RW | 0 | 组 7（Group 7） |

---

【PDF 第 462 页】

**寄存器：`CIRQ_GROP08`**　地址：`102046A0`　功能：中断的定时器组（Timer group）设置　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 30:28 | CIRQ_GRP_INT71 | RW | 0 | 组 8（Group 8） |
| 26:24 | CIRQ_GRP_INT70 | RW | 0 | 组 8（Group 8） |
| 22:20 | CIRQ_GRP_INT99 | RW | 0 | 组 8（Group 8；位名原文为 INT99，疑为原 PDF 笔误，应为 INT69） |
| 18:16 | CIRQ_GRP_INT88 | RW | 0 | 组 8（Group 8；位名原文为 INT88，疑为原 PDF 笔误，应为 INT68） |
| 14:12 | CIRQ_GRP_INT67 | RW | 0 | 组 8（Group 8） |
| 10:8 | CIRQ_GRP_INT66 | RW | 0 | 组 8（Group 8） |
| 6:4 | CIRQ_GRP_INT65 | RW | 0 | 组 8（Group 8） |
| 2:0 | CIRQ_GRP_INT64 | RW | 0 | 组 8（Group 8） |

---

【PDF 第 463 页】

**寄存器：`CIRQ_GROP09`**　地址：`102046A4`　功能：中断的定时器组（Timer group）设置　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 30:28 | CIRQ_GRP_INT79 | RW | 0 | 组 9（Group 9） |
| 26:24 | CIRQ_GRP_INT78 | RW | 0 | 组 9（Group 9） |
| 22:20 | CIRQ_GRP_INT77 | RW | 0 | 组 9（Group 9） |
| 18:16 | CIRQ_GRP_INT76 | RW | 0 | 组 9（Group 9） |
| 14:12 | CIRQ_GRP_INT75 | RW | 0 | 组 9（Group 9） |
| 10:8 | CIRQ_GRP_INT74 | RW | 0 | 组 9（Group 9） |
| 6:4 | CIRQ_GRP_INT73 | RW | 0 | 组 9（Group 9） |
| 2:0 | CIRQ_GRP_INT72 | RW | 0 | 组 9（Group 9） |

---

【PDF 第 464 页】

**寄存器：`CIRQ_GROP10`**　地址：`102046A8`　功能：中断的定时器组（Timer group）设置　复位值：`00000000`

| 位（Bit(s)） | 名称（Name） | 类型（Type） | 复位值（Reset） | 描述（Description） |
|---|---|---|---|---|
| 30:28 | CIRQ_GRP_INT87 | RW | 0 | 组 10（Group 10） |
| 26:24 | CIRQ_GRP_INT86 | RW | 0 | 组 10（Group 10） |
| 22:20 | CIRQ_GRP_INT85 | RW | 0 | 组 10（Group 10） |
| 18:16 | CIRQ_GRP_INT84 | RW | 0 | 组 10（Group 10） |
| 14:12 | CIRQ_GRP_INT83 | RW | 0 | 组 10（Group 10） |
| 10:8 | CIRQ_GRP_INT82 | RW | 0 | 组 10（Group 10） |
| 6:4 | CIRQ_GRP_INT81 | RW | 0 | 组 10（Group 10） |
| 2:0 | CIRQ_GRP_INT80 | RW | 0 | 组 10（Group 10） |

---

【PDF 第 465 页】

