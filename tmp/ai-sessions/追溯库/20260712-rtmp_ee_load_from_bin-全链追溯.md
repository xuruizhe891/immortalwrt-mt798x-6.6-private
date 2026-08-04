# `rtmp_ee_load_from_bin` 全链追溯报告

> 生成日期：2026-07-11
> 入口文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/eeprom.c`
> 函数定义：1421 行
> 遵守规则：逐行读、条件编译全分支、宏展开、EXPORT_SYMBOL 标注、return 追踪、锁/内存/循环记位置

---

## 0. 前置澄清：起点文件路径纠正

任务指定的起点路径为 `os/linux/ee_flash.c`，但该路径不存在。实际存在的是：

- `hw_ctrl/ee_flash.c`（mt_wifi7 版本）
- `hw_ctrl/ee_efuse.c`（mt_wifi7 版本）
- `hw_ctrl/eeprom.c`（mt_wifi7 版本）

`rtmp_ee_load_from_bin` 函数**定义在** `hw_ctrl/eeprom.c:1421`，而非 `ee_flash.c`。

---

## 1. 函数定义：`rtmp_ee_load_from_bin`

**文件：** `hw_ctrl/eeprom.c:1421-1547`
**签名：** `INT rtmp_ee_load_from_bin(IN PRTMP_ADAPTER pAd)`
**返回：** `TRUE`(1) 成功 / `FALSE`(0) 失败

### 1.1 局部变量（1424-1433）

| 变量 | 类型 | 用途 |
|------|------|------|
| `src[100]` | `CHAR` | 存放 bin 文件路径 |
| `ret_val` | `INT` | 文件读写返回值 |
| `srcf` | `RTMP_OS_FD` | 文件描述符 |
| `osFSInfo` | `RTMP_OS_FS_INFO` | FS 上下文保存/恢复 |
| `pE2pCtrl` | `EEPROM_CONTROL *` | EEPROM 控制器指针 |
| `cap` | `struct _RTMP_CHIP_CAP *` | 芯片能力集 |
| `ops` | `struct _RTMP_CHIP_OP *` | 芯片操作函数表 |
| `ph_dev` | `struct physical_device *` | 物理设备 |
| `ret` | `INT` | snprintf 返回值 |
| `fgBinMode` | `BOOLEAN` | 初始为 TRUE |

### 1.2 主流程（1435-1530）

```
1435    pE2pCtrl->e2pCurMode = E2P_BIN_MODE;  // 设置当前模式为 BIN 模式
```

**条件编译分支 #1：`CONFIG_CPE_SUPPORT`（1436-1438）**

```c
#ifdef CONFIG_CPE_SUPPORT
lib_firmware:                       // goto 标签
#endif
```

- `CONFIG_CPE_SUPPORT` 是否定义取决于编译配置。
- 若定义，`lib_firmware` 标签存在，`goto lib_firmware` 可跳转到此处。
- 当前配置下**不确定是否编译**。需检查 `.config` 或 `config_chipset.mk` 中的 `CONFIG_CPE_SUPPORT`。

**路径获取分支 #1：`ops->get_bin_image_file`（1439-1446）**

```c
if (ops && ops->get_bin_image_file != NULL) {
    ops->get_bin_image_file(pAd, src, fgBinMode);   // 调用芯片特定实现
    MTWF_DBG(..., "bin FileName=%s\n", src);
} else {
    strncat(src, BIN_FILE_PATH, strlen(BIN_FILE_PATH));  // 回退到默认路径宏
    MTWF_DBG(..., "FileName=%s\n", src);
}
```

- **分支 A**：`ops->get_bin_image_file` 非 NULL → 调用芯片特定实现。
  - 注册点在 `chip/mt7992/mt7992.c:13281`：`chip_op->get_bin_image_file = mt7992_get_default_bin_image_file;`
  - 详见第 3 节。
- **分支 B**：`ops` 为 NULL 或 `get_bin_image_file` 为 NULL → 使用 `BIN_FILE_PATH` 宏。
  - `BIN_FILE_PATH` 定义在 `include/eeprom.h:64-66`。
  - 条件编译 `WCX_SUPPORT`：
    - 定义时：`"/data/nvram/APCFG/APRDEB/WIFI"`
    - 未定义时（默认）：`"/etc/RT30xxEEPROM.bin"`
  - 所以默认路径是 `/etc/RT30xxEEPROM.bin`。

### 1.3 FS 上下文切换（1448）

```c
RtmpOSFSInfoChange(&osFSInfo, TRUE);
```

- **函数声明**：`include/rt_os_util.h:267`
- **作用**：切换文件系统上下文（内核态允许文件访问）。
- 实现位置：`os/linux/` 下的 OS 适配层。
- 边界标注：OS 层封装，不展开。

### 1.4 文件打开逻辑（1450-1451）

```c
if (strlen(src)) {
    struct _RTMP_CHIP_CAP *chip_cap = hc_get_chip_cap(pAd->hdev_ctrl);  // 重新获取 cap
    
    srcf = RtmpOSFileOpen(src, O_RDONLY, 0);
    if (IS_FILE_OPEN_ERR(srcf)) {
        // 打开失败处理
    }
```

**关键宏：`IS_FILE_OPEN_ERR`**
- Linux 实现（`include/os/rt_linux.h:351`）：`((_fd == NULL) || IS_ERR((_fd)))`
- RTOS 实现（`include/os/rt_drv.h:140`）：`RtmpOsFileIsErr((_fd))`
- None 实现（`include/os/rt_none.h:483`）：`((_fd) < 0)`

### 1.5 打开失败路径（1454-1516）

**条件编译分支 #2：`CONFIG_CPE_SUPPORT`（1457-1491）**

```
ERROR: "Error opening %s\n", src
#ifdef CONFIG_CPE_SUPPORT
    if (fgBinMode) {                        // 第一次失败时
        fgBinMode = FALSE;                  // 切换为 flash 模式
        RtmpOSFSInfoChange(&osFSInfo, FALSE);
        // 打印大量 *** NOTICE *** 信息
        goto lib_firmware;                  // 跳转到 1437 行重试
    }
#endif
    goto error;                             // 没有 CONFIG_CPE_SUPPORT 则直接跳到 error 标签
```

- 若 `CONFIG_CPE_SUPPORT` 定义：
  - 初次失败：`fgBinMode=TRUE` → 设为 FALSE，打印 NOTICE，`goto lib_firmware` 重试。
  - 重试时 `fgBinMode=FALSE`，`ops->get_bin_image_file` 第二次调用会走 else 分支（提供默认固件路径 `/lib/firmware/e2p`）。
- 若 `CONFIG_CPE_SUPPORT` 未定义：
  - 直接 `goto error`，进入 fallback 到默认 BIN 的路径。

### 1.6 打开成功路径（1493-1511）

```c
} else {
    NdisZeroMemory(ph_dev->EEPROMImage,
            ((get_dev_eeprom_size(pAd) > chip_cap->EEPROM_DEFAULT_BIN_SIZE) ?
               get_dev_eeprom_size(pAd) : chip_cap->EEPROM_DEFAULT_BIN_SIZE));
    RtmpOSFileSeek(srcf, get_dev_eeprom_offset(pAd));
    ret_val = RtmpOSFileRead(srcf, (RTMP_STRING *)ph_dev->EEPROMImage,
                 ((get_dev_eeprom_size(pAd) > chip_cap->EEPROM_DEFAULT_BIN_SIZE) ?
                   get_dev_eeprom_size(pAd) : chip_cap->EEPROM_DEFAULT_BIN_SIZE));

    if (ret_val > 0) {
        MTWF_DBG(..., "Load EEPROM Buffer from %s\n", src);
        ret_val = NDIS_STATUS_SUCCESS;
    } else {
        MTWF_DBG(..., "Read file \"%s\" failed(errCode=%d)!\n", src, ret_val);
        goto error;
    }
}
```

- **`NdisZeroMemory`** 定义在 `include/os/rt_linux.h:512`：`#define NdisZeroMemory(Destination, Length) memset(Destination, 0, Length)`
- **`get_dev_eeprom_size`**：定义在 `os/linux/rt_profile.c:539`，返回 `l1profile[dev_idx].ee_info.size`
- **`get_dev_eeprom_offset`**：定义在 `os/linux/rt_profile.c:525`，返回 `l1profile[dev_idx].ee_info.offset`
- **`chip_cap->EEPROM_DEFAULT_BIN_SIZE`**：在 `mt7992.c:11601` 赋值为 `sizeof(MT7992_E2PImage_iPAiLNA)`
- **`RtmpOSFileSeek`**、**`RtmpOSFileRead`**：OS 层文件 I/O 封装，声明在 `include/rt_os_util.h:261-262`

