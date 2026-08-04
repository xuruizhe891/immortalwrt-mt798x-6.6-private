# 全链追溯报告：`bin2h.c`

**文件路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/tools/bin2h.c`
**总行数**：1279
**追溯日期**：2026-07-11
**前置条件**：无 `#ifdef` / 预编译条件宏，全部为运行时 if-else 分支

---

## 1. 函数调用链

```
exit(0)                            [L1278]
  └─ main()                        [L237-1279]   ← 入口，解析 env → chipset 循环
       ├─ bin2h_len()              [L49-136]     ← 含路径参数版，输出 "#define FOO_LEN N"
       │    └─ snprintf_error()    [L31-34]      ← snprintf 截断检测
       ├─ bin2h()                  [L140-203]    ← 基本版，二进制→C数组
       │    └─ snprintf_error()    [L31-34]
       └─ combin_header()          [L205-235]    ← 合三为一个 header (指针数组+长度数组)
```

## 2. 内部函数详情

| 函数 | 行号 | 作用 | 关键调用 |
|------|------|------|----------|
| `snprintf_error` | 31-34 | 检查 `snprintf` 返回值是否截断 | 仅被 bin2h/bin2h_len 调用 |
| `strlcpy` | 36-47 | 安全的字符串复制（非标准，自实现） | C标准库: `strlen`, `memcpy` |
| `bin2h_len` | 49-136 | 二进制→C数组 + 长度宏 | `getc`, `feof`, `fopen`, `fputs`, `fprintf`, `fclose`, `snprintf` |
| `bin2h` | 140-203 | 二进制→C数组（无长度宏） | `getc`, `feof`, `fopen`, `fputs`, `fprintf`, `fclose`, `snprintf` |
| `combin_header` | 205-235 | 合并3个firmware成1个组合头文件 | `fopen`, `fputs`, `fprintf`, `fclose` |
| `main` | 237-1279 | 调度器，解析 env → chipset 循环 | 上述所有 + `getenv`, `strtok`, `strcat`, `memset`, `exit` |

---

## 3. 条件分支全景（全部为运行时 if-else，无 `#ifdef`）

### 3.1 环境变量依赖（main 入口，L261-L296）

| 环境变量 | 行号 | 必需 | 用途 |
|----------|------|------|------|
| `TOP_DIR` | 261 | **是** | 输出文件根路径 |
| `TOP_BIN_DIR` | 267 | **是** | 输入二进制根路径 |
| `CHIPSET` | 273 | **是** | 芯片型号（可逗号/空格分隔多个） |
| `WIFI_MODE` | 285 | **是** | Wi-Fi 模式 |
| `ADIE` | 279 | 否 | A-Die 类型 (如 mt7976) |
| `SKU` | 280 | 否 | SKU 型号 (如 BE5040) |
| `PROJECT` | 281 | 否 | 项目代号 (如 CCN34) |
| `FW_LOG_TYPE` | 282 | 否 | 固件日志类型 |
| `HAS_WOW_SUPPORT` | 283 | 否 | WoW 支持 |
| `MT7990_2ADIE_TRIBAND` | 294 | 否 | MT7990 双 ADIE 三频标志 |

### 3.2 Chipset 分支树（L315-L1221，`while(chipset=strtok(...))` 多 chipset 循环）

