# mtwifi-cfg 目录工作准则

> 本文件只放「进场时不带上就会系统性走错」的内容。通用方法论见 0802 文档保管仓（`/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353`）的 `docs/SYSTEM.md` 与 `docs/01-rules.md`；本仓根目录没有 `docs/`。
> 本文件不写会随代码基线与 `.config` 变化的数值（文件条数、键条目数、函数行号、版本号、Hash），需要时按第 2 节命令现取。引用任何历史文档的结论前，先按第 4 节复核。
> 界面层在同级 `../luci-app-mtwifi-cfg/`；反向读取层在 `../../../network/utils/iwinfo/`。三个目录共同构成一次配置保存的完整链路，只改其中一处必然产生「界面显示已改、设备行为未改」或「脚本写了、界面无法设置」的断裂。

**文档时效义务**：本文件及其中引用的文档，若与当次代码、构建产物或实机读数不符，即属过期。发现过期时，先向使用者说明过期处与当次证据，再重新阅读对应代码与产物，更新本文件及相关文档。修改后不提交，但必须修正；不得以「历史记录」「上次已验证」为由保留过期内容。

## 0. 这些约束为什么存在

本目录的配置没有编译期检查，也没有自动化测试；脚本被装进包只证明文件存在，行为正确与否只能在设备上验证。一个键的改动跨界面、uci、netifd、脚本、dat、驱动六层，任何一层漏读，结果都以「改了不生效」出现，而不会报错。
搜索只能证明字符串在某处存在，不能证明该文件被编译、该读点在当前宏面下存在、该键与另一个同名键是同一对象。本仓库已发生过：同名文件多副本、条件编译把读点整段删除、注入键与驱动键同名不同义、同一 dat 文件两种读取语义取到不同值。因此本文件的约束不是形式要求，而是把这些系统性误判提前挡住。

## 1. 结构认知：一次保存穿过五层，再穿到驱动与客户端

1.1 源码位置不等于运行位置。`Makefile` 的 install 段决定归属：`files/mtwifi-cfg/mtwifi_cfg` → `/sbin/mtwifi_cfg`；`mtwifi_defs.lua`、`mtwifi_utils.lua`、`inspect.lua` 与 `files/l1util/l1dat_parser.lua` → `/usr/lib/lua/`；`files/l1util/l1util` → `/sbin/l1util`，并建立 `/sbin/l1dat` 符号链接；`files/netifd/mtwifi.sh` → `/lib/netifd/wireless/mtwifi.sh`；`files/mtwifi.sh` → `/lib/wifi/mtwifi.sh`；`files/hotplug/10-mtwifi-detect` → `/etc/hotplug.d/net/`；`files/uci-defaults/` 下两个迁移脚本 → `/etc/uci-defaults/`。
判错：在源码树里按运行路径找文件；改了源码树就以为设备上那一份会变。设备运行的是构建产物，构建产物来自编译时的包安装，源码改动必须重新构建并安装才会进入设备。

1.2 五层与两个方向。一次保存在链路上经过：界面（`../luci-app-mtwifi-cfg` 的 `wireless-mtk.js`，安装时覆盖为全局 `wireless.js`）→ uci（`/etc/config/wireless`，写者不止界面：`detect_mtwifi`、两个 `uci-defaults`、手工 uci）→ netifd（按协议脚本声明的键裁剪并生成 JSON，通用层另行注入派生键）→ 协议脚本 `netifd/mtwifi.sh`（分配每个 AP 的虚拟接口名、拼 `device` 字段、执行 `mtwifi_cfg setup`）→ Lua `mtwifi_cfg`（校验、查表、按索引拼多值、写 dat、决定生效方式）→ dat（`/etc/wireless/mediatek/*.dat`）→ 驱动读点（按条件编译与索引读 dat，写运行期字段）→ 报文与客户端行为。
反向读取另有三条：界面 `cfgvalue` 读 uci；`iwinfo` 读驱动运行态；`l1util` 读 `/etc/wireless/l1profile.dat`。反向读取的数据会反过来决定界面能提供哪些选项（例如信道、国家码、带宽列表），所以它不是只读参考，而是配置生成的一部分。