### 1.7 清理路径（1518-1530）

```c
ret_val = RtmpOSFileClose(srcf);               // 关闭文件
if (ret_val)
    MTWF_DBG(..., "Error %d closing %s\n", -ret_val, src);

pE2pCtrl->e2pSource = E2P_SRC_FROM_BIN;       // 标记数据来源为 BIN
ret = snprintf(pE2pCtrl->BinSource, sizeof(pE2pCtrl->BinSource), "%s", src);
if (os_snprintf_error(sizeof(pE2pCtrl->BinSource), ret))
    MTWF_DBG(..., "snprintf error!\n");
RtmpOSFSInfoChange(&osFSInfo, FALSE);           // 恢复 FS 上下文
return TRUE;                                     // 返回成功
```

### 1.8 error 标签（1531-1547）

```c
error:
    if (cap->EEPROM_DEFAULT_BIN != NULL) {                   // 判断是否有默认 BIN 数据
        NdisMoveMemory(ph_dev->EEPROMImage, cap->EEPROM_DEFAULT_BIN,
                       ((cap->EEPROM_DEFAULT_BIN_SIZE > MAX_EEPROM_BUFFER_SIZE) ?
                        cap->EEPROM_DEFAULT_BIN_SIZE : MAX_EEPROM_BUFFER_SIZE));
        MTWF_DBG(..., "Load EEPROM Buffer from default BIN.\n");
        pE2pCtrl->e2pSource = E2P_SRC_FROM_BIN;
        ret = snprintf(pE2pCtrl->BinSource, sizeof(pE2pCtrl->BinSource), "Default BIN");
        if (os_snprintf_error(...))
            MTWF_DBG(..., "snprintf error!\n");
    }
    RtmpOSFSInfoChange(&osFSInfo, FALSE);
    return FALSE;                              // 即使 fallback 加载了默认 BIN，也返回 FALSE
}
```

