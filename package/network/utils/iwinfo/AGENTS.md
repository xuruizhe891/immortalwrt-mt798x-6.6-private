# iwinfo 目录工作准则

> 本文件只放「进场时不带上就会系统性走错」的内容。通用方法论见 0802 文档保管仓（`/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353`）的 `docs/SYSTEM.md` 与 `docs/01-rules.md`；798x 仓根目录没有 `docs/`。
> 本目录是上游 `iwinfo.git` 源码加本地 `src/` 附加文件与 `patches/` 补丁，不是完整源码树；界面层在 `package/mtk/applications/luci-app-mtwifi-cfg/`，配置面在 `package/mtk/applications/mtwifi-cfg/`，rpcd 插件源码在 rpcd 包内，三者都不在本目录。
> 本文件不写会随代码基线变化的值（文件条数、行号、结构体大小、版本号、Hash、实测条数）；需要时按第 2 节与第 4 节的命令现取。引用任何历史文档的结论前先按第 5 节复核。

**文档时效义务**：本文件及其中引用的文档，若与当次代码、构建产物或实机读数不符，即属过期。发现过期时，先向使用者说明过期处与当次证据，再重新阅读对应代码与产物，更新本文件及相关文档。修改后不提交，但必须修正；不得以「历史记录」「上次已验证」为由保留过期内容。

## 0. 这些约束为什么存在

本目录没有自动化测试。编译通过只证明文件被装进库，不证明后端被选中、函数指针非空、驱动 ioctl 的 case 编入、返回字段含义正确；这些只能在源码、构建产物与实机三处对照中验证。

一个子命令是否可用，由四层共同决定，缺一层就可能得出错误结论：
1. CLI 是否把该子命令分派到目标函数（按首字母分派，见 3.1）；
2. `iwinfo_ops` 中对应函数指针是否非空（现役 `mtk_ops` 已补齐，见 3.3 与 6 节）；
3. `iwinfo_backend` 是否选中 mtk 后端（backends 顺序在前，见 2 节）；
4. 驱动侧对应私有命令或标准 ioctl 的 case 是否在本构建编入（见 4.1 与 4.2）。

本目录还存在三类系统性误判来源：同名文件多副本（源码树、构建树、设备库）；历史文档结论过期（例如 0802 仓 0536 的旧结论称 `assoclist`/`htmode`/`country` 失效，当前固件实测可用）；把「命令存在」「方法存在」「源码里有」当成「本构建可用」。

## 1. 目录结构与编译归属

1.1 文件角色：
- `Makefile`：包定义、上游源码版本与 hash、`BACKENDS`、ABI 版本；版本类取值现取，不写死。
- `patches/0001-support-mt798x.patch`：MTK 后端接线的唯一入口。它向构建树 `Makefile` 加入 `-DUSE_MTK` 与 `iwinfo_mtk.o iwinfo_mtk_rate.o`，向 `include/iwinfo.h` 加入 `mtk_ops` 声明与速率字段，向 `iwinfo_lib.c` 的 `backends[]` 加入 `mtk_ops`，向 CLI 与 Lua 绑定加入 mtk 方法，并修改 `iwinfo_utils.c` 的 mtd 标识读取。
- `patches/0002-skip-ioctl-ifdown.patch`：只在构建树生效，改 `mtk_ioctl`，命令不是 `SIOCGIFFLAGS` 且接口未 up 时直接返回 -1。
- `patches/100-multi_radio.patch`：只改 nl80211 后端与 `api/nl80211.h`，与 mtk 后端无关。判断 mtk 行为时不得用它推断。
- `src/`：本地附加源码。`iwinfo_mtk.c`、`iwinfo_mtk_ccode.c`、`iwinfo_mtk_rate.c`、`mtwifi.h` 参与编译；`iwinfo_mtk_l1util.c` 是死文件（无任何文件 include，构建树无对应 `.o`），`mtwifi.h` 中相关声明也是死声明。

1.2 构建准备方式：`Build/Prepare/Default` 把 `src/` 复制进 `PKG_BUILD_DIR`，再应用 `patches/`。因此源码树的 `src/` 是未打补丁形态，构建树是打过补丁形态；在源码树里找不到补丁新增内容属正常。

1.3 编译归属判据：
- 文件是否参与编译，以构建树的 `.o`、`.o.cmd` 与 `IWINFO_LIB_OBJ` 为准，不以 `src/` 里有 `.c` 为准。
- 宏是否生效，以 `.o.cmd` 的 `-D` 全集为最终裁判；`BACKENDS` 与包 Makefile 只是输入。
- `0001` 接入的是 `iwinfo_mtk.o iwinfo_mtk_rate.o` 两个对象；`iwinfo_mtk_l1util.o` 不在其中。

1.4 三处对照：源码、构建树、设备库不是同一对象。源码与构建树的差异只应是 `0002` 补丁的 `mtk_is_ifup` 追加；若出现其他差异，先查补丁顺序与 `Build/Prepare` 状态。设备库与构建树库用 sha256 对照，只有内容相同才能说「设备运行的是该构建的同一份二进制」；部署时间早于构建时间时，只能断言内容相同，不能断言部署来源。