1.3 调用链的关键环节与判据：
- netifd 以 `argv = [脚本, 驱动名, "setup"|"teardown", 设备名, JSON]` 启动协议脚本；协议脚本先 `json_dump | /sbin/mtwifi_cfg setup`，退出码取管道最后一条命令；失败调 `wireless_setup_failed` 并把重试次数置 0，设备 down；成功后才 `wireless_set_up`。`teardown` 调 `mtwifi_cfg down`，当前不检查其退出码。
- `mtwifi_cfg setup` 从标准输入读一行 JSON；`cjson.decode` 失败、结构不是表、`l1profile` 未加载、设备名不在 `devname_ridx` 时以 `os.exit(1)` 结束。设备名形如 `MT7992_1_1`，由 `l1profile.dat` 的 `INDEX_mainidx_subidx` 生成，不是接口名。
- 协议脚本声明的键才进入 netifd 生成的 JSON；未声明的 uci 键不会出现在 `device` 或接口的 `config` 里。但通用属性（如 `serialize`）可能由 netifd 自身的设备对象携带，不能把「声明清单」当成「JSON 全部键」。
- 通用层会向接口的 `config` 子对象注入 `isolate`（见 3.2），该键与 uci 的接口隔离不是同一个对象，也不是驱动读取的客户端隔离键。

1.4 一个键的完整链路。以 `legacy_rates` 为例：界面按 band 给出选项 → uci → netifd 声明 → 脚本把旧值 `n`/`ac` 迁移为新值、查 `mtwifi_defs.lua` 的 `phy_generations` → 写 `WirelessMode`、`BasicRate`、`VHT_DisallowNonVHT` → 驱动在 band 首个接口打开时读 dat → 运行期字段 → 报文与客户端准入。
这条链上的改动面：界面选项与 `cfgvalue`、`uci-defaults` 迁移脚本、脚本的迁移与查表、`mtwifi_defs.lua` 的对照表、驱动读点与条件编译、`.o.cmd` 的宏面，共六处。改一个映射通常只动两三行，但要读清的源码是这六处的函数体及其前后上下文；`mtwifi_cfg` 一个文件里注释与空行占相当比例，先分清注释、空行与执行语句，再判断改动位置。

## 2. 观测面：三个证据点与现取命令

2.1 设备上跑的是哪一份。取设备脚本的 sha256 与行数，与源码、构建树的 staging/ipkg 副本逐一对照：
```
sha256sum /sbin/mtwifi_cfg; wc -l /sbin/mtwifi_cfg
find build_dir/*/staging_dir -path '*mtwifi*' -name mtwifi_cfg
find build_dir/*/mtwifi-cfg-*/  -name mtwifi_cfg
```
三处可能各是一版：源码是当前工作区形态；staging/ipkg 是上一次包安装的形态；设备是上一次刷机或替换的形态。判错：只看源码树就断言设备行为；只看构建产物就断言源码现状；把设备上的一份当作源码快照。

2.2 脚本收到的输入是什么。`/tmp/mtwifi.log` 记录每次 setup 的输入 JSON 与 diff，输入经 `mtwifi_utils.redact` 按字段名脱敏。判错：把 uci 里看到的值当成脚本输入（中间隔着 netifd 的类型转换、裁剪与注入）；把日志里的 `isolate = true` 当成 uci 的隔离选项。
现取命令：`wc -l /tmp/mtwifi.log`、`grep -c "input = " /tmp/mtwifi.log`、`cat /tmp/mtwifi.log`。日志文件权限为 0600，只有 root 可读；它不轮转，不进入 syslog，掉电或重启后丢失。

2.3 是否生效。三类读数并用：
- dat 的实际值：`grep -nE "^(键名)=" /etc/wireless/mediatek/*.dat`。判错：以界面显示值代替 dat 值；以脚本内存里的表代替写盘结果。
- 驱动与接口状态：`iwinfo <接口> info`（标准 WEXT 段，当前可用）、`iwinfo <接口> assoclist`（当前可用，需驱动侧命令号有 case）、`iwinfo <接口> freqlist`、`iwinfo <接口> htmode`、`iwinfo <接口> country`；`/sys/class/net/<接口>/flags`、`/sys/class/net/<接口>/address`；`logread` 中 `netifd-mtwifi` 与 `mtwifi-cfg` 标签。
- 界面与反向读取：`iwpriv` 的 `set` 命令是否可达（当前构建的私有命令号落段与 `ndo_siocdevprivate` 相关，`set` 可达不代表 `show` 的其他子命令可达）；`txpowerlist` 是空实现，界面功率下拉只有 `driver default`；`hwmodelist` 按 uci band 返回能力位图，位图缺失项会使对应模式不在界面出现，界面模式回落依赖这些返回值；2.4G 不报 `B`/`G`，5G 的 `IWINFO_80211_A` 受 Legacy 依赖约束（增加 `A` 位会使 `legacy_rates` 的 Legacy 选项成立并改变界面行为，见 0601 的 ECR-v11-102 条目），判据以 `iwinfo` 源码与 0601 为准。

