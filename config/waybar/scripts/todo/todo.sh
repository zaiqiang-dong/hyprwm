#!/bin/bash

#####################################
## author @Harsh-bin Github #########
#####################################

# --- directory and file paths ---
todo_dir="$HOME/.config/waybar/scripts/todo"
json_file="$todo_dir/todo.json"

# script paths
tui_script="$todo_dir/todo_tui.sh"
rofi_script="$todo_dir/todo_rofi.sh"

# Colors matching nvim "mycolor" colorscheme
primary_color="#00af5f"   # DiffAdd / manSectionHeading green -> completed
secondary_color="#d7205f" # Title / Statement magenta -> pending

# 256-color versions for the TUI (cterm values from mycolor.vim)
term_primary=$'\e[38;5;161m'   # pending tasks: Title ctermfg=161
term_secondary=$'\e[38;5;002m' # done tasks: DiffAdd ctermfg=002
reset=$'\e[0m'

# define colors for rofi ui and tooltip
done_color="$primary_color"
pending_color="$secondary_color"

# --- Core Functions ---

ensure_json_exists() {
    if [[ ! -f "$json_file" ]]; then
        echo '{
  "config": {
    "scheduled_time": "none",
    "scheduled_action": "none",
    "last_checked_timestamp": 0,
    "middle_click_action": "none"
  },
  "tasks": []
}' >"$json_file"
    fi

    # normalize task numbers to a compact 1..N sequence (handles legacy data
    # with gaps from manual priorities or deletions)
    if ! jq -e '[.tasks[].priority] == [range(1; (.tasks | length) + 1)]' "$json_file" >/dev/null 2>&1; then
        json_renumber_tasks
    fi
}

get_config() {
    local key="$1"
    jq -r ".config.$key" "$json_file"
}

update_config() {
    local key="$1"
    local value="$2"
    local tmp_file=$(mktemp)
    jq --arg k "$key" --arg v "$value" '.config[$k] = $v' "$json_file" >"$tmp_file" && mv "$tmp_file" "$json_file"
}

# Shared JSON Manipulation Functions

# Renumber tasks to a compact 1..N sequence, keeping current order
json_renumber_tasks() {
    local tmp_file=$(mktemp)
    jq '.tasks |= (sort_by(.priority) | to_entries | map(.value.priority = (.key + 1)) | map(.value))' "$json_file" >"$tmp_file" && mv "$tmp_file" "$json_file"
}

