# N09: 实机第二轮诊断块 2-6 源码分析

> 第 10 项 中优先级 代码研究产物。2026-06-22 会话 17 归档。
> 来源：子 agent 仔细阅读后输出。
> 目的：记录实机第二轮诊断脚本块 2-6 的命令清单 + 对应仓内源码分析，供写入固件后实机执行参考。

---

## 1. 背景

第 10 项来源：`tmp/ai-sessions/MTK_CODE_REVIEW_20260622.md:233` 第 5 节"未读但可能相关的内容"表格第 10 行：

> | 10 | 实机第二轮诊断块 2-6（用户暂停未跑）| netifd 实际跑的 mtwifi.sh、UCI 字段名权威验证 |

诊断脚本：`/home/rz/桌面/diag-7230-round2.txt`（236 行，6 块）

已执行 vs 未执行：只执行过块 1（CONTEXT-9 + CONTEXT-12），块 2-6 全部未在实机执行。

---

## 2. 块 2：BSSColorValue 驱动真实生效值

### 2.1 目的

- 验证 wireless-mtk.js 改了 bss_color 改为 he_bss_color 字段名后，UCI 写 he_bss_color=N 是否真让驱动生效 N
- 验证 iwpriv ra0 show bss_color 是哪条子命令真正返回 BSS Color
- 验证 dat 文件中 BSSColorValue= 写入路径是否走通

### 2.2 仓内对应源码

- wireless-mtk.js:1090-1100：v8.1 头里 BSS Color UI 已由 commit 18005715 改成 he_bss_color，与实机 5.2 闭源固件保持一致
- mt7992.b0.dat:440 / mt7992.b1.dat:443：模板默认 BSSColorValue=255（IEEE 802.11ax 哨兵值），驱动接受 255 后自选
- dat 字段权威源：luci-app-mtk/.../mt_wifi_dev_cfg.htm:78、chip_cfg.htm:77

### 2.3 块 2 脚本内容

```sh
grep -n -i 'bsscolor|bss_color' /etc/wireless/mediatek/mt7992.b0.dat
grep -n -i 'bsscolor|bss_color' /etc/wireless/mediatek/mt7992.b1.dat
grep -n -i 'bsscolor|bss_color' /etc/wireless/mediatek/mt7992.1.dat
iwpriv ra0 show bss_color
iwpriv ra0 get_bss_color
iwpriv ra0 show heinfo
iwpriv ra0 show bsscolorinfo
iwpriv ra0 show he_bss_color
iwpriv rai0 show bss_color
iwpriv rai0 get_bss_color
iwpriv rai0 show heinfo
iwpriv rai0 show bsscolorinfo
uci show wireless | grep -i color
iwpriv ra0 set BSSColorValue=24
sleep 1; iwpriv ra0 show bss_color; iwpriv ra0 show heinfo
grep -i 'bsscolor' /etc/wireless/mediatek/mt7992.b0.dat
```

### 2.4 预期结果（基于源码推断）

- 五条 iwpriv show * 大概率 4 条 "unknown command"、1 条返回值
- 基于实机第一轮日志 bss_color_profile_enable: value = 255，最可能命中 iwpriv ra0 show heinfo 或 iwpriv ra0 show bss_color
- iwpriv set BSSColorValue=24 后 dat 文件不会变（iwpriv 只改 runtime 内存，不回写 dat）；但 iwpriv show 应返回 24

### 2.5 优先级

在设备上第 1 步必须执行（决定 BSS Color 链路是否真生效）

---

## 3. 块 3：内核模块与加速链路

### 3.1 目的

- 列出实机 lsmod 看 ko 加载链是否与推断一致
- 检查 /lib/modules/ 下是否真有 mt_whnat* / mtfwd* / mtk_warp* / mt_wifi* / mtk_wed* / *hnat*
- 检查 hnat debugfs 节点
- 检查 WED/warp debugfs
- ip -d link show br-lan + bridge link 看 DSA 重命名与 br-lan 端口组成

### 3.2 仓内对应源码

- mt_hwifi/Makefile：AUTOLOAD=$(call AutoLoad,55,mt_wifi mt_wifi_cmn mtk_hwifi,1)
- mt_warp/Makefile：AUTOLOAD=$(call AutoLoad,56,mtk_warp,1)
- mtk_wed：内核两套 ko：mediatek/mtk_wed.ko（DTS warp1/warp2 phandle）vs mt_wifi7/.../mtk_wed.ko（GPL hook）
- HNAT debugfs：hook_toggle、hnat_setting、qos_toggle、qdma_sch0/1、qdma_txq0..63
- DSA 重命名：v8.1 仓里 target/linux/mediatek/files-6.6/... 与 02_network 把 ETH 端口重命名 lan1/lan2.5g/wan2.5g

### 3.3 预期结果