判错：看到 `iwinfo` 某个子命令返回 `Unknown command` 就断言驱动异常——先确认该子命令在当前 `iwinfo` 版本里是否存在；旧文档记录的「`assoclist`/`htmode`/`country` 失效」在当前固件已不成立（实机可用），文档结论必须当次重验。

## 3. 证据陷阱

3.1 同名不同义：`isolate`、`client_isolate`、`multicast_to_unicast`、`NoForwarding` 是四个不同对象。
- `isolate` 是 netifd 通用层在接口 `config` 子对象里注入的派生键（判据见 3.2），不进入 netifd 内部的 `vif->isolate`，不对应 bridge 端口属性。
- `client_isolate` 是脚本与界面维护的专用键，脚本只读它写 `NoForwarding`。
- `multicast_to_unicast` 在 uci 接口段被写入 vif 自己的 netdev 设置，`vif_config_add_bridge` 读的是 bridge 设备的设置，两者不是同一对象。
- `NoForwarding` 是驱动 dat 键，按 `;` 逐 BSS 读，非 0 置 `IsolateInterStaTraffic = TRUE`。
判错：把注入的 `isolate` 写入 `NoForwarding`（会把「关闭隔离」写成开启）；把 vif 层的 `multicast_to_unicast` 当成注入判据（它不进入 `vif_config_add_bridge` 的输出，反而会关闭 bridge 端口的组播转单播与 hairpin）；用 `client_isolate` 键名去 netifd 通用层找判据（通用层不认这个键）。

3.2 注入链的对象关系（复跑判据）：
- `netifd-wireless.sh` 的 `_wireless_set_brsnoop_isolation` 在 `json_select config` 之后读 `isolate`/`proxy_arp`，条件满足时 `json_add_boolean isolate 1`；注入只落在下发给驱动脚本的 `config` 子对象。
- netifd C 侧的 `vif_config_add_bridge` 读 `iface->main_dev.dev`（bridge 设备）的 `multicast_to_unicast` 标志，输出到 interface 顶层；`wireless_interface_handle_link` 把 uci 接口段的 `multicast_to_unicast` 写进 vif 自己的 netdev 设置。
判错：在 uci 接口段写 `multicast_to_unicast=0` 就以为能阻止注入；在 `config` 子对象看到 `isolate=true` 就以为脚本会读它。

3.3 dat 读取有两种相反语义。`datconf` 的 `getall` 枚举全部有效项、同名键后写覆盖先写，取**末个**；`kvc_get` 与驱动 `RTMPGetKeyParameter` 从前往后取**首个**；`merge` 只覆盖首个匹配、从不删除键。
判错：脚本读到的值与驱动实际值相同（重复键存在时可能不同：板级脚本以追加方式写 `MacAddress_Default`，同一 dat 内可出现十余行；值相同时无害，值不同则脚本取末个、驱动取首个）；「这次没写，所以是关闭」（未在重置循环或显式写入段的键保留旧值）；「空串覆盖等于删除键」（空串只是把值写成空，键仍在）。

3.4 布尔与多返回值。`config_add_boolean` 的正常路径发布尔值，但防御面也可能出现数字 `0/1` 或字符串 `"0"`；Lua 中数字 0 与非空字符串 `"0"` 都是真值，直接用 `if cfg.config.x then` 会把显式关闭当开启。所有布尔判据先经 `cfg2dat` 归一，再按数值判定。
`cfg2dat` 在三个分支之外必须显式 `return nil`：Lua 5.1 中函数无 `return` 时返回 0 个值，作为 `tonumber` 的末位实参会被展开为 0 个实参并抛 `bad argument #1 to 'tonumber' (value expected)`；`cfg_is_on` 必须用局部变量取值再判空。历史事故：二次修复写成 `tonumber(cfg2dat(cfg))`，缺键时任何一次 setup 都在该处崩溃，两设备 setup 失败并 down。

