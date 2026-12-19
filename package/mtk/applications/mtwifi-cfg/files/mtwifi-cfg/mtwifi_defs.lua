#!/usr/bin/lua
--[[
 *
 * Copyright (C) 2023 hanwckf <hanwckf@vip.qq.com>
 *
 * 	This program is free software; you can redistribute it and/or modify
 * 	it under the terms of the GNU General Public License as published by
 * 	The Free Software Foundation; either version 2 of the License, or
 * 	(at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
]]

--[[
 * ECR 变更索引:
 * - ECR-v11-073: 补齐加密组合到 AuthMode 与 EncrypType 的映射, 并把 BSS Color 加入重载判定清单
 * - ECR-v11-096: 无驱动读取点的 TxRate、Key1Type 至 Key4Type 与 Wapiifname 改为注释保留
 * - ECR-v11-097: 按芯片选择 dat 键集: 799x 排除无读点键并精简重载清单, 其他芯片保留完整键集; 最低 802.11 标准按基础速率与 VHT 能力给出, 仅 n 选项覆盖 PHY 模式
 * - ECR-v11-098: 802.11 标准对照表改用 n_only 与 ac_min, 与旧值 n/ac 区分, 使旧值迁移逻辑不改写用户新选择
 * - ECR-v11-099: WdsEnable 移出逐 BSS 键表, 改由 setup 按频段单值写入; 删去 WHNAT 的 band 级写入与重载清单条目（读点在物理设备级）; ACL 条数与字节上限按驱动整行缓冲取值; 无界面控件的脚本专有键按规则注释
]]

local mtwifi_defs = {}

mtwifi_defs.max_mbssid = 16

-- ECR-v11-099: 驱动读 profile 时把整行原样拷入 2048 字节的临时缓冲, 不判长度,
-- 整行超过 2047 字节即越界写。AccessControlList%d 的键名最长 19 字符, 每条 MAC
-- 连分隔符占 18 字节, 故条数上限为 112。驱动的 ACL 数组容量 129 大于该值,
-- 配置面按整行缓冲取值; 改本值前须重读驱动的 MAX_PARAM_BUFFER_SIZE 与拷贝段。
mtwifi_defs.max_acl_entry = 112
-- ECR-v11-099: 单个 ACL 值的字节上限, 按整行缓冲 2047 字节减去最长键名 19 字符
-- 与等号 1 字符得出; 脚本按条数与字节双重判定, 覆盖 uci 手工写入超长项的情形。
mtwifi_defs.max_acl_value_len = 2027

-- ECR-v11-099: WdsEnable 是频段级单值读点, 驱动用 kstrtol 解析整串; 它不是逐 BSS 键,
-- 写入在 mtwifi_cfg 的重置循环之后单独完成, 不要加回本表。
-- ECR-v11-099: 下列键没有界面控件, 由脚本按下述规则维护:
-- HT_BAWinSize 在 is_be_mode 写 1024、is_ax_mode 写 256、其余写 64; RekeyMethod 在 authmode 非 OPEN 且非 OWE 时固定写 TIME;
-- WscConfMode、DLSCapable、VHT_BW_SIGNAL、HT_OpMode、HT_PROTECT 只按本表默认值重置。
mtwifi_defs.vif_cfgs = {
    -- dat cfg = default val
    ["AuthMode"] = "OPEN",
    ["EncrypType"] = "NONE",
    ["PMFMFPC"] = "0",
    ["PMFMFPR"] = "0",
    ["PMFSHA256"] = "0",
    ["RekeyInterval"] = "3600",
    ["DefaultKeyID"] = "1",
    ["IEEE8021X"] = "0",
    ["Key1Type"] = "0",
    ["Key2Type"] = "0",
    ["Key3Type"] = "0",
    ["Key4Type"] = "0",
    ["PMKCachePeriod"] = "10",
    ["PreAuth"] = "0",
    ["RADIUS_Port"] = "1812",
    ["RADIUS_Server"] = "0",
    ["RekeyMethod"] = "DISABLE",
    ["session_timeout_interval"] = "0",
    ["Wapiifname"] = "",
    ["HideSSID"] = "0",
    ["WirelessMode"] = "",
    ["NoForwarding"] = "0",
    ["APSDCapable"] = "1",
    ["WmmCapable"] = "1",
    ["FragThreshold"] = "2346",
    ["RTSThreshold"] = "2347",
    ["HT_AMSDU"] = "1",
    ["HT_AutoBA"] = "1",
    ["HT_BAWinSize"] = "1024",
    ["HT_GI"] = "1",
    ["HT_LDPC"] = "1",
    ["HT_OpMode"] = "0",
    ["HT_PROTECT"] = "1",
    ["HT_STBC"] = "1",
    ["IgmpSnEnable"] = "0",
    ["RRMEnable"] = "1",
    ["WNMEnable"] = "0",
    ["VHT_BW_SIGNAL"] = "0",
    ["VHT_LDPC"] = "1",
    ["VHT_SGI"] = "1",
    ["VHT_STBC"] = "1",
    ["MuMimoDlEnable"] = "0",
    ["MuMimoUlEnable"] = "0",
    ["MuOfdmaDlEnable"] = "1",
    ["MuOfdmaUlEnable"] = "1",
    ["PpMuMimoDlEnable"] = "0",
    ["PpMuMimoUlEnable"] = "0",
    ["PpOfdmaDlEnable"] = "1",
    ["PpOfdmaUlEnable"] = "1",
    ["DLSCapable"] = "0",
    ["WscConfMode"] = "0",
    ["TxRate"] = "0",
    ["DtimPeriod"] = "1",
}

-- ECR-v11-097: 799x 驱动的 dat 读点不包含以下键; 其他芯片保留完整键集,
-- 避免把本仓看不到的旧芯片读点当成不存在。
mtwifi_defs.vif_cfgs_799x_exclude = {
    ["TxRate"] = true,
    ["Key1Type"] = true,
    ["Key2Type"] = true,
    ["Key3Type"] = true,
    ["Key4Type"] = true,
    ["Wapiifname"] = true,
}

mtwifi_defs.vif_cfgs_idx = {
    ["WPAPSK"] = "12345678",
    ["SSID"] = "",
    ["RADIUS_Key"] = "",
}

mtwifi_defs.vif_mac = {
    ["MacAddress"] = "",
    -- ["MldAddr"] = "",
}

mtwifi_defs.vif_acl = {
    ["AccessPolicy"] = "0",
    ["AccessControlList"] = "",
}

mtwifi_defs.chip_cfgs = {
    -- uci config = dat config, default value
    -- ECR-v11-099: 原 whnat 条目已删; 该键读点在物理设备级 profile, band dat 写入不生效。
    ["beacon_int"] = { "BeaconPeriod" , "100"},
}

-- ECR-v11-097: 799x 的重载判定只保留满足以下判据的键: 驱动在 band 级 dat 读取、
-- 脚本有写入路径、值随用户操作变化且需要整模块重建。E2pAccessMode、HT_RxStream、
-- HT_TxStream 无脚本写入路径; WdsEnable 由 mtwifi_cfg 单独写单值 0 (ECR-v11-099),
-- 不随用户操作变化。其他芯片沿用完整清单, 不按 799x 的读点裁剪。
-- ECR-v11-099: WHNAT 已从两张清单删除; 该键读点在物理设备级 profile,
-- band 级写入不生效, 也无需模块重载。
mtwifi_defs.reinstall_cfgs_799x = {
    "BssidNum", "BSSColorValue", "WirelessMode"
}

mtwifi_defs.reinstall_cfgs = {
    "BssidNum", "E2pAccessMode", "BSSColorValue",
    "HT_RxStream", "HT_TxStream", "WdsEnable"
}

-- ECR-v11-097: 按频段的最低 802.11 标准。basic_rate 是基础速率位图; disallow_non_vht
-- 写入 VHT_DisallowNonVHT; mode 只在驱动没有其他限制键时覆盖 WirelessMode。
-- 驱动没有「拒绝全部低版本、保留全部高版本」的通用键, 可用条件只有两种:
-- 基础速率集写入 6/12/24M 使 11b 无法关联, 或 VHT_DisallowNonVHT 拒绝无 VHT 能力的 STA。
-- 设置限制的选项不覆盖 WirelessMode, 上限仍由 htmode 决定;
-- n_only 选项没有对应的拒绝键, 以 PHY 模式把上限压到 n, 即「仅 n」。
-- all 与未设置不在表中, 表示不设置限制, WirelessMode 完全由 htmode 决定。
-- ECR-v11-098: 「仅 n」与「最低 802.11ac」使用 n_only 与 ac_min, 与旧版本的同名值区分。
mtwifi_defs.phy_generations = {
    ["2g"] = {
        ["g"]      = { basic_rate = 336 },
        ["n_only"] = { mode = 6,  basic_rate = 336 },
        ["ax"]     = { basic_rate = 336 },
        ["be"]     = { basic_rate = 336 },
    },
    ["5g"] = {
        ["n_only"] = { mode = 11, basic_rate = 336 },
        ["ac_min"] = { basic_rate = 336, disallow_non_vht = 1 },
        ["ax"]     = { basic_rate = 336, disallow_non_vht = 1 },
        ["be"]     = { basic_rate = 336, disallow_non_vht = 1 },
    },
    ["6g"] = {
        ["ax"] = { basic_rate = 336, disallow_non_vht = 0 },
        ["be"] = { basic_rate = 336, disallow_non_vht = 0 },
    },
}

mtwifi_defs.iwpriv_ap_cfgs = {
    -- uci config = iwpriv set cmd , default value
    ["kicklow"] = {"KickStaRssiLow", "0"},
    ["assocthres"] = {"AssocReqRssiThres" , "0"},
}

mtwifi_defs.enc2dat = {
    -- enc = AuthMode, EncrypType
    -- 加密与 PMF 的对应关系见 ECR-v11-073
    ["none"] = {"OPEN", "NONE"},
    ["sae"] = {"WPA3PSK", "AES"},
    ["sae+ccmp"] = {"WPA3PSK", "AES"},
    ["sae+aes"] = {"WPA3PSK", "AES"}, -- ECR-v11-073
    ["sae+gcmp256"] = {"WPA3PSK", "GCMP256"},
    ["sae+ccmp256"] = {"WPA3PSK", "CCMP256"},
    ["sae-mixed"] = {"WPA2PSKWPA3PSK", "AES"},
    ["sae-mixed+ccmp"] = {"WPA2PSKWPA3PSK", "AES"},
    ["sae-mixed+aes"] = {"WPA2PSKWPA3PSK", "AES"}, -- ECR-v11-073
    ["sae-mixed+gcmp256"] = {"WPA2PSKWPA3PSK", "GCMP256"},
    ["sae-mixed+ccmp256"] = {"WPA2PSKWPA3PSK", "CCMP256"},
    ["psk2+tkip+ccmp"] = {"WPA2PSK", "TKIPAES"},
    ["psk2+tkip+aes"] = {"WPA2PSK", "TKIPAES"},
    ["psk2+tkip"] = {"WPA2PSK", "TKIP"},
    ["psk2+ccmp"] = {"WPA2PSK", "AES"},
    ["psk2+aes"] = {"WPA2PSK", "AES"},
    ["psk2+gcmp256"] = {"WPA2PSK", "GCMP256"},
    ["psk2+ccmp256"] = {"WPA2PSK", "CCMP256"},
    ["psk2"] = {"WPA2PSK", "AES"},
    ["psk+tkip+ccmp"] = {"WPAPSK", "TKIPAES"},
    ["psk+tkip+aes"] = {"WPAPSK", "TKIPAES"},
    ["psk+tkip"] = {"WPAPSK", "TKIP"},
    ["psk+ccmp"] = {"WPAPSK", "AES"},
    ["psk+aes"] = {"WPAPSK", "AES"},
    ["psk"] = {"WPAPSK", "AES"},
    ["psk-mixed+tkip+ccmp"] = {"WPAPSKWPA2PSK", "TKIPAES"},
    ["psk-mixed+tkip+aes"] = {"WPAPSKWPA2PSK", "TKIPAES"},
    ["psk-mixed+tkip"] = {"WPAPSKWPA2PSK", "TKIP"},
    ["psk-mixed+ccmp"] = {"WPAPSKWPA2PSK", "AES"},
    ["psk-mixed+aes"] = {"WPAPSKWPA2PSK", "AES"},
    ["psk-mixed+gcmp256"] = {"WPAPSKWPA2PSK", "GCMP256"},
    ["psk-mixed+ccmp256"] = {"WPAPSKWPA2PSK", "CCMP256"},
    ["psk-mixed"] = {"WPAPSKWPA2PSK", "AES"},
    ["owe"] = {"OWE", "AES"},
    ["owe+ccmp"] = {"OWE", "AES"}, -- ECR-v11-073
    ["owe+aes"] = {"OWE", "AES"}, -- ECR-v11-073
    ["owe+gcmp256"] = {"OWE", "GCMP256"},
    ["owe+ccmp256"] = {"OWE", "CCMP256"},
}

mtwifi_defs.countryRegions = {
    -- CountryCode = 2g region, 5g region
    ["DB"] = { 5, 13 },
    ["AE"] = { 1, 0 },
    ["AL"] = { 1, 0 },
    ["AR"] = { 1, 3 },
    ["AT"] = { 1, 1 },
    ["AM"] = { 1, 2 },
    ["AU"] = { 1, 0 },
    ["AZ"] = { 1, 2 },
    ["BE"] = { 1, 1 },
    ["BH"] = { 1, 0 },
    ["BY"] = { 1, 0 },
    ["BO"] = { 1, 4 },
    ["BR"] = { 1, 1 },
    ["BN"] = { 1, 4 },
    ["BG"] = { 1, 1 },
    ["BZ"] = { 1, 4 },
    ["CA"] = { 0, 0 },
    ["CH"] = { 1, 1 },
    ["CL"] = { 1, 0 },
    ["CN"] = { 1, 0 },
    ["CO"] = { 0, 0 },
    ["CR"] = { 1, 0 },
    ["CY"] = { 1, 1 },
    ["CZ"] = { 1, 2 },
    ["DE"] = { 1, 1 },
    ["DK"] = { 1, 1 },
    ["DO"] = { 0, 0 },
    ["DZ"] = { 1, 0 },
    ["EC"] = { 1, 0 },
    ["EG"] = { 1, 2 },
    ["EE"] = { 1, 1 },
    ["ES"] = { 1, 1 },
    ["FI"] = { 1, 1 },
    ["FR"] = { 1, 2 },
    ["GE"] = { 1, 2 },
    ["GB"] = { 1, 1 },
    ["GR"] = { 1, 1 },
    ["GT"] = { 0, 0 },
    ["HN"] = { 1, 0 },
    ["HK"] = { 1, 0 },
    ["HU"] = { 1, 1 },
    ["HR"] = { 1, 2 },
    ["IS"] = { 1, 1 },
    ["IN"] = { 1, 0 },
    ["ID"] = { 1, 4 },
    ["IR"] = { 1, 4 },
    ["IE"] = { 1, 1 },
    ["IL"] = { 1, 0 },
    ["IT"] = { 1, 1 },
    ["JP"] = { 1, 9 },
    ["JO"] = { 1, 0 },
    ["KP"] = { 1, 5 },
    ["KR"] = { 1, 5 },
    ["KW"] = { 1, 0 },
    ["KZ"] = { 1, 0 },
    ["LB"] = { 1, 0 },
    ["LI"] = { 1, 1 },
    ["LT"] = { 1, 1 },
    ["LU"] = { 1, 1 },
    ["LV"] = { 1, 1 },
    ["MA"] = { 1, 0 },
    ["MC"] = { 1, 2 },
    ["MO"] = { 1, 0 },
    ["MK"] = { 1, 0 },
    ["MX"] = { 0, 0 },
    ["MY"] = { 1, 0 },
    ["NL"] = { 1, 1 },
    ["NO"] = { 0, 0 },
    ["NZ"] = { 1, 0 },
    ["OM"] = { 1, 0 },
    ["PA"] = { 0, 0 },
    ["PE"] = { 1, 4 },
    ["PH"] = { 1, 4 },
    ["PL"] = { 1, 1 },
    ["PK"] = { 1, 0 },
    ["PT"] = { 1, 1 },
    ["PR"] = { 0, 0 },
    ["QA"] = { 1, 0 },
    ["RO"] = { 1, 0 },
    ["RU"] = { 1, 0 },
    ["SA"] = { 1, 0 },
    ["SG"] = { 1, 0 },
    ["SK"] = { 1, 1 },
    ["SI"] = { 1, 1 },
    ["SV"] = { 1, 0 },
    ["SE"] = { 1, 1 },
    ["SY"] = { 1, 0 },
    ["TH"] = { 1, 0 },
    ["TN"] = { 1, 2 },
    ["TR"] = { 1, 2 },
    ["TT"] = { 1, 2 },
    ["TW"] = { 0, 3 },
    ["UA"] = { 1, 0 },
    ["US"] = { 0, 0 },
    ["UY"] = { 1, 5 },
    ["UZ"] = { 0, 1 },
    ["VE"] = { 1, 5 },
    ["VN"] = { 1, 0 },
    ["YE"] = { 1, 0 },
    ["ZA"] = { 1, 1 },
    ["ZW"] = { 1, 0 },    
}

return mtwifi_defs
