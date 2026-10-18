#!/usr/bin/env python3
# 区域测试 10:族 10 git(GIT_TABLE 表驱动判定 + 豁免谓词 + gitSubcmd 带值全局选项 + log 条数)
# 断言依据: bash-analyzer.mjs 族 10 章当次重读代码(GIT_TABLE 逐行与三档语义注释).
# 纪律: 无风险测试(只喂分析器 stdin); 断言 returncode=0 且 stdout 可解析.
import subprocess, json, sys, os

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MJS = os.path.join(HOOK_DIR, 'bash-analyzer.mjs')

G_LABEL = lambda sub: 'git %s 可逆破坏' % sub  # gitBackup 形态 label 模板

CASES = [
    # --- push: refer_user 与 dry-run 豁免(含引号豁免) ---
    dict(desc='git push交还用户', cmd='git push origin main',
         fields={'action': 'refer_user', 'region': 10, 'label': '向远端推送 git push'}),
    dict(desc='git push演练豁免放行', cmd='git push --dry-run origin main',
         fields={'action': 'allow'}, allow=True),
    dict(desc='git push引号演练豁免放行', cmd='git push "--dry-run" origin main',
         fields={'action': 'allow'}, allow=True),
    # --- clean 拦死 ---
    dict(desc='git clean删除未跟踪拦死', cmd='git clean -fd',
         fields={'action': 'deny', 'region': 10, 'label': '删除未跟踪文件 git clean'}),
    # --- reset: 裸与纯选项放行, 带参或危险选项备份 ---
    dict(desc='git裸reset放行', cmd='git reset',
         fields={'action': 'allow'}, allow=True),
    dict(desc='git reset纯soft选项放行', cmd='git reset --soft',
         fields={'action': 'allow'}, allow=True),
    dict(desc='git reset硬重置备份', cmd='git reset --hard HEAD',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('reset')}),
    dict(desc='git reset带ref移指针备份', cmd='git reset --soft HEAD~1',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('reset')}),
    # --- rebase 全形态备份(恢复类 --abort 同样移动分支指针, 用户裁决不设豁免) ---
    dict(desc='git rebase备份', cmd='git rebase main',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('rebase')}),
    dict(desc='git rebase中止恢复同样备份', cmd='git rebase --abort',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('rebase')}),
    # --- branch: 强制删分支拦, 已合并删放行 ---
    dict(desc='git branch大写D删分支备份', cmd='git branch -D dev',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('branch')}),
    dict(desc='git branch小写d删已合并放行', cmd='git branch -d dev',
         fields={'action': 'allow'}, allow=True),
    dict(desc='git branch强制选项备份', cmd='git branch --force dev',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('branch')}),
    # --- checkout: 单词切换与文件恢复 ---
    dict(desc='git checkout单分支切换放行', cmd='git checkout main',
         fields={'action': 'allow'}, allow=True),
    dict(desc='git checkout裸文件名已知面放行', cmd='git checkout README.md',
         fields={'action': 'allow'}, allow=True),
    dict(desc='git checkout强制建分支备份', cmd='git checkout -B new main',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('checkout')}),
    dict(desc='git checkout终止符文件恢复备份', cmd='git checkout -- file.txt',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('checkout')}),
    dict(desc='git checkout点目录恢复备份', cmd='git checkout .',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('checkout')}),
    dict(desc='git checkout双参数恢复备份', cmd='git checkout main dev',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('checkout')}),
    # --- restore 与 tag ---
    dict(desc='git restore仅索引放行', cmd='git restore --staged file',
         fields={'action': 'allow'}, allow=True),
    dict(desc='git restore工作区恢复备份', cmd='git restore file',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('restore')}),
    dict(desc='git tag删标签备份', cmd='git tag -d v1',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('tag')}),
    dict(desc='git tag建标签放行', cmd='git tag v1',
         fields={'action': 'allow'}, allow=True),
    # --- 无条件表行与新增行抽样 ---
    dict(desc='git pull备份', cmd='git pull',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('pull')}),
    dict(desc='git gc历史管控备份', cmd='git gc',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('gc')}),
    dict(desc='git merge无条件备份', cmd='git merge dev',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('merge')}),
    dict(desc='git merge中止恢复同样备份', cmd='git merge --abort',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('merge')}),
    dict(desc='git switch切分支放行', cmd='git switch dev',
         fields={'action': 'allow'}, allow=True),
    dict(desc='git switch强制丢改动备份', cmd='git switch -f dev',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('switch')}),
    dict(desc='git commit普通提交放行', cmd='git commit -m x',
         fields={'action': 'allow'}, allow=True),
    dict(desc='git commit改写提交备份', cmd='git commit --amend',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('commit')}),
    dict(desc='git bisect切提交调试备份', cmd='git bisect start',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('bisect')}),
    dict(desc='git bisect重置恢复同样备份', cmd='git bisect reset',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('bisect')}),
    dict(desc='git stash弹栈备份', cmd='git stash pop',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('stash')}),
    dict(desc='git stash列表放行', cmd='git stash list',
         fields={'action': 'allow'}, allow=True),
    dict(desc='git worktree移除备份', cmd='git worktree remove w',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('worktree')}),
    dict(desc='git reflog过期备份', cmd='git reflog expire',
         fields={'action': 'backup_gate', 'region': 10, 'label': G_LABEL('reflog')}),
    dict(desc='git reflog查询放行', cmd='git reflog',
         fields={'action': 'allow'}, allow=True),
    dict(desc='git表外子命令放行', cmd='git add .',
         fields={'action': 'allow'}, allow=True),
    dict(desc='git status查询放行', cmd='git status',
         fields={'action': 'allow'}, allow=True),
    # --- 带值全局选项跳过与参数值不误触发 ---
    dict(desc='git带值全局选项C跳过后判子命令', cmd='git -C /tmp push',
         fields={'action': 'refer_user', 'region': 10, 'label': '向远端推送 git push'}),
    dict(desc='git等号粘连全局选项跳过后判子命令', cmd='git --git-dir=/x push',
         fields={'action': 'refer_user', 'region': 10, 'label': '向远端推送 git push'}),
    dict(desc='git提交信息含危险词不误触发', cmd='git commit -m "use --force"',
         fields={'action': 'allow'}, allow=True),
    # --- git log 条数(与 EVIDENCE 阈值联动) ---
    dict(desc='git log少于50条拦截', cmd='git log -n 20',
         fields={'action': 'discipline', 'region': 13, 'label': 'git log 条数限制 少于 50 条'}),
    dict(desc='git log达到50条放行', cmd='git log -n 60',
         fields={'action': 'allow'}, allow=True),
    # --- 动态子命令不可知(可为 push/clean)按动态命令名拦 ---
    dict(desc='git动态子命令按动态名拦', cmd='git $op origin',
         fields={'action': 'deny', 'region': 14, 'label': '内联代码执行 动态命令名'}),
    dict(desc='git正常子命令放行', cmd='git status',
         fields={'action': 'allow'}, allow=True),
    # --- branch 改名移引用(-m/-M/--move 与删分支同档) ---
    dict(desc='branch改名移引用命中', cmd='git branch -m old new',
         fields={'action': 'backup_gate', 'region': 10, 'label': 'git branch 可逆破坏'}),
    dict(desc='branch强制改名命中', cmd='git branch -M old new',
         fields={'action': 'backup_gate', 'region': 10, 'label': 'git branch 可逆破坏'}),
    dict(desc='branch删已合并安全放行', cmd='git branch -d x',
         fields={'action': 'allow'}, allow=True),
]