3.5 布尔或 table 值直接进 `datconf` 的 `merge` 会触发 `invalid key to 'next'`。`datconf_merge` 在值不是字符串时 `continue` 前未弹栈，下一轮 `lua_next` 以残留值作键。`save_profile` 在进入 merge 前逐项检查写盘表，遇到非字符串且非数字值即记 syslog 并返回失败；该校验只拒绝非法值，不做类型转换。正确形态仍是先经 `cfg2dat` 转成 `1`/`0` 或字符串，再交给 `merge`。

3.6 索引基准至少三套，不能混用：
- `AccessPolicy%d`、`AccessControlList%d` 从 0 起，循环上界 `BssidNum`，读前 `os_zero_mem` 清空 ACL。
- `SSID%d`、`WPAPSK%d`、`RADIUS_Key%d` 从 1 起；`SSID`/`WPAPSK` 有无后缀的回退读法。
- `MacAddress` 第一个 BSS 读无后缀键名，第 i+1 个读 `MacAddress{i}`；首 BSS 判据用 AP 序号，不用接口表键。
- `MldGroup` 按 BSS 索引逐项读；`MldAddr%d` 只对 `mld_grp_idx != 0` 的 BSS 读。
判错：按接口表键 `idx == 0` 判首 BSS；把 `apidx` 直接传给从 0 起的键；用 `pairs()` 遍历接口表（顺序不定，AP 序号会错位，必须用字符串序的键表，与 netifd 的 AVL 字符串序一致）。

3.7 条件编译决定读点是否物理存在。源码里有 `RTMPGetKeyParameter("某键", ...)` 不等于本构建编入；判据是目标文件 `.o.cmd` 的 `-D` 全集。当前构建的已知面：
- `WHNAT_SUPPORT` 已定义，`WHNAT` 读点编入，但读点在物理设备级 profile（`mt7992.1.dat`），band 级 dat 写入无效。
- `MAC_REPEATER_SUPPORT` 未传入，`MACRepeaterEn` 读点不编入；脚本跳过该键是正确行为。
- `RT_CFG80211_SUPPORT` 未定义，`RekeyMethod`/`RekeyInterval`/`PMKCachePeriod` 的赋值生效；cfg80211 分支不编入。
- `DOT11W_PMF_SUPPORT`、`DOT1X_SUPPORT`、`DOT11_HE_AX`、`DOT11_EHT_BE`、`WIFI_TWT_SUPPORT`、`CFG_SUPPORT_FALCON_SR`、`WDS_SUPPORT` 已定义。
判错：在源码里看到读点就断言生效；在 `.config` 里看到 `=y` 就断言 `-D` 已传入；用单条 `strings` 命中或未命中当宏面判据（调试字符串可能被编译级别剔除）。

3.8 构建产物与源码不一致是常态，不是异常。历史事故：一次修复只存在于 staging 与 ipkg 的脚本副本，源码树被还原且没有任何提交，设备按构建产物运行。三处对照（源码、staging/ipkg、设备）是唯一判据；差值列出后再判断，不能以任一处代替其余两处。

3.9 禁用 AP 仍占序号。netifd 的本地补丁把 `vif`/`vlan`/`station` 的 `disabled` 早退注释掉，禁用的接口仍分配索引；协议脚本为每个 AP（含禁用）分配虚拟接口名；`BssidNum` 取 netifd 下发的 AP 条目数（含禁用项），AP 数为 0 时写 1。判错：按「启用的 AP」计数；用 `pairs()` 遍历；以为禁用 AP 不占 `SSID%d` 的序号。

3.10 重启范围由变更类型决定，不是「任何改动都重启两个频段」。同芯片双频只在 `chip_cfgs` 清单内的键变化时连带另一频段；频段级键（SSID、密钥、信道等）不连带；`reinstall_cfgs` 命中才进入模块重载判定；模块重载在 `mtk_wed` 存在时跳过，配置生效实际依赖该 band 的全部 vif down 使计数归零、再重开首个 vif。`reinstall_cfgs` 只决定是否进入模块重载，不决定是否生效：不在清单的键（如 `gi`）靠该 band 的 down/up 重读；在清单的键（如 `he_bss_color` 写 `BSSColorValue`）即使重载被跳过也走同一 down/up 路径。`WdsEnable` 已移出 `vif_cfgs` 并由 setup 固定写单值，`reinstall_cfgs` 中保留的该项在当前写入面下不会产生差异，属死条目。判错：把 `mtk_wed` 存在当成「重载成功」；把 `is_dbdc_dev` 的判据换成 profile 路径字样（判据是 `INDEX` 与 `mainidx` 相同）。

