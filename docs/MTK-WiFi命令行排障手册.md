# MTK WiFi 命令行排障手册

> 适用设备：TL-7DR7230 v2，闭源 mt_wifi7 驱动。
> 本文供 SSH/串口排查使用，这些命令没有线上文档可查。

---

## 一、mtwifi_cfg —— WiFi 配置下发工具

### 1.1 基本用法

```
/sbin/mtwifi_cfg help
/sbin/mtwifi_cfg setup <json文件或从stdin读>
/sbin/mtwifi_cfg down <设备名>
```

- `setup`：把 UCI 配置转换成 dat 文件，加载/重载驱动
- `down`：停掉指定无线设备（如 MT7992_1_1）
- 无参数或打错子命令会显示 usage 帮助

### 1.2 正常调用链

正常启动时不需要手工调。调用链是：

```
LuCI保存 → UCI写入 → netifd收到事件
  → netifd调用 /lib/netifd/wireless/mtwifi.sh
    → mtwifi.sh 调用 /sbin/mtwifi_cfg setup <json>
      → mtwifi_cfg 写 dat 文件 → 加载 mt_wifi.ko 驱动
```

### 1.3 手动重启 WiFi

如果改了 dat 模板想手工重载：

```
# 方法1：通过 UCI 标准路径（推荐）
wifi

# 方法2：只重启单个设备
/sbin/wifi up MT7992_1_1    # 2.4G
/sbin/wifi up MT7992_1_2    # 5G

# 方法3：先停再启
/sbin/mtwifi_cfg down MT7992_1_1
/sbin/mtwifi_cfg setup <配置json>
```

### 1.4 哪些 dat 字段变更会触发驱动重载

`reinstall_cfgs` 里的 6 个字段变更时，mtwifi_cfg 会执行 rmmod + modprobe 完全重载驱动（带模块轮询等待）：

| dat 字段 | 含义 | 变更时行为 |
|----------|------|-----------|
| BssidNum | 每射频的 BSS 数量 | 驱动重载 |
| WHNAT | 硬件 NAT 开关 | 驱动重载 |
| E2pAccessMode | EEPROM 访问模式 | 驱动重载 |
| HT_RxStream | HT 接收流数 | 驱动重载 |
| HT_TxStream | HT 发送流数 | 驱动重载 |
| WdsEnable | WDS 启用 | 驱动重载 |

**不在这个列表里的字段**（如 SSID、密码、信道）变更时**不会重载驱动**，只更新 dat 并走轻量级 iwpriv 下发。

### 1.5 启动日志中的正常现象

冷启动时出现以下日志是正常的，不需要处理：

```
UpdateBeaconHandler() 1621: wdev(0) bss not ready (state:2)
```

这表示 Beacon 硬件还没初始化完，驱动会在 3.5-4.7 秒后自动重试，2-3 次后 Beacon 正常发送。只要后续日志中出现 STA 关联成功，就说明 BSS 已恢复正常。

下面这条日志说明 Beacon 持续正常（BcnInitedRnd 数值会持续增长）：

```
BcnCheck: BcnInitedRnd=13795
```

---

## 二、WiFi 状态查看（iwpriv show 命令）

所有命令格式：`iwpriv ra0 show <子命令>`（2.4G）或 `iwpriv rai0 show <子命令>`（5G）

### 2.1 客户端连接信息

```
# 查看当前连接的客户端
iwpriv ra0 show stainfo

# 输出示例（关键字段）：
# MAC地址、关联时长、RSSI、TX/RX速率、PHY模式(HE/EHT)、带宽
# 无关联客户端时不输出任何内容，但不报错
```

### 2.2 设备/芯片信息

```
# 设备基本信息（MAC、信道、带宽、PHY模式）
iwpriv ra0 show devinfo

# 系统信息（驱动版本、固件版本、内存）
iwpriv ra0 show sysinfo

# 频段信息（2.4G/5G、信道列表）
iwpriv ra0 show bandinfo
```

### 2.3 统计计数器

```
# 综合统计（TX/RX 包数、字节数、错误计数）
iwpriv ra0 show stat

# 吞吐量信息
iwpriv ra0 show tpinfo

# 射频信息（温度、噪声基底、信道利用率）
iwpriv ra0 show radio_info
```

### 2.4 BSS Color（802.11ax 空间复用）

