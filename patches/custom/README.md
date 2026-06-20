# 自定义 Patch 清单

本目录存放我们自己添加或修改的 patch，与上游自带 patch 隔离。

## 目录结构

```
patches/custom/
├── README.md
└── uboot-mediatek/
    └── 472-add-tplink_tl-7dr72x0.patch
```

## Patch 说明

| 文件 | 来源 | 作用 | 是否已应用到 package |
|---|---|---|---|
| `472-add-tplink_tl-7dr72x0.patch` | 0613-snaoshots | 添加 TP-Link TL-7DR72x0 U-Boot 支持 | 否 |

## 使用说明

这些 patch 目前仅作为归档保存。要让它们在构建时生效，需要复制到对应 package 的 `patches/` 目录下，例如：

```bash
cp patches/custom/uboot-mediatek/472-add-tplink_tl-7dr72x0.patch \
   package/boot/uboot-mediatek/patches/
```

复制后请在本清单中更新"是否已应用到 package"列。