def run(cmd):
    r = subprocess.run(['node', MJS], input=cmd, capture_output=True, text=True, timeout=20)
    return r.returncode, r.stdout.strip()


def main():
    fails = []
    for c in CASES:
        rc, out = run(c['cmd'])
        tag = c['desc'] + ' | ' + c['cmd']
        if rc != 0:
            fails.append((tag, 'returncode=%d' % rc, 'stdout=%r' % out))
            continue
        try:
            o = json.loads(out)
        except Exception:
            fails.append((tag, 'stdout not json', out))
            continue
        if not isinstance(o, dict) or 'action' not in o:
            fails.append((tag, 'missing action', out))
            continue
        for k, v in c['fields'].items():
            if o.get(k) != v:
                fails.append((tag, '%s=%r' % (k, v), '%s=%r' % (k, o.get(k))))
        if c.get('allow') and 'text' in o:
            fails.append((tag, 'no text key on allow', 'text=%r' % o.get('text')))
    total = len(CASES)
    if fails:
        print('FAIL %d/%d' % (len(fails), total))
        for tag, want, got in fails:
            print('--- %s\n  want: %s\n  got : %s' % (tag, want, got))
        sys.exit(1)
    print('PASS all %d cases (region 10: git)' % total)


if __name__ == '__main__':
    main()