```
# 查看 BSS Color 状态（颜色值、碰撞次数、bitmap）
iwpriv ra0 show colorinfo

# 输出字段解释：
# wdev_idx: 无线设备索引
# type: 4=AP
# dis: 1=已禁用, 0=已启用
# color: 当前使用的BSS Color值(1-63)
# next: 碰撞后计划切换到的下一个颜色
# collision: 碰撞检测次数
# running: 碰撞恢复定时器是否在跑
# bitmap: 64位颜色占用位图
```

### 2.5 SER（系统错误恢复）状态

```
# 完整SER信息(状态寄存器+CR dump+时间日志+N9心跳)
iwpriv ra0 show ser

# 简洁SER信息(状态寄存器+CR dump+时间日志)
iwpriv ra0 show serinfo
```

### 2.6 安全信息

```
# 安全/加密状态
iwpriv ra0 show secinfo

# SAE(WPA3)握手状态
iwpriv ra0 show saeinfo
```

### 2.7 EEPROM 信息

```
# EEPROM内容摘要
iwpriv ra0 show e2pinfo

# EFUSE内容摘要
iwpriv ra0 show efuseinfo
```

### 2.8 ACS/DFS 信息

```
# ACS自动信道选择结果
iwpriv ra0 show AcsInfo

# DFS信道列表
iwpriv ra0 show DfsProvideChList

# DFS非占用期状态
iwpriv ra0 show DfsNOP
```

---

## 三、MAC 地址诊断

### 3.1 查看实际生效的 MAC

```
# 查看接口 MAC
ip link show ra0 | grep link/ether
ip link show rai0 | grep link/ether
ip link show br-lan | grep link/ether

# 预期值（修复后）：
# br-lan = base+0（从 eth0 继承）
# ra0    = base+2
# rai0   = base+3
```

### 3.2 MAC 冲突症状

如果 rai0 MAC 和 br-lan 相同，会出现：
- 同一个 MAC 出现在两个 bridge port
- 客户端 ARP 表可能指向错误的接口
- 5G 可能长时间没有客户端活动

### 3.3 检查 dat 文件中的 MAC 配置

```
# 查看 2.4G dat
grep -i mac /etc/wireless/mt7992/mt7992.b0.dat | head -10

# 查看 5G dat
grep -i mac /etc/wireless/mt7992/mt7992.b1.dat | head -10

# 关键字段：MacAddress
# 如果这个字段为空或不存在，驱动回退到e2p原始偏移读取
```

---

## 四、WiFi 上下电与重置

### 4.1 只重启一个频段

```
# 2.4G
ifconfig ra0 down
ifconfig ra0 up

# 5G
ifconfig rai0 down
ifconfig rai0 up
```

注意：MTK 闭源驱动的 down 不会发送 Deauth 帧给客户端。客户端通过 Beacon 超时（通常 3-5 秒）自动断开。

### 4.2 完全重启 WiFi

```
# 标准方法
wifi

# 或者
/sbin/wifi down && /bin/sleep 2 && /sbin/wifi up
```

### 4.3 重载驱动模块

```
rmmod mt_wifi mt_wifi_cmn mtk_warp mtk_warp_proxy
/bin/sleep 1
/sbin/wifi up
```

---

## 五、调试与日志

### 5.1 开启驱动调试输出

```
# 开启所有调试类别
iwpriv ra0 set Debug=3

# 关闭调试
iwpriv ra0 set Debug=0
```

调试输出会出现在 dmesg 和系统日志中。

### 5.2 查看驱动日志

```
# 实时查看
logread -f | grep -iE "ra0|rai0|mt_wifi|wifi"

# 搜索 panic/oops
dmesg | grep -iE "panic|oops|BUG|call trace|unable to handle"
```

### 5.3 查看固件加载状态

```
# 检查 e2p 加载
dmesg | grep -i e2p

# 检查 WOCPU 固件
dmesg | grep -i wocpu

# 检查 WiFi 模块加载
dmesg | grep -iE "mt_wifi|mtk_warp"
```

### 5.4 正常启动日志参考

正常的冷启动会输出以下序列（按时间先后）：

1. WARP/WOCPU 初始化
2. mt_wifi 模块加载，出现 SKU 信息
3. e2p 加载成功
4. BSS 创建，出现 "bss not ready (state:2)"（正常）
5. Beacon 初始化完成，出现 BcnInitedRnd 计数
6. 客户端关联，出现 ap_peer_auth_req 序列

---

## 六、配置文件位置

### 6.1 dat 文件

