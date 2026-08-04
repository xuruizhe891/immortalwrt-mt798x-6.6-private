# 全链追溯报告：common/rt_channel.c 段1（第1-2310行）

> 追溯日期：2026-07-11
> 目标文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/rt_channel.c`（4309行）
> 段1范围：第1-2310行
> 段1内容：频率映射表（CH_HZ_ID_MAP）、2G/5G/6G信道描述表（Region-based）、按国家信道功率/DFS描述表（CH_DESP/ChRegion/allCountry）、辅助查询函数
> 调用链深度：追至有源码（EXPORT_SYMBOL / 函数体结束 / 外部头文件声明）
> 条件编译全分支标注

---

## 零、文件包含链与头文件追溯

```
rt_channel.c
├── rt_config.h              ← 主配置头，引入 rtmp.h/rtmp_def.h/chlist.h 等
├── mgmt/be_internal.h       ← Beacon IE 内部结构（段1未用到内部数据）
├── hdev_ctrl.h              ← HDEV 控制层
├── #ifdef TR181_SUPPORT     ← TR-181 管理协议支持（默认不开启）
│   └── hdev/hdev_basic.h    ← HDEV 基础接口
```

**关键头文件追溯：**
- `chlist.h`（`include/chlist.h`）：段1所有类型定义所在的头文件
- `rtmp_def.h`（`include/rtmp_def.h`）：REGION_* 宏定义所在
- `rtmp.h`（`include/rtmp.h`）：`COUNTRY_CODE_TO_COUNTRY_REGION` 结构体定义所在
- `mlme.h`（`include/mlme.h`）：`CE`/`FCC`/`JAP`/`CHN` 操作区域常量定义所在
- `ap/ap_autoChSel_cmm.h` / `bgnd_scan_cmm.h` / `rtmp.h`：`CHANNEL_DEFAULT_PROP`/`CHANNEL_PASSIVE_SCAN` 常量

---

## 一、类型定义追溯（所有类型定义在 include/chlist.h 和 include/rtmp.h）

### 1.1 CH_FREQ_MAP（chlist.h:123-126）
```c
typedef struct _CH_FREQ_MAP_ {
    UINT16  channel;     // 信道号
    UINT16  freqKHz;     // 频率（KHz）
} CH_FREQ_MAP;
```
- 使用于：`CH_HZ_ID_MAP[]`（rt_channel.c:11-94）

### 1.2 CH_DESC（chlist.h:91-95）
```c
typedef struct _CH_DESC {
    UCHAR FirstChannel;   // 起始信道号
    UCHAR NumOfCh;        // 信道数量
    UCHAR ChannelProp;    // 信道属性 (0=DEFAULT, 2=PASSIVE_SCAN)
} CH_DESC, *PCH_DESC;
```
- 使用于：`Country_Region_X_ChDesc_2GHZ/5GHZ/6GHZ` 数组

### 1.3 COUNTRY_REGION_CH_DESC（chlist.h:97-100）
```c
typedef struct _COUNTRY_REGION_CH_DESC {
    UCHAR   RegionIndex;  // 区域索引（对应 REGION_X_*_BAND 宏）
    PCH_DESC pChDesc;     // 指向 CH_DESC 数组的指针
} COUNTRY_REGION_CH_DESC, *PCOUNTRY_REGION_CH_DESC;
```
- 使用于：`Country_Region_ChDesc_2GHZ/5GHZ/6GHZ` 主表

### 1.4 CH_DESP（chlist.h:106-112）
```c
typedef struct _CH_DESP {
    UCHAR   FirstChannel; // 起始信道号
    UCHAR   NumOfCh;      // 信道数量
    CHAR    MaxTxPwr;     // 最大发射功率（dBm）
    UCHAR   Geography;    // 地理类型：0=outdoor, 1=indoor, 2=both
    BOOLEAN DfsReq;       // 是否需要 DFS
} CH_DESP, *PCH_DESP;
```
- 使用于：每个国家/地区的信道描述数组（`Country_XX_ChDesp[]`）

### 1.5 CH_REGION（chlist.h:114-119）
```c
typedef struct _CH_REGION {
    UCHAR   CountReg[3];    // 国家代码（3字节，如 "AL\0"）
    UCHAR   op_class_region; // 操作分类区域：0=CE, 1=FCC, 2=JAP, 3=JAP_W53, 4=JAP_W56, 5=CHN
    BOOLEAN edcca_on;        // EDCCA 是否开启
    CH_DESP *pChDesp;        // 指向该国家 CH_DESP 数组
} CH_REGION, *PCH_REGION;
```
- 使用于：`ChRegion[]` 主索引表（rt_channel.c:2015-2202）

### 1.6 CH_GROUP_DESC（chlist.h:86-89）
```c
typedef struct _CH_GROUP_DESC {
    UCHAR FirstChannel;  // 起始信道号
    UCHAR NumOfCh;       // 信道数量
} CH_GROUP_DESC, *PCH_GROUP_DESC;
```
- 使用于：`Channel_GRP[]`（rt_channel.c:447-453）

### 1.7 COUNTRY_CODE_TO_COUNTRY_REGION（rtmp.h:12177-12189）
```c
typedef struct CountryCodeToCountryRegion {
    USHORT      CountryNum;        // ISO 3166 数字国家码
    UCHAR       IsoName[3];        // ISO 2字母码
    RTMP_STRING *pCountryName;     // 国家全名字符串指针
    BOOLEAN     SupportABand;      // 是否支持 5G
    UCHAR       RegDomainNum11A;   // 5G 区域号（对应 REGION_X_A_BAND）
    UCHAR       RegDomainNum6G;    // 6G 区域号（对应 A_BAND_6G_REGION_X）
    BOOLEAN     SupportGBand;      // 是否支持 2.4G
    UCHAR       RegDomainNum11G;   // 2.4G 区域号（对应 G_BAND_REGION_X）
} COUNTRY_CODE_TO_COUNTRY_REGION;
```
- 使用于：`allCountry[]`（rt_channel.c:2204-2309）

---

## 二、常量与宏定义追溯

### 2.1 操作区域常量（mlme.h:91-96）
```c
#define CE    0    // Europe/CE 区域
#define FCC   1    // FCC（美/加）区域
#define JAP   2    // 日本区域
#define CHN   5    // 中国区域
```
- 用于 `ChRegion[].op_class_region` 字段（rt_channel.c:2015-2202）

### 2.2 2G 区域宏（rtmp_def.h:1898-1909）
| 宏 | 值 | 信道范围 |
|---|---|---|
| `REGION_0_BG_BAND` | 0 | 1-11 |
| `REGION_1_BG_BAND` | 1 | 1-13 |
| `REGION_2_BG_BAND` | 2 | 10-11 |
| `REGION_3_BG_BAND` | 3 | 10-13 |
| `REGION_4_BG_BAND` | 4 | 14 |
| `REGION_5_BG_BAND` | 5 | 1-14 |
| `REGION_6_BG_BAND` | 6 | 3-9 |
| `REGION_7_BG_BAND` | 7 | 5-13 |
| `REGION_31_BG_BAND` | 31 | 5-13 |
| `REGION_32_BG_BAND` | 32 | 1-13 |
| `REGION_33_BG_BAND` | 33 | 1-14 |

### 2.3 5G 区域宏（rtmp_def.h:1912-1941）
| 宏 | 值 | 信道范围 |
|---|---|---|
| `REGION_0_A_BAND` | 0 | 36,40,44,48,52,56,60,64,149,153,157,161,165 |
| `REGION_1_A_BAND` | 1 | 36,40,44,48,52,56,60,64,100-140（8ch步进） |
| `REGION_2_A_BAND` | 2 | 36,40,44,48,52,56,60,64 |
| `REGION_3_A_BAND` | 3 | 52,56,60,64,149,153,157,161 |
| `REGION_4_A_BAND` | 4 | 149,153,157,161,165 |
| `REGION_5_A_BAND` | 5 | 149,153,157,161 |
| `REGION_6_A_BAND` | 6 | 36,40,44,48 |
| `REGION_7_A_BAND` | 7 | 36-64+100-140+149-173（全5G） |
| `REGION_8_A_BAND` | 8 | 52,56,60,64 |
| `REGION_9_A_BAND` | 9 | 36-64+100-116+132-140+149-165 |
| `REGION_10_A_BAND` | 10 | 36-48+149-165 |
| `REGION_11_A_BAND` | 11 | 36-64+100-120+149-161 |
| `REGION_12_A_BAND` | 12 | 36-64+100-140（FCC ch144 扩展） |
| `REGION_13_A_BAND` | 13 | 52-64+100-140+149-161（FCC ch144 扩展） |
| `REGION_14_A_BAND` | 14 | 36-64+100-116+136-140+149-165（FCC ch144） |
| `REGION_15_A_BAND` | 15 | 149-173 |
| `REGION_16_A_BAND` | 16 | 52-64+149-165 |
| `REGION_17_A_BAND` ~ `REGION_27_A_BAND` | 17-27 | 其他国家特定信道的5G区域 |

### 2.4 6G 区域宏（rtmp_def.h:1943-1950）
| 宏 | 值 | 描述 |
|---|---|---|
| `REGION_0_A_BAND_6GHZ` | 0 | 全6G：CH1-24 + CH97-101 + CH117-134 + CH189-200 |
| `REGION_1_A_BAND_6GHZ` | 1 | CH1-24 |
| `REGION_2_A_BAND_6GHZ` | 2 | CH97-101 |
| `REGION_3_A_BAND_6GHZ` | 3 | CH117-134 |
| `REGION_4_A_BAND_6GHZ` | 4 | CH189-200 |
| `REGION_5_A_BAND_6GHZ` ~ `REGION_7_A_BAND_6GHZ` | 5-7 | 其他组合 |

### 2.5 信道属性常量
| 宏 | 值 | 定义位置 |
|---|---|---|
| `CHANNEL_DEFAULT_PROP` | 0x00 | `include/rtmp.h:1665` / `include/bgnd_scan_cmm.h:112` / `include/ap/ap_autoChSel_cmm.h:91` |
| `CHANNEL_PASSIVE_SCAN` | 0x02 | `include/rtmp.h:1667` / `include/bgnd_scan_cmm.h:114` / `include/ap/ap_autoChSel_cmm.h:93` |
| `ODOR` | 0 | `include/chlist.h:102`（Outdoor） |
| `IDOR` | 1 | `include/chlist.h:103`（Indoor） |
| `BOTH` | 2 | `include/chlist.h:104`（Indoor+Outdoor） |

### 2.6 辅助宏（chlist.h:132-138）
```c
#define MAP_CHANNEL_ID_TO_KHZ(_ch, _khz)  RTMP_MapChannelID2KHZ(_ch, (UINT32 *)&(_khz))
#define MAP_KHZ_TO_CHANNEL_ID(_khz, _ch)  RTMP_MapKHZ2ChannelID(_khz, (INT *)&(_ch))
#define JapanChannelCheck(_ch)  ((_ch == 52) || (_ch == 56) || (_ch == 60) || (_ch == 64))
```

---

## 三、段1数据表结构全景（第1-2310行）

### 3.1 全局频率映射表（L11-96）
```c
CH_FREQ_MAP CH_HZ_ID_MAP[] = { ... };          // 定义于 rt_channel.c:11
int CH_HZ_ID_MAP_NUM = ...;                     // 定义于 rt_channel.c:96
extern CH_FREQ_MAP CH_HZ_ID_MAP[];              // 声明于 chlist.h:128
extern int CH_HZ_ID_MAP_NUM;                    // 声明于 chlist.h:129
```
- 信道→频率（KHz）的直接映射
- 覆盖：CH1-14（2.4G: 2412-2484）、CH34-64+100-177（5G: 5170-5885）、CH34-46（Japan MMAC: 5170-5230）、CH184-216（Japan: 4920-5080）
- **边界点**：无 EXPORT_SYMBOL，定义和引用均在驱动内部

### 3.2 2G 区域信道描述表（L98-170）
- 8个区域变体（Region0-Region7）+ 3个扩展区域（Region31-Region33）
- 主表 `Country_Region_ChDesc_2GHZ[]`（L155-168）：以 `COUNTRY_REGION_CH_DESC` 结构组织
- 条目数 `Country_Region_GroupNum_2GHZ`（L170）

### 3.3 5G 区域信道描述表（L172-386）
- 28个区域变体（Region0-Region27）
- 主表 `Country_Region_ChDesc_5GHZ[]`（L354-384）
- 条目数 `Country_Region_GroupNum_5GHZ`（L386）

### 3.4 6G 区域信道描述表（L388-445）
- 8个区域变体（Region0-Region7）
- 主表 `Country_Region_ChDesc_6GHZ[]`（L433-443）
- 条目数 `Country_Region_GroupNum_6GHZ`（L445）

### 3.5 信道分组表（L447-455）
```c
CH_GROUP_DESC Channel_GRP[] = {
    {36, 4}, {52, 4}, {100, 12}, {149, 5}, {}
};
```
- 对 5G 信道做二次分组，用于非 DFS/DFS 信道分段
- 用到 `CH_GROUP_DESC` 类型（chlist.h:86-89）

### 3.6 辅助查询函数（L457-509）
| 函数 | 行号 | 签名 | 功能 | 返回值边界 |
|---|---|---|---|---|
| `TotalChNum` | L457 | `UINT16 TotalChNum(PCH_DESC pChDesc)` | 累计 CH_DESC 数组中所有信道数 | 循环完返回总数 |
| `GetChannel_5GHZ` | L469 | `UCHAR GetChannel_5GHZ(PCH_DESC, UCHAR)` | 按索引取5G信道号（步进4） | 索引超界返回0 |
| `GetChannel_2GHZ` | L483 | `UCHAR GetChannel_2GHZ(PCH_DESC, UCHAR)` | 按索引取2G信道号（步进1） | 索引超界返回0 |
| `GetChannelFlag` | L497 | `UCHAR GetChannelFlag(PCH_DESC, UCHAR)` | 取信道属性（PASSIVE/DEFAULT） | 索引超界返回0 |

**异常路径分析（共用模式）：**
```c
while (pChDesc->FirstChannel) {        // L461 - 遍历至终止项{0,...}
    if (index < pChDesc->NumOfCh)      // L462 - 在当前段内
        return ...;                    // L463 - 正常返回
    index -= pChDesc->NumOfCh;         // L475 - 跳过当前段
    pChDesc++;                         // L476 - 移到下一段
}
return 0;                              // L480 - 未找到，返回0（信道0非法）
```
- **静默错误**：索引越界时返回0而非错误码，调用者需自行判断

### 3.7 国家/地区信道功率描述表（L512-1991）
- 120个国家/地区的 `CH_DESP` 数组
- 每项含：首信道号、信道数、最大功率(dBm)、地理类型（ODOR/IDOR/BOTH）、DFS需求
- 格式：
  ```c
  CH_DESP Country_XX_ChDesp[] = {
      {FirstCh, NumOfCh, MaxTxPwr_dBm, Geography, DfsReq},
      ...
      {0}   // 结束标记
  };
  ```

### 3.8 地区分组描述表（L1993-2013）
| 名称 | 对应 |
|---|---|
| `Country_EU_ChDesp[]` | L1995 - 欧洲（2.4G CH1-13 + 5G CH36-48） |
| `Country_NA_ChDesp[]` | L2001 - 北美（2.4G CH1-11 + 5G CH36-48+149-165） |
| `Country_WO_ChDesp[]` | L2008 - 全球（2.4G CH1-13 + 5G CH36-48+149-165） |

### 3.9 ChRegion[] 主索引表（L2015-2202）
- 类型：`CH_REGION`（chlist.h:114-119）
- 126条记录（含3个分组+1个结束标记）
- 每项：`{"XX", op_class_region, edcca_on, pChDesp}`
- 字段说明：
  - `CountReg[3]`: ISO 2字母国家码
  - `op_class_region`: CE(0)/FCC(1)/JAP(2)/CHN(5)
  - `edcca_on`: EDCCA 是否启用
  - `pChDesp`: 指向对应国家 CH_DESP 数组的指针

### 3.10 allCountry[] 数字码→区域映射表（L2204-2309）
- 类型：`COUNTRY_CODE_TO_COUNTRY_REGION`（rtmp.h:12177-12189）
- 88条记录
- 每项：`{CountryNum, IsoName, NamePtr, SupportA, RegDomain11A, RegDomain6G, SupportG, RegDomain11G}`
- **有源码**：`pCountryName`（`RTMP_STRING*`）指向外部字符串表，可能由闭源链接提供

---

## 四、函数调用链追溯

### 4.1 调用链1：TotalChNum（L457-467）

```
调用方：
  cmm_sync.c:65    → TotalChNum(pChDesc)        // 2G信道计数
  cmm_sync.c:177   → TotalChNum(pChDesc)        // 5G信道计数
  cmm_sync.c:377   → TotalChNum(pChDesc)        // 6G信道计数

