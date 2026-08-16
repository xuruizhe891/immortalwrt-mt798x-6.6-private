#!/usr/bin/env python3
# -*- coding: utf-8 -*-
r"""
wire.jsonl 验收工具（2026-08-10，合并四个旧统计脚本）
单文件模式输出四段；多文件模式输出对比行。统计口径与四个旧脚本
（20260810-wire统计.py / 20260810-wire行为分析.py /
20260810-wire性能指标.py / 20260810-wire对比.py）原样一致：
  段1 思考统计：思考条目/总字符/平均/中位/分布区间、正文/命令/用户消息/
     疑似hook拦截计数、最短 20 条思考、操作序列（每命令前 200 字符）
  段2 行为五项：A 相邻命令间隔（Read 后间隔单独统计）
     B Read/sed 阅读行数分布  C Edit/Write 前置阅读间隔
     D 单条 grep 模式数（Bash grep 与 Grep 工具）  E 思考位置分布（前驱命令类型）
  段3 性能指标：TTFT / 输出速度 / 单步输出 token / 流式时长分布 /
     一步总时延分解 / 基准估算 / 空思考条目伴随事件
  段4 成本与末回合上下文占用：step 数、TTFT 中位、速度中位、输出总 token、
     输入各分项与合计（与 wire对比.py 口径一致）；
     末回合上下文占用 = 最后一条 usage.record 的输入侧合计
     （inputOther + inputCacheRead + inputCacheCreation）
多文件模式（>=2 个 wire 参数）仅输出对比行，逐字同 wire对比.py。
2026-08-11 口径修订（与旧脚本不再逐字一致的三处）：
  B 段分桶边界：150-200 桶含 200 行（旧版 200 被错标进 ">200 行"）；
  D 段：补 Grep 工具直接调用的模式统计（旧版只数 Bash grep）；
  成本段：排除 usageScope="session" 的整会话累计记录（与逐条 turn 级
    记录重复累加会使 output/输入合计虚高——实测 agent-22 输出虚高 4825、
    输入合计虚高 854311）；末回合上下文占用取最后一条非 session 记录。
2026-08-11 健壮性修复（崩溃路径，改动不影响正常 wire 输入的输出）：
  read_records 只收 dict 记录（喂提取 txt 等非 wire 输入时，txt 中恰好是
  合法 JSON 的行会被解析成 str 混入统计，下游 obj.get("type") 抛
  AttributeError——复现：20260811-agent22-extract.txt）；
  A 段间隔分布与 E 段思考占比的分母加零保护（全非 JSON 输入时抛
  ZeroDivisionError——复现：20260811-复现-全非JSON.txt）；
  单文件模式解析到 0 条记录时 stderr 输出警告。
2026-08-17 审计修复（完整重读 493 行后的缺陷清单处置，用户指令全修）：
  段1 hook 拦截计数：8/16 拦截文案改版后旧检测词（拒绝执行 / hook+拦截）
    整体失效——改为 isError=True 门控 + 文本含"拦截"/"拒绝"（新旧文案
    全覆盖；isError 门控排除"读取 hook 脚本内容"类正常输出的误计）；
  段2 A 命令间隔：缺 time 字段记录（t=0）的相邻对跳过，不再污染分布；
  段2 B 阅读行数：未指定 n_lines 的 Read（默认全读）单独计数打印；
  段2 B sed 正则：兼容单引号/双引号/无引号三种形态；
  段2 D grep 模式数：命令位判定（排除 echo "grep" 类字样误纳）；
    -E/egrep 扩展正则按模式串内裸 | 计数（旧版整条命令只数 \| 漏算）；
  段3 与段4 的 TTFT/速度/step 采集合并为 collect_step_metrics（消除两处
    独立实现同口径的漂移面）；
  段3 流式时长分布：streams 为空时不再打印空桶行；
  多文件模式：name 提取改为"路径末段是 wire.jsonl 则取父目录名"；
    补 0 记录 stderr 警告（与单文件模式一致）。
用法：
  python3 20260810-wire验收.py <wire.jsonl路径>          # 单文件四段
  python3 20260810-wire验收.py <wire.jsonl路径...>       # 多文件对比行
注：只读输入文件。
"""
import json
import re
import sys
from collections import Counter