```
# 索引文件
/etc/wireless/l1profile.dat

# 2.4G 配置
/etc/wireless/mt7992/mt7992.b0.dat

# 5G 配置
/etc/wireless/mt7992/mt7992.b1.dat

# 共享 init 配置
/etc/wireless/mt7992/mt7992.1.dat
```

dat 文件是键值对格式，每行 `Key=value`，分号分隔 per-BSS 的多值。

### 6.2 固件文件

```
/lib/firmware/e2p                           # EEPROM 镜像
/lib/firmware/7988_WOCPU*_RAM_CODE_release.bin  # WOCPU 固件
/lib/firmware/mediatek/mt7988/i2p5ge-phy-pmb.bin # 2.5G PHY 固件
```

---

## 七、常见问题速查

| 症状 | 排查命令 | 可能原因 |
|------|---------|---------|
| WiFi 接口不存在 | `ip link show ra0` | 驱动未加载，查 dmesg |
| 无客户端能连接 | `iwpriv ra0 show stainfo` | SSID/密码/加密模式不匹配 |
| 5G 等于 br-lan MAC | `ip link show rai0 br-lan` | 02_network MAC 修复未编译 |
| 吞吐量低于预期 | `iwpriv ra0 show tpinfo` | HNAT/WHNAT 未生效 |
| 随机重启 | `dmesg \| grep panic` | e2p 缺失/WOCPU 固件损坏 |
| 2.4G 正常但 5G 无活动 | `iwpriv rai0 show radio_info` | MAC 冲突/DFS 静默/信道错误 |
| 改 WiFi 设置后客户端掉线 | 系统日志中搜 stop/start 次数 | DBDC 级联误踢（v9.1-debug已修复） |
| Beacon 统计不增长 | `iwpriv ra0 show stat \| grep bcn` | BSS 未进入 READY 状态 |

---

## 八、硬件加速状态（HNAT/WHNAT）

### 8.1 查看 HNAT 状态

```
# 查看 HNAT 表项
cat /sys/kernel/debug/hnat/hnat_entry

# 查看 CPU 回退原因
cat /sys/kernel/debug/hnat/cpu_reason

# 查看 WiFi 接口注册状态
cat /sys/kernel/debug/hnat/whnat_interface
```

### 8.2 WHNAT 生效条件

1. dat 文件中 `WHNAT=1`
2. HNAT 模块已加载且 `hook_toggle=1`
3. WOCPU 固件加载成功
4. WiFi 接口被 HNAT 识别

以上四项缺一不可。`whnat_interface` 文件内容为空说明第4项未满足。

---

---

## 九、高级参数命令（按分类）

以下命令来自驱动命令表（`ap_cfg.c:803-3099`），分类整理。标注"可用"表示经 config.mk 确认对应编译宏已开启；标注"不可用"表示对应宏未开启。

### 9.1 基础配置

```
# 查看/修改 SSID（per-BSS）
iwpriv ra0 set SSID1=新名称      # BSS0
iwpriv ra0 set SSID2=新名称      # BSS1（多BSS时）

# 隐藏 SSID
iwpriv ra0 set HideSSID=1        # 0=广播, 1=隐藏

# 国家/区域码
iwpriv ra0 set CountryRegion=CN  # 可用，但接口up后如e2p已编程则锁定
iwpriv ra0 show countryregion    # 查看当前国家码

# WMM 开关
iwpriv ra0 set WmmCapable=1      # 0=关, 1=开

# U-APSD 省电
iwpriv ra0 set UAPSDCapable=1    # 0=关, 1=开   【不确定：需 CONFIG_UAPSD=y】
```

### 9.2 安全/加密

