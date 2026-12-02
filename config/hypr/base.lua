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
		-- 切换焦点即切换显示（替代 master 的分隔平铺）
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
	},
	input = {
		follow_mouse = 2,
	},
	cursor = {
		hide_on_key_press = true,
		-- 禁用所有合成器光标 warp：
		-- WPS 字体下拉列表选完字体、释放 X11 指针抓取时，
		-- 光标会被 warp 到列表窗口中心，no_warps 阻止这次传送
		no_warps = true,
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