3.11 层错配与文件层。`WHNAT` 在物理设备级；`BeaconPeriod` 在 band 级；`MacAddress_Default` 由板级脚本追加写、脚本只读；`MacAddress` 是驱动实际消费的键。判错：把物理级键写到 band 级；把 `MacAddress_Default` 当成驱动读点；用 `02_network` 的追加写结果推断驱动行为。

3.12 产品语义不是缺陷。`MldGroup=0` 是单链路 MLD，不是「关闭 MLO」；`TWTSupport` 的 1/2/3 是 ITWT/BTWT/两者；`legacy_rates` 的选项表达的是「最低准入标准」，不是速率上限；`MacAddress` 两源皆空写空串与「保留旧值」各有语义；`country` 为空保留旧 dat 值。`MldGroup` 不在每次重置的键表内，dat 可残留历史多值（例如两值而 `BssidNum` 为 1）；驱动按 `i >= BssidNum` 截断，残留无害，但 `BssidNum` 增大后旧值会进入新 BSS。判错：凭「看起来不一致」就改语义；把界面文案的旧表述当成驱动契约。

3.13 单行长度上限。驱动读 profile 时把整行原样拷入 2048 字节的临时缓冲且不判长度，整行超过 2047 字节即越界写；`datconf` 写盘同样不截断，配置面写入的值长度是唯一防线。`AccessControlList%d` 的键名最长 19 字符，每条 MAC 连分隔符占 18 字节，条数上限为 112；驱动的 ACL 数组容量 129 是另一口径，不能当作可写入条数。判错：把数组容量当写入上限；只按条数判定而不按字节判定（uci 手工写入超长单条时条数上限挡不住）。

## 4. 改动前必读：生命周期四问与跨层清单

4.1 动任何一处之前，先走完从写入端到消费端的整条链路，逐环回答四问：这一环谁写入、谁读取、失败路径是什么、失败能否观测。本仓没有自动化测试兜底，编译通过只证明文件被装进了包，不证明行为正确；缺陷只在实机或脚本行为对照中暴露。
判错：只看自己准备改的那一个函数；把「源码里读到了」当成「链路已读全」；把「语法检查通过」当成「行为验证通过」。

4.2 先定层，再定键，再定写入形态：
- 改的是界面控件、netifd 协议端、主脚本、键表、迁移脚本，还是驱动读点。跨层改动要同时改齐，并核对两个包的 `Makefile` 安装段。
- 键的所有权：同一个键可能有多个写者（界面、`detect_mtwifi`、`uci-defaults`、脚本）。新增写者前先列出既有写者与它们的失败出口，避免两个写者互相覆盖。
- 写入形态：单值还是 `;` 分隔多值；索引从 0 还是从 1；文件层是 band 级还是物理设备级；是否需要条件编译；是否需要 `cfg2dat` 归一。这五项在写代码前必须逐项确定，不能写一半再回头补。

动任何键之前，先把六格填完：uci 键名与写者；netifd 是否声明及类型；脚本写入函数与写入形态（单值、多值、索引）；dat 键名与文件层（band 级或物理设备级）；驱动读点与条件编译；生效方式与观测点。任何一格填不出来，说明链路未读全，先补读再改；不要用「先改一半再看」的方式试探。

4.3 新旧耦合边界（当前形态，不是理想形态）：
- 当前是「070 至 098 的执行逻辑对所有芯片生效，799x 只做三组键集裁剪」：`mac_repeater` 写入、`vif_cfgs` 排除表、`reinstall_cfgs` 清单。芯片判据收敛在 `setup` 内的策略表；不要新增散落的 `is_mt799x` 判断。
- `mtwifi_defs.lua` 的 `vif_cfgs` 是完整键集，`vif_cfgs_799x_exclude` 是 799x 的排除表；`reinstall_cfgs` 是 legacy 的完整清单，`reinstall_cfgs_799x` 是 799x 的精简清单。改任一表先判断它服务哪一代芯片，另一代的等价性是否仍然成立。
- legacy 路径共享失败退出、写盘回滚、字符串序、`cfg_is_on`、`phy_generations` 等执行逻辑，不是「上游基线原样」。声称「只改 799x」前，先确认改动是否落在共享语句上。
- 新增芯片差异优先落到策略表与键表；不要把芯片名判断散进 AP 循环或写盘段。