```
chipset = strtok(chipsets, "-, ")          ← 可处理多个 chipset
│
├─ [adie=mt7976 && chipset=mt7915]        L442  mt7915 + MT7976 A-Die
│   ROM patch:  rebb/mt7915_6e_patch_e1_hdr.bin
│   WM:         rebb/WIFI_RAM_CODE_7915_6e.bin
│   WA:         rebb/7915_6e_WACPU_RAM_CODE_release.bin
│   EEPROM:     rebb/MT7915_MT7976_iPAiLNA_EEPROM.bin
│   is_bin2h_fw=1, is_bin2h_wa_fw=1, is_bin2h_rom_patch=1, is_bin2h_rom_patch_e2=1
│   → EEPROM 直接调用 bin2h (is_bin2h_e2p 不置位)
│
├─ [chipset=mt7915]                       L485  mt7915 通用
│   ROM patch E1: rebb/mt7915_patch_e1_hdr.bin
│   ROM patch E2: rebb/mt7915_patch_e2_hdr.bin
│   WM E1:        rebb/WIFI_RAM_CODE_7915.bin
│   WM E2:        rebb/WIFI_RAM_CODE_7915_E2.bin
│   WA:           rebb/7915_WACPU_RAM_CODE_release.bin
│   EEPROM:       4 variants (iPAiLNA/iPAeLNA/ePAeLNA/ePAiLNA)
│   is_bin2h_fw=1, is_bin2h_wa_fw=1, is_bin2h_rom_patch=1, is_bin2h_rom_patch_e2=1
│   → 每个 variant 直接调用 bin2h
│
├─ [chipset=bellwether]                   L572  Bellwether (MT7995?)
│   ROM patch:    rebb/BELLWETHER_patch_e1_hdr.bin
│   WM:           rebb/WIFI_RAM_CODE_BELLWETHER.bin
│   WA:           rebb/BELLWETHER_WACPU_RAM_CODE_release.bin
│   EEPROM:       4 variants
│   is_bin2h_fw=1, is_bin2h_wa_fw=1, is_bin2h_rom_patch=1, is_bin2h_rom_patch_e2=0
│
├─ [chipset=mt7990]                       L649  MT7990 (Filogic 880)
│   ├─ [MT7990_2ADIE_TRIBAND=y]          L650  双 ADIE 三频
│   │   ROM patch: rebb/2adie_triband/WIFI_MT7990_PATCH_MCU_1_1_hdr.bin
│   │   WM:        rebb/2adie_triband/WIFI_RAM_CODE_MT7990_1_1.bin
│   │   Testmode:  rebb/2adie_triband/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin
│   │   WA:        rebb/2adie_triband/WIFI_MT7990_WACPU_RAM_CODE_1_1.bin
│   │
│   └─ [else]                             L668  单 ADIE
│       ROM patch: rebb/WIFI_MT7990_PATCH_MCU_1_1_hdr.bin
│       WM:        rebb/WIFI_RAM_CODE_MT7990_1_1.bin
│       Testmode:  rebb/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin
│       WA:        rebb/WIFI_MT7990_WACPU_RAM_CODE_1_1.bin
│   EEPROM: 5 variants (default + iPAiLNA/iPAeLNA/ePAeLNA/ePAiLNA)
│   is_bin2h_fw=1, is_bin2h_wa_fw=1, is_bin2h_rom_patch=1, is_bin2h_rom_patch_e2=0
│
├─ [chipset=mt7992]                       L767  MT7992 (Filogic 660 "Kite")
│   ├─ [sku=BE5040]                       L771  2-radio BE5040
│   │   ROM patch: rebb/WIFI_MT7992_PATCH_MCU_2_1_hdr.bin
│   │   WM:        rebb/WIFI_RAM_CODE_MT7992_2_1.bin / idx_2_1.bin
│   │   Testmode:  rebb/WIFI_RAM_CODE_MT7992_2_1_TESTMODE.bin
│   │   WA:        rebb/WIFI_MT7992_WACPU_RAM_CODE_2_1.bin
│   │
│   ├─ [sku=BE6500]                       L775  3-radio BE6500
│   │   ROM patch: rebb/WIFI_MT7992_PATCH_MCU_3_1_hdr.bin
│   │   WM:        rebb/WIFI_RAM_CODE_MT7992_3_1.bin / idx_3_1.bin
│   │   Testmode:  rebb/WIFI_RAM_CODE_MT7992_3_1_TESTMODE.bin
│   │   WA:        rebb/WIFI_MT7992_WACPU_RAM_CODE_3_1.bin
│   │
│   ├─ [sku=BE3600SDB]                    L777  3-radio SDB
│   │   ├─ [project=CCN34]                L778  CCN34 项目(4_1/5_1/6_1三组固件)
│   │   │   ROM patch: 使用 bin2h_len ×3 → combin_header 合并
│   │   │   WM:        使用 bin2h_len ×3 → combin_header 合并
│   │   │   WM idx:    使用 bin2h_len ×3 → combin_header 合并
│   │   │   Testmode:  使用 bin2h_len ×3 → combin_header 合并
│   │   │   WA:        使用 bin2h_len ×3 → combin_header 合并
│   │   │   is_bin2h_fw/wa/rom_patch = 0 (已内联处理完)
│   │   │
│   │   └─ [else]                         L800  通用 SDB
│   │       ROM patch: 使用 bin2h_len ×3 → combin_header
│   │       WM:        使用 bin2h_len ×3 → combin_header
│   │       WM idx:    使用 bin2h_len ×3 → combin_header
│   │       Testmode:  使用 bin2h_len ×3 → combin_header
│   │       WA:        使用 bin2h_len ×3 → combin_header
│   │       is_bin2h_fw/wa/rom_patch = 0
│   │
│   └─ [else]                             L936  默认
│       ROM patch: rebb/WIFI_MT7992_PATCH_MCU_1_1_hdr.bin
│       WM:        rebb/WIFI_RAM_CODE_MT7992_1_1.bin / idx_1_1.bin
│       Testmode:  rebb/WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin
│       WA:        rebb/WIFI_MT7992_WACPU_RAM_CODE_1_1.bin
│   EEPROM: 5 variants (iPAiLNA/iPAeLNA/ePAeLNA/ePAiLNA + SKU特化)
│   is_bin2h_fw=1, is_bin2h_wa_fw=1, is_bin2h_rom_patch=1
│   (BE3600SDB 时 is_bin2h_*=0 因为已内联处理)
│
├─ [chipset=mt7993]                       L1134 MT7993 (Filogic 360 "Griffin")
│   ROM patch: rebb/WIFI_MT7993_PATCH_MCU_1_1_hdr.bin
│   WM:        rebb/WIFI_RAM_CODE_MT7993_1_1.bin
│   Testmode:  rebb/WIFI_RAM_CODE_MT7993_1_1_TESTMODE.bin
│   (无 WA)
│   EEPROM: 4 variants
│   is_bin2h_fw=1, is_bin2h_wa_fw=0, is_bin2h_rom_patch=1, is_bin2h_rom_patch_e2=0
│
└─ [else]                                 L1220 unknown chipset → printf 警告
```

