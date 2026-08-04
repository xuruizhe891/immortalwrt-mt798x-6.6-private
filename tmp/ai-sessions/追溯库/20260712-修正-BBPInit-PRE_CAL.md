# 修正：BBPInit 和 PRE_CAL_MT7992_SUPPORT 的预设结论

> 核查日期：2026-07-12
> 目标文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c`
> 方法：Read 工具逐段追溯，Bash grep 辅助定位行号

---

## 错误1：BBPInit（mt7992.c:1111）

### 之前断言

"BBPInit 只打印 todo，是空函数"。

### 实际内容（完整追溯，line 1111–1157）

```c
static VOID BBPInit(RTMP_ADAPTER *pAd)
{
    uint8_t band_vld[2];
    INT idx, cbw[2] = {0};
    INT cent_ch[2] = {0}, prim_ch[2] = {0}, prim_ch_idx[2] = {0};
    INT band[2] = {0};
    INT txStream[2] = {0};
    UCHAR use_bands;

    band_vld[0] = TRUE;
    cbw[0] = RF_BW_20;
    cent_ch[0] = 1;
    prim_ch[0] = 1;
    band[0] = BAND_24G;
    txStream[0] = 2;
#ifdef DOT11_VHT_AC
    prim_ch_idx[0] = vht_prim_ch_idx(cent_ch[0], prim_ch[0], cbw[0]);
#endif

    if (pAd->CommonCfg.dbdc_mode) {
        band_vld[1] = TRUE;
        band[1] = BAND_5G;
        cbw[1] = RF_BW_20;
        cent_ch[1] = 36;
        prim_ch[1] = 36;
#ifdef DOT11_VHT_AC
        prim_ch_idx[1] = vht_prim_ch_idx(cent_ch[1], prim_ch[1], cbw[1]);
#endif
        txStream[1] = 2;
        use_bands = 2;
    } else {
        band_vld[1] = FALSE;
        use_bands = 1;
    }

    MTWF_DBG(pAd, DBG_CAT_HW, CATHW_PHY, DBG_LVL_DEBUG,
             "BBP Initialization.....\n");

    for (idx = 0; idx < 2; idx++) {
        MTWF_DBG(pAd, DBG_CAT_HW, CATHW_PHY, DBG_LVL_DEBUG,
                 "\tBand %d: valid=%d, isDBDC=%d, Band=%d, CBW=%d, "
                 "CentCh/PrimCh=%d/%d, prim_ch_idx=%d, txStream=%d\n",
                  idx, band_vld[idx], pAd->CommonCfg.dbdc_mode, band[idx],
                  cbw[idx], cent_ch[idx], prim_ch[idx],
                  prim_ch_idx[idx], txStream[idx]);
    }

    MTWF_DBG(pAd, DBG_CAT_HW, CATHW_PHY, DBG_LVL_ERROR, "todo\n");
}
```

### BBPInit 实际做了什么事

| 步骤 | 行号 | 内容 |
|------|------|------|
| 1 | 1113–1118 | 声明 9 个局部变量，涵盖频段有效性、信道带宽、中心/主信道、频段类型、发射流数 |
| 2 | 1120–1125 | **配置 2.4G 默认参数**：有效(true)、BW20、信道1、BAND_24G、2流 |
| 3 | 1127–1128 | 条件计算 VHT 主信道索引（`prim_ch_idx`，受 `DOT11_VHT_AC` 保护） |
| 4 | 1130–1144 | **DBDC 分支**：若启用了 dbdc_mode，配置 5G 频段参数——信道36、BAND_5G、BW20、2流；否则设 Band1 为无效 |
| 5 | 1146–1147 | 打印 BBP 初始化开始标记 |
| 6 | 1149–1154 | **循环打印两个 Band 的完整配置**（valid、dbdc_mode、band、cbw、cent_ch、prim_ch、prim_ch_idx、txStream） |
| 7 | 1156 | 打印 `"todo\n"`（仅为调试占位标记，并非函数主体） |

**结论**：BBPInit 有 46 行实质性代码，完成了频段有效性判断、2.4G/5G 默认信道参数初始化、DBDC 模式配置分支以及调试输出。末尾的 `"todo"` 仅是一个调试占位打印，不代表函数是空的。

---

## 错误2：PRE_CAL_MT7992_SUPPORT

### 之前断言

"PRE_CAL_MT7992_SUPPORT 可能不编译"。

### 实际编译状态

`config_chipset.mk`（`mt_wifi7/src/mt_wifi/mk/config/config_chipset.mk`）中：

```
142: CONFIG_PRE_CAL_SUPPORT=y
174: ifeq ($(CONFIG_PRE_CAL_SUPPORT),y)
175: WFLAGS += -DPRE_CAL_MT7992_SUPPORT
```

即 `CONFIG_PRE_CAL_SUPPORT` 硬编码为 `=y`，直接导致编译时添加 `-DPRE_CAL_MT7992_SUPPORT` 宏定义。**所有被该宏保护的代码均被编译**，而非"可能不编译"。

---

### PRE_CAL_MT7992_SUPPORT 保护的内容（5 个区块）

#### 区块1：数据表（line 362–488）

**位置**：文件级全局作用域（非函数内部）

| 项目 | 说明 |
|------|------|
| 5G (A5) 频率表 | `MT7992_PER_CH_A5_BW20_FREQ` / `BW80_FREQ` / `BW160_FREQ` / 组合表（共4个数组） |
| 5G (A5) 信道号表 | `MT7992_PER_CH_A5_BW20` / `BW80` / `BW160` / 组合表（共4个数组） |
| 6G (A6) 频率表 | `MT7992_PER_CH_A6_BW20_FREQ` ~ 组合表（共4个数组） |
| 6G (A6) 信道号表 | `MT7992_PER_CH_A6_BW20` ~ 组合表（共4个数组） |
| 2.4G (G) 频率表 | `MT7992_PER_CH_G_BW20_FREQ`（1个数组） |
| 2.4G (G) 信道号表 | `MT7992_PER_CH_G_BW20`（1个数组） |
| 数组大小常量 | 11 个 `_SIZE` 变量（每个组合表和单频宽表的元素计数） |

**用途**：为 DPD/Flatness 预校准数据提供信道→频率的查询映射表。

---

#### 区块2：mt7992_apply_dpd_flatness_data()（line 536–697）

**签名**：`void mt7992_apply_dpd_flatness_data(RTMP_ADAPTER *pAd, MT_SWITCH_CHANNEL_CFG SwChCfg)`

**功能**：在信道切换时，从 EEPROM/Flash 中加载 DPD + Flatness 预校准数据到硬件。

执行流程：

| 步骤 | 行号 | 操作 |
|------|------|------|
| 1 | 557–561 | 校验 EEPROM 访问模式（仅 FLASH/BIN 模式才继续） |
| 2 | 563–566 | 读 `PRECAL_INDICATION_BYTE` 指示字节，打印 doCal 值 |
| 3 | 568–624 | 检查 DPD 预校准完成标志位（5G/2G/6G 各自的 bit）决定是否加载预校准数据 |
| 4 | 573–617 | 根据中心信道号计算对应的中心频率：2.4G 查表映射；5G/6G 通过 `channel*5+offset` 计算；BW320 特殊处理跨组场景 |
| 5 | 627–663 | 在预校准频率表中查找计算出的 `CentralFreq`：分别对 2G/5G/6G 使用对应的频率表 |
| 6 | 666–669 | 未命中频率表的边界检查 |
| 7 | 671–678 | 根据 Band 和 BW 计算 `sendNum`（需发送的校准数据段数） |
| 8 | 679–694 | 循环调用 `MtCmdSetDpdFlatnessCal_7992()` 逐段写入校准数据到硬件，区分 2G legacy/5G BW80-160 mem/5G legacy/6G 等不同场景 |

---

#### 区块3：inline 调用点（line 725–727）

**位置**：`switch_channel()` 函数内部（line 700–750）

```c
#ifdef PRE_CAL_MT7992_SUPPORT
    mt7992_apply_dpd_flatness_data(pAd, SwChCfg);
