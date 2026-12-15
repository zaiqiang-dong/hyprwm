#!/usr/bin/env bash
# 配置同步脚本: 在仓库与 ~/.config 之间双向同步
#   deploy  部署仓库配置到 ~/.config (按主机适配)
#   back  备份 ~/.config 配置回仓库

set -u

# 切换到仓库根目录, 支持从任意路径调用
cd "$(dirname "${BASH_SOURCE[0]}")"

usage() {
    cat <<EOF
用法: $(basename "$0") <命令> [参数]

命令:
  deploy [NBJT|NBGT|NBGB]  部署: 按主机(默认自动识别)适配配置后复制到 ~/.config
  back                   备份: 将 ~/.config 中的配置复制回仓库
  -h, --help               显示本帮助
EOF
}

deploy() {
    local host=${1:-$(uname -a | cut -d " " -f 2)}

    # 显式指定的主机不合法时直接报错退出, 不部署
    if [[ -n ${1:-} && $host != "NBJT" && $host != "NBGT" && $host != "NBGB" ]]; then
        echo "未知主机: $host"
        echo "可用主机: NBJT NBGT NBGB" >&2
        exit 1
    fi

    # 先原样复制配置到 ~/.config, 不修改仓库中的配置文件
    mkdir -p ~/.config
    cp -r ./config/* ~/.config/
    cp ./config/gtk-2.0/gtkrc-2.0 ~/.gtkrc-2.0

    # 在 ~/.config 的部署副本上按主机适配
    if [[ $host == "NBJT" ]]; then
        echo "config host NBJT"
        sed -i '/hl\.monitor({/,/})/c\hl.monitor({\n  output = "DP-1",\n  mode = "3840x2160@60",\n  position = "0x0",\n  scale = 2,\n})\n\nhl.monitor({\n  output = "HDMI-A-1",\n  mode = "3840x2160@60",\n  position = "1920x0",\n  scale = 2,\n})' ~/.config/hypr/monitors.lua

        sed -i 's|"DP-5"\: \[1, 2, 3, 4, 5\]|"DP-1"\: \[1, 2, 3, 4, 5\]|g' ~/.config/waybar/config.jsonc
        sed -i 's|"DP-6"\: \[6, 7, 8, 9, 10, 11\]|"HDMI-A-1"\: \[6, 7, 8, 9, 10, 11\]|g' ~/.config/waybar/config.jsonc

        cp ./workspace/NBJT/workspace.lua ~/.config/hypr/workspace.lua

    elif [[ $host == "NBGT" ]]; then
        echo "config host NBGT"
        cp ./workspace/NBGT/workspace.lua ~/.config/hypr/workspace.lua

    elif [[ $host == "NBGB" ]]; then
        echo "config host NBGB"

        sed -i 's|scale = 2|scale = 1|g' ~/.config/hypr/monitors.lua
        sed -i '/hl\.env("GDK_SCALE", "2")/d;/hl\.env("QT_FONT_DPI", "144")/d' ~/.config/hypr/env.lua

        sed -i '/\"DP-5\"\: \[1, 2, 3, 4, 5\]/d' ~/.config/waybar/config.jsonc
        sed -i '/\"DP-6\"\: \[6, 7, 8, 9, 10, 11\]/d' ~/.config/waybar/config.jsonc
        if ! sed -n '/"modules-right": \[/,/]/p' ~/.config/waybar/config.jsonc | grep -q '^[[:space:]]*"backlight",'; then
            sed -i '/^[[:space:]]*"pulseaudio",/a\    "backlight",' ~/.config/waybar/config.jsonc
        fi

        cp ./workspace/NBGB/workspace.lua ~/.config/hypr/workspace.lua

        # rofi 主题按 4k 设计, 1080p 下调小窗口尺寸
        sed -i 's|padding:[[:space:]]*30;|padding: 12;|' ~/.config/rofi/theme/style_7.rasi
        sed -i 's|width:[[:space:]]*50%;|width: 40%;|' ~/.config/rofi/theme/style_7.rasi
        sed -i 's|lines:[[:space:]]*10;|lines: 6;|' ~/.config/rofi/theme/style_7.rasi
        sed -i 's|padding:[[:space:]]*6px 10px;|padding: 4px 8px;|' ~/.config/rofi/theme/style_7.rasi

        # 剪贴板 rofi 的 -theme-str 按 4k 设计, 会覆盖上面的适配, 1080p 下同步缩小
        sed -i 's|-dpi 192|-dpi 96|' ~/.config/hypr/keybinds.lua
        sed -i 's|window { padding: 60; } mainbox { padding: 12; } inputbar { padding: 16px; } listview { spacing: 8px; padding: 10px 10px 0px 10px; } element { padding: 12px 20px; } element-text { margin: 0px 0px 0px 16px; }|window { padding: 12; } mainbox { padding: 6; } inputbar { padding: 8px; } listview { spacing: 4px; padding: 5px 5px 0px 5px; } element { padding: 4px 8px; } element-text { margin: 0px 0px 0px 8px; }|' ~/.config/hypr/keybinds.lua

        # hyprlock 按 4k 设计, 1080p 下字体大小/模块尺寸/位置减半适配
        sed -i -e 's|size = 680, 80|size = 340, 40|' \
               -e 's|outline_thickness = 3|outline_thickness = 2|' \
               -e 's|position = 0, -680|position = 0, -340|' \
               -e 's|font_size = 480|font_size = 240|' \
               -e 's|shadow_size = 4|shadow_size = 2|' \
               -e 's|position = 0, 200|position = 0, 100|' \
               -e 's|font_size = 160|font_size = 80|' \
               -e 's|position = 20, -280|position = 10, -140|' \
               ~/.config/hypr/hyprlock.conf
    else
        echo "跳过主机适配"
    fi

    # 链接主题目录
    if [[ ! -e ~/.local/share/themes ]]; then
        mkdir -p ~/.local/share
        ln -s "$(realpath themes)" ~/.local/share/themes
    fi

    if [[ -e ~/.config/gtk-4.0 ]]; then
        rm -rf ~/.config/gtk-4.0
    fi
    ln -s ~/.local/share/themes/Catppuccin-Green-Dark/gtk-4.0 ~/.config/gtk-4.0

    # 初始化 todo 数据的 git 多机同步(幂等: 未初始化则建仓库并接上远程, 已初始化则只跑一轮同步)
    if [[ -f ~/.config/waybar/scripts/todo/todo-sync.sh ]]; then
        bash ~/.config/waybar/scripts/todo/todo-sync.sh --init
    fi

    echo "部署完成"
}

back() {
    cp -r ~/.config/hypr ./config/

    if lsmod | grep -q "nvidia"; then
        # gpu.conf 是部署时由 nvidia.conf 复制生成的, 备份为 nvidia.conf 后移除
        cp ./config/hypr/gpu.conf ./config/hypr/nvidia.conf
        rm -f ./config/hypr/gpu.conf
    fi

    # workspace.conf 为主机运行状态, 不备份
    git checkout ./config/hypr/workspace.conf
    cp -r ~/.config/waybar ./config/

    # todo 数据由 scripts/todo/todo-sync.sh 用独立 git 仓库同步,
    # 机器本地的 .git/.sync/todo.json 不进配置仓库(deploy 也就不会覆盖目标机数据)
    rm -rf ./config/waybar/scripts/todo/.git ./config/waybar/scripts/todo/.sync
    rm -f ./config/waybar/scripts/todo/todo.json
    cp -r ~/.config/rofi ./config/
    cp -r ~/.config/satty ./config/
    cp -r ~/.config/swaync ./config/
    cp -r ~/.config/gtk-3.0 ./config/
    rm -f ./config/gtk-3.0/bookmarks
    cp -r ~/.config/gtk-4.0 ./config/
    cp -r ~/.gtkrc-2.0 ./config/gtk-2.0/gtkrc-2.0

    echo "备份完成, 可用 git diff 查看改动"
}

case ${1:-} in
    deploy)
        shift
        deploy "$@"
        ;;
    back)
        back
        ;;
    -h|--help)
        usage
        ;;
    *)
        usage >&2
        exit 1
        ;;
esac
