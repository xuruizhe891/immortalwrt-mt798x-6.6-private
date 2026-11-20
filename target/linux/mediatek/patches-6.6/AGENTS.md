# AGENTS.md（patches-6.6/ 目录守卫）

> 本目录是 MT7988 内核补丁体系。本文件是进场速读版；完整版见 0802 仓库 `docs/06-device/0605-设备-内核补丁清单.md`，两处内容同步维护，冲突以 0605 为准。

## 硬性纪律（违反会静默出错）

1. **新增补丁必须登记 series 文件一行**（本目录下的 series）。本目录存在 series 文件，构建只应用 series 列出的补丁；不在 series 的补丁静默不生效——构建不报错，产物缺内容。登记后核对 series 生效数 = 329 件基线加你的新增（对账命令：`grep -v '^#' series | grep -c '[a-zA-Z0-9]'`）。
2. **不可让"已固化"补丁重新生效**。series 注释区登记的六件（999-2000、999-2005、999-cpufreq-03、9991、9992 原件、9993）内容已固化进 files-6.6 源文件。KPATCH 用 `patch -f` 打补丁，重复应用会把固化内容**反向删除**（已实证）。
3. 改 files-6.6 的 dts 或本目录补丁后，必须跑模拟验证（方法见下）两遍对跑产物零差异，才可提交。

> 2026-11-14 对账更新: serial-01 与 999-1700 两件经 6.6.159 源码实证已上游化(目标形态已在基线)删除,对账口径 series 总行 343 减注释 14 = 329。

## 补丁应用顺序（构建时）

generic/files（84 件）覆盖 → mediatek/files-6.6（199 件）覆盖 → backport-6.6（390）→ pending-6.6（149）→ hack-6.6（51）→ 本目录（335 件，series 生效 329 件）。files 覆盖优先于补丁——固化机制的基础。

## 已固化六件（ECR-v10.0-033，series 注释区登记）

| 补丁 | 固化去向 |
|---|---|
| 999-2000（sgmii/usxgmii phys 移动） | mt7988a.dtsi |
| 999-2005（cpufreq cooling） | mt7988a.dtsi + mt7988d-rfb.dts |
| 999-cpufreq-03（efuse 校准） | mt7988a.dtsi |
| 9991（hnat 节点注入） | mt7988a.dtsi |
| 9992 原件（dtsi 四 hunk） | mt7988a.dtsi；pcie 两 hunk 拆为 9992-pcie-mediatek-gen3-shutdown-fix.patch 生效 |
| 9993（wifi 块替换加 simple-mfd） | mt7988a.dtsi |

## 本地模拟验证（改补丁或 files 后必跑）

```bash
# 1. 复制 vanilla 树（dl 包解出，见 0605 第五节）
cp -a /mnt/sda3/linux-6.6.94 /tmp/<日期>-模拟树
# 2. files 两层覆盖
cp -a <mtwifi树>/target/linux/generic/files/. /tmp/<日期>-模拟树/
cp -a <mtwifi树>/target/linux/mediatek/files-6.6/. /tmp/<日期>-模拟树/
# 3. 四层补丁按序真打（patch -p1 --batch，勿用 dry-run 代替）
# 4. 改动前后各一遍，diff -r 产物必须零差异
```

注意：patch reversed 检测靠"应用后形态完全匹配"，被后续补丁改过的固化区不会判 reversed 而是 fuzz 错位——同一文件的补丁必须全部固化，不能只固化一部分。build.log 里的 offset/fuzz 成功是常态；FAILED/Reversed 才是故障。

## 上游刷新已固化补丁的处置

pull origin 后上游改了六件之一：`git diff` 看改动 → 净改动手工并入 files-6.6 对应文件（新增段直接加/删除段删/改写段重写）→ 确认 series 注释登记仍准确 → 模拟两遍对跑零差异 → 提交。禁止让已固化内容重新进入 series 生效区。

## 不固化 mtk_eth_soc.c 面

mtk_eth_soc.c 被 45 补丁叠打且不在 files-6.6——固化会把上游 refresh 的 diff 对照恶化为 6000 行源文件级。叠打面保持补丁形态，固化仅限 dts 小面。