#endif
```

**用途**：在每次信道切换流程中，条件调用 DPD + Flatness 预校准数据加载，确保切换信道后射频校准数据正确。

---

#### 区块4：ATE 预校准函数簇（line 3210–3590）

**位置**：`#ifdef CONFIG_WLAN_SERVICE` 内部，受 `PRE_CAL_MT7992_SUPPORT` 保护

| 函数 | 行号 | 作用 |
|------|------|------|
| `MtATE_Dump_Group_PreCal_7992()` | 3211–3243 | **ATE 调试**：dump Group 预校准数据（2G/5G/6G 分别按 flash offset 读取并打印） |
| `MtATE_Dump_DPD_PreCal_7992()` | 3245–3271 | **ATE 调试**：dump DPD/Flatness 预校准数据（2G/5G/6G） |
| `mt7992_ate_group_prek()` | 3273–3335 | **ATE 测试指令**：支持 CLEAN（清空预校准数据并清除标志位）、DUMP（调用 dump 函数）、PROC（执行 Group 预校准并设置标志位）三种操作 |
| `mt7992_ate_dpd_prek()` | 3338–3588 | **ATE 测试指令**：支持 CLEAN（清空 TxDPD Image）、DUMP（2G/5G/6G）、5G_PROC（遍历 5G 所有信道执行 DPD+Flatness 校准）、6G_PROC、2G_PROC。每个 PROC 操作会遍历该频段所有信道/BW，调用 `UniCmdChannelSwitch`/`MtCmdDoCalibration` 执行实际校准并写回标志位 |