def pctile(sorted_list, p):
    if not sorted_list:
        return 0
    return sorted_list[min(len(sorted_list) - 1, int(len(sorted_list) * p))]


def read_records(path):
    """返回 [(文件行号, obj), ...]；解析失败或非 dict 类型（字符串/数字/数组）的行跳过
    ——喂错输入（如把提取 txt 当 wire 喂入）时，txt 中恰好是合法 JSON 的行
    （如以引号包围的续行）会被 json.loads 解析成 str，混入 recs 后下游
    obj.get("type") 会抛 AttributeError；此处统一只收 dict 记录。
    （与四个旧脚本的 enumerate(f, 1) 行号口径一致）。"""
    recs = []
    for i, line in enumerate(open(path, encoding="utf-8"), 1):
        try:
            obj = json.loads(line)
            if not isinstance(obj, dict):
                continue
            recs.append((i, obj))
        except Exception:
            continue
    return recs


def collect_step_metrics(recs):
    """step.end 事件采集（section3 与 cost_stats 共用口径，2026-08-17 合并，
    消除两处独立实现同口径的漂移面）。
    返回 (ttfts, speeds, steps)：ttfts 为 [(行号, 毫秒)]；speeds 为
    [(行号, 输出token, 流式秒, token/秒)]；steps 为 step.end 总数。"""
    ttfts = []
    speeds = []
    steps = 0
    for i, obj in recs:
        if obj.get("type") != "context.append_loop_event":
            continue
        ev = obj.get("event", {})
        if ev.get("type") != "step.end":
            continue
        steps += 1
        u = ev.get("usage", {})
        out = u.get("output", 0)
        ttft = ev.get("llmFirstTokenLatencyMs")
        stream = ev.get("llmStreamDurationMs")
        if ttft:
            ttfts.append((i, ttft))
        if out and stream and stream > 0:
            speeds.append((i, out, stream / 1000.0, out / (stream / 1000.0)))
    return ttfts, speeds, steps