调用方入口：
  cmm_sync.c 中的 NdisMoveMemory/CreateChannelListEx 等函数
  
参数：
  pChDesc = Country_Region_ChDesc_2GHZ[X].pChDesc  // 实际传Country_Region_ChDesc_2GHZ数组的元素指针
          或 Country_Region_ChDesc_5GHZ[X].pChDesc
          或 Country_Region_ChDesc_6GHZ[X].pChDesc

返回值：UINT16
异常路径：空表返回0（无 FirstChannel=0 时返回0）
边界：无 EXPORT_SYMBOL
```

### 4.2 调用链2：GetChannel_5GHZ（L469-481）

```
调用方：
  cmm_sync.c:223   → GetChannel_5GHZ(pChDesc, ChIdx)    // 用于5G信道列表构建
  cmm_sync.c:233-278  → GetChannel_5GHZ(pChDesc, ChIdx)  // 多次调用，受MTChGrpChannelChk筛选

参数规则：
  index: 线性索引，跨越多个 CH_DESC 段
  5G步进4：return pChDesc->FirstChannel + index * 4

返回值：UCHAR（信道号，0=非法）
异常路径：索引越界返回0（静默）
```

### 4.3 调用链3：GetChannel_2GHZ（L483-495）

```
调用方：
  cmm_sync.c:99-100 → GetChannel_2GHZ(pChDesc, ChIdx)   // 用于2G信道列表构建
  还用于 pChannelList[pChannelListFlag] 填值