---

#### 区块5：chipCap 预校准 EEPROM 布局配置（line 11768–11840）

**位置**：`mt7992_chipCap_init()` 函数内

**功能**：配置 `RTMP_CHIP_CAP.prek_ee_info` 结构体中的预校准 EEPROM/Flash 布局参数：

| 参数组 | 内容 |
|--------|------|
| Group 校准大小 | `cal_result_size` 系列（2G=4KB, 5G=45KB, 6G=110KB, ADCDCOC 每频段4-5个word） |
| DPD 每信道大小 | `per_legaycy_ch_cal_size`=5KB, `per_mem_ch_cal_size`=16KB, `per_ch_cal_OTFG0_size`=2KB |
| 各频段信道数 | `per_ch_6g/5g/2g_num`（引用区块1的数组大小常量） |
| DPD 各频段总大小 | `dpd_cal_6g/5g/2g_total_size`（legacy + mem 合计） |
| Flash 偏移量 | `group_flash_offset_g/a5/a6_begin` 和 `dpd_flash_offset_g/a5/a6_begin` 相对基地址的偏移计算 |

---

#### 区块6：chip_ops 函数指针注册（line 13263–13268）

**位置**：`mt7992_chipOp_init()` 函数内

```c
#ifdef PRE_CAL_MT7992_SUPPORT
    chip_op->ate_group_prek = mt7992_ate_group_prek;
    chip_op->ate_dpd_prek = mt7992_ate_dpd_prek;
    chip_op->ChipCheckPrek = mt7992_apply_dpd_flatness_data;
#endif
```

**功能**：将区块2和区块4的函数注册到芯片操作结构体中，使上层代码可以通过统一的 `chip_op` 接口调用这些函数。同时受 `#ifdef CONFIG_WLAN_SERVICE` 保护（外层）。

---

### 总结

| 区块 | 行号范围 | 性质 | 是否函数定义 |
|------|----------|------|-------------|
| 1 | 362–488 | 信道频率查询数据表 | 否（全局数据） |
| 2 | 536–697 | `mt7992_apply_dpd_flatness_data()` | 是（1个函数） |
| 3 | 725–727 | `switch_channel()` 内的条件调用 | 否（调用点） |
| 4 | 3210–3590 | ATE 预校准函数簇 | 是（4个函数） |
| 5 | 11768–11840 | `mt7992_chipCap_init()` 内的 EEPROM 布局配置 | 否（结构体赋值） |
| 6 | 13263–13268 | `mt7992_chipOp_init()` 内的函数指针注册 | 否（指针赋值） |

**编译状态**：`CONFIG_PRE_CAL_SUPPORT=y` 硬编码 → `WFLAGS += -DPRE_CAL_MT7992_SUPPORT` → **上述代码全部参与编译**，非"可能不编译"。