1.5 版本与 ABI：上游版本、`PKG_SOURCE_VERSION`、`IWINFO_ABI_VERSION` 现取 Makefile；设备库文件名与 ABI 后缀必须与 Makefile 一致。设备上同时存在旧版备份是替换操作的结果，不是当前库。

判错：看到 `src/` 里有 `.c` 就认为全部参与编译；看到源码树没有补丁内容就认为补丁未打；用源码树的 `iwinfo_mtk.c` 直接代表设备库；只看 `BACKENDS` 变量就断言后端已编入。

## 2. 后端选择与设备名解析

2.1 `backends[]` 的顺序由 `iwinfo_lib.c` 决定，`0001` 把 mtk 追加在末尾；本包 Makefile 的 `BACKENDS` 当前为 nl80211 与 mtk，实际编入哪些后端以构建树 `.o.cmd` 的 `-D` 全集为准。`iwinfo_backend` 按顺序调用每个后端的 `probe`，第一个命中即返回。

2.2 `nl80211_probe` 以能否取得 wiphy 为判据；MTK 私有接口没有 `phy80211` 节点时不命中。设备 `iwinfo ra0 info` 的 `Type: mtk` 是后端选择正确的直接证据；反过来，同名的 `ra0` 在别的驱动上可能命中 nl80211，不能只看接口名。

2.3 `mtk_probe` 的判据分两段：接口名含 `ra` 或 `apcli` 时直接命中；否则要求传入的是 uci `wireless` 的 `wifi-device` 段名，且该段 `type=mtwifi`、`phy` 选项非空。传普通接口名（非 `ra`/`apcli`）不会命中 uci 分支。

2.4 `mtk_dev2phy` 同样分两段：接口名含 `ra`/`apcli` 直接返回；否则按 uci 段名查 `phy`，复制到静态缓冲后再释放 uci 上下文。它返回的是静态缓冲，调用者必须在同一次调用内立即使用，不能跨调用持有，也不能用于需要并发的路径。

2.5 两种设备名形态必须分清：CLI 通常传接口名（`ra0`、`rai0`）；LuCI 与 rpcd 通常传 uci 段名（如 `MT7992_1_1`）。段名路径会走 uci 的 `band` 分支；接口名路径在 `hwmodelist`/`htmodelist` 中命中 uci 失败后回退 `freqlist`。把接口名当段名，或把段名当接口名，都会得到不同的能力位图或空结果。

判错：只看 `Type` 输出就推断后端，不核对 `backends[]` 与 probe；把 `ra` 前缀判断当成对所有接口生效；把 `mtk_dev2phy` 的静态缓冲当普通字符串保存。

## 3. 调用面：CLI、ubus、LuCI 与 ACL

3.1 CLI 子命令按首字母分派，不校验完整名称：`i`→info、`s`→scan、`t`→txpowerlist、`f`→freqlist、`a`→assoclist、`c`→countrylist、`h`→htmodelist；其他首字母打印 `Unknown command`。因此：
- `iwinfo ra0 htmode` 与 `iwinfo ra0 htmodelist` 都执行 htmodelist，输出相同；
- `iwinfo ra0 country` 与 `iwinfo ra0 countrylist` 都执行 countrylist；
- `iwinfo ra0 encryption` 首字母 `e` 未匹配，返回 `Unknown command`，不代表驱动 encryption 失效；加密信息在 `info` 输出中。
判错：用 `htmode` 子命令判断 `htmode` 函数；用 `encryption` 子命令判断驱动异常；把 `Unknown command` 当成 ioctl 失败。

3.2 子命令到函数指针的对应：`info` 调用一组函数（ssid、bssid、mode、channel、frequency、htmode、txpower、quality、signal、noise、bitrate、encryption、hwmodelist、hardware_id、hardware_name、phyname 等）；`scan`→`scanlist`；`txpowerlist`→`txpwrlist`；`freqlist`→`freqlist`；`assoclist`→`assoclist`；`countrylist`→`countrylist`；`htmodelist`→`htmodelist`；`phyname <section>`→`lookup_phy`，不是 `phyname` 函数。`mtk_ops` 提供 `lookup_phy`，按 uci 段名解析到接口名；无法解析的名字返回失败。

3.3 rpcd 插件的方法表包含 devices、info、scan、assoclist、freqlist、txpowerlist、countrylist、survey、phyname；方法存在不等于后端实现存在。`mtk_ops` 已提供 `survey`、`lookup_phy`、`phy_path` 三个函数指针：
- `survey` 是返回 -1 的失败桩，rpcd 的 `rpc_iwinfo_survey` 直接调用它不会空指针；rpcd 在返回 -1 时提前返回成功但未发送回复，实机 ubus 调用无输出（见 5.17）；
- `lookup_phy` 按 uci 段名解析到接口名，rpcd 的 `phyname` 方法可用；
- `phy_path` 是返回 -1 的失败桩，CLI 与 rpcd 判空后按不支持处理。
判错：把「有函数指针」当成「有数据源」；把 survey 的空回复当成驱动没有扫描能力，或把空回复当成空数组。

