# profiles/ 小文件合并 — `sta_profile.c`

## 文件元信息

- **路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/sta_profile.c`
- **大小**：367 行
- **编译条件**：`!CONFIG_PROFILE_OFF` → `CONFIG_STA_SUPPORT` → `DOT11_EHT_BE`
- **函数数**：1 个

---

## 函数清单

### 1. `read_sta_eht_config_from_file`

```c
void read_sta_eht_config_from_file(
    IN PRTMP_ADAPTER pAd,
    IN char *tmpbuf,
    IN char *pBuffer)
```

**签名分析**：三个入参，无返回值。`pAd` 是主适配器对象，`tmpbuf` 是临时解析缓冲区，`pBuffer` 是原始配置文件的文字缓冲区（通常是 ini 风格键值对）。

**行为**：从 `pBuffer` 中按 Key 名读取配置值，每个 Key 用 `;` 分隔多个 STA 的配置值，遍历所有 STA（上限 `pAd->MaxMSTANum`）逐一设置。

**遍历模式高度一致**，每个 Key 的处理都是一个独立 `if (RTMPGetKeyParameter(...))` 块，内部结构完全重复：

```
for (idx = 0, macptr = rstrtok(tmpbuf, ";");
     (macptr && idx < pAd->MaxMSTANum);
     macptr = rstrtok(NULL, ";"), idx++) {
    wdev = &pAd->StaCfg[idx].wdev;
    if (kstrtol(macptr, 10, &value))
        MTWF_PRINT(error);
    else {
        MTWF_PRINT(debug);
        wlan_config_set_xxx(wdev, (u8/u16)value);
    }
}
```

---

## 处理的 Key（共 15 个）

| # | Key 名称 | 调用函数 | 值类型 | 说明 |
|---|---|---|---|---|
| 1 | `EHT_StaNsepPriAccess` | `wlan_config_set_nsep_priority_access` | u8 | NSEP 优先级访问 |
| 2 | `EHT_StaOmCtrl` | `wlan_config_set_eht_om_ctrl` | u8 | EHT OM 控制 |
| 3 | `EHT_StaTxopSharing` | `wlan_config_set_eht_txop_sharing_trigger` | u8 | EHT TXOP 共享触发 |
| 4 | `EHT_StaRestrictedTwt` | `wlan_config_set_eht_restricted_twt` | u8 | EHT 受限 TWT |
| 5 | `EHT_StaScsTraffic` | `wlan_config_set_eht_scs_traffic` | u8 | EHT SCS 流量 |
| 6 | `EHT_StaEmlsr_mr` | `wlan_config_set_emlsr_mr` | u8 | EMLSR MR 模式 |
| 7 | `EHT_StaEmlsr_padding_delay` | `wlan_config_set_emlsr_padding` | u8 | EMLSR 填充延迟 |
| 8 | `EHT_StaEmlsr_trans_delay` | `wlan_config_set_emlsr_trans_delay` | u8 | EMLSR 传输延迟 |
| 9 | `EHT_StaEmlsr_bitmap` | `wlan_config_set_emlsr_bitmap` | u16 | EMLSR 链路位图 |
| 10 | `EHT_StaLinkAntNum` | `wlan_config_set_emlsr_antnum` | u8 | 各链路天线数 |
| 11 | `EHT_StaNstr_bitmap` | `wlan_config_set_nstr_bitmap` | u8 | NSTR 位图 |
| 12 | `EHT_StaBw` | `wlan_config_set_eht_bw` | u8 | EHT 带宽 |
| 13 | `EHT_StaTxNss` | `wlan_config_set_eht_tx_nss` | u8 | EHT TX 空间流数 |
| 14 | `EHT_StaRxNss` | `wlan_config_set_eht_rx_nss` | u8 | EHT RX 空间流数 |
| 15 | `ApcliMloDisable` | 直接写 `wdev->apcli_mlo_diable` | long | APCLI MLO 禁用标志（含 `CONFIG_MAP_SUPPORT && MTK_HOSTAPD_SUPPORT` 额外分支） |

---

## 模式总结

1. **纯数据驱动**：每个 Key 解析后直接调用对应的 `wlan_config_set_*` 函数，无聚合逻辑、无状态机、无回退策略。
2. **极端模板化**：15 个 Key 中有 14 个的解析代码完全相同，差异仅在于 Key 名、目标 setter 函数和值类型（u8 vs u16）。`ApcliMloDisable` 是唯一例外（直接写字段而非通过 setter）。
3. **无错误恢复**：`kstrtol` 失败时只打印日志，不中断、不回滚、不设默认值。
4. **编译栅栏严格**：全文件受三层条件编译保护，仅在 STA 模式 + EHT 开启 + Profile 子系统启用时编译。

---

## 潜在问题

- **宏模板候选**：14 个重复块完全可以用一个 `for_each_sta_eht_param` 宏或 X-Macro 简化，当前重复约 700 行等价代码（含展开）。
- **`wdev` 空指针**：`ApcliMloDisable` 分支在设置前有 `if (wdev)` 保护，其余 14 个分支无此检查。虽然 `StaCfg[idx].wdev` 通常非空，但从模式一致性和防御性看，这是个瑕疵。
- **`ApcliMloDisable` 拼写**：字段名 `apcli_mlo_diable` 疑似 `disable` 的拼写错误（少一个 `s`），需对照定义确认是笔误还是命名故意。

---

## 调用关系

- **调用者**：`read_sta_eht_config_from_file` 被更上层的 profile 入口调用（如 `cmm_profile.c` 中的统一配置解析循环），通过函数指针或直接调用。
- **被调者**：14 个 `wlan_config_set_*` 函数 + 1 个直接字段写入。
- **外部依赖**：`RTMPGetKeyParameter`（配置键值解析）、`rstrtok`（分号分隔解析）、`kstrtol`（字符串转长整型）、`hc_get_hw_band_idx`（获取硬件频段索引）。

---

## 合并意见

作为 profiles/ 小文件，`sta_profile.c` 的职责非常清晰——**STA 模式下的 EHT 配置参数加载**。它只含一个被调用函数，逻辑自包含，编译条件独立。保留为独立文件是合理的，没有与同目录其他文件合并的必要性。

如果一定要合并，适合的目标是 `profiles/cmm_profile.c`（通用的 profile 入口），但前提是将本文件的函数声明改为非静态并包容编译条件差异。当前不建议合并，因为编译条件（`CONFIG_STA_SUPPORT && DOT11_EHT_BE`）独立于其他 profiles 子模块。