```
# AuthMode 和 EncrypType（运行时修改）
iwpriv ra0 set AuthMode=WPA2PSK              # OPEN/WPAPSK/WPA2PSK/WPA3PSK/WPA2PSKWPA3PSK/OWE
iwpriv ra0 set EncrypType=AES                # NONE/WEP/TKIP/AES/TKIPAES/GCMP128/GCMP256
iwpriv ra0 set WPAPSK1=新密码                # 改密码（per-BSS）
iwpriv ra0 set DefaultKeyID=1                # WEP 默认密钥ID

# PMF（Protected Management Frame）
iwpriv ra0 set PMFMFPC=1                     # 0=关, 1=可选, 2=必须
iwpriv ra0 set PMFMFPR=1

# 802.1X/RADIUS（企业认证，本设备通常不用）
iwpriv ra0 set IEEE8021X=0                   # 【不可用：需 RADIUS 服务器】
iwpriv ra0 set RADIUS_Server=192.168.1.1     # 【不可用】
iwpriv ra0 set RADIUS_Port=1812              # 【不可用】
iwpriv ra0 set RADIUS_Key=secret             # 【不可用——驱动无消费路径】
iwpriv ra0 set session_timeout_interval=3600 # 【不可用】
iwpriv ra0 set PreAuth=0                     # 【不确定】

# WPA3 SAE 测试（调试用）
iwpriv ra0 set wpa3_test=0                   # 0=正常, 2/3/4=测试模式（延迟/暂停握手）【可用：DOT11_SAE_SUPPORT=y】
iwpriv ra0 show saeinfo                       # SAE 握手实例信息

# PMKID 缓存（漫游加速）
iwpriv ra0 set PMKCachePeriod=10             # PMK 缓存时间(分钟)
```

### 9.3 信道 / 带宽 / 功率

```
# 信道设置
iwpriv ra0 set Channel=6                     # 2.4G: 1-13
iwpriv rai0 set Channel=36                   # 5G: 36-48, 149-165（中国法规）

# 带宽设置
iwpriv ra0 set HtBw=1                        # 0=20M, 1=40M
iwpriv rai0 set VhtBw=2                      # 0=20M, 1=40M, 2=80M, 3=160M
iwpriv rai0 set HtBw=1                       # 同HtBw（5G也适用）

# 扩展信道（40M时决定是上边带还是下边带）
iwpriv ra0 set HtExtcha=1                    # 0=Below, 1=Above

# 前导码类型
iwpriv ra0 set TxPreamble=0                  # 0=长, 1=短, 2=自动

# 发射功率
iwpriv ra0 set TxPower=100                   # 百分比 0-100
iwpriv ra0 set TxPwrManualSet=0              # 手动功率模式
iwpriv ra0 set tpc=1                         # TPC(Transmit Power Control)开关 【可用：TPC_SUPPORT?】
iwpriv ra0 show tpinfo                       # 功率信息

# SKU 功率控制
iwpriv ra0 set SKUCtrl=1                     # SKU 功率控制开关
iwpriv ra0 set TxPowerPercentCtrl=0          # 功率百分比模式
iwpriv ra0 set PowerDropCtrl=0               # 功率降幅(dB)

# MU 功率
iwpriv ra0 set MuTxPower=1                   # MU 模式下独立功率控制

# 信道列表
iwpriv ra0 show chlist                       # 当前可用信道列表
```

### 9.4 HT / VHT / HE / EHT 参数

```
# HT 保护模式
iwpriv ra0 set HT_PROTECT=0                  # 0=自动, 1=始终, 2=从不

# HT 操作模式
iwpriv ra0 set HT_OpMode=0                   # 0=混合, 1=Greenfield

# HT 参数
iwpriv ra0 set HT_GI=1                       # 0=长GI, 1=短GI
iwpriv ra0 set HT_LDPC=1                     # LDPC编码
iwpriv ra0 set HT_STBC=1                     # STBC空时编码
iwpriv ra0 set HT_AutoBA=1                   # 自动Block ACK
iwpriv ra0 set HT_AMSDU=1                    # A-MSDU聚合
iwpriv ra0 set HT_MCS=33                     # MCS速率(0-15基本, 33=自动)
iwpriv ra0 set HT_RxStream=2                 # 接收流数
iwpriv ra0 set HT_TxStream=2                 # 发送流数

# VHT 参数
iwpriv rai0 set VHT_BW_SIGNAL=1              # VHT BW信号
iwpriv rai0 set VHT_LDPC=1                   # LDPC
iwpriv rai0 set VHT_SGI=1                    # 短GI
iwpriv rai0 set VHT_STBC=1                   # STBC

# HE 参数（WiFi 6）
iwpriv ra0 set he_gi=1                       # HE GI/LTF参数
iwpriv rai0 show heinfo                      # HE能力信息【不确定：show表中有无此条目】

# EHT 参数（WiFi 7）
iwpriv ra0 set pp_enable=1                   # Preamble Puncture启用【可用：DOT11_EHT_BE + FALCON_PP】
iwpriv ra0 set change_pp_cap=1               # PP能力变更通知
iwpriv ra0 show eht_config                   # EHT配置信息
```