3.4 LuCI 调用点（`wireless-mtk.js`）：`callFrequencyList` 声明 `object: 'iwinfo'`、`method: 'freqlist'`、`params: ['device']`，`load` 传入的是 `section_id`（uci 段名）；`callTxPowerList`→`txpowerlist`；`callCountryList`→`countrylist`。`hwmodes`/`htmodes` 经 `network.getWifiDevice(section_id)` 读取，最终来自 ubus `iwinfo info` 的 `hwmodes`/`htmodes` 字段；LuCI 的 `getHWModes` 在字段缺值时回退 `['b','g']`，`getHTModes` 回退 null，不能把回退值当成驱动能力。Channel Analysis 菜单依赖 `uci wireless` 的 wifi-device 段（具体 type 条件以当次 `luci-mod-status.json` 为准；当次文件把 `mac80211` 类型条件放宽为 wifi-device 存在），ACL 为 `luci-mod-status-channel_analysis`。

3.5 ACL 面：`luci-mod-network` 允许 assoclist、countrylist、freqlist、txpowerlist 与 scan；`luci-mod-status-channel_analysis` 允许 info、freqlist、scan；`luci-mod-status-index` 允许 assoclist。ACL 只决定 ubus 调用是否放行，不决定后端是否实现；root 调用不受 ACL 限制。

判错：以 ubus 方法表判断 mtk 支持 survey；以界面能显示某控件判断后端已返回值；把 ACL 允许的 scan 当成驱动 scan 一定成功。

## 4. 驱动契约

4.1 私有命令入口链。用户态 `mtk_ioctl` 发出 WEXT 私有命令后，依次经过：内核无线扩展处理入口 → 驱动 `ap_iw_handler`/`mt_iw_handler` → `mt_os_wifi_ioctl` 的分派 switch → 白名单转调 → `rt28xx_ap_ioctl` → `ap_ioctl.c` 的 case → `RTMP_AP_IoctlHandle` → `ap_cfg.c` 的 case → `RTMPIoctl*`。任一环没有 case 或未编入，用户态都表现为失败或假成功。
- `RTPRIV_IOCTL_GET_MAC_TABLE_STRUCT` 与 `RTPRIV_IOCTL_GSITESURVEY` 的数值由 `SIOCIWFIRSTPRIV` 偏移定义，用户态 `mtwifi.h` 与驱动 `rt_os.h` 必须同源；两者不同步时表现为 `Not supported` 或错误数据。
- `0x8BFF`（MAC 表）与 `0x8BED`（GSITESURVEY）是旧 WEXT 入口恢复时补的兼容 case，仅在对应内核版本与条件编译下编入；判断可达性要同时看 `ap_ioctl.c` 的 case 与 `.o.cmd` 的宏面。

4.2 条件编译决定表头与数据行的形态。`AP_SCAN_SUPPORT` 决定扫描 ioctl 是否编入；`WSC_INCLUDED` 追加 WPS/DPID，`TR181_SUPPORT` 追加 radio mode、Rssi、SupRate/ExtRate，此外还有 BcnRept 与 MWDSCap 等条件列；`CUSTOMER_MAXBITRATE_SUPPORT` 在另一条扫描输出函数 `mtk_cfg80211_get_scan_result`（是否编入取决于 `RT_CFG80211_SUPPORT`）的表头分支中使表头多 `MaxBitRate` 列而数据行没有对应列。宏面以 `.cmm_info.o.cmd` 的 `-D` 全集为准，不得凭 `.config` 或历史记录推断。

4.3 扫描输出与解析。`RTMPIoctlGetSiteSurvey` 的输出固定为：行首换行、`Total=%-4d`、换行、表头、数据行；数据行前缀依次为 No、Ch、SSID、BSSID、Security、Siganl(%)、W-Mode、ExtCH、MaxBW、NT、SSID_Len。关键判据：
- `RTMPIoctlGetSiteSurvey` 的表头**没有 BW 列**，数据行在 ExtCH 后有 MaxBW；表头的 NT/SSID_Len 偏移比数据行小一个 MaxBW 宽度。**不得用表头字符串偏移推导数据行**。
- 表头的 SSID_Len 列宽与数据行的 `" %-8d"` 不同；数据行最后一列有前导空格。
- 数据行在 SSID_Len 之后可能还有 WPS/DPID 与 TR181 附加列，前缀列不受影响，但行尾内容不能参与前缀偏移计算。
- 列宽以驱动 `RTMPCommSiteSurveyData` 的格式串为准，按列顺序累加；任何一列增删或宽度变化都会使后续列整体错位。漏列、把表头当数据行、把 `MaxBW` 当成 `NT`，都会表现为全部数据行被过滤或字段错位。
- `mtk_get_scanlist` 的 `data_len` 必须传实际缓冲区长度；`sizeof(data)` 是指针大小，属于历史错误形态，若再次出现即退回旧形态。