参数规则：
  index: 线性索引，步进1
  return pChDesc->FirstChannel + index

返回值：UCHAR（信道号，0=非法）
异常路径：索引越界返回0（静默）
```

### 4.4 调用链4：GetChannelFlag（L497-509）

```
调用方：
  cmm_sync.c:101   → GetChannelFlag(pChDesc, ChIdx)     // 获取信道属性（PASSIVE/DEFAULT）
  cmm_sync.c:224-280 → GetChannelFlag(pChDesc, ChIdx)   // 多次调用与GetChannel_5GHZ配对

返回值：UCHAR（信道属性值，0=CHANNEL_DEFAULT_PROP）
异常路径：索引越界返回0（静默，与DEFAULT值0重叠，可能误判）
边界问题：0既是"默认属性"也是"未找到"标记，调用方无法区分
```

### 4.5 调用链5：BuildChannelListEx（L2550，段2）

```
声明：chlist.h:144（受 #ifdef EXT_BUILD_CHANNEL_LIST 保护）

调用方（全仓列表）：
  ap/ap.c:1122                              -> AP初始化
  common/cmm_info.c:588,3684,23346          -> 信息查询/配置同步
  common/fsm/fsm_sync.c:995                 -> FSM同步
  common/fsm/sta_mgmt_cntl.c:3193           -> STA管理控制
  sta/sta_cfg.c:1097                        -> STA配置
  sta/sta.c:87                              -> STA初始化
  os/linux/cfg80211/cfg80211_ap.c:3100      -> cfg80211 AP
  os/linux/cfg80211/cfg80211drv.c:1112      -> cfg80211 驱动
  ap/ap_cfg.c:19713                         -> AP配置（iwpriv）
  feature/map/map.c:1690                    -> MAP（Wi-Fi EasyMesh）
  hw_ctrl/hwifi_main.c:522                  -> HW控制层（mt_hwifi）

