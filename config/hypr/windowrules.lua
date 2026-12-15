-- 窗口规则

hl.window_rule({
    name = "windowrule-0",
    match = { class = "" },
		float = 1,
})
-- clash-verge → workspace 11
hl.window_rule({
    name = "windowrule-1",
    match = { class = "^(clash-verge)$" },
    workspace = "11 silent",
})

-- Google Chrome → workspace 10
hl.window_rule({
    name = "windowrule-2",
    match = { class = "^([Gg]oogle-chrome(-beta|-dev|-unstable)?)$" },
    workspace = "10 silent",
})

-- 飞书 → workspace 9
hl.window_rule({
    name = "windowrule-3",
    match = { class = "^(Bytedance-feishu)$" },
    workspace = "9 silent",
})

-- xdg-desktop-portal-gtk → float
hl.window_rule({
    name = "windowrule-4",
    match = { class = "^([x|X]dg-desktop-portal-gtk)$" },
    float = true,
    size = "1000 600",
    center = true,
})

-- xdg-desktop-portal-phosh → float
hl.window_rule({
    name = "windowrule-5",
    match = { class = "^(xdg-desktop-portal-phosh)$" },
    float = true,
    size = "800 600",
    center = true,
})

-- neovide → maximize
hl.window_rule({
    name = "windowrule-6",
    match = { class = "^(neovide)$" },
    maximize = true,
})

-- WPS Office → float
hl.window_rule({
    name = "windowrule-7",
    match = { title = "^(wpsoffice)$" },
    float = true,
    center = false,
})
hl.window_rule({
    name = "windowrule-7-wpp",
    match = { title = "^(wpp)$" },
    float = true,
    center = false,
    no_focus = true,  -- WPS 字体下拉列表：阻止其获得焦点，
                      -- 否则鼠标一动焦点跳回主窗口，列表因失焦被 WPS 关闭
})

-- 飞书会议 → float, workspace 12
hl.window_rule({
    name = "windowrule-8-0",
    match = { class = "^(飞书会议)$" },
    float = true,
    center = true,
    workspace = "12",
    -- no_initial_focus = true,
    suppress_event = "x11configurerequest",  -- 拦截飞书会议自己的 X11 定位请求
})

-- Meeting → float, workspace 12
hl.window_rule({
    name = "windowrule-8-1",
    match = { class = "^(Meeting)$"},
    float = true,
    center = true,
    workspace = "12",
    -- no_initial_focus = true,
    suppress_event = "x11configurerequest",  -- 拦截飞书会议自己的 X11 定位请求
})

-- 飞书会议主窗 → float, workspace 12
-- 该窗口不设置 WM_CLASS（class 为空，xprop 查无 WM_CLASS），只有 title，故按 title + 空 class 匹配
hl.window_rule({
    name = "windowrule-8-2",
    match = { title = "^(飞书会议)$", class = "^$" },
    float = true,
    -- center = true,
    workspace = "12",
    -- no_initial_focus = true,
    suppress_event = "x11configurerequest",  -- 拦截飞书会议自己的 X11 定位请求
})

-- KDE portal → float
hl.window_rule({
    name = "windowrule-9",
    match = { class = "^(org.freedesktop.impl.portal.desktop.kde)$" },
    float = true,
})

-- scrcpy → float + maximize
hl.window_rule({
    name = "windowrule-10",
    match = { class = "^(scrcpy)$" },
    float = true,
    maximize = true,
    center = true,
})

-- QualcommPackageManager3 → maximize
hl.window_rule({
    name = "windowrule-11",
    match = { class = "^(QualcommPackageManager3)$" },
    maximize = true,
})

-- PCATApp → maximize
-- suppress_event：PCAT 打开文件选择对话框时，Qt 通过 xwayland ConfigureRequest
-- 把主窗改为浮动（不是走 maximize 通道，故 maximize 单独抑制无效）；
-- 同时抑制 maximize 防止客户端解除最大化的状态请求
hl.window_rule({
    name = "windowrule-12",
    match = { class = "^(PCATApp)$" },
    maximize = true,
    suppress_event = "maximize x11configurerequest",
})

-- Video Player → float
hl.window_rule({
    name = "windowrule-13",
    match = { title = "^(Video Player)$" },
    float = true,
    center = true,
    size = "(monitor_w*0.8) (monitor_h*0.8)",
})

-- 图片 → float
hl.window_rule({
    name = "windowrule-14",
    match = { title = "^(图片)$", initial_title = "^(图片)$" },
    float = true,
    center = true,
})

-- satty → float
hl.window_rule({
    name = "windowrule-15",
    match = { title = "^(satty)$" },
    float = true,
    center = true,
    size = "(monitor_w*0.6) (monitor_h*0.6)",
})

-- J-Flash → float
hl.window_rule({
    name = "windowrule-16",
    match = { title = "^(Welcome to J-Flash)$" },
    float = true,
    center = true,
    size = "(monitor_w*0.6) (monitor_h*0.6)",
})

-- 微信 → workspace 9
hl.window_rule({
    name = "windowrule-17",
    match = { class = "^(wechat)$" },
    workspace = "9 silent",
})


hl.window_rule({
    name = "windowrule-17-1",
    match = { class = "^(wechat)$", initial_title = "^(图片和视频)$" },
    float = true,
    center = true,
    workspace = "9 silent",
})
