#!/usr/bin/env bash
#
# todo-sync.sh — 通过 git 仓库在多台电脑间同步 waybar todo 数据(todo.json)
#
# 同步策略(由 systemd user timer 每 10s 调起一次,见 --install-timer):
#   1. 本地有未提交修改 → 先提交,提交时间戳 = todo.json 的 mtime
#      (这样"最后提交时间"比较的就是真实编辑时间,而不是同步时间)
#   2. fetch 远程后比较 HEAD 与 origin/<branch>:
#        一致      → 无事发生
#        本地领先  → 普通 push(fast-forward,绝不 force,远程新提交不会被覆盖)
#        远程领先  → fast-forward 拉取(本地已提交,刚加的 todo 不会丢)
#        双方分叉  → 语义合并:两边任务取并集;描述相同的任务取"更新的一边"
#                   的状态;config 取更新的一边。合并后提交再推送
#   3. 分叉合并前把双方版本备份到 .sync/backup-<时间>/
#
# 用法:
#   todo-sync.sh --init          # 首次初始化(git 仓库/远程/.gitignore)
#   todo-sync.sh --install-timer# 安装并启用 10s 的 systemd user timer
#   todo-sync.sh                # 执行一轮同步
#
# 新机器接入:复制 waybar 配置后执行上面两条命令即可,
# 本机已有的 todo 会与远程做并集合并,不会被清掉。
#
# 测试/自定义: TODO_SYNC_REMOTE / TODO_SYNC_BRANCH / TODO_DIR 环境变量可覆盖默认值

set -u

TODO_DIR="${TODO_DIR:-$HOME/.config/waybar/scripts/todo}"
DATA_NAME="todo.json"
DATA_FILE="$TODO_DIR/$DATA_NAME"
REMOTE="${TODO_SYNC_REMOTE:-git@github.com:zaiqiang-dong/todo.git}"
BRANCH="${TODO_SYNC_BRANCH:-main}"
REMOTE_REF="origin/$BRANCH"
STATE_DIR="$TODO_DIR/.sync"
LOG_FILE="$STATE_DIR/sync.log"

# 离线时快速失败,不阻塞 sync 进程
export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=5"

git_in() { git -C "$TODO_DIR" "$@"; }

log() { echo "[$(date '+%F %T')] $*" >>"$LOG_FILE"; }

rotate_log() {
    [[ -f "$LOG_FILE" ]] || return 0
    tail -n 300 "$LOG_FILE" >"$LOG_FILE.tmp" 2>/dev/null && mv "$LOG_FILE.tmp" "$LOG_FILE"
}

acquire_lock() {
    exec 9>"$STATE_DIR/lock"
    if [[ "${1:-}" == "--init" ]]; then
        # --init 承担一次性迁移,被锁时等它完成(否则会静默跳过导致迁移不生效)
        flock -w 30 9 || exit 0
    else
        flock -n 9 || exit 0 # 常规同步: 上一轮还在跑,本轮直接跳过
    fi
}

data_mtime() { stat -c %Y "$DATA_FILE" 2>/dev/null || echo 0; }

