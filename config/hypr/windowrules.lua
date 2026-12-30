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
-- focus_on_activate=false: 点聊天里的链接后飞书会给自己发 X11 activate 抢回焦点
-- (hyprland.log 实证: wrapper 聚焦 Chrome 后紧跟 "X11 Activate request for 飞书"),
-- 导致跳不到浏览器 workspace; 关掉后飞书自身点击聚焦不受影响
hl.window_rule({
    name = "windowrule-3",
    match = { class = "^(Bytedance-feishu)$" },
    workspace = "9 silent",
    focus_on_activate = false,
})

-- xdg-desktop-portal-gtk → float
hl.window_rule({
    name = "windowrule-4",
    match = { class = "^([x|X]dg-desktop-portal-gtk)$" },
    float = true,
    size = "(monitor_w*0.6) (monitor_h*0.6)",
    center = true,
})

-- xdg-desktop-portal-phosh → float
hl.window_rule({
    name = "windowrule-5",
    match = { class = "^(xdg-desktop-portal-phosh)$" },
    float = true,
    size = "(monitor_w*0.6) (monitor_h*0.6)",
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
    -- 选完字体释放 X11 抓取时，WPS 给本列表窗口发激活请求（_NET_ACTIVE_WINDOW），
    -- CWindow::activate() 里 no_focus 只挡 fullWindowFocus、挡不住末尾的
    -- warpCursor()（光标跳到列表中心）；focus_on_activate 让 activate() 提前
    -- return（0.57.2 源码 Window.cpp:833），warp 随之消失
    focus_on_activate = false,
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

-- PCATApp 弹窗（文件选择 "Open Files"、"Choose meta build..." 等）→ 60% 浮动
-- 先按 class 给全部 PCATApp 窗口 60% 浮动；主窗由后面的 windowrule-12 覆盖。
-- 引擎实证(0.57.2 实测)：
--  - match 不支持负向前瞻 (?!...)——旧版按 title 排除主窗的写法从未命中过
--  - initial_title 字段无效；class+title 组合、^...$ 锚点、size 表达式均有效
--  - 多条规则命中时后写的覆盖先写的(实测 float/size 均如此)，故弹窗规则在前、
--    主窗覆盖规则在后
-- 弹窗自然尺寸接近全屏，故显式 size+center。
-- 注：经 xdg-desktop-portal-gtk 弹出的文件选择器 class 是 Xdg-desktop-portal-gtk，
-- 由 windowrule-4 处理(同为 60% 浮动)
hl.window_rule({
    name = "windowrule-12b",
    match = { class = "^(PCATApp)$" },
    float = true,
    size = "(monitor_w*0.6) (monitor_h*0.6)",
    center = true,
})

-- PCATApp 主窗 → maximize（覆盖上面的 60% 浮动）
-- 实证(hyprland.log)：主窗 map 时 title 是过渡值 "PCATApp"，map 之后才变成
-- "Product Configuration Assistant Tool"；弹窗 map 时 title 已是各自标题。
-- 规则只在 map 时刻匹配、title 后续变化不重新应用(实证)，故按 map 时刻
-- title="PCATApp" 区分主窗。保留 float=false：Qt 打开弹窗时会解除主窗最大化
-- (fs→0)，浮动窗会缩回 634×634(旧日志实证)；平铺在 monocle 下恒铺满，
-- 不受解除影响
hl.window_rule({
    name = "windowrule-12",
    match = { class = "^(PCATApp)$", title = "^(PCATApp)$" },
    float = false,
    maximize = true,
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