def section1_thinking(recs):
    """段1：思考程度与操作序列统计（口径同 20260810-wire统计.py）。"""
    thinks = []   # (wire行号, 字符数)
    cmds = []     # (wire行号, "name: args前200字符")
    texts = 0
    users = 0
    hook_blocks = 0

    for i, obj in recs:
        if obj.get("type") != "context.append_loop_event":
            if obj.get("type") == "turn.prompt" and obj.get("origin", {}).get("kind") == "user":
                users += 1
            continue
        ev = obj.get("event", {})
        et = ev.get("type")
        if et == "tool.call" or ("name" in ev and "args" in ev):
            args = ev.get("args", "")
            if not isinstance(args, str):
                args = json.dumps(args, ensure_ascii=False)
            cmds.append((i, f"{ev.get('name','?')}: {args[:200]}"))
            continue
        if et == "tool.result" or ("result" in ev and "toolCallId" in ev):
            res = ev.get("result", "")
            is_err = isinstance(res, dict) and res.get("isError") is True
            if isinstance(res, dict):
                res = res.get("output", "")
            if not isinstance(res, str):
                res = json.dumps(res, ensure_ascii=False)
            # 拦截识别（2026-08-17 重修）：isError=True 门控 + 文本含"拦截"/"拒绝"
            # ——新文案（已拦截/已强制拦截）与旧文案（本拒绝不区分指令来源）全覆盖；
            # isError 门控排除"读取 hook 脚本内容"类正常工具输出的误计
            if is_err and ("拦截" in res or "拒绝" in res):
                hook_blocks += 1
            continue
        part = ev.get("part", {})
        pt = part.get("type")
        if pt == "think":
            txt = part.get("think", "")
            thinks.append((i, len(txt)))
        elif pt == "text":
            texts += 1

    n = len(thinks)
    total = sum(c for _, c in thinks)
    avg = total / n if n else 0
    sorted_c = sorted(c for _, c in thinks)
    median = sorted_c[n // 2] if n else 0
    buckets = {"0(空)": 0, "1-49": 0, "50-199": 0, "200-499": 0, "500-999": 0, "1000-1999": 0, ">=2000": 0}
    for _, c in thinks:
        if c == 0:
            buckets["0(空)"] += 1
        elif c < 50:
            buckets["1-49"] += 1
        elif c < 200:
            buckets["50-199"] += 1
        elif c < 500:
            buckets["200-499"] += 1
        elif c < 1000:
            buckets["500-999"] += 1
        elif c < 2000:
            buckets["1000-1999"] += 1
        else:
            buckets[">=2000"] += 1

    print("===== 思考程度统计 =====")
    print(f"思考条目总数: {n}")
    print(f"总字符数: {total}")
    print(f"平均字符/条: {avg:.0f}")
    print(f"中位字符/条: {median}")
    print(f"最小: {sorted_c[0] if n else 0}  最大: {sorted_c[-1] if n else 0}")
    print("分布（字符数区间: 条数, 占比）:")
    for k, v in buckets.items():
        pct = v / n * 100 if n else 0
        print(f"  {k}: {v} 条 ({pct:.1f}%)")
    print()
    print(f"正文条数: {texts}  命令条数: {len(cmds)}  用户消息数: {users}  疑似hook拦截结果数: {hook_blocks}")
    print()
    print("===== 最短的 20 条思考（wire行号: 字符数） =====")
    for i, c in sorted(thinks, key=lambda x: x[1])[:20]:
        print(f"  wire行{i}: {c} 字符")
    print()
    print("===== 操作序列（每条前 200 字符） =====")
    for i, c in cmds:
        print(f"[{i}] {c}")


def section2_behavior(recs):
    """段2：行为模式五项（口径同 20260810-wire行为分析.py）。"""
    events = []  # (wire行号, 时间ms, 类型, 摘要)
    for i, obj in recs:
        t = obj.get("time") or 0
        if obj.get("type") != "context.append_loop_event":
            continue
        ev = obj.get("event", {})
        et = ev.get("type")
        if et == "tool.call" or ("name" in ev and "args" in ev):
            name = ev.get("name", "?")
            args = ev.get("args", "")
            if not isinstance(args, str):
                args = json.dumps(args, ensure_ascii=False)
            events.append((i, t, "cmd", (name, args)))
            continue
        part = ev.get("part", {})
        if part.get("type") == "think":
            events.append((i, t, "think", len(part.get("think", ""))))

    # ===== A. 相邻命令间隔 =====
    cmd_events = [(i, t) for i, t, k, _ in events if k == "cmd"]
    gaps = []
    read_gaps = []  # Read 命令后紧跟的间隔（阅读思考时间）
    for idx in range(1, len(cmd_events)):
        t_prev, t_cur = cmd_events[idx - 1][1], cmd_events[idx][1]
        if not t_prev or not t_cur:
            continue  # 缺 time 字段（t=0）的相邻对不计，避免巨量伪间隔污染分布
        gap = (t_cur - t_prev) / 1000.0
        gaps.append(gap)
        prev_i = cmd_events[idx - 1][0]
        prev_name = [e[3][0] for e in events if e[0] == prev_i and e[2] == "cmd"][0]
        if prev_name == "Read":
            read_gaps.append(gap)
    gaps_s = sorted(gaps)
    print("===== A. 相邻命令间隔（秒） =====")
    print(f"命令数: {len(cmd_events)}  间隔数: {len(gaps)}")
    print(f"中位: {pctile(gaps_s, 0.5):.1f}s  P90: {pctile(gaps_s, 0.9):.1f}s  最大: {gaps_s[-1] if gaps_s else 0:.1f}s")
    gaps_denom = len(gaps) or 1  # 间隔数 0（如喂错输入）时不除零
    for lo, hi, label in [(0, 2, "<2s(物理不可能思考)"), (2, 5, "2-5s"), (5, 15, "5-15s"), (15, 60, "15-60s"), (60, 10**9, ">=60s")]:
        n = sum(1 for g in gaps if lo <= g < hi)
        print(f"  {label}: {n} 条 ({n / gaps_denom * 100:.1f}%)")
    if read_gaps:
        rg_s = sorted(read_gaps)
        print(f"Read 后间隔（理解时间）: n={len(read_gaps)} 中位 {pctile(rg_s, 0.5):.1f}s  最小 {rg_s[0]:.1f}s  最大 {rg_s[-1]:.1f}s")

    # ===== B. 阅读行数分布 =====
    read_sizes = []
    default_reads = []  # 未指定 n_lines 的 Read（默认全读，2026-08-17 补统计）
    sed_sizes = []
    for i, t, k, v in events:
        if k != "cmd":
            continue
        name, args = v
        if name == "Read":
            m = re.search(r'"n_lines":\s*(\d+)', args)
            if m:
                read_sizes.append((i, int(m.group(1))))
            else:
                default_reads.append(i)
        if name == "Bash" and "sed -n" in args:
            # 兼容 sed -n '1,5p' / "1,5p" / 1,5p 三种引号形态（2026-08-17 修订）
            for m in re.finditer(r"sed -n\s+['\"]?(\d+),(\d+)p['\"]?", args):
                sed_sizes.append((i, int(m.group(2)) - int(m.group(1)) + 1))
    print()
    print("===== B. 阅读行数分布 =====")
    print(f"Read 带 n_lines: {len(read_sizes)} 次  未指定 n_lines（默认全读）: {len(default_reads)} 次")
    if read_sizes:
        for lo, hi, label in [(0, 50, "<50 行"), (50, 100, "50-99"), (100, 150, "100-149"), (150, 201, "150-200"), (201, 10**9, ">200 行")]:
            n = sum(1 for _, s in read_sizes if lo <= s < hi)
            print(f"  {label}: {n} 次")
    print(f"sed 范围读: {len(sed_sizes)} 次")
    if sed_sizes:
        for lo, hi, label in [(0, 30, "<30 行"), (30, 60, "30-59"), (60, 100, "60-99"), (100, 150, "100-149"), (150, 201, "150-200"), (201, 10**9, ">200 行")]:
            n = sum(1 for _, s in sed_sizes if lo <= s < hi)
            print(f"  {label}: {n} 次")

    # ===== C. Edit 前置阅读间隔 =====
    print()
    print("===== C. Edit/Write 前置阅读（同文件） =====")
    cmd_seq = [(i, v[0], v[1]) for i, t, k, v in events if k == "cmd"]
    edit_stats = {"有前置阅读(<=5命令内)": 0, "前置阅读远(>5命令)": 0, "无前置阅读": 0}
    for idx, (wi, name, args) in enumerate(cmd_seq):
        if name not in ("Edit", "Write"):
            continue
        m = re.search(r'"path":\s*"([^"]+)"', args)
        target = m.group(1) if m else ""
        found = None
        for back in range(idx - 1, max(idx - 30, -1), -1):
            _, pname, pargs = cmd_seq[back]
            if pname in ("Read", "Bash") and target and target in pargs:
                found = idx - back
                break
        if found is None:
            edit_stats["无前置阅读"] += 1
        elif found <= 5:
            edit_stats["有前置阅读(<=5命令内)"] += 1
        else:
            edit_stats["前置阅读远(>5命令)"] += 1
    for k, v in edit_stats.items():
        print(f"  {k}: {v} 次")

    # ===== D. grep 模式数 =====
    print()
    print("===== D. 单条 grep 的模式数分布 =====")
    grep_pattern_counts = []
    for i, t, k, v in events:
        if k != "cmd":
            continue
        name, args = v
        if name == "Bash" and "grep" in args:
            try:
                cmd = json.loads(args).get("command", "")
            except Exception:
                cmd = args
            # 只统计命令位上的 grep/egrep（排除 echo "grep" 类字样误纳；
            # git grep / zgrep 不在口径内——2026-08-17 修订）
            if not re.search(r'(^|[|;&]\s*|\bsudo\s+)e?grep\s', cmd):
                continue
            head = cmd.split("'")[0].split('"')[0]  # 模式串之前的部分（选项区）
            if "egrep" in head or re.search(r'(^|\s)-[a-zA-Z]*E', head):
                # 扩展正则：数模式串内未转义裸 |（避免把 shell 管道 | 数进去）
                pm = re.search(r"'([^']*)'", cmd) or re.search(r'"([^"]*)"', cmd)
                pat = pm.group(1) if pm else cmd
                n_patterns = len(re.findall(r'(?<!\\)\|', pat)) + 1
            else:
                # 基本正则：\| 是或（\| 在 shell 里只出现于 grep 模式参数，整条命令计数安全）
                n_patterns = cmd.count("\\|") + 1
            grep_pattern_counts.append((i, n_patterns))
        elif name == "Grep":
            # Grep 工具直接调用：pattern 为 ripgrep 正则，| 是或运算符（\| 为字面竖线）
            try:
                pat = json.loads(args).get("pattern", "")
            except Exception:
                pat = ""
            if not pat:
                continue
            n_patterns = len(re.findall(r"(?<!\\)\|", pat)) + 1
            grep_pattern_counts.append((i, n_patterns))
    if grep_pattern_counts:
        total_grep = len(grep_pattern_counts)
        multi = sum(1 for _, c in grep_pattern_counts if c >= 5)
        print(f"grep 命令数（Bash 命令 + Grep 工具，可解析模式）: {total_grep}")
        for lo, hi, label in [(1, 2, "单模式"), (2, 4, "2-3 模式"), (4, 7, "4-6 模式"), (7, 10**9, ">=7 模式")]:
            n = sum(1 for _, c in grep_pattern_counts if lo <= c < hi)
            print(f"  {label}: {n} 条")
        print(f"  >=5 模式（一条验多件事形态）: {multi} 条 ({multi / total_grep * 100:.1f}%)")
        worst = sorted(grep_pattern_counts, key=lambda x: -x[1])[:5]
        print(f"  最多的 5 条（wire行: 模式数）: {worst}")

    # ===== E. 思考位置分布 =====
    print()
    print("===== E. 思考位置分布（思考的前驱事件类型） =====")
    think_after = {"Read": 0, "Bash": 0, "Edit/Write": 0, "Skill": 0, "思考/开头": 0, "其他": 0}
    prev_kind = "思考/开头"
    for i, t, k, v in events:
        if k == "think":
            think_after[prev_kind] = think_after.get(prev_kind, 0) + 1
            prev_kind = "思考/开头"
        elif k == "cmd":
            name = v[0]
            if name == "Read":
                prev_kind = "Read"
            elif name == "Bash":
                prev_kind = "Bash"
            elif name in ("Edit", "Write"):
                prev_kind = "Edit/Write"
            elif name == "Skill":
                prev_kind = "Skill"
            else:
                prev_kind = "其他"
    total_think = sum(think_after.values())
    think_denom = total_think or 1  # 无思考时不除零
    for k, v in sorted(think_after.items(), key=lambda x: -x[1]):
        print(f"  {k} 后: {v} 条 ({v / think_denom * 100:.1f}%)")


def section3_perf(recs):
    """段3：性能指标（口径同 20260810-wire性能指标.py；
    TTFT/速度 2026-08-17 起与 cost_stats 共用 collect_step_metrics）。"""
    ttft_pairs, speeds, _ = collect_step_metrics(recs)
    ttfts = [v for _, v in ttft_pairs]
    streams = []      # (wire行, 流式时长s, out_tok)
    outs = []
    empty_think_context = []  # 空思考(wire行) 的相邻命令名

    for idx, (i, obj) in enumerate(recs):
        if obj.get("type") != "context.append_loop_event":
            continue
        ev = obj.get("event", {})
        et = ev.get("type")
        if et == "step.end":
            u = ev.get("usage", {})
            out = u.get("output", 0)
            stream = ev.get("llmStreamDurationMs")
            if out:
                outs.append(out)
            if stream and stream > 0:
                streams.append((i, stream / 1000.0, out))
        part = ev.get("part", {})
        if part.get("type") == "think" and not part.get("think", ""):
            # 空思考：找同一 step 内相邻的命令名
            ctx = []
            for j in range(idx + 1, min(idx + 6, len(recs))):
                _, nxt = recs[j]
                if nxt.get("type") != "context.append_loop_event":
                    continue
                nev = nxt.get("event", {})
                if "name" in nev and "args" in nev:
                    ctx.append(nev.get("name"))
                    break
                npt = nev.get("part", {})
                if npt.get("type") == "think":
                    break
            empty_think_context.append((i, ctx[0] if ctx else "(无后续命令)"))

    ttfts_s = sorted(ttfts)
    print("===== TTFT（首 token 延迟，毫秒） =====")
    print(f"n={len(ttfts)}  中位 {pctile(ttfts_s, 0.5)}  P90 {pctile(ttfts_s, 0.9)}  最大 {ttfts_s[-1] if ttfts_s else 0}")

    sp = sorted(s[3] for s in speeds)
    print()
    print("===== 输出速度（token/秒） =====")
    print(f"n={len(speeds)}  中位 {pctile(sp, 0.5):.0f}  P10 {pctile(sp, 0.1):.0f}  P90 {pctile(sp, 0.9):.0f}  最大 {sp[-1] if sp else 0:.0f}")

    outs_s = sorted(outs)
    print()
    print("===== 单步输出 token =====")
    print(f"n={len(outs)}  中位 {pctile(outs_s, 0.5)}  P90 {pctile(outs_s, 0.9)}  最大 {outs_s[-1] if outs_s else 0}")

    st_s = sorted(s[1] for s in streams)
    print()
    print("===== 流式时长（秒，生成阶段耗时） =====")
    print(f"n={len(streams)}  中位 {pctile(st_s, 0.5):.1f}s  P90 {pctile(st_s, 0.9):.1f}s  最大 {st_s[-1] if st_s else 0:.1f}s")
    if streams:
        for lo, hi, label in [(0, 2, "<2s"), (2, 5, "2-5s"), (5, 10, "5-10s"), (10, 20, "10-20s"), (20, 60, "20-60s"), (60, 10**9, ">=60s")]:
            n = sum(1 for _, s, _ in streams if lo <= s < hi)
            print(f"  {label}: {n} 条 ({n / len(streams) * 100:.1f}%)")
    # TTFT 与流式的占比（一步总时延 ≈ TTFT + 流式）
    if ttfts and streams:
        n_pair = min(len(ttfts), len(streams))
        ttft_med = pctile(sorted(ttfts), 0.5) / 1000.0
        st_med = pctile(st_s, 0.5)
        print(f"一步总时延分解（中位）：TTFT {ttft_med:.1f}s + 流式 {st_med:.1f}s ≈ {ttft_med + st_med:.1f}s；TTFT 占比 {ttft_med / (ttft_med + st_med) * 100:.0f}%")

    print()
    print("===== 基准估算（读 200 行文档约 4000-8000 token 输入） =====")
    if sp:
        med = pctile(sp, 0.5)
        print(f"按中位速度 {med:.0f} tok/s：输出 500 字笔记（约 700 tok）需 {700 / med:.1f}s；")
        print(f"即：一段阅读后间隔 <{700 / med:.0f}s 时，不可能写了 500 字笔记——低于此值判打勾")
        print(f"读+思考一段合理下限参考：TTFT 中位 {pctile(ttfts_s, 0.5)}ms + 笔记输出 {700 / med:.1f}s ≈ {pctile(ttfts_s, 0.5) / 1000 + 700 / med:.0f}s")

    print()
    print("===== 空思考条目的伴随事件（验证工具调用后空思考正常说） =====")
    c = Counter(name for _, name in empty_think_context)
    print(f"空思考总数: {len(empty_think_context)}")
    for name, n in c.most_common():
        print(f"  后续命令 {name}: {n} 条")


def cost_stats(recs):
    """成本与末回合上下文占用统计（口径同 20260810-wire对比.py，
    另加末回合上下文占用 = 最后一条 usage.record 的输入侧合计）。
    TTFT/速度/step 计数 2026-08-17 起与 section3 共用 collect_step_metrics。"""
    ttft_pairs, speed_quads, steps = collect_step_metrics(recs)
    ttfts = [v for _, v in ttft_pairs]
    speeds = [s[3] for s in speed_quads]
    out_total = 0
    in_other = 0
    cache_read = 0
    cache_write = 0
    last_turn_input = None  # 最后一条非 session 级 usage.record 的输入侧合计
    for _, obj in recs:
        if obj.get("type") != "usage.record":
            continue
        if obj.get("usageScope") == "session":
            # session 级记录是整会话累计值，与逐条 turn 级记录内容重复；
            # 混入累加会使 output/输入各分项虚高（2026-08-11 修复，
            # 实测 agent-22：output 虚高 4825、输入合计虚高 854311）。
            continue
        u = obj.get("usage", {})
        out_total += u.get("output", 0)
        in_other += u.get("inputOther", 0)
        cache_read += u.get("inputCacheRead", 0)
        cache_write += u.get("inputCacheCreation", 0)
        last_turn_input = (u.get("inputOther", 0) + u.get("inputCacheRead", 0)
                           + u.get("inputCacheCreation", 0))
    ttfts_s = sorted(ttfts)
    sp = sorted(speeds)
    total_in = in_other + cache_read + cache_write
    return {
        "steps": steps,
        "ttft_med": pctile(ttfts_s, 0.5),
        "ttft_p90": pctile(ttfts_s, 0.9),
        "speed_med": pctile(sp, 0.5),
        "out_total": out_total,
        "in_other": in_other,
        "cache_read": cache_read,
        "cache_write": cache_write,
        "total_in": total_in,
        "last_turn_input": last_turn_input,
    }


def cmp_line(name, s):
    """对比行输出（逐字同 20260810-wire对比.py）。"""
    print(f"{name}: step={s['steps']}  TTFT中位={s['ttft_med']}ms (P90={s['ttft_p90']})  "
          f"速度中位={s['speed_med']:.0f}tok/s  输出总token={s['out_total']:,}  "
          f"输入其他={s['in_other']:,} 缓存读={s['cache_read']:,} 缓存写={s['cache_write']:,} 输入合计={s['total_in']:,}")


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    paths = sys.argv[1:]

    if len(paths) == 1:
        # 单文件：四段
        recs = read_records(paths[0])
        if not recs:
            print(f"警告: {paths[0]} 中未解析到任何 JSON 对象记录——本工具只接受原始 wire.jsonl（每行一个 JSON 对象），"
                  f"不是 20260801-extract-wire.py 提取后的 txt。", file=sys.stderr)
        section1_thinking(recs)
        print()
        section2_behavior(recs)
        print()
        section3_perf(recs)
        print()
        print("===== 成本与末回合上下文占用 =====")
        s = cost_stats(recs)
        cmp_line(paths[0], s)
        if s["last_turn_input"] is not None:
            print(f"末回合上下文占用（最后一条 usage.record 输入侧合计）: {s['last_turn_input']:,} tokens")
        else:
            print("末回合上下文占用: 无 usage.record")
    else:
        # 多文件：仅对比行（wire对比.py 原功能）
        for path in paths:
            # name 提取：末段是 wire.jsonl 则取父目录名（2026-08-17 修订，不再假设 agents/ 目录深度）
            parts = path.rstrip("/").split("/")
            name = parts[-2] if parts[-1] == "wire.jsonl" else path
            recs = read_records(path)
            if not recs:
                print(f"警告: {path} 中未解析到任何 JSON 对象记录——本工具只接受原始 wire.jsonl（每行一个 JSON 对象），"
                      f"不是 20260801-extract-wire.py 提取后的 txt。", file=sys.stderr)
            cmp_line(name, cost_stats(recs))


if __name__ == "__main__":
    main()