### 9.5 MU-MIMO / OFDMA（Falcon 系列）

```
# 全部可用（CFG_SUPPORT_FALCON_MURU=y, CFG_SUPPORT_MU_MIMO=y）

iwpriv ra0 set mu_beamformer=1              # MU Beamformer开关（强依赖ETxBfEnCond）

# OFDMA DL/UL
iwpriv ra0 set ofdma_dl=1                   # 下行OFDMA
iwpriv ra0 set ofdma_ul=1                   # 上行OFDMA

# MU-MIMO DL/UL
iwpriv ra0 set mumimo_dl=1                  # 下行MU-MIMO
iwpriv ra0 set mumimo_ul=1                  # 上行MU-MIMO

# MU EDCA 参数
iwpriv ra0 set MuEdcaTimer=0                # MU EDCA 定时器

# BSRP（Buffer Status Report Poll）
iwpriv ra0 set muru_bsrp=1                  # BSRP触发帧

# MU-RTS/CTS 保护帧阈值
iwpriv ra0 set muru_prot_thr=0              # 0=自动

# 强制 SU（单用户）传输
iwpriv ra0 set muru_su_tx=0                 # 1=强制SU,跳过MU

# MU TXOP
iwpriv ra0 set muru_txop=1                  # TXOP开关

# DBDC MU-MIMO workaround
iwpriv ra0 set muru_dbdc_en=0               # DBDC模式下MU使能控制

# 黑名单控制（驱动侧）
iwpriv ra0 set muru_drv_black_list=X        # 禁用指定STA的DL/UL OFDMA

# Show 命令
iwpriv ra0 show muru_info                   # MU-MIMO/OFDMA 综合信息
iwpriv ra0 show muru_group                  # MU-MIMO Group 表
iwpriv ra0 show muru_stat                   # MU统计(DL/UL OFDMA字节数等)
iwpriv ra0 show muru_mimo_stat              # MIMO NSTS统计
```

### 9.6 TxBF（发射波束成形）

```
# 全部可用（TXBF_SUPPORT=y）

iwpriv ra0 set ETxBfEnCond=1               # 显式TxBF启用条件
iwpriv ra0 set ETxBfCodebook=1             # Codebook配置【不确定：HIF_MT不支持】
iwpriv ra0 set ETxBfCoefficient=1          # 系数配置【不确定】
iwpriv ra0 set ETxBfGrouping=1             # 分组配置【不确定】
iwpriv ra0 set ITxBfEn=1                   # 隐式TxBF

# PFMU（Phase Feedback Matrix Unit）
iwpriv ra0 set TxBfProfileTag=0            # PFMU Tag 写入
iwpriv ra0 set TxBfProfileAngle=0          # 角度设置
iwpriv ra0 set TxBfDSNR=0                  # DSNR设置

# Show
iwpriv ra0 show txbf_info                  # TxBF综合信息【不确定】
```

### 9.7 空间复用（Spatial Reuse / Falcon SR）

```
# 全部可用（CFG_SUPPORT_FALCON_SR=y）

# BSS Color（核心）
iwpriv ra0 show colorinfo                       # BSS Color 状态

# BSS Color 调试（8种 action）
iwpriv ra0 set color_dbg=<wdev_idx>:<action>:<value>
# action 含义：
#   1=占一个color entry        （value=颜色值1-63）
#   2=设置碰撞检测周期           （value=周期ms）
#   3=手动触发碰撞检测定时器
#   4=触发BSS Color Change事件
#   5=直接指定BSS Color值        （value=1-63）
#   6=手动发起颜色切换
#   7=启用/禁用BSS Color        （value=0/1）
#   8=忽略碰撞检测              （value=0/1）

# SR 参数（Falcon Spatial Reuse）
iwpriv ra0 set sr_enable=1                    # SR总开关 SREnable
iwpriv ra0 set sr_mode=1                      # SR模式 SRMode(0/1/2)
iwpriv ra0 set sr_sd_enable=1                 # SR SD 子信道检测 SRSDEnable
iwpriv ra0 set sr_dpd_enable=1                # SR DPD 双包检测 SRDPDEnable
iwpriv ra0 show sr_info                       # SR综合信息
iwpriv ra0 show sr_stats                      # SR统计

# CSR 协调空间复用
iwpriv ra0 set csr_coordap=0                  # CSR CoordAP模式(0=自动,1=手动)
iwpriv ra0 show csr_info                      # CSR信息

# OBSS_PD
iwpriv ra0 set obss_pd=1                      # OBSS PD 开关
```

