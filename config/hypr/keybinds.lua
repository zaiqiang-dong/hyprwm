-- 按键绑定

local mainMod = "CTRL"
local term = "neovide -- +terminal -c startinsert"

-- 显示器/窗口切换
hl.bind(mainMod .. " + period", hl.dsp.focus({ monitor = "+1" }))

-- ctrl+comma: 在同一 workspace 内切换窗口（monocle 专用命令）
-- monocle 布局下通用 cycle_next 调度器未实现，必须用 layout 的 cyclenext；
-- 注意：0.55+ dispatch 均为 Lua 语法，不能走 exec_cmd("hyprctl dispatch ...")
hl.bind(mainMod .. " + comma", hl.dsp.layout("cyclenext"))

-- 启动器
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd("rofi -i -no-lazy-grab -show drun -modi run,drun,window"))
hl.bind(mainMod .. " + Tab", hl.dsp.exec_cmd("swaync-client -t -sw"))

-- 剪贴板历史
hl.bind(
	"CTRL + SHIFT + v",
	hl.dsp.exec_cmd('cliphist list | env -u WAYLAND_DISPLAY XMODIFIERS=@im=fcitx rofi -dpi 192 -theme-str "window { padding: 60; } mainbox { padding: 12; } inputbar { padding: 16px; } listview { spacing: 8px; padding: 10px 10px 0px 10px; } element { padding: 12px 20px; } element-text { margin: 0px 0px 0px 16px; }" -dmenu -i -window-title "🐕‍🦺"| cliphist decode | wl-copy')
)

-- 终端
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(term))

-- 截图
hl.bind("CTRL + SHIFT + a", hl.dsp.exec_cmd("bash -c \"grim -g '$(slurp -d)' -t ppm - | satty --filename -\""))
hl.bind(
	"CTRL + SHIFT + b",
	hl.dsp.exec_cmd(
		'bash -c "slurp > /tmp/slurp-out 2>&1 &&  sleep 5 && cat /tmp/slurp-out | xargs -I {} grim -g {} - | satty --filename -"'
	)
)

-- 工作区切换
for i = 1, 9 do
	hl.bind(mainMod .. " + " .. i, hl.dsp.focus({ workspace = i }))
end
hl.bind(mainMod .. " + 0", hl.dsp.focus({ workspace = 10 }))

-- 窗口操作
hl.bind("CTRL + SHIFT + W", hl.dsp.window.close())
-- ctrl+shift+F: 全屏单窗 ↔ 分隔平铺 切换
-- 两个状态必须视觉可辨：monocle 下平铺/最大化外观相同，需同时切布局
-- （fs=1 最大化 + monocle 单窗铺满；fs=0 平铺 + master 分隔）
-- 注意（0.57.2 实测）：hl.dispatch 在按键回调上下文中被静默吞掉，必须经 hl.timer 转派
hl.bind("CTRL + SHIFT + F", function()
	local log = function(msg)
		local f = io.open("/tmp/bind-fired.log", "a")
		if f then
			f:write(os.date("%H:%M:%S ") .. msg .. "\n")
			f:close()
		end
	end
	local ok, err = pcall(function()
		local w = hl.get_active_window()
		if w == nil then
			log("w=nil")
			return
		end
		local ws = hl.get_active_workspace()
		local wsid = tostring(ws.id)
		local target = (w.fullscreen == 0) and 1 or 0
		log("fired fs=" .. tostring(w.fullscreen) .. " target=" .. target .. " ws=" .. wsid)
		hl.timer(function()
			local ok2, err2 = pcall(function()
				hl.dispatch(hl.dsp.window.fullscreen_state({ internal = target, client = target }))
				hl.workspace_rule({ workspace = wsid, layout = (target == 1) and "monocle" or "master" })
			end)
			log("timer ok=" .. tostring(ok2) .. " err=" .. tostring(err2))
			hl.timer(function()
				local w2 = hl.get_active_window()
				log("result fs=" .. tostring(w2 and w2.fullscreen))
			end, { timeout = 400, type = "oneshot" })
		end, { timeout = 50, type = "oneshot" })
	end)
	if not ok then
		log("ERROR: " .. tostring(err))
	end
end)

-- 触摸板开关
-- hl.device 运行时立即生效（detach/attach 指针设备）；无内置查询接口，用 Lua 变量记账。
-- 注意：reload 会清空 device 配置并重建 Lua 状态，触摸板恢复默认启用，与该变量初值一致。
-- 设备名以 `hyprctl devices` 输出为准（原始名 SynPS/2 Synaptics TouchPad）。
local touchpad = "synps/2-synaptics-touchpad"
local touchpad_enabled = true
hl.bind("CTRL + SHIFT + ALT + t", function()
	touchpad_enabled = not touchpad_enabled
	hl.device({ name = touchpad, enabled = touchpad_enabled })
end)

-- 系统操作
-- 锁屏 10 秒后关屏；锁屏期间被唤醒但 20 秒内未解锁则再次关屏，直到解锁退出监视
-- 注意：0.55+ 中 hyprctl dispatch 参数按 Lua 解析，dpms 必须用 hyprctl eval 走 hl.dsp
hl.bind("SUPER + period", hl.dsp.exec_cmd([[hyprlock & sleep 10 && pgrep -x hyprlock >/dev/null && hyprctl eval 'hl.dispatch(hl.dsp.dpms({action = "off"}))'; (while pgrep -x hyprlock >/dev/null; do if hyprctl monitors -j | grep -q '"dpmsStatus": *true'; then sleep 20; pgrep -x hyprlock >/dev/null && hyprctl eval 'hl.dispatch(hl.dsp.dpms({action = "off"}))'; else sleep 10; fi; done) &]]))
hl.bind("SUPER + e", hl.dsp.exec_cmd("hyprctl dispatch exit"))
hl.bind("SUPER + minus", hl.dsp.exec_cmd("systemctl poweroff"))

-- 移动窗口到工作区
for i = 1, 9 do
	hl.bind("CTRL + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end
hl.bind("CTRL + SHIFT + 0", hl.dsp.window.move({ workspace = 10 }))

-- 调整窗口大小 (binde = repeating)
-- 0.55 起 resize 默认是绝对尺寸，必须加 relative = true 才是增量调整
hl.bind("CTRL + SHIFT + h", hl.dsp.window.resize({ x = 10, y = 0, relative = true }), { repeating = true })
hl.bind("CTRL + SHIFT + l", hl.dsp.window.resize({ x = -10, y = 0, relative = true }), { repeating = true })
hl.bind("CTRL + SHIFT + k", hl.dsp.window.resize({ x = 0, y = -10, relative = true }), { repeating = true })
hl.bind("CTRL + SHIFT + j", hl.dsp.window.resize({ x = 0, y = 10, relative = true }), { repeating = true })