# $1=description (the task number is auto-assigned: max existing + 1)
json_add_task() {
    local desc="$1"
    local tmp_file=$(mktemp)

    jq --arg d "$desc" '
        .tasks += [{
            "priority": ([.tasks[].priority] | max // 0) + 1,
            "status": 0,
            "description": $d
        }] |
        .tasks |= sort_by(.priority)
    ' "$json_file" >"$tmp_file" && mv "$tmp_file" "$json_file"
}

# $1=task number
json_delete_task() {
    local num="$1"
    local tmp_file=$(mktemp)
    jq --argjson n "$num" '.tasks |= map(select(.priority != $n))' "$json_file" >"$tmp_file" && mv "$tmp_file" "$json_file"
    json_renumber_tasks
}

# $1=task number
json_toggle_task() {
    local num="$1"
    local tmp_file=$(mktemp)
    jq --argjson n "$num" '
        .tasks |= map(if .priority == $n then .status = (if .status == 0 then 1 else 0 end) else . end)
    ' "$json_file" >"$tmp_file" && mv "$tmp_file" "$json_file"
}

json_clear_tasks() {
    local tmp_file=$(mktemp)
    jq '.tasks = []' "$json_file" >"$tmp_file" && mv "$tmp_file" "$json_file"
}

# delete completed tasks and compact the numbering
json_delete_completed_tasks() {
    local tmp_file=$(mktemp)
    jq '.tasks |= map(select(.status == 0))' "$json_file" >"$tmp_file" && mv "$tmp_file" "$json_file"
    json_renumber_tasks
}

# --- Automation Logic ---

check_scheduled_actions() {
    local scheduled_action=$(get_config "scheduled_action")
    local scheduled_time=$(get_config "scheduled_time")
    local last_checked=$(get_config "last_checked_timestamp")

    if [[ "$scheduled_action" != "none" && "$scheduled_time" != "none" ]]; then
        local current_ts=$(date +%s)
        local scheduled_ts_today=$(date -d "$scheduled_time" +%s 2>/dev/null)

        if [[ -n "$scheduled_ts_today" ]]; then
            # Check if we passed the time AND haven't checked since then
            if ((current_ts > scheduled_ts_today)) && ((last_checked < scheduled_ts_today)); then
                if [[ "$scheduled_action" == "all" ]]; then
                    json_clear_tasks
                elif [[ "$scheduled_action" == "completed" ]]; then
                    json_delete_completed_tasks
                fi
                update_config "last_checked_timestamp" "$current_ts"
            fi
        fi
    fi
}

# --- Waybar Output Logic ---

generate_waybar_output() {
    # Extract current task and all tasks sorted by priority
    {
        read -r current_task_desc
        read -r all_tasks_json
    } < <(jq -r '
        .tasks |= sort_by(.priority) |
        ( [.tasks[] | select(.status == 0)] | first | .description // "" ) as $curr |
        $curr, (.tasks | tojson)
    ' "$json_file")

    local tooltip=""
    local bar_text=""
    local json_class=""

    local task_count=$(echo "$all_tasks_json" | jq 'length')
    local pending_count=$(echo "$all_tasks_json" | jq '[.[] | select(.status == 0)] | length')

    # bar text: pending/total counts (shown via { } in the waybar format)
    bar_text="$pending_count/$task_count"
    if [[ "$pending_count" -gt 0 ]]; then
        json_class="pending"
    else
        json_class="all-done"
    fi

    tooltip="<b><u>Todo List\n</u></b>\n"
    local pending_tasks=""
    local completed_tasks=""

    while IFS=$'\t' read -r status num desc; do
        if [[ "$status" -eq 1 ]]; then
            completed_tasks+="<span color='$done_color'>$num. <s>$desc</s></span>\n"
        else
            pending_tasks+="<span color='$pending_color'>$num. $desc</span>\n"
        fi
    done < <(echo "$all_tasks_json" | jq -r '.[] | "\(.status)\t\(.priority)\t\(.description)"')

    tooltip+="<span color='$pending_color'>●</span> pending tasks\n"
    tooltip+="$pending_tasks\n"
    tooltip+="<span color='$done_color'>●</span> completed tasks\n"
    tooltip+="$completed_tasks"

    if [[ -n "$current_task_desc" ]]; then
        tooltip+="\n<b>Current task:</b> <span color='$pending_color'>$current_task_desc</span>"
    else
        tooltip+="\n<b>All tasks cleared. Great job!</b>"
    fi

    local bar_text_json=$(echo "$bar_text" | sed 's/"/\\"/g')
    local tooltip_json=$(echo -e "$tooltip" | sed 's/"/\\"/g' | sed ':a;N;$!ba;s/\n/\\n/g')

    printf '{"text": "%s", "tooltip": "%s", "class": "%s"}\n' "$bar_text_json" "$tooltip_json" "$json_class"
}

# --- Git 多机同步(见 todo-sync.sh) ---
# waybar 每 5s 调用一次本脚本,这里节流为最多每 10s 后台跑一次同步,
# 无需 systemd timer;todo-sync.sh 自带 flock,重叠运行会自动退出。
# 只有目录已经是 git 仓库时才启用,未 --init 的机器零开销。
maybe_sync_git() {
    [[ -d "$todo_dir/.git" && -f "$todo_dir/todo-sync.sh" ]] || return 0
    local state_file="$todo_dir/.sync/lastrun"
    local now last
    now=$(date +%s)
    last=$(cat "$state_file" 2>/dev/null) || last=0
    [[ "$last" =~ ^[0-9]+$ ]] || last=0
    (( now - last >= 10 )) || return 0
    mkdir -p "$todo_dir/.sync" 2>/dev/null
    echo "$now" >"$state_file" 2>/dev/null
    # setsid 脱离进程组,git 卡住也不会拖累 waybar 模块刷新
    setsid bash "$todo_dir/todo-sync.sh" >/dev/null 2>&1 </dev/null &
}

ensure_json_exists
check_scheduled_actions
maybe_sync_git

# --- Argument Handling ---
case "$1" in
--show-rofi)
    if [[ -f "$rofi_script" ]]; then
        source "$rofi_script"
        run_rofi_main
    else
        echo "Error: Rofi script not found at $rofi_script"
    fi
    exit 0
    ;;
--show-tui)
    if [[ -f "$tui_script" ]]; then
        source "$tui_script"
        run_tui_main
    else
        echo "Error: TUI script not found at $tui_script"
    fi
    exit 0
    ;;
--mark-done)
    tmp_file=$(mktemp)
    jq '
          .tasks |= sort_by(.priority) |
          (.tasks | map(.status == 0) | index(true)) as $idx |
          if $idx != null then .tasks[$idx].status = 1 else . end
        ' "$json_file" >"$tmp_file" && mv "$tmp_file" "$json_file"
    exit 0
    ;;
--middle-click)
    middle_click_action=$(get_config "middle_click_action")
    if [[ "$middle_click_action" == "all" ]]; then
        json_clear_tasks
    elif [[ "$middle_click_action" == "completed" ]]; then
        json_delete_completed_tasks
    fi
    exit 0
    ;;
esac

generate_waybar_output