- lsmod 应有 mt_wifi_cmn / mt_wifi / mtk_hwifi / connac_if / mtk_pci / mtk_wed / mt7992 / mtkhnat / mtk_warp 共约 9-12 个 mt_/mtk_ ko
- /sys/kernel/debug/hnat/ 应至少有 hook_toggle(默认 1)、hnat_setting、foe_dump、qos_toggle、qdma_*
- cat /sys/kernel/debug/hnat/hook_toggle 期望返回 1
- /sys/kernel/debug/mtk_wed* 应展示 wed0/wed1/wed2（mt7988a 三套 WED）
- ip -d link show br-lan 应展示主桥 + 子接口（lan1-4 + lan2.5g）

### 3.4 优先级

在设备上第 2 步必须执行——若 ko 链断（如 mtk_wed 未加载或 mtkhnat 未注册），后续 BSS Color/cipher 测试都没意义

---

## 4. 块 4：e2p / firmware / l1profile

### 4.1 目的

- 验证 /lib/firmware/e2p 是否存在
- 用 dd 读 BN0/BN1 MAC 对照 /dev/mtd2 factory 区
- cat /etc/wireless/mediatek/l1profile.dat 看 INDEX0_EEPROM_* 字段
- 读三道脚本源码日志

### 4.2 仓内对应源码

- REREAD_04_wifi_firmware_e2p_tailer.md（244 行）完整覆盖：
  - §3.2 三级提取：preinit 到 hotplug 到 init.d
  - §3.4 fallback BIN 路径：MT7992_EEPROM.bin 是 NULL EEPROM、MT7992_*_iPAiLNA.bin 是 SKU 模板
  - §4.4-4.6 WOCPU V3 tailer 格式
  - §6.5 EEPROM BIN 文件名解码（iPAiLNA / iFEMiLNA / 6500 / 7200）
  - §6.6 关键 EEPROM 偏移（MAC 0x4/0xa、SKU 0x0、Region 0x44 等）
- wifi_e2p.init v8.1 改动版（修复 hotplug 错过最早 request_firmware 时窗）

### 4.3 预期结果

- /lib/firmware/e2p 文件大小应是 6144 字节（mt7988a EEPROM 标准）
- 三个 BIN fallback：MT7992_EEPROM.bin（NULL）回退（fallback）到 MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin，再回退（fallback）到 MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin
- l1profile.dat 第 1 节有 INDEX0_EEPROM_NAME = MT7992_EEPROM.bin、INDEX0_EEPROM_FROM = 5（5=mtd factory）、INDEX0_OFFSET = 0、INDEX0_SIZE = 0xC00
- /dev/mtd2 0x1e001c 6 字节应与 /lib/firmware/e2p 0x4 偏移一致，表明 MAC patch 成功

### 4.4 优先级

在设备上第 3 步必须执行（与块 3 同时跑）——EEPROM 三级提取与 MAC patch 是 WiFi 启动失败的首查

---

## 5. 块 5：iwpriv 全清单 + 加密 + 多 VAP MAC

### 5.1 目的

- iwpriv ra0 2>&1 | head -200 拿到驱动支持的全部子命令清单
- iwpriv ra0 show stainfo 看关联站
- iwpriv ra0 show_ce / show_akmmap / show_cipher / show_security 看 cipher 能力位图
- iwpriv ra0 set EncrypType=GCMP256/GCMP128/TKIPAES/AES 实测驱动接受哪个 token
- ip link show ra0..ra3 / rai0..rai3 / apcli0 / apclii0 看多 VAP MAC 排列
- iwpriv ra0 e2p 0..12 读 EEPROM 前 16 个 word

### 5.2 仓内对应源码

- mtwifi.h:121-205：cipher bitmask 枚举 SEC_CIPHER_*
- security.c：bitmask 反查字符串 AES/TKIP/TKIPAES/CCMP256/GCMP128/GCMP256/BIP-*
- wireless-mtk.js:1485-1492（v8.1-debug commit 1fe0084a）：mtwifi 分支允许 auto/ccmp/gcmp256，禁 TKIP/TKIP+CCMP
- luci-app-mtk apcli.htm:164：APCli 屏蔽 GCMP256，允许 AES/TKIPAES/TKIP/WEP
- mtwifi_defs.lua enc2dat：把 UCI encryption 翻译成 dat AuthMode/EncrypType

### 5.3 预期结果

- iwpriv ra0 命令清单应有约 100-200 行子命令
- 如果 iwpriv ra0 set EncrypType=GCMP256 返回 OK + show_cipher 反映 GCMP256，表明驱动确认支持
- 如果 set EncrypType=TKIP 返回 OK，表明驱动其实接受 TKIP，v8.1-debug 屏蔽 TKIP 的 UI 决策变成纯安全策略
- ra0..ra3 / rai0..rai3 MAC：BSSID Num=4 时 last byte 递增
- iwpriv ra0 e2p 0 应返回 chip ID（0x7992 或 0x7988）；e2p 4 返回 BN0 MAC 前 2 字节；e2p a 返回 BN1 MAC 前 2 字节

### 5.4 优先级

在设备上第 4 步——驱动 cipher 真值未确认，块 5 跑完才能定

---

## 6. 块 6：UCI 字段名实验（破坏性，3 次 wifi reload）

### 6.1 目的

