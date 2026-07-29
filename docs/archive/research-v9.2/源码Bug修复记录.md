# 源码 Bug 修复记录

> 修复时间：2026-06-30
> 分支：tmp/v9.2-work

---

## Bug 1 — hnat_mcast.c:98 index>=16 写错寄存器 ✅ 已修复

**文件**：`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_mcast.c`

**问题**：index>=16 分支在第 98 行写 `mcast_h.u.value` 到 `PPE_MCAST_L_10` 寄存器，应写 `mcast_l.addr`。对比 index<16 的正确分支（第 92 行写 `mcast_l.addr`），这是复制粘贴错误。

**修复前**（第 93-99 行）：
```c
} else {
    index = index - 0x10;
    reg = hnat_priv->fe_base + PPE_MCAST_H_10 + ((index) * 8);
    writel(mcast_h.u.value, reg);
    reg = hnat_priv->fe_base + PPE_MCAST_L_10 + ((index) * 8);
    writel(mcast_h.u.value, reg);   // ❌ 应写 mcast_l.addr
}
```

**修复后**：
```c
} else {
    index = index - 0x10;
    reg = hnat_priv->fe_base + PPE_MCAST_H_10 + ((index) * 8);
    writel(mcast_h.u.value, reg);
    reg = hnat_priv->fe_base + PPE_MCAST_L_10 + ((index) * 8);
    writel(mcast_l.addr, reg);      // ✅ 写低位寄存器
}
```

**影响**：多队列组播场景（index>=16），组播 MAC 地址低位寄存器被写入错误值，导致组播转发出错。

---

## Bug 2 — hnat_mcast.c:160 `||` 应为 `|` ✅ 已修复

**文件**：同上

**问题**：第 160 行使用逻辑或 `||` 替代位或 `|`，导致 `mc_port` 恒为 0 或 1，无法同时设置 PDMA 和 GDMA1 两个位。

**修复前**（第 160 行）：
```c
group->mc_port = (MCAST_TO_PDMA || MCAST_TO_GDMA1);
```

**修复后**：
```c
group->mc_port = (MCAST_TO_PDMA | MCAST_TO_GDMA1);
```

**影响**：WiFi 和以太网同时有组播成员时，无法正确同时转发到 CPU（PDMA）和 GDMA1，组播流量可能只走一条路径。

---

## Bug 3 — wed_release_rx_token() 空实现 ✅ 已修复

**文件**（3 个副本，全部修复）：
- `package/mtk/drivers/warp/src/wed.c:391`
- `package/mtk/drivers/mt_wifi7/src/warp_driver/warp/wed.c:391`
- `package/mtk/drivers/mt_hwifi/src/warp_driver/warp/wed.c:391`

**问题**：函数永远返回 -1（失败），调用者 `warp_rx_bm.c:218` 检查 `== 0` 的成功路径从未执行。注释说明 token 释放由 WED_RX_BM 软件模块处理，本函数仅需确认 token 可重用。

**修复前**：
```c
int wed_release_rx_token(
    struct wed_entry *wed,
    u32 token_id)
{
    int ret = -1;
    return ret;
}
```

**修复后**：
```c
int wed_release_rx_token(
    struct wed_entry *wed,
    u32 token_id)
{
    /* Token release is handled by WED_RX_BM SW module;
     * this function acknowledges the caller that the token
     * can be reused. Previously returned -1 (always fail)
     * causing the rxbm_recycle_handler success path to be
     * unreachable.
     */
    return 0;
}
```

**影响**：WED RX Buffer Manager 的 recycle handler 中 token 回收成功路径从未执行，可能导致 RX token 泄漏。

---

## Bug 4 — warp_fwdl.c 固件版本检查缺失 ⚠️ 未修复（需硬件规格）

**文件**：`package/mtk/drivers/warp/src/mcu/warp_fwdl.c:274-298`

**问题**：驱动从固件 trailer 中读取了 chip_id、eco_ver、format_ver、ram_ver、ram_built_date、crc 共 7 个字段（第 274-282 行），但仅通过 `warp_dbg()` 打印日志（第 286-298 行），不做任何校验。如果放置了错误版本的 WOCPU 固件文件，驱动不会拒绝加载。

**不能安全修复的原因**：
- 缺少 MT7988 WOCPU 固件的预期 chip_id 值（release bin 中 chip_id=0x00，不是 0x7988）
- CRC 校验算法未文档化——不清楚固件的 CRC 计算方式是否与驱动可实现的算法一致
- 校验失败后的行为未定义——拒绝加载可能导致 WOCPU 不启动，放宽校验则无意义

**建议**：获取 MTK SDK 文档中关于 WOCPU 固件 trailer 的 CRC 算法和预期 chip_id 后，再添加校验逻辑。

---

## Bug 5 — warp_rx_bm.c 动态 BM tasklet 无锁保护 ⚠️ 未修复（需设计审计）

**文件**：`package/mtk/drivers/warp/src/warp_rx_bm.c:777-780`

**问题**：4 个 tasklet（`rbudge_refill_task`、`rbuf_alloc_task`、`rbuf_free_task`、`rbudge_release_task`）共享 `budget_grp`、`budget_head_idx`、`budget_tail_idx` 等数据结构，但未使用 `spin_lock` 保护。已识别 7 个竞争条件（含 use-after-free 风险）。

MT7988 4 核 SMP 系统上，4 个 tasklet 可能在不同 CPU 同时执行，并发概率非零。唯一的锁 `recy_lock` 仅在 `#ifdef EXTEND_POLLING` 下存在且仅保护 timer↔recycle 一对。

**不能安全修复的原因**：
- 需要理解 4 个 tasklet 的设计意图和期望的同步模型（独立 tasklet 设计可能是有意为之，依赖 Linux tasklet 不自重入的保证）
- 添加 spin_lock 需要精确分析每个 tasklet 访问哪些共享数据、读写模式、临界区范围
- 锁顺序设计不当可能导致死锁（4 个 tasklet 之间的依赖关系需要先梳理清楚）
- 性能影响——WED RX 路径是热路径，过度加锁会影响吞吐量

**建议**：先与 MTK SDK 上游对比确认此设计是否有意为之（可能上游已有修复版本）。如需自行修复，应先画出 4 个 tasklet 的数据依赖图，确定最小锁范围。

---

## 修复汇总

| Bug | 状态 | 修改文件数 | 风险 |
|-----|------|-----------|------|
| hnat_mcast.c:98 | ✅ 已修复 | 1 | 低（明显的复制粘贴错误） |
| hnat_mcast.c:160 | ✅ 已修复 | 1 | 低（明显的运算符错误） |
| wed_release_rx_token | ✅ 已修复 | 3（三驱动树同步） | 低（注释已说明由其他模块处理） |
| warp_fwdl.c | ⚠️ 未修复 | — | 需 MTK 固件规格文档 |
| warp_rx_bm tasklets | ⚠️ 未修复 | — | 需完整并发设计审计 |
