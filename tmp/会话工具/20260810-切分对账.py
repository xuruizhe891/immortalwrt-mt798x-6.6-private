#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""切分不变性对账（2026-08-10 主会话编写）
验证：工作区版本与 HEAD 版本的差异**只能**是切分插入的 "\\n + 空格 + - "。
任何字符级删改都会被本脚本暴露。
"""
import difflib
import subprocess
import sys

path = "tmp/ai-sessions/CONTEXT-20260730-02.md"
old = subprocess.check_output(["git", "show", f"HEAD:{path}"]).decode("utf-8")
new = open(path, encoding="utf-8").read()

sm = difflib.SequenceMatcher(None, old, new, autojunk=False)
bad = 0
inserts = 0
for tag, i1, i2, j1, j2 in sm.get_opcodes():
    if tag == "equal":
        continue
    if tag == "insert":
        frag = new[j1:j2]
        inserts += 1
        # 插入片段只允许由换行、空格、连字符组成（形如 "\n  - "）
        if set(frag) <= {"\n", " ", "-"}:
            print(f"OK  insert @{j1}: {frag!r}")
        else:
            bad += 1
            print(f"BAD insert @{j1}: {frag!r}  上下文: ...{new[max(0,j1-60):j1]!r} | {new[j2:j2+60]!r}...")
    elif tag == "delete":
        bad += 1
        print(f"BAD delete @{i1}: 删除了 {old[i1:i2]!r}")
    else:  # replace
        bad += 1
        print(f"BAD replace @{i1}: 旧 {old[i1:i2]!r} -> 新 {new[j1:j2]!r}")

print()
print(f"插入点数: {inserts}（预期 33 刀=33 处）  异常差异: {bad}")
print("结论:", "全部差异均为切分插入的换行+缩进+列表符，内容逐字未变" if bad == 0 else "存在字符级改动，必须逐处修复")