4.4 扫描语义与条数：
- `iwinfo <if> scan` 先执行 `iwpriv <if> set SiteSurvey=` 触发扫描，再以 index 轮询 `RTPRIV_IOCTL_GSITESURVEY`；`system()` 返回值已检查，非 0 时释放缓冲并返回 -1，不再进入 dump 轮询；iwpriv 缺失或失败时表现为 scan 返回失败，而不是 `No BssInfo`。
- 驱动扫描表为空时返回 `No BssInfo`；用户态按固定次数与固定间隔轮询，驱动内部在扫描进行中另有等待循环；两层等待都存在，具体次数与间隔现取源码，不能只看其中一层。
- 扫描结果条数随扫描完成度与空口环境变化；连续调用可出现不同条数，不能以单次条数判断成败。`iwpriv <if> get_site_survey` 读同一张扫描表的原始文本，可对照 Total、表头与列宽；它是观测入口，不触发新扫描。
- 数据行按 NT 列只保留 `In`；Security 只保留含 `PSK`、`OPEN`、`OWE` 的行，其余 AP 不输出。输出条数小于驱动 Total 是过滤结果，不一定是扫描失败。
- scan 的 `signal` 不是驱动直接给出，而是由 `Siganl(%)` 质量值按驱动 `Rssi_Quality` 分段函数反推；驱动质量公式改动时必须同步反推函数。`quality_max` 固定为 100，`mode` 固定为 Master。
- `ht_chan_info` 只填 20/40 MHz；ExtCH 与 MaxBW 只覆盖两档，更高带宽需要驱动中心频率，当前保持清零。VHT/HE/EHT 的 center_chan 字段不由扫描文本填充。
- 驱动 `ap_ioctl.c` 在 scan 路径留有 `printk("iwinfo signal is coming")` 调试输出，scan 时出现在内核日志，属既有残留，不是新故障。

4.5 assoclist 契约：
- `mtk_get_assoclist` 传 `sizeof(RT_802_11_MAC_TABLE)`，驱动回填 `Num` 与 `Entry[]`；`RT_802_11_MAC_ENTRY_FIX` 定义在驱动 `cmm_info.c` 内，不在头文件；用户态 `mtwifi.h` 是它的副本，字段顺序必须逐项一致。
- 结构体大小与偏移以驱动 `sizeof` 为准；`LastRxRate` 是位域联合体而不是 32 位整数，`InactiveTime`、`TxPackets`、`RxPackets`、`TxBytes`、`RxBytes` 的顺序不能调换。
- `mtk_parse_rateinfo` 从 `TxRate`/`LastRxRate` 解析 MCS/NSS；MCS 高 2 位承载 NSS，不是 DCM；DCM 固定按不支持上报，改动该判据前先核对用户态 ABI。
- 每条输出结构在填字段前 `memset` 清零；`thr`、`tx_retries`、`tx_failed` 等驱动未提供的字段保持 0，CLI 的 expected throughput 显示 unknown，rpcd 输出 `thr: 0`；这是数据源缺口，不是解析错误。
- `noise` 由 `AvgRssi0 - AvgSnr` 计算，结果低于 `int8_t` 下界时钳制为 -128；`signal` 与 `signal_avg` 当前都取 `AvgRssi0`，未用 `AvgRssi1..3`。
- `rx_bytes`/`tx_bytes` 在驱动 MAC 表里可能为 0；CLI 不显示，rpcd 原样输出，不能据此判断流量为零。

4.6 标准 WEXT 与私有 OID：
- SIOCGIWMODE 的 `.mode` 取值 1/2/3/6 映射 AdHoc/Client/Master/Monitor。
- SIOCGIWFREQ 的 `.freq.m` 在 MTK 驱动是**信道号**，不是 MHz；`mtk_get_channel` 直接返回它。`mtk_get_frequency` 先取该信道号，再以 `SIOCGIWRANGE` 频率表首项 mhz 判接口频段：首项 mhz 落在 5925 至 7124 区间判为 6G，按 6G 公式换算（channel 2 为 5935，channel <= 233 为 `channel * 5 + 5950`，其余返回失败）；判为非 6G 或频率表不可用时按 2.4G/5G/4.9G 信道号公式换算。把它当 MHz 会导致 channel 与 frequency 同时错。
- SIOCGIWRATE 的 `.u.bitrate.value` 是 bps；`mtk_get_bitrate` 除以 1000 后返回 kbps；CLI 再除以 1000 显示 MBit/s；rpcd 原样输出 kbps。
- SIOCGIWRANGE 的 `range.freq[i].m` 是 MHz、`.i` 是信道号；该表受 UAPI `IW_MAX_FREQUENCIES` 上限约束，超出项不返回。`freqlist` 按表项逐项输出并按 mhz 分档填 `band`；`mtk_get_frequency` 只用表首项 mhz 判 6G 频段，2.4G 与 5G 仍按信道号公式换算，不按表项查值。
- `RT_PRIV_IOCTL` + `OID_802_11_COUNTRYCODE` 回填 4 字节，用户态只取前 2 字节；`OID_802_11_BW` 与 `RT_OID_802_11_PHY_MODE` 共同决定 htmode；`OID_802_11_SECURITY_TYPE` 回填 `security_info` 的三个 32 位字段。
- `mtk_get_freqlist`、`mtk_get_htmode`、`mtk_get_encryption` 在源码层自带接口 up 检查；`0002` 补丁又在 `mtk_ioctl` 层统一短路一次。接口 down 时返回失败属预期，不代表驱动损坏。