- 实验 A：UCI 加 wireless.MT7992_1_1.bss_color=20（保留 he_bss_color=24），wifi reload，看 dat BSSColorValue 是否变 20
- 实验 B：删 bss_color、改 he_bss_color=30，wifi reload，重复观察
- 实验 C：直接 iwpriv ra0 set BSSColorValue=33，wifi reload，看是否被脚本覆盖回 dat 值
- 比较 md5sum 看 dat 是否真被 mtwifi-cfg 重写

### 6.2 仓内对应源码

- wireless-mtk.js:1090 已改 bss_color 改为 he_bss_color（commit 18005715）
- mtwifi_cfg lua（package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg）：行 585 段有 BSS Color 翻译逻辑
- mtwifi.sh netifd：drv_mtwifi_init_device_config 未注册 he_bss_color / bss_color（CONTEXT-12 §2 抓出的关键事实）

### 6.3 预期结果

- 实验 A 期望：dat BSSColorValue 不变（lua 翻译走 he_bss_color，bss_color 被忽略）
- 实验 B 期望：dat BSSColorValue 变 30，iwpriv 返回 30，表明 v8.1 BSS Color UI 链路真生效
- 实验 C 期望：iwpriv set 33 立即生效，但 wifi reload 后 dat 值覆盖回 30

### 6.4 破坏性副作用

- 三次 wifi reload，每次 5-10 秒断流
- UCI 修改不复原（CONTEXT-7 §2.5 用户已确认）

### 6.5 优先级

在设备上第 5 步（需用户授权含三次 wifi reload 的破坏性同意）

---

## 7. v8.1-debug 历史记录补查

### 7.1 完整 commit 清单

唯一一个标题含 v8.1-debug 字面的 commit：

```
1fe0084a  v8.1-debug: restrict mtwifi cipher choices in UI and bump version
          / 在界面中限制 mtwifi 可选加密算法并升级版本号
```

### 7.2 commit 1fe0084a 完整 diff

作者：rz <xuruizhe891@outlook.com>
时间：2026-06-22 04:00:24 +0800

stat：
```
 configs/tl-7dr7230-v2.config                                       | 2 +-
 .../root/usr/share/luci-app-mtwifi-cfg/wireless-mtk.js             | 9 +++++++--
 2 files changed, 8 insertions(+), 3 deletions(-)
```

### 7.3 改动 1：configs/tl-7dr7230-v2.config:341

```diff
-CONFIG_VERSION_NUMBER="v8.1"
+CONFIG_VERSION_NUMBER="v8.1-debug"
```

### 7.4 改动 2：wireless-mtk.js:1482-1492

```diff
 			o.value('auto', _('auto'));
 			o.value('ccmp', _('Force CCMP (AES)'));
 			o.value('gcmp256', _('Force GCMP-256 (AES)'));
-			o.value('tkip', _('Force TKIP'));
-			o.value('tkip+ccmp', _('Force TKIP and CCMP (AES)'));
+			// mtwifi (MT7992/MT7988) 闭源驱动对 TKIP 系列加密支持不稳定，仅在非 mtwifi 驱动分支保留 TKIP 选项。
+			// mtwifi (MT7992/MT7988) closed-source driver does not reliably support TKIP-based ciphers,
+			// so keep TKIP options only for non-mtwifi drivers.
+			if (hwtype != 'mtwifi') {
+				o.value('tkip', _('Force TKIP'));
+				o.value('tkip+ccmp', _('Force TKIP and CCMP (AES)'));
+			}
```

### 7.5 v8.1 vs v8.1-debug 全部技术差异

| 维度 | v8.1 | v8.1-debug |
|---|---|---|
| CONFIG_VERSION_NUMBER | "v8.1" | "v8.1-debug" |
| 固件文件名后缀 | -v8.1.bin | -v8.1-debug.bin |
| mtwifi UI cipher 选项 | 5 个：auto/ccmp/gcmp256/tkip/tkip+ccmp | 3 个：auto/ccmp/gcmp256 |
| mac80211 UI cipher 选项 | 5 个 | 5 个（未变） |
| broadcom UI cipher 选项 | 5 个 | 5 个（未变） |

其他没有任何差异：
- 不改 dat 模板、不改 mtwifi_cfg lua、不改 mtwifi.sh、不改 mtwifi.h、不改 security.c
- 不改 driver ko、不改 DTS/DTSi/Kconfig/Makefile、不改任何 patch
- 不改 firewall4/turboacc/hnat
- kmod-mt7992_dbg 与 v8.1-debug 无关（CONTEXT-12 §4.3 已确认）

### 7.6 结论

v8.1-debug 与 v8.1 在二进制层面唯一区别是：(a) 版本号字符串 + (b) LuCI 前端 JS 中 3 行 if 包裹。固件其余部分完全一致。

---

## 8. 写入固件后执行顺序

1. 块 3（ko 链 + HNAT debugfs）：确认硬件基础正常
2. 块 4（e2p + l1profile）：确认 EEPROM 与 MAC patch
3. 块 2（BSSColorValue）：验证 BSS Color 链路
4. 块 5（iwpriv cipher）：验证 cipher 真值
5. 块 6（UCI 完整流程，需用户授权 3 次 wifi reload）：验证 UCI 到 dat 到 driver 完整流程
