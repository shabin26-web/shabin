#Requires AutoHotkey v2.0
#SingleInstance Force
; Opens each group from a send file and pastes its message.
; Nothing is sent until you check the chat and press F9.
;   F8  open the group and paste (or try again)
;   F9  send, then prepare the next group
;   F10 skip this group
;   Esc stop

; ---- Settings: adjust these if WhatsApp behaves differently on your PC ----
SEARCH_KEYS := "^!/"     ; same search shortcut as the old script. Try "^f" if it does not work
WAIT_SEARCH := 500       ; after opening the search box (milliseconds)
WAIT_RESULT := 1200      ; for the search results to load
WAIT_CHAT   := 900       ; for the chat to open
WAIT_SEND   := 900       ; after sending, before the next group
; ---------------------------------------------------------------------------

queue := [], pos := 0, pasted := false, busy := false, logPath := ""

ui := Gui("+AlwaysOnTop", "Group Message Helper")
ui.SetFont("s10", "Segoe UI")
btnOpen := ui.AddButton("w130", "Open send file")
btnOpen.OnEvent("Click", (*) => OpenQueue())
lblPos := ui.AddText("x+12 yp+6 w210", "No file open")
ui.SetFont("s12 bold")
lblGroup := ui.AddText("xm w360 r2", "")
ui.SetFont("s10 norm")
boxMsg := ui.AddEdit("xm w360 r9 ReadOnly", "")
lblState := ui.AddText("xm w360 r3", "Open the file you saved from Group Message Desk.")
ui.AddText("xm w360", "F8 open and paste    F9 send    F10 skip    Esc stop")
ui.OnEvent("Close", (*) => ExitApp())
ui.Show("x20 y20 NoActivate")
if A_Args.Length
    LoadQueue(A_Args[1])

Esc::ExitApp
#HotIf queue.Length > 0
F8::Prepare()
F9::SendCurrent()
F10::SkipCurrent()
#HotIf

OpenQueue() {
    ui.Opt("+OwnDialogs")
    path := FileSelect(1, , "Open send file", "Send file (*.tsv)")
    if path != ""
        LoadQueue(path)
}

LoadQueue(path) {
    global queue, pos, pasted, logPath
    if busy
        return
    queue := [], pos := 0, pasted := false, logPath := path ".log"
    lines := StrSplit(FileRead(path, "UTF-8"), "`n", "`r")
    head := StrSplit(lines[1], A_Tab)
    if head[1] != "#WAQ1" || head.Length < 2 {
        Say("This is not a send file.")
        return
    }
    done := Map()
    if FileExist(logPath)
        for line in StrSplit(FileRead(logPath, "UTF-8"), "`n", "`r") {
            f := StrSplit(line, A_Tab)
            if f.Length >= 3
                done[f[2]] := true
        }
    total := 0, items := []
    for i, line in lines {
        f := StrSplit(line, A_Tab)
        if i = 1 || f.Length != 3
            continue
        total++
        if !done.Has(f[1])
            items.Push({id: f[1], group: Unescape(f[2]), text: Unescape(f[3])})
    }
    if total != Integer(head[2]) {
        Say("The file is incomplete: " total " of " head[2] " messages found. Save it again.")
        return
    }
    queue := items
    Say(total " messages in file, " (total - items.Length) " already handled, " items.Length " to go. Press F8 to start.")
    Advance(false)
}

Unescape(s) {
    out := "", i := 1
    while i <= StrLen(s) {
        c := SubStr(s, i, 1)
        if c = "\" {
            i++
            n := SubStr(s, i, 1)
            c := n == "n" ? "`n" : n == "t" ? "`t" : n
        }
        out .= c
        i++
    }
    return out
}

Say(t) {
    lblState.Text := t
}

Advance(announce := true) {
    global pos, pasted, queue
    pasted := false
    pos++
    if pos > queue.Length {
        lblPos.Text := "Finished"
        lblGroup.Text := ""
        boxMsg.Value := ""
        Say("No messages left. In Group Message Desk, choose Read helper log and open:`n" logPath)
        queue := []
        return false
    }
    lblPos.Text := pos " of " queue.Length
    lblGroup.Text := StrReplace(queue[pos].group, "&", "&&")
    boxMsg.Value := StrReplace(queue[pos].text, "`n", "`r`n")
    if announce
        Say("Press F8 to open this group.")
    return true
}

FindWhatsApp() {
    for hwnd in WinGetList() {
        try {
            if RegExMatch(WinGetTitle(hwnd), "^(\(\d+\)\s*)?WhatsApp( Business| Beta)?$")
                return hwnd
        }
    }
    return 0
}

Focus(hwnd) {
    try {
        WinActivate(hwnd)
        return WinWaitActive(hwnd, , 2) != 0
    }
    return false
}

PasteText(hwnd, text) {
    A_Clipboard := ""
    A_Clipboard := text
    if !ClipWait(2) || !WinActive(hwnd)
        return false
    Send("^a")
    Sleep(80)
    Send("^v")
    return true
}

Prepare() {
    global busy, pasted
    if busy || pos < 1 || pos > queue.Length
        return
    busy := true
    pasted := false
    try pasted := OpenAndPaste(queue[pos])
    catch as e
        Say("Stopped: " e.Message)
    busy := false
}

OpenAndPaste(item) {
    hwnd := FindWhatsApp()
    if !hwnd || !Focus(hwnd) {
        Say("WhatsApp Desktop was not found. Open it, then press F8.")
        return false
    }
    Say("Opening the group. Do not type.")
    Send(SEARCH_KEYS)
    Sleep(WAIT_SEARCH)
    if !PasteText(hwnd, item.group)
        return Lost()
    Sleep(WAIT_RESULT)
    if !WinActive(hwnd)
        return Lost()
    Send("{Enter}")
    Sleep(WAIT_CHAT)
    if !PasteText(hwnd, item.text)
        return Lost()
    Say("CHECK the group name at the top of the chat and the message.`nCorrect: F9 to send. Wrong: clear the text, then F8 or F10.")
    return true
}

Lost() {
    Say("WhatsApp lost focus, so nothing was sent. Press F8 to try again.")
    return false
}

SendCurrent() {
    global busy, pasted
    if busy
        return
    if !pasted {
        Say("Nothing is ready to send. Press F8 first.")
        return
    }
    hwnd := FindWhatsApp()
    if !hwnd || !WinActive(hwnd) {
        Say("Click in the WhatsApp message box, check it, then press F9.")
        return
    }
    busy := true
    pasted := false
    Send("{Enter}")
    WriteLog("sent")
    Sleep(WAIT_SEND)
    more := Advance()
    busy := false
    if more
        Prepare()
}

SkipCurrent() {
    if busy || pos < 1 || pos > queue.Length
        return
    WriteLog("skipped")
    Advance()
}

WriteLog(status) {
    FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") "`t" queue[pos].id "`t" status "`t" StrReplace(queue[pos].group, "`n", " ") "`n", logPath, "UTF-8")
}