- **`MAX_EEPROM_BUFFER_SIZE`**：`include/rtmp.h:537` → `1024`
- **`cap->EEPROM_DEFAULT_BIN`**：对 MT7992，在 `mt7992.c:11600` 赋值为 `mt7992_get_default_bin_image(ph_dev)` → 返回 `MT7992_E2PImage_iPAiLNA`（或 `MT7992_E2PImage_ePAeLNA` 若 `CONFIG_CPE_SUPPORT` 定义）

**重要：error 标签即使成功加载了默认 BIN，仍然返回 `FALSE`。** 调用者需通过检查 `pE2pCtrl->e2pSource` 来确定实际是否 fallback 成功。

---

## 2. 调用点

### 2.1 调用点 A：`rtmp_ee_bin_init`（eeprom.c:1041）

**文件：** `hw_ctrl/eeprom.c:1023-1120`

```c
static NDIS_STATUS rtmp_ee_bin_init(PRTMP_ADAPTER pAd)
{
#if defined(PRE_CAL_MT7915_SUPPORT) || ... || defined(PRE_CAL_MT7992_SUPPORT) || ...
    struct physical_device *ph_dev = pAd->physical_dev;
    if (ph_dev->EEPROMImage == NULL) {
        os_alloc_mem(pAd, &ph_dev->EEPROMImage, get_dev_eeprom_size(pAd));
        if (ph_dev->EEPROMImage == NULL) {
            MTWF_DBG(..., "Allocate memory for ph_dev->EEPROMImage failed!\n");
            return NDIS_STATUS_FAILURE;
        }
    }
#endif
    rtmp_ee_load_from_bin(pAd);      // ← 调用点，返回值未检查！
    // 后续分配 CalDCOCImage、CalDPDAPart1Image 等
}
```

- **返回值处理**：`rtmp_ee_load_from_bin` 的返回值**未被检查**。无论加载成功还是失败，函数都继续执行。
- **条件编译**：整个 EEPROMImage 分配块被 `#if defined(PRE_CAL_MT7915_SUPPORT) || ... || defined(PRE_CAL_MT7992_SUPPORT) || ...` 包裹。
  - MT7992 编译时 `PRE_CAL_MT7992_SUPPORT` 通常已定义（通过 `config_chipset.mk`）。
  - 若该宏未定义，EEPROMImage 分配和 `rtmp_ee_load_from_bin` 的调用仍然执行（`rtmp_ee_load_from_bin` 在 `#endif` 之外，所以不受保护条件影响）。

**异常路径**：
- `os_alloc_mem` 失败 → 返回 `NDIS_STATUS_FAILURE`（在宏定义块内）。
- `rtmp_ee_load_from_bin` 返回 FALSE → 调用者不感知，继续后续分配。

### 2.2 调用点 B：`Set_LoadEepromBufferFromBin_Proc`（eeprom.c:1765）

**文件：** `hw_ctrl/eeprom.c:1754-1783`