# --- 语义合并: 两边任务取并集,相同描述的任务取 winner 的版本 ---
# $1=winner(更新的一边) $2=loser; 输出合并后的 todo.json 内容
merge_json() {
    jq -s '
        (.[0]) as $w | (.[1]) as $l |
        ($w.tasks | map(.description)) as $wd |
        ([($l.tasks | sort_by(.priority))[]
          | select(.description as $d | ($wd | index($d)) == null)]) as $extra |
        {
            "config": ($w.config // {}),
            "tasks": (($w.tasks | sort_by(.priority)) + $extra)
        }
        | .tasks |= (to_entries | map(.value.priority = (.key + 1)) | map(.value))
    ' "$1" "$2" 2>/dev/null
}

# 提交本地未提交的修改(提交时间 = 文件 mtime = 真实编辑时间)
commit_local_changes() {
    git_in add -- "$DATA_FILE" 2>/dev/null || return 1
    git_in diff --cached --quiet -- "$DATA_FILE" 2>/dev/null && return 0 # 干净
    local ts
    ts=$(data_mtime)
    if ! GIT_AUTHOR_DATE="@$ts" GIT_COMMITTER_DATE="@$ts" \
        git_in commit -q -m "todo@$(hostname -s): $(date -d "@$ts" '+%F %T' 2>/dev/null || echo "$ts")"; then
        log "提交本地修改失败"
        return 1
    fi
    log "提交本地修改 (编辑时间: $(date -d "@$ts" '+%F %T' 2>/dev/null))"
}

# --- 分叉处理: 按 mtime/提交时间决定 winner,两边任务做并集 ---
resolve_diverged() {
    local our_time their_time
    our_time=$(git_in log -1 --format=%ct HEAD)
    their_time=$(git_in log -1 --format=%ct "$REMOTE_REF")

    local bak="$STATE_DIR/backup-$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$bak"
    git_in show "HEAD:$DATA_NAME" >"$bak/local.json" 2>/dev/null
    git_in show "$REMOTE_REF:$DATA_NAME" >"$bak/remote.json" 2>/dev/null

    local winner loser wname
    if ((our_time >= their_time)); then
        winner="$bak/local.json" loser="$bak/remote.json" wname="local"
    else
        winner="$bak/remote.json" loser="$bak/local.json" wname="remote"
    fi

    # 先启动 merge(此时工作区必须干净),再覆盖写入合并结果
    if ! git_in merge -q --no-commit --no-ff --allow-unrelated-histories \
        "$REMOTE_REF" >/dev/null 2>&1; then
        # 退出码非 0 通常就是 todo.json 冲突,属预期;确认 MERGE_HEAD 在再继续
        git_in rev-parse -q --verify MERGE_HEAD >/dev/null || {
            log "无法启动合并(分叉),跳过本轮"
            return 1
        }
    fi

    local merged
    if merged=$(merge_json "$winner" "$loser") && jq empty <<<"$merged" >/dev/null 2>&1; then
        printf '%s\n' "$merged" >"$DATA_FILE"
        log "分叉: 语义合并完成(较新一边: $wname),备份在 $bak"
    elif jq empty "$winner" >/dev/null 2>&1; then
        # 合并失败(或某一侧根本没有 todo.json)时兜底: 直接采用较新的一边
        cp "$winner" "$DATA_FILE"
        log "分叉: 语义合并失败,采用 $wname 版本(备份在 $bak)"
    else
        log "分叉: 两边数据均异常,放弃本轮(备份在 $bak)"
        git_in merge --abort >/dev/null 2>&1
        return 1
    fi

    # 关键: 写入合并结果后必须 add,否则 index 里 todo.json 仍是冲突状态,commit 会拒绝
    git_in add -- "$DATA_FILE" 2>/dev/null

    local ts
    ts=$(data_mtime)
    if ! GIT_AUTHOR_DATE="@$ts" GIT_COMMITTER_DATE="@$ts" \
        git_in commit -q -m "todo@$(hostname -s): merged local+remote (newer: $wname)"; then
        log "合并提交失败"
        git_in merge --abort >/dev/null 2>&1
        return 1
    fi
    git_in push -q origin "$BRANCH" && log "已推送合并结果" || log "推送合并结果失败"
}

do_sync() {
    [[ -f "$DATA_FILE" ]] || exit 0

    # 注意: timeout 无法调用 shell 函数,这里直接用 git -C
    if ! timeout 12 git -C "$TODO_DIR" fetch -q origin --prune 2>>"$LOG_FILE"; then
        log "fetch 失败(离线?),跳过本轮"
        exit 0
    fi

    commit_local_changes || exit 1

    local head remote_sha base
    head=$(git_in rev-parse -q --verify HEAD) || {
        log "仓库无任何提交,异常"
        exit 1
    }

    # 远程还没有分支(空仓库): 首次推送
    if ! git_in rev-parse -q --verify "$REMOTE_REF" >/dev/null; then
        git_in push -q -u origin "$BRANCH" && log "首次推送 -> origin/$BRANCH" || log "首次推送失败"
        return 0
    fi

    remote_sha=$(git_in rev-parse -q --verify "$REMOTE_REF")
    [[ "$head" == "$remote_sha" ]] && return 0 # 已同步

    base=$(git_in merge-base HEAD "$REMOTE_REF")
    if [[ "$base" == "$remote_sha" ]]; then
        # 本地领先: 普通 push(fast-forward,远程的新提交都包含在内,不会被覆盖)
        git_in push -q origin "$BRANCH" && log "推送本地更新" || log "推送失败(下轮重试)"
    elif [[ "$base" == "$head" ]]; then
        # 远程领先: 本地修改已全部提交,fast-forward 拉取不会丢本地数据
        git_in merge --ff-only -q "$REMOTE_REF" && log "拉取远程更新" || log "fast-forward 拉取失败"
    else
        resolve_diverged # 两边都有新提交: 语义合并
    fi
}

do_init() {
    mkdir -p "$STATE_DIR"

    # 新机器部署时数据文件还不存在,先建一个空的,这样才能立刻拉取远程任务
    if [[ ! -f "$DATA_FILE" ]]; then
        echo '{
  "config": {
    "scheduled_time": "none",
    "scheduled_action": "none",
    "last_checked_timestamp": 0,
    "middle_click_action": "none"
  },
  "tasks": []
}' >"$DATA_FILE"
    fi

    if [[ ! -d "$TODO_DIR/.git" ]]; then
        git init -q -b "$BRANCH" "$TODO_DIR" 2>/dev/null || git init -q "$TODO_DIR"
    fi

    # 本仓库只跟踪 todo.json(脚本/备份/锁不入库)。
    # 忽略规则写在 .git/info/exclude 而不是 .gitignore:
    # .gitignore 会被外层配置仓库(hyprwm)一起读到,导致新增脚本/配置
    # 文件在外层仓库里被忽略、back 之后 git status/diff 里看不到
    local exclude_file="$TODO_DIR/.git/info/exclude"
    mkdir -p "$TODO_DIR/.git/info"
    if ! grep -q "todo-sync: only track" "$exclude_file" 2>/dev/null; then
        cat >>"$exclude_file" <<'EOF'

# todo-sync: only track the data file, scripts/backups stay out of this repo
/*
!/todo.json
EOF
    fi

    # 迁移: 删除旧版本写下的 .gitignore(规则已移入 info/exclude),
    # 否则它在外层配置仓库中继续隐藏新文件
    if [[ -f "$TODO_DIR/.gitignore" ]] && grep -q '^!todo.json' "$TODO_DIR/.gitignore" 2>/dev/null; then
        rm -f "$TODO_DIR/.gitignore"
        log "已移除旧 .gitignore(忽略规则移至 .git/info/exclude)"
    fi

    # 本地缺 git 身份时补一个(仅写入本仓库,不动全局配置)
    [[ -z $(git_in config --get user.name) ]] && git_in config user.name "todo-sync"
    [[ -z $(git_in config --get user.email) ]] && git_in config user.email "todo-sync@$(hostname -s)"

    if [[ -z $(git_in remote get-url origin 2>/dev/null) ]]; then
        git_in remote add origin "$REMOTE"
    elif [[ $(git_in remote get-url origin) != "$REMOTE" ]]; then
        git_in remote set-url origin "$REMOTE"
    fi

    log "初始化完成 (remote: $REMOTE)"
    do_sync
}

install_timer() {
    local unit_dir="$HOME/.config/systemd/user"
    mkdir -p "$unit_dir"

    if ! cat >"$unit_dir/todo-sync.service" <<EOF
[Unit]
Description=Sync waybar todo list with git remote

[Service]
Type=oneshot
ExecStart=$TODO_DIR/todo-sync.sh
TimeoutStartSec=30
EOF
    then
        echo "无法写入 $unit_dir/todo-sync.service" >&2
        return 1
    fi

    if ! cat >"$unit_dir/todo-sync.timer" <<'EOF'
[Unit]
Description=Run todo-sync every 10 seconds

[Timer]
Unit=todo-sync.service
OnBootSec=20s
OnUnitActiveSec=10s
AccuracySec=1s
Persistent=true

[Install]
WantedBy=timers.target
EOF
    then
        echo "无法写入 $unit_dir/todo-sync.timer" >&2
        return 1
    fi

    systemctl --user daemon-reload || {
        echo "systemctl --user daemon-reload 失败" >&2
        return 1
    }
    systemctl --user enable --now todo-sync.timer || {
        echo "启用 todo-sync.timer 失败" >&2
        return 1
    }
    echo "timer 已安装并启动,验证: systemctl --user list-timers | grep todo"
}

mkdir -p "$STATE_DIR"
rotate_log
acquire_lock "${1:-}"

case "${1:-}" in
--init)
    do_init
    ;;
--install-timer)
    install_timer
    ;;
--help | -h)
    sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'
    ;;
"")
    do_sync
    ;;
*)
    echo "unknown option: $1 (try --help)" >&2
    exit 1
    ;;
esac
