#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""扫描公共链 1 的超长行（>1500 字符），输出行号+长度+开头预览（2026-08-10 主会话编写）"""
import sys

path = sys.argv[1]
threshold = int(sys.argv[2]) if len(sys.argv) > 2 else 1500

with open(path, encoding="utf-8") as f:
    lines = f.readlines()

print(f"文件: {path}  总行数: {len(lines)}")
print(f"阈值: >{threshold} 字符")
print()
count = 0
for i, line in enumerate(lines, 1):
    n = len(line.rstrip("\n"))
    if n > threshold:
        count += 1
        preview = line[:100].replace("\t", " ")
        print(f"行 {i}: {n} 字符  开头: {preview}")
print()
print(f"共 {count} 行超过阈值")