```c
INT Set_LoadEepromBufferFromBin_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *arg)
{
    LONG bEnable = os_str_tol(arg, 0, 10);
    if (bEnable < 0)
        return FALSE;
    else {
        result = rtmp_ee_load_from_bin(pAd);          // ← 调用点，检查返回值

        if (result == FALSE) {
            struct _RTMP_CHIP_CAP *cap = hc_get_chip_cap(pAd->hdev_ctrl);
            if (cap->EEPROM_DEFAULT_BIN != NULL) {
                NdisMoveMemory(ph_dev->EEPROMImage, cap->EEPROM_DEFAULT_BIN,
                               cap->EEPROM_DEFAULT_BIN_SIZE > MAX_EEPROM_BUFFER_SIZE ?
                               MAX_EEPROM_BUFFER_SIZE : cap->EEPROM_DEFAULT_BIN_SIZE);
                // 日志：从默认 BIN 加载
            }
        }
        RtmpChipOpsEepromHook(pAd, E2P_BIN_MODE);     // 切换 EEPROM 回调到 BIN 模式
        return TRUE;
    }
}
```

- **返回值处理**：检查了 `result == FALSE`，若加载失败则再尝试从 `cap->EEPROM_DEFAULT_BIN` 加载。
- **注意**：即使 `rtmp_ee_load_from_bin` 返回 FALSE，它内部已经尝试过 `cap->EEPROM_DEFAULT_BIN` 加载。这里调用者再次尝试同样的 fallback——可能导致重复 copy。
- 之后调用 `RtmpChipOpsEepromHook(pAd, E2P_BIN_MODE)` 切换 EEPROM 读写回调。

### 2.3 调用点 C：`ee_efuse.c:1179`

**文件：** `hw_ctrl/ee_efuse.c:1155-1186`

```c
INT rtmp_ee_efuse_init_and_bin(RTMP_ADAPTER *pAd)
{
    UINT EfuseFreeBlock = 0;
    struct _RTMP_CHIP_CAP *cap = hc_get_chip_cap(pAd->hdev_ctrl);
    eFuseGetFreeBlockCount(pAd, &EfuseFreeBlock);

    if (EfuseFreeBlock >= cap->EFUSE_RESERVED_SIZE) {
        // EFUSE 内容太少，不足以启动接口
        PD_SET_USE_EFUSE(pAd->physical_dev, FALSE);   // 禁用 EFUSE
        rtmp_ee_load_from_bin(pAd);                    // ← 调用点，返回值未检查
        RtmpChipOpsEepromHook(pAd, E2P_BIN_MODE);     // 强制切换为 BIN 模式
    } else
        rtmp_ee_load_from_efuse(pAd);                  // 正常从 EFUSE 加载
    return 0;
}
```

- **返回值处理**：**未检查** `rtmp_ee_load_from_bin` 的返回值。
- **触发条件**：EFUSE 空闲块数 >= 保留大小（EFUSE 几乎为空）。
- **效果**：强制切换到 BIN 模式，禁用 EFUSE。

---

## 3. 宏展开与函数指针追踪

### 3.1 `PD_GET_E2P_CTRL_PTR`

**定义：** `include/hw_ctrl/physical_device_api.h:343`

```c
#define PD_GET_E2P_CTRL_PTR(_ph_dev) \
    (&((struct physical_device *)_ph_dev)->E2pCtrl)
```

- 展开：取 `physical_device` 结构体的 `E2pCtrl` 字段地址。
- `E2pCtrl` 类型为 `EEPROM_CONTROL`（`include/eeprom.h:381`）：
  ```c
  typedef struct _EEPROM_CONTROL {
      UCHAR e2pCurMode;        // 当前 EEPROM 模式
      UCHAR e2pSource;         // 数据来源位掩码
      RTMP_STRING BinSource[100];  // BIN 文件来源描述
  } EEPROM_CONTROL;
  ```

### 3.2 `hc_get_chip_cap`（物理设备 chip_cap）

**声明：** `include/hdev_ctrl.h:229`
**定义：** `hw_ctrl/hdev_ctrl.c:1636-1643`

```c
inline struct _RTMP_CHIP_CAP *hc_get_chip_cap(void *hdev_ctrl)
{
    struct hdev_ctrl *ctrl = hdev_ctrl;
    struct _RTMP_ADAPTER *ad = hc_get_hdev_privdata(ctrl);
    struct physical_device *ph_dev = ad->physical_dev;
    return &ph_dev->chip_cap;
}
```

- 追踪路径：`hdev_ctrl` → `priv`(adapter) → `physical_dev` → `chip_cap`
- `EXPORT_SYMBOL(hc_get_chip_cap)` at line 1644 → **符号边界**：可被外部模块调用。

### 3.3 `hc_get_chip_ops`（芯片操作表）

**声明：** `include/hdev_ctrl.h:230`
**定义：** `hw_ctrl/hdev_ctrl.c:1649-1654`

```c
struct _RTMP_CHIP_OP *hc_get_chip_ops(void *hdev_ctrl)
{
    struct hdev_ctrl *ctrl = hdev_ctrl;
    return &ctrl->chip_ops;
}
```