内部调用：
  BuildChannelListEx 在 seg2 中会遍历 ChRegion[] / 调用 GetChRegion / 构建信道列表
```

### 4.6 调用链6：BuildBeaconChList（L2561，段2）

```
声明：chlist.h:148（受 #ifdef EXT_BUILD_CHANNEL_LIST 保护）

调用方：
  common/bcn.c:899                          -> Beacon帧构建
  common/fsm/ap_mgmt_sync.c:108             -> AP管理同步/CSA流程

功能：构建Beacon通告信道列表，受ACS选择结果限制
```

### 4.7 调用链7：RTMP_MapChannelID2KHZ / RTMP_MapKHZ2ChannelID

```
声明：chlist.h:172-178
定义：rt_channel.c 段2（L2967/L2985）
宏封装：MAP_CHANNEL_ID_TO_KHZ / MAP_KHZ_TO_CHANNEL_ID（chlist.h:132-135）

调用方（段1未定义，段2定义）：
  多处用于信道号↔频率转换，属于公共工具函数
```

---

## 五、条件编译分支完整标注（段1范围内）

| 行号 | 宏 | 说明 |
|---|---|---|
| L7-L9 | `#ifdef TR181_SUPPORT` - `#endif` | TR-181 管理协议支持。**默认 OFF**。仅在启用 TR181_SUPPORT 时包含 hdev_basic.h |