4.7 硬件标识：
- `0001` 补丁改后的 `iwinfo_hardware_id_from_mtd` 在标识不匹配时执行 `close(fd); return 0;`，**返回成功但 id 未填**；原 mmap 路径被该返回变为不可达。判「mtd 返回成功」不等于「id 已取得」。
- `mtk_get_hardware_id` 以「返回非 0 或 id 全 0」回退 l1profile 的 `INDEX0`；l1profile 路径与键名现取，匹配芯片名后填 vendor 0x14c3 与对应 device id。
- `devices.txt` 的名称表由 `0001` 补丁加入 MT7990/MT7992 条目；Hardware 名称显示依赖该表与 id 匹配。

4.8 能力位图与静态表：
- `hwmodelist`/`htmodelist` 先按 uci 段名的 `band` 选项返回固定位图（`2g`、`5g`、`6g` 分支）；uci 不命中时回退 `freqlist`，按 `mtk_get_freqlist` 以 mhz 分档填写的 `band` 判 `IWINFO_BAND_6`，命中时返回与 uci `6g` 分支相同的 6G 位图，其余按 `channel <= 14` 区分 2.4G 与 5G。界面与脚本的模式、宽度选项以这两条路径的位图为数据源。
- 核对界面选项前先核对两条路径的位图与驱动能力集合是否一致；驱动侧判据为 `cmm_cfg.c` 的 `CFG_WMODE_MAP` 与 `wmode_valid_and_correct` 按 `PHY_CAP_N`、`PHY_CAP_AC`、`PHY_CAP_AX`、`PHY_CAP_BE` 的裁剪。位图与驱动能力不一致时，界面会回落并可能改写用户既有 htmode；这条链路属界面缺陷，由 `luci-app-mtwifi-cfg` 侧修正。
- `htmode` 按带宽与 PHY mode 映射，含 EHT320 case；带宽 switch 只覆盖 20/40/80/8080/160/320，未覆盖的带宽值按 NOHT 上报；设备实际返回取决于驱动 `OID_802_11_BW` 与 PHY mode，不以 `htmodelist` 代替。
- `countrylist` 是静态表，驱动没有列表接口；CLI 以 `IWINFO_ISO3166_NAMES` 全表匹配静态表条目，输出只列静态表中存在的国家。条目数现取，不写死。
- `txpwrlist` 恒返回 -1；CLI 输出 `No TX power information available`，界面功率下拉只有 driver default。`txpower_offset` 与 `frequency_offset` 是 `*buf=0; return -1` 的桩，CLI 显示 unknown。

## 5. 证据陷阱

5.1 CLI 首字母：`htmode`/`country` 是 `htmodelist`/`countrylist` 的别名形态，`encryption` 不是子命令；不要用它们判断函数是否存在。

5.2 表头与数据行：表头没有 BW 列、数据行有 MaxBW；表头 SSID_Len 与数据行宽度不同；数据行尾部附加列随 `WSC_INCLUDED`/`TR181_SUPPORT` 变化。只用数据行格式串累加，不用表头 `strstr`。

5.3 `strtok` 会跳过前导分隔符：第一次返回 `Total=` 行，第二次返回表头；表头只用于形态校验，不用于偏移。

5.4 缓冲区：调用方 `buf` 未清零时，`iwinfo_scanlist_entry` 的 VHT/HE/EHT 中心信道字段会带栈上残留；必须先 `memset` 结构体。`signal` 是 `uint8_t`，赋值用 `(uint8_t)(256 + rssi)`，输出层用 `signal - 0x100` 转负 dBm；`format_signal(0)` 视为 unknown。

5.5 位图与数组：`band` 是位图（2.4G/5G/6G/60G 各一位），不是 GHz 数值；`ht_chan_width` 只有两档（20 MHz 与「40 MHz or higher」）；VHT/HE/EHT 宽度数组各自独立，填错数组会输出错误带宽。

5.6 扫描未完成与部分结果：`No BssInfo` 轮询只覆盖空表；已有部分 BSS 时可能提前返回部分列表；连续两次 scan 条数可不同。验证时记录当次命令、时间与条数，不以固定条数判成败。

5.7 扫描触发：`system("iwpriv ...")` 返回值已检查，非 0 时直接返回失败；iwpriv 缺失、接口名错误或驱动入口未编入时表现为 scan 返回失败。先核对 iwpriv 可达性与驱动 case，再判断解析代码。

5.8 接口 down：`0002` 补丁在 `mtk_ioctl` 层统一返回 -1；源码函数另有局部 ifup 检查；down 时子命令失败属预期。判「驱动损坏」前先看接口状态。

5.9 扫描 Security 过滤：只保留 PSK/OPEN/OWE；WPA-Enterprise、WEP、未知类型不输出。输出条数小于驱动 Total 可能只是过滤。

5.10 源码、构建树、设备库三处不同：源码是未打补丁形态；构建树是补丁态；设备库是替换或刷机时的一份。源码与构建树差异只应是 `0002`；设备库用 sha256 对照；包级 clean 重编后重新取 mtime 与 sha256。