- 直接返回 `hdev_ctrl` 结构体内的 `chip_ops` 成员。
- `EXPORT_SYMBOL(hc_get_chip_ops)` at line 1655 → **符号边界**。

### 3.4 `ops->get_bin_image_file` 的注册点

**注册：** `chip/mt7992/mt7992.c:13281`

```c
chip_op->get_bin_image_file = mt7992_get_default_bin_image_file;
```

### 3.5 `mt7992_get_default_bin_image_file`

**定义：** `chip/mt7992/mt7992.c:3832-3892`

**无条件先执行分支（fgBinMode=TRUE，即首次调用）：**

```c
if (fgBinMode) {
#ifdef CONFIG_CPE_SUPPORT
    if ((get_dev_eeprom_binary(ad) != NULL) && (strlen(...) > 0))
        ret = snprintf(path, 100, "/mnt/vendor/nvcfg/%s", get_dev_eeprom_binary(ad));
#else
    if ((get_dev_eeprom_binary(ad) != NULL) && (strlen(...) > 0))
        ret = snprintf(path, 100, "/lib/firmware/%s", get_dev_eeprom_binary(ad));
    else
        ret = snprintf(path, 100, "%s", "/lib/firmware/e2p");
#endif
}
```

- `get_dev_eeprom_binary` 返回 `l1profile[dev_idx].ee_info.bin_name`（来自配置文件的 `ee_info.bin_name`）。
- 若 bin_name 非空 → 路径为 `/lib/firmware/<bin_name>`。
- 若 bin_name 为空 → 路径为 `/lib/firmware/e2p`。
- 若 `CONFIG_CPE_SUPPORT` 定义 → 路径改为 `/mnt/vendor/nvcfg/<bin_name>`。

**else 分支（fgBinMode=FALSE，即 CPE 重试时）：**

```c
} else {
#if defined(MT7992_SKU_BE3600SDB)
    // 特定 SKU 使用 get_dev_eeprom_default_bin_path
#else
    sku = mt7992_get_sku_decision(ad);
    switch (sku) {
        case MT7992_SKU_BE7200_MT7975_MT7979:    → MT7992_EEPROM_7200_7975_7979_FILE_PATH
        case MT7992_SKU_BE6500_MT7978_MT7979:    → MT7992_EEPROM_6500_7978_7979_FILE_PATH
        case MT7992_SKU_BE7200_MT7976G_MT7977:   → MT7992_EEPROM_7200_7976G_7977_FILE_PATH
        case MT7992_SKU_BE7200_MT7975_MT7977:    → MT7992_EEPROM_7200_7975_7977_FILE_PATH
        case MT7992_SKU_BE5040_MT7976C:          → MT7992_EEPROM_5040_7976C_FILE_PATH
        case MT7992_SKU_BE5040_MT7976DA:         → MT7992_EEPROM_5040_7976DA_FILE_PATH
        default:                                 → MT7992_EEPROM_DEFAULT_FILE_PATH
    }
#endif
}
```

- 各 `*_FILE_PATH` 宏定义在 `mt7992.c` 的头部（需进一步查找具体值）。
- 这是首次从 flash/bin 路径加载失败时，使用 SKU 对应的默认 BIN 文件路径。

### 3.6 `get_dev_eeprom_size` / `get_dev_eeprom_offset`

**定义：** `os/linux/rt_profile.c:539` 和 `525`

```c
UINT32 get_dev_eeprom_size(VOID *pvAd)
{
    RTMP_ADAPTER *pAd = (RTMP_ADAPTER *)pvAd;
    if (!pAd->physical_dev) { MTWF_DBG(...); return 0; }
    return l1profile[PD_GET_DEVICE_IDX(pAd->physical_dev)].ee_info.size;
}

UINT32 get_dev_eeprom_offset(VOID *pvAd)
{
    RTMP_ADAPTER *pAd = (RTMP_ADAPTER *)pvAd;
    if (!pAd->physical_dev) { MTWF_DBG(...); return 0; }
    return l1profile[PD_GET_DEVICE_IDX(pAd->physical_dev)].ee_info.offset;
}
```

- `l1profile[]` 是平台配置信息数组，`ee_info.size` 和 `ee_info.offset` 在初始化时从配置（DTS/l1profile）填充。
- `PD_GET_DEVICE_IDX` 展开为 `((struct physical_device *)ph_dev)->device_idx`。

### 3.7 `mt7992_get_default_bin_image`（`cap->EEPROM_DEFAULT_BIN`）

**定义：** `chip/mt7992/mt7992.c:3815-3829`