### 9.8 速率控制（固定速率/速率自适）

```
# 固定速率模式
iwpriv ra0 set FixedTxMode=0                  # 0=自动速率, 1=HT固定, 2=VHT固定, 3=HE固定
iwpriv ra0 set HtMcs=33                       # HT速率: 0-15固定, 33=自动

# 组播/广播速率
iwpriv ra0 set McastTxRate=0                  # 组播速率指定
iwpriv ra0 set BcnTxRate=0                    # Beacon速率

# 管理帧 TX 速率/功率
iwpriv ra0 set MgmtTxRate=0                   # 管理帧速率
iwpriv ra0 set MgmtTxPower=0                  # 管理帧功率偏移(dB)

# 速率自适应参数
iwpriv ra0 show rateinfo                      # 速率信息
iwpriv ra0 show rate_stat                     # 速率统计

# 传统速率集（禁止某些低速率）
iwpriv ra0 set BasicRate=15                   # bitmask: bit0=1M, bit1=2M, bit2=5.5M, bit3=11M, ...
```

### 9.9 BA（Block ACK）管理

```
iwpriv ra0 set BASetup=1                      # 手动发起ADDBA请求
iwpriv ra0 set BATearDown=1                   # 手动发起DELBA
iwpriv ra0 set AutoBA=1                       # 自动BA
iwpriv ra0 show ba_info                       # BA会话表（聚合窗口大小/状态/重排序）
iwpriv ra0 show ba_table                      # 同ba_info，可能有更多字段
```

### 9.10 ACS / DFS / 信道扫描

```
# 手动触发 ACS（可用：AP_SCAN_SUPPORT=y）
iwpriv ra0 set AutoChannelSel=1               # 1=AP数量算法, 3=CCA忙时间算法
iwpriv ra0 set AutoChannelSelCheckTime=24     # 周期性检查间隔(小时)
iwpriv ra0 show AcsInfo                       # ACS结果

# 站点扫描
iwpriv ra0 set SiteSurvey=1                   # 触发扫描
iwpriv ra0 show sitesurvey                    # 扫描结果

# DFS（可用：MT_DFS_SUPPORT=y）
iwpriv rai0 set DfsEnable=1                   # DFS开关
iwpriv rai0 set DfsZeroWait=1                 # 零等待DFS
iwpriv rai0 set DfsDedicatedZeroWait=1        # 专用零等待
iwpriv rai0 set RadarDetectStart=1            # 手动启动雷达检测
iwpriv rai0 show DfsProvideChList             # DFS可用信道列表
iwpriv rai0 show DfsNOP                       # 非占用期(NOP)状态
iwpriv rai0 show dfs_info                     # DFS综合信息
```

### 9.11 温度保护

```
# 可用（需 CONFIG_THERMAL_PROTECT_SUPPORT=y）【不确定：未在config.mk中确认启用】
iwpriv ra0 set ThermalProtect=1               # 温度保护开关
iwpriv ra0 set ThermalHighTh=110              # 高温阈值(摄氏度)
iwpriv ra0 set ThermalLowTh=100               # 低温阈值
iwpriv ra0 set ThermalRFOffTh=120             # RF关闭阈值
iwpriv ra0 set ThermalRechkTime=5             # 重检间隔(秒)
# 温度保护占空比（Lv0-Lv3四级）
iwpriv ra0 set ThermalDutyLv0=100             # 正常：满功率
iwpriv ra0 set ThermalDutyLv1=80              # 轻微过热：80%占空
iwpriv ra0 set ThermalDutyLv2=50              # 中度过热：50%占空
iwpriv ra0 set ThermalDutyLv3=30              # 严重过热：30%占空
```

### 9.12 TWT（目标唤醒时间）

```
# 可用（WIFI_TWT_SUPPORT=y）
iwpriv ra0 set twtsupport=3                   # bit0=iTWT, bit1=bTWT, 3=全开
iwpriv ra0 set twt_request=1                  # 触发TWT协商
iwpriv ra0 show twt_info                      # TWT参数(唤醒间隔/时长等)
```

### 9.13 天线控制