5.11 mtd 标识路径：`read` 成功、函数返回 0 都可能没有填 id；必须判 id 是否全 0。l1profile 回退只在 id 未取得时发生。

5.12 单位：`SIOCGIWFREQ` 的 `.m` 是信道号；bitrate op 返回 kbps；txpower 是 dBm；scan 的 quality 是百分比，signal 是反推值。混用单位会同时错两个字段。

5.13 rpcd 方法面：方法表存在不等于后端实现存在；`mtk_ops` 的 survey/lookup_phy/phy_path 已补齐，但 survey 与 phy_path 是失败桩、lookup_phy 只做段名解析。survey 返回空回复不等于驱动支持信道占用统计；见 5.17。

5.14 6G 与三频：`hwmodelist`/`htmodelist` 的 6G 位图由 uci `band=6g` 分支与 `freqlist` 回退分支给出：`hwmodelist` 为 AX|BE，`htmodelist` 为 HE20/HE40/HE80/HE160 与 EHT20/EHT40/EHT80/EHT160/EHT320；`freqlist` 回退按 `mtk_get_freqlist` 以 mhz 分档填写的 `band` 判 `IWINFO_BAND_6`（6G 信道号 1 至 14 与 2.4G 重叠，不能按信道号判 6G）。6G 接口的频段判据是 `SIOCGIWRANGE` 频率表首项 mhz 落在 5925 至 7124 区间（`num_frequency` 为 0 或首项 m 为 0 时不判 6G）；`mtk_get_frequency` 用它判频段后，6G 按驱动 `channel_to_frequency` 的 6G 分支换算（channel 2 为 5935，channel <= 233 为 `channel * 5 + 5950`，其余返回失败，不回退 5G 公式），非 6G 或频率表不可用时按 2.4G/5G/4.9G 信道号公式换算；`mtk_get_scanlist` 主路径按频率表查 mhz 后分档（含 6G），表项未命中且表首项判为 6G 时置 `IWINFO_BAND_6` 并按同一 6G 公式填 `mhz`（公式返回 0 时 `mhz` 保持 0），否则按 `channel <= 14` 判 2.4G 并按 2.4G/4.9G/5G 公式回退。`SIOCGIWRANGE` 受 UAPI `IW_MAX_FREQUENCIES` 上限约束，6G 信道数可超过该上限，高信道不在频率表内；频率表不可用（含接口 down 被 `0002` 补丁拦截）时上述 6G 判据不生效并回退到 2.4G/5G 信道号判据。`hwmodelist` 的 802.11 标准位图无法表达 EHT320，`htmode` 另有 EHT320 case。三频或 6G 设备触发，本设备是 DBDC 双频，不触发。

5.15 速率表：`iwinfo_mtk_rate.c` 的 HE/EHT/VHT 表是厂商表；表内存在与相邻值不连续的数值，在回驱动 `cmm_info.c` 的同名表核对前，不得判笔误，也不得与标准表直接对齐或自行修正。`getRate` 必须与驱动同名实现逐项对照：VHT MCS10/11 在取值前索引减 2、取值后按 10/8 补偿；HE 与 EHT 表在同一带宽与流数位置可能不同，不能相互替代。

5.16 AKM 枚举与宏面：驱动 `SEC_AKM_MODE` 在 `CONFIG_HOTSPOT_R3` 下插入 `SEC_AKM_OSEN`，其后的 `SEC_AKM_DPP`、`SEC_AKM_SAE_EXT` 等位号整体后移；用户态 `mtwifi.h` 是副本，位号随驱动宏面变化。`IS_AKM_WPA3PSK` 在 `DOT11_SAE_SUPPORT` 下还包含 `SAE_EXT`，用户态当前只判 `SAE_SHA256`。判 `encryption` 位图前先核对 `.cmm_info.o.cmd` 的 `CONFIG_HOTSPOT_R3` 与 `DOT11_SAE_SUPPORT`；位号不一致时 encryption 的 wpa/auth 字段会整体错位。

5.17 survey 与 rpcd：`mtk_get_survey` 返回 -1 时，rpcd 的 `rpc_iwinfo_survey` 提前返回 `UBUS_STATUS_OK`，未调用 `blobmsg_close_array`、未发送回复、未调用 `rpc_iwinfo_close`。实机 `ubus -t 5 call iwinfo survey` 无输出、退出码 0；这不是空数组，也不代表驱动支持信道占用统计。旧库的 `mtk_ops.survey` 是空指针，直接调用有使 rpcd 崩溃的风险。

## 6. 当前覆盖项与缺口