段1数据表无其他条件编译保护——所有数组和 helper 函数无编译开关限制，**无条件编译**。

---

## 六、函数指针/ops 注册追溯

段1中 **没有** 函数指针注册或 ops 结构体使用。所有辅助函数（TotalChNum、GetChannel_5GHZ、GetChannel_2GHZ、GetChannelFlag）均为直接函数调用，无间接调用层。

---

## 七、有源码标记

### 7.1 EXPORT_SYMBOL
- 本文件中 **没有** EXPORT_SYMBOL 语句
- 段1各数组和函数均未被导出到内核符号表

### 7.2 有源码标识

| 边界类型 | 具体位置 | 说明 |
|---|---|---|
| 内联声明 | `chlist.h:128-129` | `extern CH_FREQ_MAP CH_HZ_ID_MAP[];` 符号在驱动内部 |
| 声明到定义 | `chlist.h:140-141` | `GetChRegion()` 声明，定义在 rt_channel.c:2311（段2起点） |
| 字符串表 | `Country_XX_ChDesp[]` 注释 | 国家名称注释在代码中，但 `pCountryName` 指针可能指向闭源字符串表 |
| `RTMP_ADAPTER` | 函数参数中多次出现 | 核心驱动结构体，定义在闭源头文件 `rtmp.h` 内部 |
| `wifi_dev` | 函数参数 | `struct wifi_dev` 定义在闭源头文件 |
| NDIS 类型 | `UINT16`, `UCHAR`, `BOOLEAN` | NDIS 类型别名（见 `rtmp_type.h`），属于 Windows NDIS 兼容层 |