### 3.3 后处理统一调度（L1223-L1273，每个 chipset 循环迭代后执行）

| 标志位 | 条件 | 行号 | 动作 |
|--------|------|------|------|
| `is_bin2h_fw` | infname != input_fw_path | 1223-1241 | bin2h: N9 WM E1 / E2 / E3 / idx / Testmode |
| `is_bin2h_wa_fw` | infname1 != input_fw_path | 1243-1245 | bin2h: CR4 WA |
| `is_bin2h_rom_patch` | in_rom_patch != input_fw_path | 1248-1250 | bin2h: ROM patch |
| `is_bin2h_rom_patch_e2` | in_rom_patch_e2 != input_fw_path | 1252-1254 | bin2h: ROM patch E2 |
| `is_bin2h_rom_patch_e3` | in_rom_patch_e3 != input_fw_path | 1256-1258 | bin2h: ROM patch E3 |
| `is_b2h_emi_ram` | (未在 chipset 分支设置) | 1260-1263 | bin2h: EMIRAM ILM(w) + DLM(a) |
| `is_bin2h_e2p` | (未在 chipset 分支设置) | 1265-1273 | bin2h: EEPROM(w) + e2pname2(a) + e2pname3(a) |

> **注意**：部分 chipset 分支（mt7915, bellwether, mt7990, mt7992, mt7993）的 EEPROM 已在分支内**直接调用 `bin2h` 处理**，`is_bin2h_e2p` 被注释为 `// is_bin2h_e2p = 1; b2h is already done`，因此不会进入后处理 EEPROM 流程。而 `is_b2h_emi_ram` 始终为 0，EMI RAM 相关代码路径不可达。

---

## 4. 有源码分析

### 4.1 结论：`bin2h.c` **内部无有源码**

本文件只使用了 C 标准库函数（`stdio.h` / `string.h` / `stdlib.h`），编译仅需：
```makefile
gcc -g bin2h.c -o bin2h
```

**没有任何 MediaTek 专有头文件、链接库或 SDK 导入**。该工具是完全开源的格式转换器。

### 4.2 真正的有源码：输入二进制文件

`bin2h.c` 读取的输入二进制文件来自 `${TOP_BIN_DIR}/bin/${chipset}/rebb/*.bin`，这些才是有源码固件。清单如下：

#### 4.2.1 MCU 固件 (N9/CR4)

| 固件类型 | 芯片 | 文件模式 | 说明 |
|----------|------|----------|------|
| WM (N9) | mt7915 | `WIFI_RAM_CODE_7915*.bin` | Wi-Fi MCU 主固件（E1/E2） |
| WM (N9) | mt7990 | `WIFI_RAM_CODE_MT7990_1_1*.bin` | Wi-Fi MCU 主固件 |
| WM (N9) | mt7992 | `WIFI_RAM_CODE_MT7992_{1,2,3,4,5,6}_1*.bin` | Kite WM 固件（SKU 特化） |
| WM (N9) | mt7993 | `WIFI_RAM_CODE_MT7993_1_1*.bin` | Griffin WM 固件 |
| WM (N9) | bellwether | `WIFI_RAM_CODE_BELLWETHER*.bin` | Bellwether WM 固件 |
| WA (CR4) | mt7915 | `*WACPU_RAM_CODE*` | WACPU 辅助固件 |
| WA (CR4) | mt7990 | `WIFI_MT7990_WACPU_RAM_CODE_1_1*.bin` | WACPU 辅助固件 |
| WA (CR4) | mt7992 | `WIFI_MT7992_WACPU_RAM_CODE_{1,2,3,4,5,6}_1*.bin` | Kite WACPU 固件 |
| WA (CR4) | bellwether | `BELLWETHER_WACPU_RAM_CODE*` | Bellwether WACPU 固件 |
| ROM Patch | 全部 | `*PATCH_MCU*_hdr.bin` | MCU ROM 补丁 |
| EMI RAM ILM/DLM | (代码中有但不可达) | `*ILM.bin` / `*DLM.bin` | EMIO 固件 |

