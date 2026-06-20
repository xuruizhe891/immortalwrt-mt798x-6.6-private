#!/usr/bin/env bash
set -e

cd "$(dirname "$0")"

PASS=0
FAIL=0

run() {
  local name="$1" expected="$2" hook="$3" input="$4"
  if [ "$expected" = "0" ]; then
    if echo "$input" | "$hook" >/dev/null 2>&1; then
      echo "PASS: $name"
      PASS=$((PASS+1))
    else
      echo "FAIL: $name (expected pass, got block)"
      FAIL=$((FAIL+1))
    fi
  else
    if echo "$input" | "$hook" >/dev/null 2>&1; then
      echo "FAIL: $name (expected block, got pass)"
      FAIL=$((FAIL+1))
    else
      echo "PASS: $name"
      PASS=$((PASS+1))
    fi
  fi
}

# skill-edit-guard
run "skill-edit: 非本仓库路径放行" 0 ./skill-edit-guard.sh '{"tool_name":"Write","cwd":"/tmp","tool_input":{"path":"/tmp/.kimi-code/skills/x/SKILL.md","content":"name: x\ndescription: y\n---\n"}}'
run "skill-edit: 命中 SKILL.md 但 cwd 是本仓库仍检查，无违规通过" 0 ./skill-edit-guard.sh '{"tool_name":"Edit","cwd":"/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2","tool_input":{"path":"/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2/.kimi-code/skills/x/SKILL.md","new_string":"name: x\ndescription: y\n---\n合法内容"}}'
run "skill-edit: Write SKILL.md 缺 name 拦截" 2 ./skill-edit-guard.sh '{"tool_name":"Write","cwd":"/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2","tool_input":{"path":"/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2/.kimi-code/skills/x/SKILL.md","content":"---\ndescription: y\n---\n"}}'
run "skill-edit: Write SKILL.md 缺 description 拦截" 2 ./skill-edit-guard.sh '{"tool_name":"Write","cwd":"/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2","tool_input":{"path":"/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2/.kimi-code/skills/x/SKILL.md","content":"---\nname: x\n---\n"}}'
run "skill-edit: 内容含 Turn99 拦截" 2 ./skill-edit-guard.sh '{"tool_name":"Edit","cwd":"/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2","tool_input":{"path":"/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2/.kimi-code/skills/x/SKILL.md","new_string":"name: x\ndescription: y\n---\n在 Turn99 我们做了某事"}}'
run "skill-edit: 内容含 封盘 拦截" 2 ./skill-edit-guard.sh '{"tool_name":"Edit","cwd":"/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2","tool_input":{"path":"/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2/.kimi-code/skills/x/SKILL.md","new_string":"name: x\ndescription: y\n---\n先封盘"}}'
run "skill-edit: naming-discipline 自身放行" 0 ./skill-edit-guard.sh '{"tool_name":"Edit","cwd":"/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2","tool_input":{"path":"/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2/.kimi-code/skills/naming-discipline/SKILL.md","new_string":"name: naming-discipline\ndescription: x\n---\nTurn99"}}'

# destructive-bash-guard
run "destructive: 非本仓库放行" 0 ./destructive-bash-guard.sh '{"tool_name":"Bash","cwd":"/tmp","tool_input":{"command":"git reset --hard HEAD"}}'
run "destructive: dry-run 放行" 0 ./destructive-bash-guard.sh '{"tool_name":"Bash","cwd":"/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2","tool_input":{"command":"git push --force --dry-run"}}'
run "destructive: git reset --hard 无 tag 拦截" 2 ./destructive-bash-guard.sh '{"tool_name":"Bash","cwd":"/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2","tool_input":{"command":"git reset --hard HEAD"}}'

echo ""
echo "SUMMARY: PASS=$PASS FAIL=$FAIL"
[ "$FAIL" = "0" ] || exit 1