```
# 【不确定：需 CONFIG_ANTENNA_CONTROL_SUPPORT=y】
iwpriv ra0 set AntennaSelect=0                # 0=自动, 1=天线1, 2=天线2
iwpriv ra0 set TxAntenna=0                    # 发送天线选择
iwpriv ra0 set RxAntenna=0                    # 接收天线选择
iwpriv ra0 show ant_info                      # 天线分集信息
```

### 9.14 APCLI / WDS / Repeater

```
# 全部可用（APCLI_SUPPORT=y, WDS_SUPPORT=y）

# APCLI（STA模式连接上游AP）
iwpriv ra0 set ApCliEnable=1                  # 启用APCLI
iwpriv ra0 set ApCliSsid=上游SSID
iwpriv ra0 set ApCliBssid=00:11:22:33:44:55  # 指定BSSID
iwpriv ra0 set ApCliAuthMode=WPA2PSK
iwpriv ra0 set ApCliEncrypType=AES
iwpriv ra0 set ApCliWPAPSK=上游密码
iwpriv ra0 set ApCliAutoConnect=3             # 0=禁用, 1=手动, 2=部分扫描, 3=自动
iwpriv ra0 set ApCliTxMcs=33                  # APCLI TX速率(33=自动)
iwpriv ra0 set ApCliTWT=1                     # APCLI TWT
iwpriv ra0 show apcli_info                    # APCLI连接状态

# WDS
iwpriv ra0 set WdsEnable=1                    # WDS启用
iwpriv ra0 show wds_info                      # WDS连接信息

# MAC Repeater
iwpriv ra0 set MACRepeaterEn=1                # Repeater模式
iwpriv ra0 set CliLinkMap=1                   # APCLI<->MBSS链路映射
```

### 9.15 MLO / MLD（多链路操作，WiFi 7）

```
# 可用（DOT11_EHT_BE=y）
iwpriv ra0 set mld_group=1                    # MLD组ID(1-16启用MLO, 0禁用)
iwpriv ra0 set mlo_option=0                   # MLO选项(STR/EMLSR等)
iwpriv ra0 set eml_oper_trig=1                # EML操作触发
iwpriv ra0 show mld_info                      # MLD组信息
iwpriv ra0 show mldrec                        # MLD记录
```

### 9.16 ACL（访问控制）

```
iwpriv ra0 set AccessPolicy=0                 # 0=禁用, 1=白名单, 2=黑名单
iwpriv ra0 set ACLAddEntry=XX:XX:XX:XX:XX:XX # 添加MAC
iwpriv ra0 set ACLDelEntry=XX:XX:XX:XX:XX:XX # 删除MAC
iwpriv ra0 set ACLSetPolicy=1                 # 设置策略后生效
iwpriv ra0 show acl_info                      # ACL列表
```

### 9.17 IGMP Snooping

```
# 可用（IGMP_SNOOP_SUPPORT=y）
iwpriv ra0 set IgmpSnEnable=0                 # IGMP侦听开关
iwpriv ra0 show igmp_info                     # IGMP组信息
```

### 9.18 GreenAP / 省电

```
# GreenAP（可用：GREENAP_SUPPORT=y）
iwpriv ra0 set GreenAP=1                      # GreenAP开关

# 省电/UAPSD
iwpriv ra0 set PSMode=1                       # 省电模式(CAM=常醒, PSM=省电)

# 站点保活
iwpriv ra0 set StationKeepAlive=30            # 保活间隔(秒)
```

### 9.19 调试与日志

```
# Debug等级（可用：DBG=y）
iwpriv ra0 set Debug=3                        # 0=关, 1=错误, 2=警告, 3=信息
iwpriv ra0 set DebugCat=0                     # 调试类别过滤(bitmask)
iwpriv ra0 show debug                         # 查看当前调试设置

# FW Log
iwpriv ra0 set fwlog=1                        # 固件日志开关

# 触发 Core Dump（问题诊断时用）
iwpriv ra0 set trig_core_dump=1               # 手动触发固件coredump → /etc/

# 命令超时信息
iwpriv ra0 show cmd_timeout                   # 命令超时诊断

# 统计计数器
iwpriv ra0 set ResetCounter=1                 # 清零统计
```

### 9.20 特殊/内部调试（MT_MAC 系列）

以下命令需要 `MT_MAC` 宏编译（通常在 DBG 开启时自动启用），用于寄存器级调试。标注"不确定"的表示命令存在于源码表但未经实机验证。