4.4 界面与反向读取的联动（改键前必查）：
- 界面能提供哪些取值由 `iwinfo` 的返回值决定：`freqlist` 决定信道列表（标准 WEXT `SIOCGIWRANGE`，当前可用）；`hwmodelist` 按 uci `band` 返回能力位图（位图决定可选模式与 `htmode` 选项，影响 `htmode` 与模式回落；2.4G 不报 `B`/`G`，5G 报 `N` 与 `HT20`/`HT40`；5G 的 `IWINFO_80211_A` 受 Legacy 依赖约束，增加 `A` 位会改变 `legacy_rates` 的 Legacy 选项行为，详情见 0601 的 ECR-v11-102 条目）；`countrylist` 是静态表（与脚本的 `countryRegions` 条目集合当前一致，但 region 值只在脚本表里）；`txpowerlist` 是空实现。`iwinfo <接口> htmode` 因 CLI 按首字母分派实际执行 `htmodelist`，与 `iwinfo <接口> htmodelist` 输出相同，返回 HT 模式位图（优先按 uci `band` 返回固定位图，uci 不命中时回退 `freqlist`）；后端 `mtk_get_htmode` 另读驱动 `OID_802_11_BW` 与 `RT_OID_802_11_PHY_MODE`，只返回当前带宽对应的单个 `IWINFO_HTMODE_*`，由 `iwinfo info` 的 HT Mode 行展示，不能当作支持带宽列表。界面选项过滤与模式回落以 `iwinfo info` 的 `hwmodes`/`htmodes` 位图为数据源。
- `mtk_dev2phy` 对含 `ra`/`apcli` 的接口名直接返回，对其他名字查 uci `phy`；返回前先复制到静态缓冲再释放 uci，调用者必须在同一次调用内使用。
- 改界面选项、默认值、带宽过滤、国家码列表时，先确认 `iwinfo` 的返回值形态；界面能选而脚本不认的值会让 setup 在查表处退出。
- 界面文件安装时覆盖为全局 `wireless.js`，同时通过 `sed` 就地修改 `network.js` 的设备名正则；mac80211 路径共用同一文件，改控件时必须保留 `hwtype != 'mtwifi'` 分支的既有行为。
- 5G 的 `htmode` 为 `HT20`/`HT40` 时，`mtwifi_cfg` 写 `WirelessMode=8`（`PHY_11AN_MIXED`），驱动不构造 VHT IE 且 `VHT_DisallowNonVHT` 不生效；界面保存时据此拒绝 `legacy_rates` 的 `ac_min`/`ax`/`be`，该组合校验必须读取 `_freq` 的当前表单值，不能读取 `parse` 写入前的 `uci.get` 旧值。
- 依赖 `_freq` 的控件在依赖不成立时会被 `form.js` 的 `parse` 删除 uci 键（`retain` 默认假），会因 `htmode` 切到 HT/VHT 或禁用状态丢失用户设置；这类控件必须显式设置 `o.retain = true`。

4.5 写盘与失败路径：
- 当前频段 `save_profile` 失败即中止；同芯片另一频段在当前频段保存成功后再同步，任一失败按基线回滚已写文件并中止。
- `restore_profile` 写临时文件失败或重命名失败时保留 `.mtwifi-restore` 并记 syslog；回滚自身失败时文件可能保持损坏。
- `save_profile` 先在目标同目录写临时文件 `.mtwifi-new`，在临时文件上 merge 与 commit，逐键回读首次出现值一致后才 `rename` 覆盖目标。提交失败、回读不一致或 rename 失败都只删除临时文件，目标保持原内容。
- `datconf` 的 `kvc_commit` 在 `ftruncate` 失败时返回 0（假成功），这是外部包缺陷，本仓不维护其源码；`save_profile` 的回读核验覆盖该路径，外部写入仍需写入前读基线、写入后核对实际值。
- 密钥类键（`WPAPSK`、`WPAPSK%d`、`ApCliWPAPSK`、`ApCliWPAPSK%d`）由 `datconf` 的 `dat_nostrip_list` 保留首尾空格，驱动以 `bTrimSpace = FALSE` 读取；修改 `datconf` 补丁或 `save_profile` 的回读归一规则时须同步，`RADIUS_Key` 不在该清单内。
- 失败出口：JSON 非法、`l1profile` 未加载、设备名不存在、profile 打开失败、profile 为空、vif 数为 0、`BssidNum` 超限、启用的 sta 多于 1 个、`htmode` 非法、`WirelessMode` 非法、带宽非法、国家码未登记、写盘失败、跨频段同步失败、`mt_wifi` 内建需重启，每一种都要有退出码与日志。