---

## 八、全局变量引用表（段1定义的全局符号）

| 变量名 | 行号 | 其他引用文件 |
|---|---|---|
| `CH_HZ_ID_MAP[]` | L11 | `include/rtmp_comm.h:68`（注释引用） |
| `CH_HZ_ID_MAP_NUM` | L96 | - |
| `Country_Region_ChDesc_2GHZ[]` | L155 | `common/cmm_sync.c:33`（extern声明） |
| `Country_Region_GroupNum_2GHZ` | L170 | - |
| `Country_Region_ChDesc_5GHZ[]` | L354 | `common/cmm_sync.c:35`（extern声明） |
| `Country_Region_GroupNum_5GHZ` | L386 | - |
| `Country_Region_ChDesc_6GHZ[]` | L433 | `common/cmm_sync.c:37`（extern声明） |
| `Country_Region_GroupNum_6GHZ` | L445 | - |
| `Channel_GRP[]` | L447 | - |
| `Channel_GRP_Num` | L455 | - |
| `ChRegion[]` | L2015 | `include/chlist.h:121`（extern声明） |
| `allCountry[]` | L2204 | `include/chlist.h:84`（extern声明） |

---

## 九、返回值未检查和静默错误

### 9.1 返回值未检查
| 函数 | 调用者 | 文件:行号 | 风险 |
|---|---|---|---|
| `GetChannel_2GHZ` | `cmm_sync.c` | `cmm_sync.c:99-100` | 返回0（非法信道）时直接填入pChannelList |
| `GetChannel_5GHZ` | `cmm_sync.c` | `cmm_sync.c:223-280` | 返回0（非法信道）时直接填入pChannelList |
| `GetChannelFlag` | `cmm_sync.c` | `cmm_sync.c:101/224/240...` | 返回0无法区分"DEFAULT属性"和"未找到" |