当前实现覆盖（ECR-v11-102；提交与 0601 登记状态以当次 git 历史与 0601 为准）：
1. `mtk_dev2phy` 返回静态缓冲，消除释放后指针；`mtk_get_hwmodelist`/`mtk_get_htmodelist` 改用 `mtk_uci_get_band` 在释放前复制 band，消除同类释放后使用；
2. `mtk_get_freqlist` 每项清零并填 band/flags，ioctl 前清零 range；
3. `fill_rate_info` 不再以 MCS 高位推断 DCM；
4. `mtk_get_signal`、`mtk_get_quality`、`mtk_get_quality_max` 无数据源时返回 -1，界面显示 unknown；
5. `mtk_get_scanlist` 按数据行宽度表解析，补 band/mhz、HT 20/40、signal 反推、SSID 钳制与结构体清零；频率表未命中时按表首项判 6G 频段并填 `IWINFO_BAND_6` 与 6G mhz（ECR-v11-102）；检查 iwpriv 触发返回值；Security 判断限制在列宽内；
6. `mtk_get_assoclist`、`mtk_get_scanlist`、`mtk_get_freqlist` 按调用方 `IWINFO_BUFSIZE` 约定截断输出，`assoclist` 的 `Num` 截到 `MAX_NUMBER_OF_MAC`；
7. `mtk_get_hardware_id` 在 mtd 返回成功但 id 全 0 时回退 l1profile；
8. `mtk_ops` 补 `survey`（失败桩）、`lookup_phy`（段名解析）、`phy_path`（失败桩）；
9. `hwmodelist`/`htmodelist` 补 6G 分支（未实测）；
10. `mtk_get_htmode` 未覆盖带宽按 NOHT 上报；`mtk_get_assoclist` 每条清零并钳制 noise；`mtk_dev2phy`/`mtk_probe` 拒绝超长设备名，`mtk_is_ifup` 清零 ifreq；`getRate` 补 VHT MCS10/11 修正；
11. `mtk_get_frequency` 按 `SIOCGIWRANGE` 表首项判 6G 频段，6G 信道按驱动 `channel_to_frequency` 的 6G 公式换算，无法换算时返回失败（ECR-v11-102）；

剩余缺口：
1. `txpwrlist` 返回 -1，界面功率下拉只有 driver default；
2. 能力位图未包含的标准不提供对应界面选项；补入 Legacy 相关位（`a`/`b`/`g`）会让界面 Legacy 可选，而 `mtwifi_cfg` 的空 `htmode` 会使 `bandwidth_dat` 返回 nil 并退出，属跨包联动，暂不补；
3. `assoclist` 的 expected throughput（`thr`）无数据源，结构清零后输出 0；
4. `countrylist` 是静态表，驱动无列表接口；
5. `noise`、`center_chan`、`txpower_offset`、`frequency_offset` 无数据源或为桩；
6. `survey` 无信道占用数据源，只有失败桩；rpcd 在失败桩返回 -1 时不发送回复，返回形态为空回复；
7. `hwmodelist` 的 802.11 标准位图无法表达 EHT320；6G 与 2.4G 的信道号 1 至 14 重叠，`freqlist` 回退按 `mtk_get_freqlist` 以 mhz 分档填写的 `band` 判 `IWINFO_BAND_6`，`mtk_get_frequency` 与 `mtk_get_scanlist` 的 6G 判据按 `SIOCGIWRANGE` 表首项 mhz，不能按信道号判 6G；频率表不可用时回退现有 2.4G/5G 判据（ECR-v11-102）；
8. `phy_path` 无 sysfs 路径，只有失败桩；
9. `assoclist` 的 `rx_bytes`/`tx_bytes` 在驱动 MAC 表里可能为 0，`signal_avg` 只取 `AvgRssi0`；
10. `IS_AKM_WPA3PSK` 未覆盖 `SAE_EXT`，当前路径不触发；
11. 用户态 EHT 表 MCS14/15 两列来源未核对，驱动表只有 14 列。

待验证：
1. 6G 三频形态与 EHT320 未实测，6G 分支只有静态代码证据；
2. rpcd 的 `info`、`phyname`、`freqlist`、`assoclist` 已在系统库与 rpcd 上验证；`survey` 为空回复，属 rpcd 跨包缺陷；
3. scan 条数不稳定的量化关系未建立，已实测连续调用条数不同；
4. 旧芯片（非 MT7992）的 iwinfo 行为未实测；
5. 用户态 HE/EHT/VHT 表与驱动 `cmm_info.c` 已逐项对照；EHT MCS14/15 补充列来源未核对；
6. VHT MCS10/11 修正未在实机链路触发；`noise` 钳制与设备名长度检查未在实机触发。

## 7. 修改与交付要求

7.1 改 `iwinfo_mtk.c`、`iwinfo_mtk_rate.c` 或 `mtwifi.h` 后，必须在具备 `.config` 的 v11.10 构建树执行包级 clean 与 compile；任务树无 `.config` 时不擅自 `make defconfig`，按 10 技能的临时复制与恢复流程处理。记录退出码、日志判据、`iwinfo_mtk.o`/`iwinfo_mtk_rate.o`/`libiwinfo.so.20230701` 的 mtime 与 sha256；日志不得用 `/dev/null` 丢弃，用 `${PIPESTATUS[0]}` 取 `make` 退出码。

