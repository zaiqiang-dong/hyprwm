-- 基础设置
hl.config({
	general = {
		border_size = 0,
		gaps_in = 0,
		gaps_out = 0,
		col = {
			active_border = "rgba(00af5fff)",
			inactive_border = "rgba(00af5fff)",
		},
		resize_on_border = true,
		-- monocle：焦点窗口独占整个工作区，其余窗口叠在后面，
		-- 切换焦点即切换显示
		layout = "monocle",
	},
	misc = {
		disable_hyprland_logo = true,
		background_color = "rgb(1c1c1c)",
		exit_window_retains_fullscreen = true,
		focus_on_activate = true,
		key_press_enables_dpms = true,
		mouse_move_enables_dpms = true,
	},
	decoration = {
		shadow = {
			enabled = false,
		},
		blur = {
			enabled = false,
		},
		-- 模态对话框打开时不压暗父窗口（飞书选文件时整窗变暗即此效果）
		dim_modal = false,
	},
	input = {
		follow_mouse = 2,
		-- 关窗后焦点回退策略：cursor = 焦点落到光标所在位置的窗口。
		-- 光标在被关窗口所在的屏时焦点留在原屏；注意光标停在另一块屏
		-- 且用键盘（ctrl+shift+W）关窗时，焦点会跳到光标所在的屏
		focus_on_close = "cursor",
	},
	cursor = {
		hide_on_key_press = true,
		-- 禁用所有合成器光标 warp：
		-- WPS 字体下拉列表选完字体、释放 X11 指针抓取时，
		-- 光标会被 warp 到列表窗口中心，no_warps 阻止这次传送
		-- no_warps = true,
		-- 注：no_warps 与 warp_on_monitor_change（光标随焦点跨屏）互斥，
		-- 取 no_warps 保 WPS；关窗留屏由 focus_on_close = "cursor" 负责
	},
	binds = {
		-- 切换焦点时保持 fullscreen/maximized 状态，
		-- 避免 ctrl+comma 切换窗口时退回分隔平铺
		movefocus_cycles_fullscreen = true,
	},
	debug = {
		disable_logs = false,
	},
})