### 9.2 静默错误位置
| 函数 | 行号 | 问题 |
|---|---|---|
| `TotalChNum` | L466 | 空表返回0，调用方不检查是否有效 |
| `GetChannel_5GHZ` | L480 | 索引越界返回0，与合法信道0冲突（信道0不存在，不影响逻辑但不如返回错误码） |
| `GetChannel_2GHZ` | L494 | 同上 |
| `GetChannelFlag` | L508 | 返回0与`CHANNEL_DEFAULT_PROP`(0)值重叠 |

---

## 十、涉及的其他模块

| 模块 | 文件 | 关系 |
|---|---|---|
| **信道同步/扫描** | `common/cmm_sync.c` | 段1辅助函数的直接使用者，通过 `RegionDesc` 迭代构建信道列表 |
| **AP管理** | `ap/ap.c`, `ap/ap_cfg.c` | AP模式初始化时调用 `BuildChannelListEx`（段2） |
| **STA管理** | `sta/sta.c`, `sta/sta_cfg.c` | STA模式初始化时调用 `BuildChannelListEx` |
| **cfg80211** | `os/linux/cfg80211/` | Linux无线子系统集成层 |
| **Beacon帧** | `common/bcn.c` | 构建Beacon时调用 `BuildBeaconChList` |
| **信息查询** | `common/cmm_info.c` | 多个 iwpriv 命令触发信道列表重建 |
| **FSM状态机** | `common/fsm/` | AP/STA管理同步中调用信道列表构建 |
| **MAP/Wi-Fi EasyMesh** | `feature/map/map.c` | Mesh 场景需要刷新信道列表 |
| **HW控制层** | `hw_ctrl/hwifi_main.c` | mt_hwifi 的硬件控制主入口 |
| **AutoChSel/ACS** | `ap/ap_autoChSel.c` | ACS 自动信道选择使用信道表（通过 `BuildChannelListEx`） |

---

## 十一、段1结构总结

```
段1 整体结构：
┌──────────────────────────────────────────────────────────────┐
│  头文件包含（L1-9）                                          │
├──────────────────────────────────────────────────────────────┤
│  CH_HZ_ID_MAP[]        ← 信道→频率映射表（L11-96）            │
│  Country_Region_ChDesc_2GHZ[] ← 2G区域描述（L98-170）        │
│  Country_Region_ChDesc_5GHZ[] ← 5G区域描述（L172-386）        │
│  Country_Region_ChDesc_6GHZ[] ← 6G区域描述（L388-445）        │
│  Channel_GRP[]         ← 信道分组表（L447-455）                │
│  ── 辅助函数 ──                                              │
│  TotalChNum()          ← 信道总数计算（L457）                  │
│  GetChannel_5GHZ()     ← 5G信道号查询（L469）                 │
│  GetChannel_2GHZ()     ← 2G信道号查询（L483）                 │
│  GetChannelFlag()      ← 信道属性查询（L497）                  │
│  ── 国家功率表 ──                                            │
│  Country_XX_ChDesp[]   ← 120国家信道/功率/DFS描述（L512-1991）│
│  Country_EU/NA/WO_ChDesp[] ← 地区分组（L1993-2013）           │
│  ChRegion[]            ← 国家→区域索引主表（L2015-2202）       │
│  allCountry[]          ← 数字码→区域映射表（L2204-2309）       │
└──────────────────────────────────────────────────────────────┘
```

---

## 十二、汇总

### 1. 调用链总条数
共 **7条** 主要调用链（TotalChNum、GetChannel_5GHZ、GetChannel_2GHZ、GetChannelFlag、BuildChannelListEx、BuildBeaconChList、RTMP_MapChannelID2KHZ/RTMP_MapKHZ2ChannelID）。其中段1定义的函数为4条（L457-509的4个辅助函数），段2定义的函数为3条（在段1中仅声明引用）。

