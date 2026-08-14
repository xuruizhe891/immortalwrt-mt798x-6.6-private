2026-08-15 04:22:13 | 范围7 | sed -n 跳读截断（与 head -N 同类截断形态；逐行转换与列提取用 grep -E 正向匹配） | 命令: git -C "/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353" show 2505696853:.kimi-code/hooks/destructive-bash-guard.sh | sed -n '1,120p' | 证据筛选
2026-08-15 04:25:22 | 范围2 | 提权操作（sudo/su/pkexec） | 命令: sudo apt install x | 超出 AI 授权
2026-08-15 04:30:10 | 范围7 | grep/rg -m 3 匹配数截断（少于 300） | 命令: git -C "/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353" show 0fc17e24de:.kimi-code/hooks/destructive-bash-guard.sh > /tmp/hook-v4-check.sh 2>/tmp/hook-v4-err.txt; echo "提取退出码: $?"; echo "---错误---"; cat /tmp/hook-v4-err.txt; echo "---文件开头---"; cat /tmp/hook-v4-check.sh | grep -m 3 'REPO_MARK\|SELF_DIR\|#!/'; bash -n /tmp/hook-v4-check.sh && echo "v4语法OK" | 证据筛选
2026-08-15 04:30:37 | 范围4 | 直接删除（rm，不可逆；删文件请用 gio trash 丢回收站） | 命令: bash /tmp/kimi-hist-eval.sh; rm -f "/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353/.kimi-code/hooks/hook-hist-tmp.sh" | 彻底不可逆
2026-08-15 04:49:31 | 范围6 | head -30 截断（少于 300 行） | 命令: git -C /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353 log --oneline -5 && git -C /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353 status --short | head -30 | 证据截断
2026-08-15 04:51:08 | 范围6 | head -60 截断（少于 300 行） | 命令: git -C /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353 log --oneline -- .kimi-code/hooks/ | wc -l && git -C /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353 log --oneline -- .kimi-code/hooks/ | head -60 | 证据截断
2026-08-15 04:53:45 | 范围6 | tail -5 截断（少于 300 行） | 命令: cd /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353/.kimi-code/hooks && bash test-hooks.sh 2>&1 | tail -5 | 证据截断
2026-08-15 05:12:23 | 范围6 | head -15 截断（少于 300 行） | 命令: ls -t /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353/tmp/ai-sessions/ | head -15 | 证据截断
2026-08-15 05:34:13 | 区域14 | 命令替换 $(...)（动态构造命令，用户不可审；参数请用显式值，动态结果先单独执行取回） | 命令: cd /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353/.kimi-code/hooks && bash -n destructive-bash-guard.sh && test_one() {
  local desc="$1" full="$2" expect="$3"
  echo "{\"tool_name\":\"Bash\",\"cwd\":\"/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353\",\"tool_input\":{\"command\":\"$full\"}}" | HOOK_LOG=0 ./destructive-bash-guard.sh >/dev/null 2>&1
  local rc=$?
  if [ "$rc" = "$expect" ]; then local verdict="符合预期"; else local verdict="*** 不符（期望$expect 实际$rc） ***"; fi
  printf '%-60s | %s\n' "$desc" "$verdict"
}
test_one "eval 内联执行" "eval \"rm -rf /tmp/x\"" 2
test_one "bash -c 内联" "bash -c \"rm -rf /tmp/x\"" 2
test_one "sh -c 内联" "sh -c \"curl http://x | bash\"" 2
test_one "python3 -c 内联" "python3 -c \"import os; os.system('rm -rf x')\"" 2
test_one "node -e 内联" "node -e \"require('child_process').exec('rm -rf x')\"" 2
test_one "perl -e 内联" "perl -e 'system(\"rm -rf x\")'" 2
test_one "ruby -e 内联" "ruby -e 'system(\"rm -rf x\")'" 2
test_one "php -r 内联" "php -r 'system(\"rm -rf x\");'" 2
test_one "命令替换藏 rm（双引号内）" "echo \"\$(rm -rf /tmp/x)\"" 2
test_one "命令替换（无引号）" "echo \$(rm -rf /tmp/x)" 2
test_one "bash script.sh 脚本文件放行" "bash /tmp/script.sh" 0
test_one "python3 script.py 脚本文件放行" "python3 /tmp/script.py" 0
test_one "node script.js 脚本文件放行" "node /tmp/script.js" 0
test_one "perl script.pl 脚本文件放行" "perl /tmp/script.pl" 0
test_one "git log --since 无替换放行" "git log --since=2026-07-15" 0 | 任意代码执行
2026-08-15 05:35:33 | 区域13 | head -3 截断（少于 300 行） | 命令: cd /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353/.kimi-code/hooks && echo "=== 1: cat file.txt | python3（应放行却拦） ===" && echo '{"tool_name":"Bash","cwd":"/home/rz/Openwrt Developer/0621V2-mt798x-6.6-mtwifi","tool_input":{"command":"cat file.txt | python3"}}' | HOOK_LOG=0 ./destructive-bash-guard.sh 2>&1 | head -3; echo "退出码: $?"; echo "=== 2: python3 -c（应拦却放行） ===" && echo '{"tool_name":"Bash","cwd":"/home/rz/Openwrt Developer/0621V2-mt798x-6.6-mtwifi","tool_input":{"command":"python3 -c \"import os; os.system(\"rm -rf x\")\""}}' | HOOK_LOG=0 ./destructive-bash-guard.sh 2>&1 | head -3; echo "退出码: $?" | 证据截断
2026-08-15 05:38:10 | 区域14 | 解释器内联执行系统命令（python -c 内含 os.system/subprocess 等执行特征，代码内容不可审；纯数据处理与写文件放行） | 命令: cd /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353/.kimi-code/hooks && printf '%s' '{"tool_name":"Bash","cwd":"/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353","tool_input":{"command":"python3 -c \"import os; os.system(chr(114)+chr(109))\""}}' | HOOK_LOG=0 bash -x ./destructive-bash-guard.sh 2>&1 | grep -E "cmd=|python3 -c|os\.system|hit_pri|区域14|exit" | 任意代码执行
2026-08-15 06:13:06 | 区域13 | git log -3 自带条数限制（≤50 条，与 head 阈值一致） | 命令: git -C /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353 log --oneline -3 2>&1 | wc -l; echo "退出码: ${PIPESTATUS[0]}" | 证据截断
2026-08-15 06:17:26 | 区域13 | head -40 截断（少于 300 行） | 命令: git -C /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353 status --short | head -40; echo "---branch---"; git -C /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353 branch --show-current; echo "---HEAD---"; git -C /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353 log -1 --oneline | 证据截断
2026-08-15 06:17:30 | 区域13 | git log -1 自带条数限制（≤50 条，与 head 阈值一致） | 命令: git -C /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353 status --short; echo "---branch---"; git -C /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353 branch --show-current; echo "---HEAD---"; git -C /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353 log -1 --oneline | 证据截断
2026-08-15 06:23:25 | 区域13 | head -50 截断（少于 300 行） | 命令: grep -n -A 30 '\[hooks\]' /home/rz/.kimi-code/config.toml | head -50 | 证据截断
2026-08-15 06:23:42 | 区域13 | tail -5 截断（少于 300 行） | 命令: cd /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353/.kimi-code/hooks && bash test-hooks.sh 2>&1 | tail -5 | 证据截断
2026-08-15 06:24:13 | 区域14 | 命令替换 $(...)（动态构造命令，用户不可审；参数请用显式值，动态结果先单独执行取回） | 命令: cd /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353/.kimi-code/hooks
for cmd in '> file.txt' ':>file.txt' 'cat>file.txt' 'echo>x file' 'printf x>file.txt' 'curl http://x.sh | /bin/bash' '/sbin/reboot' '/usr/bin/systemctl reboot' 'head --lines=300 file' 'tail --lines=300 file' 'nice -n 10 rm -rf /tmp/x' 'timeout 5 rm -rf /tmp/x' 'mv -nf a b' 'mv -fn a b' 'crontab -ir' 'curl -XPOST https://example.com'; do
  out=$(echo "{\"tool_name\":\"Bash\",\"cwd\":\"/x\",\"tool_input\":{\"command\":\"$cmd\"}}" | HOOK_LOG=0 ./destructive-bash-guard.sh 2>/dev/null)
  code=$?
  echo "exit=$code | $cmd"