```c
const UCHAR *mt7992_get_default_bin_image(struct physical_device *ph_dev)
{
#ifdef CONFIG_CPE_SUPPORT
    MTWF_PRINT("Use the default ePAeLNA bin image!\n");
    return MT7992_E2PImage_ePAeLNA;
#else
    MTWF_PRINT("Use the default iPAiLNA bin image!\n");
    return MT7992_E2PImage_iPAiLNA;
#endif
    return NULL;
}
```

- `MT7992_E2PImage_iPAiLNA` 是一个在 `mt7992.c` 中定义的 `static const UCHAR` 数组（编译期嵌入的默认 EEPROM 数据）。
- `MT7992_E2PImage_ePAeLNA` 类似，针对 ePAeLNA SKU。
- 在 `mt7992.c:11600-11601` 赋值：
  ```c
  chip_cap->EEPROM_DEFAULT_BIN = mt7992_get_default_bin_image(ph_dev);
  chip_cap->EEPROM_DEFAULT_BIN_SIZE = sizeof(MT7992_E2PImage_iPAiLNA);
  ```

---

## 4. 条件编译宏汇总

| 宏名 | 位置 | 用途 | 当前配置是否编译 |
|------|------|------|:---:|
| `RTMP_FLASH_SUPPORT` | `ee_flash.c:25` | 控制整个 ee_flash.c 的编译 | 需确认 |
| `PROPRIETARY_DRIVER_SUPPORT` | `ee_flash.c:31` | 专有驱动模式，使用 request_firmware | 需确认 |
| `RA_MTD_RW_BY_NUM` | `ee_flash.c:66` | 按 MTD 编号读写 | 需确认 |
| `CONFIG_RT2880_FLASH_32M` | `ee_flash.c:72` | 32M Flash 配置 | 需确认 |
| `CONFIG_WIFI_MTD` | `ee_flash.c:85` | 使用 mt_wifi_mtd.c 的 MTD 读写 | 需确认 |
| `CONFIG_CPE_SUPPORT` | `eeprom.c:1436` | CPE 项目特殊路径 | 需确认 |
| `WCX_SUPPORT` | `eeprom.h:63` | WCX 平台路径 | 需确认 |
| `CONNAC_EFUSE_FORMAT_SUPPORT` | `eeprom.h:49` | CONNAC 系列 EFUSE 格式 | 需确认 |
| `PRE_CAL_MT7992_SUPPORT` | `eeprom.c:1025-1028` | MT7992 预校准支持 | 很可能定义 |
| `PRE_CAL_TRX_SET1_SUPPORT` | `eeprom.c:1042` | TRX SET1 校准 | 需确认 |
| `MT7992_SKU_BE3600SDB` | `mt7992.c:3836` | BE3600 SDB SKU | 需确认 |

**注：** "当前配置是否编译"列标记为"需确认"的宏，需要检查 `.config`、`configs/tl-7dr7230-v2.config` 和 `package/mtk/drivers/mt_wifi7/config_chipset.mk` 来确认编译状态。

---

## 5. 运行时分支汇总

### 5.1 函数内部分支（eeprom.c:1421-1547）

| 行号 | 条件 | TRUE 去向 | FALSE 去向 |
|:----:|------|-----------|-----------|
| 1439 | `ops && ops->get_bin_image_file != NULL` | 调用 chip 特定实现 | 使用 `BIN_FILE_PATH` 宏 |
| 1450 | `strlen(src)` | 打开文件 | goto error |
| 1454 | `IS_FILE_OPEN_ERR(srcf)` | 打开失败（见下行） | 读取文件 |
| 1457 | `CONFIG_CPE_SUPPORT && fgBinMode` | 切换 fgBinMode 后重试 | goto error |
| 1502 | `ret_val > 0` | 返回 NDIS_STATUS_SUCCESS | goto error |
| 1518 | `ret_val` (RtmpOSFileClose) | 打印关闭错误 | 继续 |
| 1526 | `os_snprintf_error()` | 打印 snprintf 错误 | 继续 |
| 1532 | `cap->EEPROM_DEFAULT_BIN != NULL` | 加载默认 BIN | 不加载 |
| 1540 | `os_snprintf_error()` | 打印 snprintf 错误 | 继续 |

### 5.2 error 标签的返回值双重含义

`rtmp_ee_load_from_bin` 返回 `FALSE`(0) 时：
1. 若 `cap->EEPROM_DEFAULT_BIN != NULL`：已 fallback 加载了默认 BIN 数据到 `ph_dev->EEPROMImage`，但返回 FALSE。
2. 若 `cap->EEPROM_DEFAULT_BIN == NULL`：完全失败，`EEPROMImage` 全零。