4.6 可观测性：
- 新增写入或新分支要能在 `logread` 与 `/tmp/mtwifi.log` 里区分。`nixio.syslog` 记错误与关键状态；输入与 diff 只写 `/tmp/mtwifi.log`。未知加密回退 OPEN 与写盘失败属安全或持久化事件，同时写 syslog。
- uci 写入失败会静默：`uci -q` 抑制输出，必须检查退出码并记日志；`detect_mtwifi`、两个 `uci-defaults` 与界面覆盖安装脚本各有自己的失败出口。
- 驱动缺键保留旧值时不产生日志；界面保存成功而 netifd setup 失败时界面无提示。这两处是当前观测盲区，改动涉及它们时要在交付说明里写「如何观测」，不能默认有日志。

4.7 验证手段只有三类，按证据强度排列：
- 语法与静态检查：`luac5.1 -p`、`sh -n`、`node --check`、`msgfmt -c`；只能证明语法成立。
- 构建产物与设备对照：源码、staging/ipkg、设备三处 sha256 与行数；dat 实际值；`logread` 与 `/tmp/mtwifi.log`。
- 实机行为：`iwinfo`、`iwpriv` 可达命令、接口状态、客户端关联；报文层与客户端隔离效果需要抓包或两客户端互 ping，当前未覆盖。
没有单元测试；行为测试脚本（`tmp/test_*`）属非永久保留，只作线索，不能作为正式交付证据。

## 5. 待验证登记

5.1 旧芯片路径。本设备只有 MT7992；`mt_wifi7` 源码含其他芯片文件，但旧芯片对 `HeLdpc`、`BasicRate`、`AccessPolicy%d`、`MacAddress` 的读点与索引基准未逐键核对，旧芯片的 `MAC_REPEATER_SUPPORT` 启用状态也未核对。改动落在共享语句或 legacy 表项时，标注「旧芯片未实机」。
5.2 报文层与客户端层。Beacon 与数据帧中 BSSColor、TWT、MU-MIMO 的实际发送，以及 `client_isolate` 的实际效果，尚无抓包或两客户端互 ping；不得以 dat 写入代替效果验证。
5.3 6G 与三频形态。`l1profile` 与 `l1dat_parser` 的频段上限、`mtwifi.sh` 与 `mtwifi_cfg` 的 6G 分支在代码中存在，但本设备只有两频，未实测。
5.4 写盘假成功。`kvc_commit` 的 `ftruncate` 失败路径未实机复现；不得声称「回滚覆盖全部写失败」。
5.5 界面呈现。`txpowerlist` 空实现与 `hwmodelist` 缺项对界面下拉的实际影响未逐项实测；`countrylist` 与 `countryRegions` 的条目集合已核对，但驱动国家码表是否与两者一致未核对。
5.6 `assoclist` 的字段完整性。驱动侧返回的客户端列表可用，但 `expected throughput` 未填；状态页依赖的字段是否完整未逐项核对。

## 6. 交付要求

6.1 声明「已生效」必须附：
- 语法检查的退出码；
- 源码、staging/ipkg、设备三处的 sha256 与行数对照；
- dat 中相关键的实际值；
- `logread` 或 `/tmp/mtwifi.log` 中对应的日志行；
- 涉及界面或反向读取时，附 `iwinfo` 的对应输出。

6.2 声明「两包已同步」必须附：界面侧与脚本侧对同一键的写入位置与读取位置；必要时附 `node --check` 与 `luac5.1 -p` 的退出码。

6.3 任何改动都要写明回退方式：单文件 revert、整包回退、重新构建安装、设备是否必须重启；不能用「恢复原状」这类无动作表述。

6.4 结论要写清触发面：这个行为或缺陷在什么输入形态下触发，当前 `.config`、当前固件是否触发。追不到驱动读点或条件编译时标注「待验证」，不得冒充本设备确认缺陷。

6.5 「不改代码」也是一种交付：如果核对后发现缺陷在当前构建不触发，或属于产品语义而非工程缺陷，写明判据与未处置的理由，不要为了形成改动而改。