7.2 宣称编译通过前核对源码与构建树差异：差异只能是 `0002` 补丁的 `mtk_is_ifup`；`mtwifi.h` 源码与构建树应完全一致。设备验证前先询问使用者是否允许连接设备，默认只读查询；至少覆盖 `iwinfo <if> info`、`scan`、`assoclist`、`freqlist`、`htmodelist` 与 `ubus call iwinfo scan`。上传临时库到独立目录并用 `LD_LIBRARY_PATH` 测试时，按 soname 命名、测试后删除临时文件；替换系统库、重启 rpcd 与刷机须使用者明确批准，替换前备份为带日期与时刻的 `.bak-` 文件并使旧备份不被覆盖，记录替换前后 sha256；替换后重启 rpcd，至少验证 `ubus call iwinfo info`（段名）、`phyname`（段名）、`freqlist`（段名）、`assoclist`（接口名）与 `survey`，并记录 `survey` 的空回复形态。

7.3 ECR 编号统一用 `ECR-v11-102`；文件头索引与现场注释同步。注释不写行号、位置序与实测数值。新增缺陷若超出该编号范围，先向使用者申请编号，不得自行取号。

7.4 交付声明必须附：源码、构建树、设备三处的路径与 sha256；源码与构建树差异；编译退出码与日志判据；实机命令原文与关键输出。只说「编译通过」「设备正常」不构成证据。

7.5 每条结论写清触发面：哪个子命令、接口名还是段名、接口 up 还是 down、哪个频段、扫描时点；未追到宏面或驱动 case 时标注「待验证」，不得冒充本设备缺陷。

7.6 `tmp/` 下的测试装置与日志属非永久保留，只作线索，不作正式引用。

## 8. 工作方法：进场顺序、验证阶梯与停止条件

8.1 进场顺序（每项可回退到上一环，不得跳环）：
1. 读本准则与 0802 仓 `docs/03` 的选档表；
2. 读 `Makefile`、三个补丁与 `src/` 文件清单；
3. 读目标函数全文，含定义点前后、调用方与失败路径；
4. 查构建树 `.o`/`.o.cmd` 与源码差异；
5. 查驱动侧 case、结构体与扫描格式串；
6. 查 CLI、rpcd、LuCI 与 ACL 调用面；
7. 需要设备读数时先询问使用者是否允许连接设备，默认只读；
8. 改动、编译、设备临时库验证；
9. 更新文件头索引、本准则与草稿纸；提交前按 09/10 技能核验。

8.2 生命周期四问（每个改动点逐环回答）：
- 谁写入：用户态函数、驱动 case、脚本还是界面；
- 谁读取：CLI、rpcd、LuCI、驱动还是内核；
- 失败路径：返回失败、空指针、截断、假成功或日志缺失；
- 失败能否观测：命令输出、`dmesg`、返回码或结构体字段。

8.3 验证阶梯（结论落到能打到的最高级）：
源码阅读 < `grep` 统计 < `.o`/`.o.cmd` 的 `-D` < `nm` 符号 < 设备临时库 < 系统库部署。
- 只读源码得到的结论标「待验证」；
- 编译通过只到产物层，不等于设备可用；
- 临时库 CLI 验证只覆盖该库与该命令，不等于 rpcd 或系统库部署；
- 系统库部署包含 CLI 与 rpcd 方法面；替换与 rpcd 重启必须使用者批准；验证时区分系统库版本与 rpcd 加载状态。

8.4 停止条件：
- 函数全文、调用方、驱动 case、编译产物、调用面、设备读数六项至少各有一手证据；缺项标「待验证」；
- 出现源码与产物不一致、表头与数据行不一致、文档与实机不一致时停下报告，不带着矛盾继续改；
- 临时库验证与系统库部署的结论范围必须分开写。

8.5 改动前清单（逐项回答后才能动手）：
1. 目标函数指针是否在 `mtk_ops` 表；
2. 后端是否会被选中（`backends` 顺序与 `probe`）；
3. 驱动 case 是否在本构建编入（`.o.cmd` 与 `ap_ioctl.c`/`ap_cfg.c`）；
4. 返回字段的单位、位图、信道号与缓冲上限；
5. 失败路径是否可观测；
6. 改动是否跨包（能力位图与 `mtwifi_cfg`、菜单与 LuCI）；
7. 设备写入是否需要使用者批准。

8.6 常见最易错点（写成检查）：
- 改后 `grep -n 'ECR-v11-'` 全量，文件头索引主题覆盖现场注释；
- 编译树临时复制前 `sha256sum`，恢复用 `git show HEAD:<路径> | cp /dev/stdin <路径>`，恢复后 `git status --short` 零输出；
- 编译日志不丢，用 `${PIPESTATUS[0]}` 取 `make` 退出码；
- 设备临时库按 soname 命名、用 `LD_LIBRARY_PATH` 测试、测试后删除；
- 6G、能力位图、临时库验证的范围写清，不冒充已支持；
- 速率表与 `getRate` 先对照驱动 `cmm_info.c` 的同名表与实现，再判断数值；
- `encryption` 位图先核对 `CONFIG_HOTSPOT_R3` 与 `DOT11_SAE_SUPPORT` 宏面；
- `assoclist` 输出先清零，`thr` 与 `noise` 的边界按结构类型处理；
- `iwinfo` 子命令按首字母分派，不按命令名假设。