### 2. 涉及文件清单
| 文件 | 路径 | 角色 |
|---|---|---|
| `rt_channel.c` | `common/rt_channel.c` | 段1数据定义 |
| `chlist.h` | `include/chlist.h` | 所有类型定义、函数声明 |
| `rtmp_def.h` | `include/rtmp_def.h` | REGION_* 宏定义 |
| `rtmp.h` | `include/rtmp.h` | COUNTRY_CODE_TO_COUNTRY_REGION、CHANNEL_DEFAULT_PROP |
| `mlme.h` | `include/mlme.h` | CE/FCC/JAP/CHN 常量 |
| `rtmp_type.h` | `include/rtmp_type.h` | UINT16/UINT8 等 NDIS 类型 |
| `cmm_sync.c` | `common/cmm_sync.c` | 主要调用方（使用段1辅助函数） |
| `rtmp_comm.h` | `include/rtmp_comm.h` | 注释引用 CH_HZ_ID_MAP |

### 3. 有条件声明无定义的函数
| 函数 | 声明 | 条件 | 定义 |
|---|---|---|---|
| `mtk_cfg80211_vndr_cmd_set_country_code` | `chlist.h:226` | `#ifdef RT_CFG80211_SUPPORT` | cfg80211 层实现 |
| `mtk_cfg80211_vndr_cmd_set_country_region` | `chlist.h:227` | `#ifdef RT_CFG80211_SUPPORT` | cfg80211 层实现 |
| `mtk_cfg80211_vndr_cmd_set_country_string` | `chlist.h:228` | `#ifdef RT_CFG80211_SUPPORT` | cfg80211 层实现 |
| `mtk_cfg80211_vndr_cmd_set_channel_attributes` | `chlist.h:229-230` | `#ifdef RT_CFG80211_SUPPORT` | cfg80211 层实现 |
| `prepare_mlo_csa` / `remove_mlo_csa` | `chlist.h:221-222` | `#ifdef DOT11_EHT_BE` | rt_channel.c 段2 |
| `phy_bw_2_nl_bw` | `chlist.h:80` | `#ifdef RT_CFG80211_SUPPORT` | rt_channel.c 段2 |

### 4. 条件编译宏位置汇总（段1范围内）
| 行号 | 宏 | 路径 |
|---|---|---|
| L7 | `#ifdef TR181_SUPPORT` | `rt_channel.c` |
| L9 | `#endif`（TR181_SUPPORT） | `rt_channel.c` |

段1数据表本身 **无任何条件编译保护**。

### 5. 函数指针注册和调用位置
段1 **无**函数指针或 ops 结构体。

### 6. 返回值未检查位置
| 文件 | 行号 | 调用 | 风险 |
|---|---|---|---|
| `cmm_sync.c` | L99-101 | `GetChannel_2GHZ` + `GetChannelFlag` | 返回0直接使用，不校验 |
| `cmm_sync.c` | L223-280 | `GetChannel_5GHZ` + `GetChannelFlag` | 9次调用无结果校验 |
| `cmm_sync.c` | L65/177/377 | `TotalChNum` | 返回0时继续逻辑 |

### 7. 静默错误位置
| 函数 | 行号 | 问题描述 |
|---|---|---|
| `GetChannel_5GHZ` | L480 | 越界返回0，无日志/错误码 |
| `GetChannel_2GHZ` | L494 | 越界返回0，无日志/错误码 |
| `GetChannelFlag` | L508 | 越界返回0，与DEFAULT属性值0重叠 |
| `TotalChNum` | L466 | 空表返回0，无错误区分 |

### 8. 涉及的其他模块
- **cfg80211**（Linux无线子系统）：通过 `RT_CFG80211_SUPPORT` 条件编译接入
- **ACS**（自动信道选择）：`ap/ap_autoChSel.c` 模块使用信道表
- **MAP**（EasyMesh）：`feature/map/map.c` 场景需重建信道列表
- **NDIS**（网络驱动接口规范）：整个代码体系基于 NDIS 类型（`UINT16`, `BOOLEAN`, `NDIS_STATUS`），Ralink 2002 年架构的遗留
- **FSM**（有限状态机）：`common/fsm/` 中 AP/STA 状态机在同步时触发信道列表重建