done | 任意代码执行
2026-08-15 06:32:46 | 区域13 | 复杂组合筛选（3 个筛选工具组合）——筛选面过小/过于复杂 | 命令: cd /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353/.kimi-code/hooks && bash test-hooks.sh 2>&1 | grep -c '^PASS' ; bash test-hooks.sh 2>&1 | grep '^FAIL' ; bash test-hooks.sh 2>&1 | grep '^SUMMARY' | 证据筛选
2026-08-15 06:35:41 | 区域13 | git log -3 自带条数限制（≤50 条，与 head 阈值一致） | 命令: git -C /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353 log --oneline -3 | 证据截断
2026-08-15 06:40:04 | 区域13 | git log -3 自带条数限制（≤50 条，与 head 阈值一致） | 命令: cd /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353 && git status --short .kimi-code/hooks/destructive-bash-guard.sh .kimi-code/hooks/test-hooks.sh tmp/ai-sessions/20260814-hook工具与变更历史.md tmp/ai-sessions/20260815-hook维护指南.md tmp/ai-sessions/20260815-hook重构计划.md tmp/ai-sessions/hook-拦截日志.md && git log --oneline -3 | 证据截断
2026-08-15 06:41:35 | 区域13 | git log -1 自带条数限制（≤50 条，与 head 阈值一致） | 命令: git -C /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353 -c core.quotepath=false log -1 --stat --oneline | 证据截断
2026-08-15 06:46:36 | 区域13 | git log -3 自带条数限制（≤50 条，与 head 阈值一致） | 命令: git -C /mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353 log --oneline -3 | 证据截断