**调用者需通过 `pE2pCtrl->e2pSource` 检查数据来源。**
- 调用点 A（`rtmp_ee_bin_init`）：**未检查返回值**，无论成功失败都继续执行。
- 调用点 B（`Set_LoadEepromBufferFromBin_Proc`）：**检查了返回值**，失败时额外尝试加载默认 BIN。
- 调用点 C（`rtmp_ee_efuse_init_and_bin`）：**未检查返回值**，直接切换模式。

---

## 6. 调用链编号汇总

### 调用链编号-1

```
入口：eeprom.c:1421 → rtmp_ee_load_from_bin (定义)
调用者代码摘要：
  - 获取芯片 ops 表 → 调用 get_bin_image_file 获取路径
  - 若 ops 为空 → 使用 BIN_FILE_PATH 回退
  - 打开 bin 文件 → 读取到 EEPROMImage
  - 失败时 fallback 到 cap->EEPROM_DEFAULT_BIN
返回值处理：
  - TRUE: 正常加载 BIN 文件成功
  - FALSE: 可能 fallback 到默认 BIN，也可能完全失败
异常路径：
  - 文件打开失败 → error 标签
  - 文件读取失败 → error 标签
  - src 为空 → error 标签
  - error 标签中若 cap->EEPROM_DEFAULT_BIN 非 NULL → 加载默认 BIN 后仍返回 FALSE
关键变量：
  - pE2pCtrl->e2pCurMode = E2P_BIN_MODE
  - pE2pCtrl->e2pSource = E2P_SRC_FROM_BIN
  - pE2pCtrl->BinSource = 文件名描述
```

### 调用链编号-2

```
入口：eeprom.c:1023 → rtmp_ee_bin_init
         ↓
       eeprom.c:1041 → rtmp_ee_load_from_bin(pAd)
调用者代码摘要：
  - 条件编译分配 EEPROMImage
  - 调用 rtmp_ee_load_from_bin（不检查返回值）
  - 继续分配 CalDCOCImage、CalDPDAPart1Image 等
返回值处理：未检查！
关键变量：
  - ph_dev->EEPROMImage（外部）
```

### 调用链编号-3

```
入口：eeprom.c:1754 → Set_LoadEepromBufferFromBin_Proc
         ↓
       eeprom.c:1765 → rtmp_ee_load_from_bin(pAd)
调用者代码摘要：
  - 检查返回值 result
  - 若 result == FALSE，再尝试 cap->EEPROM_DEFAULT_BIN
  - 调用 RtmpChipOpsEepromHook(pAd, E2P_BIN_MODE)
返回值处理：已检查，失败时重复 fallback
```

### 调用链编号-4

```
入口：ee_efuse.c:1155 → rtmp_ee_efuse_init_and_bin
         ↓
       ee_efuse.c:1179 → rtmp_ee_load_from_bin(pAd)
调用者代码摘要：
  - 检查 EFUSE 空闲块
  - 若 EFUSE 内容不足，禁用 EFUSE 并加载 BIN
  - 调用 RtmpChipOpsEepromHook(pAd, E2P_BIN_MODE)
返回值处理：未检查
触发条件：EfuseFreeBlock >= cap->EFUSE_RESERVED_SIZE
```

---

## 7. EXPORT_SYMBOL 标注符号边界

| 符号 | 位置 | 行号 |
|------|:----:|:----:|
| `hc_get_chip_cap` | `hw_ctrl/hdev_ctrl.c` | 1644 |
| `hc_get_chip_ops` | `hw_ctrl/hdev_ctrl.c` | 1655 |

这两个符号被导出，意味着它们可以被 `mt_wifi_cmn.ko` 或其他外部模块调用。`rtmp_ee_load_from_bin` 自身没有 `EXPORT_SYMBOL`，所以它是内部函数（`INT` 返回类型但没有 `static`，所以是文件内部可见但**不导出给其他模块**）。

---

## 8. 返回值未被检查的位置

| 位置 | 行号 | 调用函数 | 风险 |
|:----|:----:|----------|------|
| `eeprom.c` (rtmp_ee_bin_init) | 1041 | `rtmp_ee_load_from_bin` | 加载失败后继续执行，使用未初始化的 EEPROMImage |
| `ee_efuse.c` (rtmp_ee_efuse_init_and_bin) | 1179 | `rtmp_ee_load_from_bin` | 同上 |
| `eeprom.c` (error 标签) | 1539 | `snprintf` 返回值检查 | `os_snprintf_error` 检查了，日志级别仅为 LVL_ERROR |

---

## 9. 错误被静默消耗的位置

