#Requires AutoHotkey v2.0
#SingleInstance Force
; ============================================================
;  连按空格（通用版，任何窗口/游戏都能用）
;  双击桌面「连按空格 (F12)」→ 出现小面板
;  开 / 关：面板按钮 或 F12（备用 Alt+F12）
;  运行中时屏幕右下角有一个透明背景的「● 运行中」小浮窗
;  游戏里没反应时：先换「发送方式」，再试「以管理员身份重启」
; ============================================================

global INTERVAL := 1000      ; 间隔毫秒：1000=每秒一下，想狂点改 100 / 50
global TAPKEY   := "Space"   ; 连按的键，可改 "Enter"、"A"

global running    := false
global lastToggle := -1000
global presses    := 0
global g, edInterval, ddlMode, btnToggle, btnAdmin, lblStatus, lblCount, lblTip
global ov, ovText

g := Gui("+AlwaysOnTop", "连按空格")
g.SetFont("s10", "Microsoft YaHei UI")
g.MarginX := 16
g.MarginY := 12

g.Add("Text", "", "间隔(毫秒)：")
edInterval := g.Add("Edit", "x+8 w70 Number", INTERVAL)

g.Add("Text", "xm y+10", "发送方式：")
ddlMode := g.Add("DropDownList", "x+8 w210", ["扫描码 (sc039)", "兼容 (SendEvent)", "标准 (SendInput)", "后台消息 (ControlSend)"])
ddlMode.Value := 1     ; 默认用扫描码，游戏里最通用

btnToggle := g.Add("Button", "xm y+14 w120 h28", "开始 (F12)")
btnToggle.OnEvent("Click", (*) => Toggle())
btnAdmin  := g.Add("Button", "x+10 w150 h28", "以管理员身份重启")
btnAdmin.OnEvent("Click", (*) => RestartAsAdmin())

lblStatus := g.Add("Text", "xm y+14 w340", "状态：已停止")
lblStatus.SetFont("s10 Bold")
lblCount  := g.Add("Text", "xm y+6 w340", "已按次数：0")
lblTip    := g.Add("Text", "xm y+10 w340 cGray", "运行中右下角会显示浮窗；游戏没反应就用管理员身份运行")
lblTip.SetFont("s8")

g.OnEvent("Close", (*) => ExitApp())
g.Show("AutoSize")

; ---------- 右下角半透明浮窗（只在运行中显示） ----------
CreateOverlay()
HideOverlay()

A_IconTip := "连按空格：已停止"
$F12::Toggle()
!F12::Toggle()

CreateOverlay() {
    global ov, ovText
    ; -Caption 无边框；+AlwaysOnTop 总在最前；+ToolWindow 不出现在任务栏/Alt+Tab
    ; +E0x20 鼠标穿透（点不到它）；+E0x08000000 永不抢焦点
    ov := Gui("-Caption +AlwaysOnTop +ToolWindow +E0x20 +E0x08000000 +E0x80000")
    ov.BackColor := "000000"
    ov.SetFont("s11 Bold cLime", "Microsoft YaHei UI")
    ovText := ov.Add("Text", "x0 y7 w150 h26 Center", "● 运行中")
    ; 必须先把窗口真正建出来（Show Hide），再设置透明色，否则句柄还没创建，设置无效
    ov.Show("Hide w150 h36")
    ApplyTrans()
    ov.Hide()
}

ApplyTrans() {
    global ov
    ; 黑色当作透明色 → 只剩文字，背景全透
    try {
        WinSetTransColor("000000", "ahk_id " ov.Hwnd)
    } catch {
        ; 兜底：万一透明色失败，至少做成半透明，不会是一块死黑
        try WinSetTransparent(150, "ahk_id " ov.Hwnd)
    }
}

ShowOverlay() {
    global ov
    MonitorGetWorkArea(MonitorGetPrimary(), &WL, &WT, &WR, &WB)
    ov.Show("NoActivate x" (WR - 162) "y" (WB - 46) "w150 h36")
    ApplyTrans()      ; Show 之后再设一次，确保窗口出现时就是透明背景
}

HideOverlay() {
    global ov
    if IsObject(ov)
        ov.Hide()
}

Toggle(*) {
    global running, INTERVAL, lastToggle, TAPKEY, g
    global btnToggle, lblStatus, edInterval

    now := A_TickCount
    if (now - lastToggle < 300)      ; 防抖
        return
    lastToggle := now

    running := !running
    if (running) {
        v := edInterval.Value + 0
        if (v < 10)
            v := 1000
        if (v > 600000)
            v := 600000
        edInterval.Value := v
        INTERVAL := v

        ShowOverlay()
        SetTimer(Fire, v)
        btnToggle.Text := "停止 (F12)"
        lblStatus.Text := "状态：运行中（每 " v " 毫秒按一次 " TAPKEY "）"
        lblStatus.SetFont("c008000")
        A_IconTip := "连按空格：运行中"
        g.Title   := "连按空格 · 运行中"

        if (WinActive("ahk_id " g.Hwnd))
            g.Minimize()
    } else {
        SetTimer(Fire, 0)
        HideOverlay()
        btnToggle.Text := "开始 (F12)"
        lblStatus.Text := "状态：已停止"
        lblStatus.SetFont("cGray")
        A_IconTip := "连按空格：已停止"
        g.Title   := "连按空格"
    }
}

Fire(*) {
    global TAPKEY, presses, lblCount, g, ddlMode

    if (WinActive("ahk_id " g.Hwnd))     ; 焦点在自己身上时不发
        return

    switch ddlMode.Value {
        case 1:                           ; 扫描码：空格 = sc039（游戏最通用）
            SendMode("Event")
            Send("{sc039 down}")
            Sleep(40)
            Send("{sc039 up}")
        case 2:                           ; 兼容：SendEvent + 按键保持 50ms
            SendMode("Event")
            SetKeyDelay(50, 50)
            Send("{" TAPKEY "}")
        case 3:                           ; 标准：SendInput
            SendMode("Input")
            Send("{" TAPKEY "}")
        case 4:                           ; 后台消息：直接发给活动窗口
            ControlSend("{" TAPKEY "}",, "A")
    }

    presses += 1
    lblCount.Text := "已按次数：" presses
}

RestartAsAdmin(*) {
    if (A_IsAdmin) {
        MsgBox("当前已经是管理员权限，不用重启。", "连按空格")
        return
    }
    try {
        Run('*RunAs "' A_AhkPath '" "' A_ScriptFullPath '"')
        ExitApp()
    } catch {
        MsgBox("管理员授权被取消，程序保持当前权限运行。", "连按空格")
    }
}
