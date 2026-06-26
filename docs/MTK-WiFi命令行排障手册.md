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

> 本文基于 2026-06-27 全驱动源码逐行阅读编写，所有命令和路径均经源码确认。