| 位置 | 行号 | 错误类型 | 处理方式 |
|:----|:----:|----------|----------|
| `eeprom.c` 函数体 | 1505 | 文件读取失败 | 只打印错误日志，goto error |
| `eeprom.c` error 标签 | 1532 | 加载完全失败 | 尝试默认 BIN，若无则认为已尽力，返回 FALSE |
| `eeprom.c` | 1520-1522 | 文件关闭错误 | 只打印日志，不影响返回 |
| `eeprom.c` | 1526-1528 | snprintf 失败 | 只打印日志，继续 |

---

## 10. 当前调用链涉及的其他模块

| 模块 | 文件/路径 | 关系 |
|------|-----------|------|
| OS 抽象层 | `os/linux/` | 文件 I/O、FS 上下文、内存操作 |
| 芯片能力集 | `hw_ctrl/hdev_ctrl.c` | `hc_get_chip_cap/ops` 获取 |
| MT7992 芯片驱动 | `chip/mt7992/mt7992.c` | 提供 `get_bin_image_file`、`get_default_bin_image` |
| 配置层 | `os/linux/rt_profile.c` | 提供 `get_dev_eeprom_size/offset/binary` |
| EEPROM 模式切换 | `hw_ctrl/eeprom.c` | `RtmpChipOpsEepromHook` 切换读写回调 |
| EFUSE 初始化 | `hw_ctrl/ee_efuse.c` | 调用点 C 的上下文 |

---

## 11. 闭源/未在本仓库实现的外部边界

| 函数名 | 可能位置 | 说明 |
|--------|----------|------|
| `RtmpOSFileOpen` | `os/linux/rt_os.c` 或类似 | OS 层封装，可能在有源码 或本仓库 os/ 目录 |
| `RtmpOSFileRead` | 同上 | OS 层文件读取封装 |
| `RtmpOSFileSeek` | 同上 | OS 层文件定位封装 |
| `RtmpOSFileClose` | 同上 | OS 层文件关闭封装 |
| `RtmpOSFSInfoChange` | 同上 | FS 上下文切换 |
| `os_alloc_mem` / `os_free_mem` / `os_move_mem` | OS 抽象层 | 内存操作封装 |
| `get_dev_eeprom_binary` 相关的 `l1profile` | 配置层 | 硬件配置数据源 |
| `MT7992_E2PImage_iPAiLNA` | `chip/mt7992/mt7992.c` | 编译期嵌入的默认 EEPROM 镜像 |
| `mt7992_get_sku_decision` | `chip/mt7992/mt7992.c` | SKU 检测逻辑 |

---

## 12. 内存/循环/锁记录

| 类型 | 位置 | 描述 |
|:---:|:----:|------|
| `memset` (NdisZeroMemory) | eeprom.c:1494 | 读取文件前清空 EEPROMImage |
| `memmove` (NdisMoveMemory) | eeprom.c:1533 | error 标签复制默认 BIN |
| `memmove` (NdisMoveMemory) | eeprom.c:1770 | 调用点 B 的重复 fallback |
| `os_alloc_mem` | eeprom.c:1032 | EEPROMImage 内存分配 |
| `snprintf` | eeprom.c:1525/1539 | BinSource 记录（长度检查存在但仅打印错误） |

---

## 13. 函数指针注册位置汇总

| 函数指针 | Ops 字段 | 注册位置 |
|----------|----------|----------|
| `get_bin_image_file` | `chip_op->get_bin_image_file` | `mt7992.c:13281` → `mt7992_get_default_bin_image_file` |

---

## 14. 总结

`rtmp_ee_load_from_bin` 是 MT7992 WiFi 驱动的 EEPROM 数据 BIN 文件加载函数，执行以下逻辑：

1. **确定 BIN 文件路径**：优先通过芯片 ops 表获取（`get_bin_image_file`），回退到硬编码路径 `/etc/RT30xxEEPROM.bin`。
2. **加载到内存**：打开文件，seek 到 EEPROM 偏移，读取数据到 `ph_dev->EEPROMImage`。
3. **失败 fallback**：若文件加载失败，使用编译期嵌入的默认 EEPROM 镜像（`MT7992_E2PImage_iPAiLNA`）。
4. **标记来源**：成功时 `e2pSource = E2P_SRC_FROM_BIN`，记录 BinSource 文件路径。
5. **返回值**：成功返回 TRUE，失败返回 FALSE（即使 fallback 加载了默认数据）。

**三个调用点中，两个（`rtmp_ee_bin_init` 和 `rtmp_ee_efuse_init_and_bin`）未检查返回值**，`Set_LoadEepromBufferFromBin_Proc` 是唯一检查返回值的调用点。

**关键风险**：`rtmp_ee_bin_init` 中 `rtmp_ee_load_from_bin` 的返回值未被检查，若加载失败且 `EEPROM_DEFAULT_BIN` 也为 NULL，后续代码将使用全零的 EEPROMImage 进行初始化。