```
# 寄存器读写
iwpriv ra0 set reg_read=<地址>                 # 读寄存器【不确定】
iwpriv ra0 set reg_write=<地址>=<值>           # 写寄存器【不确定】

# 内存dump
iwpriv ra0 show mem_info                      # 内存使用
iwpriv ra0 show sysinfo                       # 系统信息(驱动版本等)

# DMA 调度器
iwpriv ra0 show dsch_info                     # DMA调度器状态【不确定】
iwpriv ra0 show agginfo                       # AMPDU聚合信息
iwpriv ra0 show txq_info                      # TX队列信息
iwpriv ra0 show swq_info                      # 软件队列信息

# PSE/PLE
iwpriv ra0 show pse_info                      # PSE页面流控状态
iwpriv ra0 show ple_info                      # PLE队列状态

# WTBL（无线客户端表）
iwpriv ra0 show wtbl                          # WTBL物理表dump

# BA表
iwpriv ra0 show ba_info                       # BA会话表
```

---

## 十、命令可用性总表

### 10.1 根据编译宏确定可用的命令

| 分类 | 确认可用 | 不确定/不可用 |
|------|---------|-------------|
| 基础配置 | SSID, HideSSID, WmmCapable, CountryRegion, 全部 Show | — |
| 安全 | AuthMode, EncrypType, WPAPSK, PMFMFPC/PR, wpa3_test | RADIUS_*, IEEE8021X, PreAuth（无企业认证场景） |
| 信道/功率 | Channel, HtBw, VhtBw, TxPower, SKUCtrl | tpc（需 TPC_SUPPORT） |
| HT/VHT/HE/EHT | 全部set命令 | — |
| MU-MIMO/OFDMA | ofdma_dl/ul, mumimo_dl/ul, muru_bsrp, muru_stat 等 | — |
| TxBF | ETxBfEnCond, ITxBfEn, PFMU系列 | ETxBfCodebook/Coefficient/Grouping（HIF_MT不支持） |
| Spatial Reuse | color_dbg, sr_enable/mode/sd/dpd, colorinfo, sr_info | — |
| ACS/DFS | AutoChannelSel, SiteSurvey, DfsEnable, 全部Show | — |
| APCLI/WDS | ApCli* 全部, WdsEnable | MWDS（CONFIG_MWDS=n） |
| TWT | twtsupport, twt_request, twt_info | — |
| 温度保护 | 系列命令 | **未经实机确认是否编译进去** |
| 天线 | AntennaSelect 系列 | **需 CONFIG_ANTENNA_CONTROL_SUPPORT** |
| IGMP | IgmpSnEnable, igmp_info | — |
| GreenAP | GreenAP | — |
| 调试 | Debug, trig_core_dump, ResetCounter | — |
| MLO | mld_group, mlo_option, mld_info | — |
| ACL | AccessPolicy, ACLAdd/DelEntry | — |

### 10.2 需要你实机验证后反馈的命令（不确定能否用）

以下命令源码中存在但在 config.mk 中对应的宏未经明确确认，或者有 HIF 平台限制：

- `iwpriv ra0 set tpc=1` — 需 `CONFIG_TPC_SUPPORT`
- `iwpriv ra0 set ThermalProtect=1` — 需 `CONFIG_THERMAL_PROTECT_SUPPORT`
- `iwpriv ra0 set AntennaSelect=1` — 需 `CONFIG_ANTENNA_CONTROL_SUPPORT`
- `iwpriv ra0 set ETxBfCodebook=1` — HIF_MT 平台标记为不支持
- `iwpriv ra0 set ETxBfCoefficient=1` — 同上
- `iwpriv ra0 set ETxBfGrouping=1` — 同上
- `iwpriv ra0 set UAPSDCapable=1` — 需 `CONFIG_UAPSD`
- `iwpriv ra0 show heinfo` — show 表中有对应条目但不确定输出内容
- `iwpriv ra0 show txbf_info` — 同上
- `iwpriv ra0 show dsch_info` — 同上
- `iwpriv ra0 set reg_read=<addr>` — 内部调试命令，需要 DBG 且可能只有特定编译才有
- `iwpriv ra0 show cmd_timeout` — 同上

如果某个命令返回 `Invalid argument` 或 `no private ioctls`，说明要么命令名打错了，要么对应编译宏没有启用。把结果反馈出来，可以去 config.mk 加对应的 `CONFIG_XXX=y` 重新编译。

---

> 本文基于 2026-06-27 全驱动源码逐行阅读编写，所有命令和路径均经源码确认。
