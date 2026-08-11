#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""一次性：从 wire.jsonl 提取指定行的 context.append_message 全文（解包 text 字段）。
用法：python3 20260811-prompt全文提取.py <wire.jsonl路径> <行号1> <行号2> ...
输出：每条打印 wire行号与完整文本。"""
import json
import sys

path = sys.argv[1]
targets = set(int(x) for x in sys.argv[2:])
for i, line in enumerate(open(path, encoding="utf-8"), 1):
    if i not in targets:
        continue
    obj = json.loads(line)
    msg = obj.get("message", {})
    content = msg.get("content", "")
    if not isinstance(content, str):
        parts = json.loads(content) if isinstance(content, str) else content
    try:
        parts = json.loads(content)
        text = "".join(p.get("text", "") for p in parts if isinstance(p, dict))
    except Exception:
        text = content
    print(f"===== wire行{i} time={obj.get('time',0)} =====")
    print(text)
    print()