#### 4.2.2 EEPROM 校准数据

| 芯片 | EEPROM 文件 | 说明 |
|------|-------------|------|
| mt7915 | `MT7915_{iPAiLNA,iPAeLNA,ePAeLNA,ePAiLNA}_EEPROM.bin` | 4 种 FEM 配置 |
| mt7915+7976 | `MT7915_MT7976_iPAiLNA_EEPROM.bin` | A-Die 特化 |
| mt7990 | `MT7990_EEPROM.bin` + 4 FEM 变体 | 含 2adie_triband 子路径 |
| mt7992 | `MT7992*_EEPROM*.bin` (按 SKU 选择) | 如 BE5040/BE6500/BE7200 等 |
| mt7993 | `MT7993_MT7976_EEPROM_BE3600_*.bin` | 4 种 FEM 配置 |
| bellwether | `BELLWETHER*_EEPROM*.bin` | 4 种 FEM 配置 |
| blackhawk | `BLACKHAWK*A0_*EEPROM*.bin` | 在 Makefile install 中引用 |

### 4.3 构建流水线有源码

```
[Open Source]                          [Closed Source / Prebuilt Binary]
                                      
bin2h.c  ← gcc →  bin2h  (host tool)
                            │
                            ├─ reads → ${TOP_BIN_DIR}/bin/${chipset}/rebb/*.bin
                            │           ↑ MediaTek 预编译有源码固件 (.bin)
                            │
                            └─ writes → ${TOP_DIR}/include/hw_ctrl/{mcu_hdr,eeprom}/*.h
                                          ↑ 生成的 C 头文件，用于编译内核模块
                                            
生成的 .h 文件被包含进 mt_wifi.ko 驱动编译
    → 驱动模块内部通过指针引用这些内嵌的固件数组
    → 运行时加载到 Wi-Fi MCU (N9/CR4)
```

### 4.4 兄弟文件：`warp/tools/bin2h.c`

另有一个独立副本存在于 `warp_driver/warp/tools/bin2h.c`（`package/mtk/drivers/mt_hwifi` 也有副本），用于 Warp 驱动（硬件数据包加速引擎）的固件嵌入。结构类似但简化，仅处理 chipset 维度（ifx/ipq95xx/mt7990/mt7992/mt7993/brcm），不含 EEPROM 合并逻辑。

---

## 5. 汇总表

| 维度 | 值 |
|------|-----|
| **总行数** | 1279 |
| **函数数** | 6 (`main`, `bin2h`, `bin2h_len`, `combin_header`, `strlcpy`, `snprintf_error`) |
| **C 标准库依赖** | `stdio.h`, `string.h`, `stdlib.h` |
| **预编译条件** | **无** (0 个 `#ifdef`/`#if`/`#else`/`#endif`) |
| **运行时分支** | 7 个 chipset 分支 + 3 个 SKU 子分支 + 2 个 project 子分支 |
| **环境变量依赖** | 10 个（3 个必需：`TOP_DIR`, `TOP_BIN_DIR`, `CHIPSET`） |
| **输出文件类型** | `*.h` C 头文件（`const char name[] = {…}` + `#define name_LEN N`） |
| **输出路径** | `${TOP_DIR}/include/hw_ctrl/mcu_hdr/` 和 `…/eeprom/` |
| **有源码** | 输入 `*.bin` 文件（固件 blob 和 EEPROM 校准数据） |
| **编译方式** | `gcc -g bin2h.c -o bin2h`（纯 host 工具，0 外部依赖） |
| **构建触发** | `Makefile` 中 `build_tools` target → `$(TOP_DIR)/tools/bin2h` |
| **闭源成分** | 全部输入 `.bin` 二进制文件（MediaTek 预编译有源码固件） |

## 6. 关键发现

1. **工具完全开源**，有源码不在 `.c` 文件内，而在输入二进制文件。
2. **32 个独特的 EEPROM bin 路径** 被引用，对应不同的 FEM 配置组合（iPAiLNA/iPAeLNA/ePAeLNA/ePAiLNA）。
3. **CCN34 项目**使用了最复杂的固件组合策略：多频段固件（2G5G/2G6G/5G6G）各自独立生成后再 `combin_header` 合并为三元素索引数组。
4. **`is_b2h_emi_ram`** 在全部 chipset 分支中始终未置 1，EMI RAM 路径形同死代码（保留前向兼容）。
5. **`e2p_name2`/`e2p_name3`** 在 mt7915/bellwether/mt7990/mt7992/mt7993 的 ePAiLNA 分支中被 `strlcpy` 保存，但在当前代码中 `is_bin2h_e2p` 后处理流程未进入（已在分支内通过 `bin2h` 直接处理），因此多 EEPROM 追加逻辑 (`a` mode) 实际未执行。
