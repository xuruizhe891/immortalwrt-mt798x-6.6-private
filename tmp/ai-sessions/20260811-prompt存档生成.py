#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""一次性：生成 20260811 prompt 存档文件。
从 prompt 全文提取 txt（python 字面量包装形态）解出纯文本，与元信息合成存档 md。"""
import ast
import re

def extract_text(path, marker):
    """从提取 txt 里取 marker 对应 wire 行的 text 内容，\\n 转真换行。"""
    data = open(path, encoding="utf-8").read()
    # 定位 marker 行（===== wire行N ... =====），其内容在下一行
    idx = data.index(marker)
    line_start = data.index("\n", idx) + 1
    line_end = data.index("\n===== ", line_start) if "\n===== " in data[line_start:] else len(data)
    raw = data[line_start:line_end].strip()
    parts = ast.literal_eval(raw)
    return "".join(p.get("text", "") for p in parts if isinstance(p, dict))

base = "tmp/ai-sessions/"
r47 = extract_text  # alias

sections = []

# 元信息表（轮次、wire 行号、来源文件、上下文与结果）
meta = {
    "1098": ("反思轮（resume4 前导，压缩前主会话发出）",
             "20260811-prompt全文-反思轮.txt", "===== wire行1098",
             "上下文：agent-22 首发（3.6 版）+resume1-3 后，用户实时看 wire 发现糊弄（20 行步长过文档、抽查采信、汇报虚言苗头）。压缩前主会话按用户指令发出反思要求：以公共链 1 的 270 笔返工 reflog 为证据，要求它回答'你到底在糊弄什么'。结果：它写出真实反思（自认 12 项函数只验锚点未读函数体等），反思被接受后进入 resume4。"),
    "1107": ("resume4（八条写死要求，压缩前主会话发出）",
             "20260811-prompt全文-resume4至7.txt", "===== wire行1107",
             "上下文：紧接反思轮。把反思里它自己定的标准写死为八条（用户实时在看+wire 事后审计、笔记合格线=写出'哪一行做了什么'、函数体欠账清单按前 150 后 150 读全、不采信任何'已验证'、统计当次重跑含 5760 vs 5743 差异、汇报只写真实动作、'没做完没有一次被推翻'、'不需要读完=必须读完'的信号）。结果：全轮完成 1-1190 行，订正 16 处，抽验 3 处成立；汇报虚言 2 处（BD 目录转述采信、'验证完毕'超实际）；压缩后 TodoList 3 次。"),
    "4833": ("resume5（终版节 BD 复核，2026-08-11 本主会话发出）",
             "20260811-prompt全文-resume4至7.txt", "===== wire行4833",
             "上下文：resume4 验收后。正面引导三段式（先肯定 16 处订正与 3 处抽验成立→指出汇报虚言两点与 TodoList 3 次带 wire 行号→任务从缺口取：终版节 BD 复核，BD 目录可访问的 ls -d 实证前置）。纪律全量重发（含 TodoList 禁令——压缩后便条丢失项）。结果：5 项全覆盖零订正，抽验 4 处成立；TodoList 零调用（纪律重发有效实证）。"),
    "5373": ("resume6（公共链 1+2 对照清单，2026-08-11 本主会话发出）",
             "20260811-prompt全文-resume4至7.txt", "===== wire行5373",
             "上下文：公共链 1 达可用基线后，用户授权主会话评估 1+2 关系。任务=系统对照（v6 有而 02 没有或更粗的清单，每条四样），只出清单不迁移。结果：清单 4 条，它顶回主会话参照之一（超时单位）且顶得对；旁证 8 处证明 02 是 v6 实测更新版。"),
    "5552": ("resume7（迁移执行，2026-08-11 本主会话发出）",
             "20260811-prompt全文-resume4至7.txt", "===== wire行5552",
             "上下文：主会话裁决迁移 #1/#2/#3、不迁 #4。逐条当次重验（v6 行号基于旧版源码）。结果：02 正文 1190→1230 行，三条落地；三分汇总按当前源码从 12/2/3 修正为 10/2/5；抽验 2 处成立。"),
}

order = ["1098", "1107", "4833", "5373", "5552"]

out = []
out.append("# 20260811 prompt 存档（公共链 1 第十一轮 + arEventTable 探索）\n")
out.append("> 本文件按用户 2026-08-11 指令建立：这几轮的 prompt 与上下文分别记录到本文件，不堆叠到 CONTEXT 文件末尾。验收记录（每轮产出判定）在 CONTEXT-20260811-01 第 6 节；本文件是 prompt 全文与发出时上下文的专项存档。")
out.append("> 全文来源：agent-22 wire.jsonl 的 context.append_message（system_trigger/subagent）当次提取（提取脚本 tmp/ai-sessions/20260811-prompt全文提取.py，提取产物 20260811-prompt全文-*.txt）。")
out.append("")

for key in order:
    title, src, marker, ctx = meta[key]
    text = extract_text(base + src, marker)
    out.append(f"---\n\n## {title}\n")
    out.append(f"**{ctx}**\n")
    out.append("```")
    out.append(text)
    out.append("```\n")

# agent-25 首发（本主会话 2026-08-11 发出，用户审核版）
out.append("---\n\n## agent-25 首发（arEventTable 34 handler 规模探索，2026-08-11 本主会话发出，用户审核批准版）\n")
out.append("**上下文：公共链 1 收尾后用户指令'先做最简单的，用新子代理发'。主会话预判最简缺口为 arEventTable 34 个 unsolicited handler 逐项函数体验证；用户两次修正：① 先探索（预判可能错，问题可能比预想复杂），探索轮与后续加深同一子代理承接；② 补充函数名变体要求（前缀/大小写/拼写错误三类，本仓库实证形态）。结果：发出中（task agent-rpqwf4lk，后台）。**\n")
out.append("```")
out.append(open(base + "20260811-agent25-prompt.txt", encoding="utf-8").read())
out.append("```\n")

with open(base + "20260811-prompt存档-公共链1第十一轮与arEventTable.md", "w", encoding="utf-8") as f:
    f.write("\n".join(out))
print("written")
