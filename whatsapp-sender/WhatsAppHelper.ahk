#Requires AutoHotkey v2.0
#SingleInstance Force
; Opens each group from a send file and pastes its pictures and message.
;   F7  send the whole list to the end (press again to pause)
; Or one group at a time:
;   F8  open the group and paste (or try again)
;   F9  send, then prepare the next group
;   F10 skip this group
;   Esc stop

; ---- Settings: adjust these if WhatsApp behaves differently on your PC ----
SEARCH_KEYS := "^!/"     ; same search shortcut as the old script. Try "^f" if it does not work
DELAY_SECONDS := 1       ; wait before each send, can also be changed in the window. Up to half as much again is added
WAIT_SEARCH := 150       ; after opening the search box (milliseconds). It then waits until the box is ready
WAIT_RESULT := 600       ; for the search results to load
WAIT_CHAT   := 250       ; after the chat opens
WAIT_PICTURE := 1500     ; for the picture preview to open. Raise it if the caption goes missing
WAIT_SENT_PICTURE := 800 ; after sending pictures, before the next group
WAIT_SEND   := 400       ; after sending text, before the next group
; ---------------------------------------------------------------------------

nextAt := 0, auto := false, skipNow := false, lastName := "", itemsRead := 0, readError := "", notFound := false, searchBox := 0, pageWindow := 0
pics := [], retry := false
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
lblState := ui.AddText("xm w360 r5", "Open the file you saved from Group Message Desk.")
ui.AddText("xm w360", "F7 send all   F8 open, paste   F9 send   F10 skip   Esc stop")
ui.AddText("xm w170", "Seconds between groups")
boxDelay := ui.AddEdit("x+4 yp-3 w60 Number Limit3")
ui.AddUpDown("Range0-600", DELAY_SECONDS)
lblWait := ui.AddText("x+10 yp+3 w112", "")
btnAuto := ui.AddButton("xm w200 h32", "Send whole list (F7)")
btnAuto.OnEvent("Click", (*) => ToggleAuto())
chkName := ui.AddCheckbox("xm w360 Checked", "Stop if the open chat's name does not match the group")
ui.OnEvent("Close", (*) => ExitApp())
ui.Show("x20 y20 NoActivate")
if A_Args.Length
    LoadQueue(A_Args[1])

Esc::ExitApp
#HotIf queue.Length > 0
F7::ToggleAuto()
F8::ManualPrepare()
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
    global queue, pos, pasted, logPath, pics, retry
    if busy || auto
        return
    loop files path
        path := A_LoopFileFullPath
    queue := [], pos := 0, pasted := false, logPath := path ".log", pics := [], retry := false
    lines := StrSplit(FileRead(path, "UTF-8"), "`n", "`r")
    head := StrSplit(lines[1], A_Tab)
    if !(head[1] = "#WAQ1" && head.Length = 2 || (head[1] = "#WAQ2" || head[1] = "#WAQ3") && head.Length = 3) {
        Say("This is not a send file.")
        return
    }
    done := Map()
    if FileExist(logPath)
        for line in StrSplit(FileRead(logPath, "UTF-8"), "`n", "`r") {
            f := StrSplit(line, A_Tab)
            if f.Length >= 3 && (f[3] = "sent" || f[3] = "skipped")
                done[f[2]] := true
        }
    total := 0, items := []
    for i, line in lines {
        f := StrSplit(line, A_Tab)
        if i = 1 || f.Length < 3
            continue
        if f[1] = "#FILE" {
            if !RegExMatch(f[2], "^\d+\.(png|jpg)$")
                continue
            DirCreate(path ".pictures")
            full := path ".pictures\" f[2]
            SaveBase64(f[3], full)
            pics.Push(full)
            continue
        }
        total++
        if !done.Has(f[1])
            items.Push({id: f[1], group: Unescape(f[2]), text: Unescape(f[3]), find: Unescape(f[f.Length > 3 ? 4 : 2])})
    }
    if total != Integer(head[2]) {
        Say("The file is incomplete: " total " of " head[2] " messages found. Save it again.")
        return
    }
    if head.Length = 3 && pics.Length != Integer(head[3]) {
        Say("The file is incomplete: a picture is missing. Save it again.")
        return
    }
    queue := items
    Say(total " messages, " pics.Length " pictures, " (total - items.Length) " already handled, " items.Length " to go. F7 sends all, F8 goes one by one.")
    Advance(false)
}

SaveBase64(text, path) {
    size := 0
    if !DllCall("crypt32\CryptStringToBinaryW", "str", text, "uint", 0, "uint", 1, "ptr", 0, "uint*", &size, "ptr", 0, "ptr", 0)
        throw Error("A picture in the send file is damaged. Save it again.")
    data := Buffer(size)
    DllCall("crypt32\CryptStringToBinaryW", "str", text, "uint", 0, "uint", 1, "ptr", data, "uint*", &size, "ptr", 0, "ptr", 0)
    f := FileOpen(path, "w")
    f.RawWrite(data, size)
    f.Close()
}

; Puts files on the clipboard, the same as copying them in File Explorer
CopyFiles(files) {
    list := ""
    for p in files
        list .= p "|"
    chars := StrLen(list) + 1
    mem := DllCall("GlobalAlloc", "uint", 0x42, "uptr", 20 + chars * 2, "ptr")
    ptr := DllCall("GlobalLock", "ptr", mem, "ptr")
    NumPut("uint", 20, ptr, 0)
    NumPut("int", 1, ptr, 16)
    StrPut(list, ptr + 20, chars, "UTF-16")
    loop chars
        if NumGet(ptr, 18 + A_Index * 2, "ushort") = 124   ; "|" cannot be in a Windows path
            NumPut("ushort", 0, ptr, 18 + A_Index * 2)
    DllCall("GlobalUnlock", "ptr", mem)
    opened := false
    loop 20 {
        if opened := DllCall("OpenClipboard", "ptr", A_ScriptHwnd)
            break
        Sleep(50)
    }
    if !opened {
        DllCall("GlobalFree", "ptr", mem)
        return false
    }
    DllCall("EmptyClipboard")
    ok := DllCall("SetClipboardData", "uint", 15, "ptr", mem, "ptr") != 0
    DllCall("CloseClipboard")
    if !ok
        DllCall("GlobalFree", "ptr", mem)
    return ok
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

StartDelay() {
    global nextAt
    nextAt := A_TickCount + ReviewTime()
    ShowDelay()
    SetTimer(ShowDelay, 250)
}

SecondsLeft() {
    return Max(0, Ceil((nextAt - A_TickCount) / 1000))
}

ShowDelay() {
    left := queue.Length ? SecondsLeft() : 0
    lblWait.Text := left ? "Wait " left " s" : queue.Length ? "Ready to send" : ""
    if !left
        SetTimer(ShowDelay, 0)
}

Advance(announce := true) {
    global pos, pasted, queue, retry
    pasted := false
    retry := false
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

; Lists what WhatsApp shows on screen, through Windows UI Automation
; (the same way a screen reader does). Positions are measured from the top of the window.
ReadScreen(hwnd) {
    global itemsRead, readError, pageWindow
    static uia := 0, cond := 0, cache := 0
    items := [], itemsRead := 0, readError := ""
    try {
        if !cache {
            uia := ComObject("{ff48dba4-60ef-4201-aa87-54103eef594e}", "{30cbe57d-d9d0-452a-ab13-7ac5ac4825ee}")
            ComCall(21, uia, "ptr*", &cond)                 ; every element
            ComCall(20, uia, "ptr*", &request := 0)         ; read these in one go:
            for id in [30005, 30001, 30022, 30003]   ; name, position, off screen, type
                ComCall(3, request, "int", id)
            cache := request
        }
    } catch as e {
        readError := e.Message
        return items
    }
    WinGetPos(, &top, , , hwnd)
    roots := [hwnd]
    if pageWindow && WinExist(pageWindow)
        roots := [pageWindow]
    else try {
        for child in WinGetControlsHwnd(hwnd)   ; WhatsApp draws its page in an inner window
            if DllCall("IsWindowVisible", "ptr", child)
                roots.Push(child)
    }
    pageWindow := 0
    for root in roots {
        el := 0, list := 0, before := items.Length, hasSearch := false
        try {
            ComCall(6, uia, "ptr", root, "ptr*", &el)
            ComCall(8, el, "int", 7, "ptr", cond, "ptr", cache, "ptr*", &list)
            count := 0
            if list
                ComCall(3, list, "int*", &count)
            itemsRead += count
            loop count {
                item := 0
                ComCall(4, list, "int", A_Index - 1, "ptr*", &item)
                try {
                    box := Buffer(16, 0)
                    ComCall(75, item, "ptr", box)
                    y1 := NumGet(box, 4, "int"), y2 := NumGet(box, 12, "int")
                    hidden := 0, type := 0
                    try ComCall(70, item, "int*", &hidden)
                    try ComCall(53, item, "int*", &type)
                    if type = 50004 && !hidden
                        hasSearch := true
                    if !hidden && y2 > y1
                        items.Push({name: ReadName(item), value: type = 50004 ? ReadValue(item) : ""
                            , type: type, height: y2 - y1, y: (y1 + y2) / 2 - top, el: item})
                    else
                        ObjRelease(item)
                } catch
                    ObjRelease(item)
            }
        } catch as e
            readError := e.Message
        if list
            ObjRelease(list)
        if el
            ObjRelease(el)
        if hasSearch && items.Length - before > 20 {   ; the whole page is in here, no need to read the rest
            pageWindow := root
            break
        }
    }
    return items
}

ReadName(item) {
    ComCall(55, item, "ptr*", &b := 0)
    if !b
        return ""
    text := Trim(StrGet(b, "UTF-16"))
    DllCall("oleaut32\SysFreeString", "ptr", b)
    return text
}

; What has been typed in a text box
ReadValue(item) {
    data := Buffer(24, 0), text := ""
    try {
        ComCall(10, item, "int", 30045, "ptr", data)
        if NumGet(data, 0, "ushort") = 8 && NumGet(data, 8, "ptr")
            text := Trim(StrGet(NumGet(data, 8, "ptr"), "UTF-16"))
        DllCall("oleaut32\VariantClear", "ptr", data)
    }
    return text
}

FreeItems(items) {
    for item in items
        ObjRelease(item.el)
}

Unit(hwnd) {
    dpi := DllCall("GetDpiForWindow", "ptr", hwnd, "uint")
    return dpi ? dpi / 96 : 1
}

; Text in the chat header. The search box and results are lower down, so they are not counted.
HeaderTexts(hwnd) {
    u := Unit(hwnd), found := [], seen := Map(), items := ReadScreen(hwnd)
    best := FindSearchBox(items, u)
    for item in items
        if item.name != "" && !(best && Abs(item.y - best.y) <= best.height / 2) && item.height < 80 * u && item.y > 25 * u && item.y < 88 * u && !seen.Has(item.name)
            seen[item.name] := true, found.Push(item.name)
    FreeItems(items)
    return found
}

; The search box is the highest text box in the window.
FindSearchBox(items, u) {
    best := 0
    for item in items
        if item.type = 50004 && item.y < 160 * u && (!best || item.y < best.y)
            best := item
    return best
}

IsFocused(el) {
    focused := 0
    try ComCall(26, el, "int*", &focused)
    return focused != 0
}

SetFocusTo(el) {
    try return ComCall(3, el) = 0
    return false
}

; Keeps the search box found in a screen reading, so it need not be looked for each time
KeepSearchBox(best) {
    global searchBox
    if searchBox
        ObjRelease(searchBox)
    searchBox := best ? best.el : 0
    if searchBox
        ObjAddRef(searchBox)
}

FocusSearchBox(hwnd) {
    if searchBox && SetFocusTo(searchBox)
        return true
    items := ReadScreen(hwnd)
    KeepSearchBox(FindSearchBox(items, Unit(hwnd)))
    FreeItems(items)
    return searchBox && SetFocusTo(searchBox)
}

; Where is the cursor? "search" = in the search box, or the search word is showing there.
; "other" = somewhere else, such as the message box. "unknown" = no search box could be read.
SearchState(hwnd, word := "") {
    if searchBox && IsFocused(searchBox)
        return "search"
    items := ReadScreen(hwnd), u := Unit(hwnd), state := "unknown"
    best := FindSearchBox(items, u)
    KeepSearchBox(best)
    if best {
        state := IsFocused(best.el) ? "search" : "other"
        if word != "" && state = "other"
            for item in items
                if Abs(item.y - best.y) <= best.height / 2 && (Plain(item.name) = Plain(word) || Plain(item.value) = Plain(word))
                    state := "search"
    }
    FreeItems(items)
    return state
}

Plain(s) {
    s := RegExReplace(s, "[\x{200E}\x{200F}\x{202A}-\x{202E}\x{2066}-\x{2069}\x{FE0F}]")
    return StrLower(Trim(RegExReplace(s, "\s+", " ")))
}

ChatMatches(hwnd, group) {
    global lastName
    ; the name must stand alone, so "Group A" does not pass for "Group AB"
    want := "(*UCP)(?<!\w)\Q" StrReplace(Plain(group), "\E", "") "\E(?!\w)"
    ends := A_TickCount + 3000
    loop {
        lastName := ""
        for text in HeaderTexts(hwnd) {
            if RegExMatch(Plain(text), want)
                return true
            if StrLen(lastName) < 60
                lastName .= (lastName = "" ? "" : " | ") text
        }
        Sleep(100)
    } until A_TickCount > ends || !auto
    if lastName = ""
        lastName := "(nothing, " itemsRead " items read" (readError = "" ? "" : ", " readError) ")"
    return false
}

ToggleAuto() {
    global auto
    if auto {
        auto := false
        Say("Pausing.")
        return
    }
    if !busy
        SetTimer(AutoRun, -1)   ; separate thread, so F7 can pause while the list is being sent
}

AutoRun() {
    global auto, pasted, skipNow
    static asking := false
    if auto || busy || asking || !queue.Length
        return
    asking := true
    left := queue.Length - pos + 1
    answer := MsgBox("Send to " left " groups without asking each time?`n`nDo not use the PC until it finishes. F7 pauses, F10 skips, Esc stops.", "Send whole list", "OKCancel Icon? 262144")
    asking := false
    if answer != "OK" || busy || !queue.Length
        return
    auto := true, pasted := false, skipNow := false
    btnAuto.Text := "Pause (F7)"
    sent := 0, reason := "", missed := "", missedCount := 0, inARow := 0, began := A_TickCount
    while auto && queue.Length {
        Prepare()
        if !pasted {
            reason := lblState.Text
            if !auto || !notFound || inARow >= 2   ; three in a row means something else is wrong
                break
            inARow++, missedCount++
            missed .= (missed = "" ? "" : ", ") queue[pos].group
            WriteLog("not found")
            Advance()
            continue
        }
        inARow := 0
        ends := A_TickCount + ReviewTime()
        while auto && !skipNow && A_TickCount < ends {
            lblWait.Text := "Sending in " Ceil((ends - A_TickCount) / 1000) " s"
            Sleep(50)
        }
        if !auto {
            reason := "Paused before sending to " queue[pos].group ". Press F7 to continue."
            break
        }
        hwnd := FindWhatsApp()
        if !hwnd || !WinActive(hwnd) {
            reason := "Paused: WhatsApp lost focus. " queue[pos].group " was not sent. Press F7 to continue."
            break
        }
        if skipNow {
            skipNow := false
            if pics.Length {
                WriteLog("skipped")
                Advance()
                reason := "Skipped and paused. Close the picture preview in WhatsApp, then press F7 to continue."
                break
            }
            Send("^a{Delete}")
            WriteLog("skipped")
            Advance()
            continue
        }
        pasted := false
        Send("{Enter}")
        WriteLog("sent")
        sent++
        Sleep(pics.Length ? WAIT_SENT_PICTURE : WAIT_SEND)
        Advance()
    }
    auto := false
    btnAuto.Text := "Send whole list (F7)"
    lblWait.Text := ""
    SoundBeep(queue.Length ? 400 : 900, 300)
    if queue.Length
        Say(reason)
    else
        Say("Finished. " sent " sent" (sent ? ", about " Round((A_TickCount - began) / 1000 / (sent + missedCount)) " s each" : "") (missedCount ? ", " missedCount " NOT sent (group not found): " SubStr(missed, 1, 90) : "") ".`nIn the app, choose Read helper log and open:`n" logPath)
}

ReviewTime() {
    base := boxDelay.Value = "" ? DELAY_SECONDS : Integer(boxDelay.Value)
    return Max(300, Random(base * 1000, base * 1500))
}

ManualPrepare() {
    if !auto
        Prepare()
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
    global busy, pasted, retry
    if busy || pos < 1 || pos > queue.Length
        return
    if pics.Length && retry {
        retry := false
        Say("If a picture is still attached in WhatsApp, close its preview first. Then press F8 again.")
        pasted := false
        return
    }
    busy := true
    pasted := false
    try pasted := OpenAndPaste(queue[pos])
    catch as e
        Say("Stopped: " e.Message)
    busy := false
}

; When going one by one, you check the chat yourself, so an unreadable screen is allowed.
SearchReady(state) {
    return state = "search" || state = "unknown" && (!auto || !chkName.Value)
}

OpenAndPaste(item) {
    global lastName, notFound := false
    hwnd := FindWhatsApp()
    if !hwnd || !Focus(hwnd) {
        Say("WhatsApp Desktop was not found. Open it, then press F8.")
        return false
    }
    wasAuto := auto, tries := auto ? 3 : 1, opened := false
    loop tries {
        slower := A_Index * 2 - 1   ; try 1 is fast, later tries wait longer
        Say("Opening the group" (A_Index > 1 ? ", try " A_Index : "") ". Do not type.")
        if A_Index = 1 || !FocusSearchBox(hwnd)
            Send(SEARCH_KEYS)
        Sleep(WAIT_SEARCH * slower)
        if SearchState(hwnd) = "other" && FocusSearchBox(hwnd)
            Sleep(150)
        if !PasteText(hwnd, item.find)
            return Lost()
        Sleep(WAIT_RESULT * slower)
        if !WinActive(hwnd)
            return Lost()
        if !SearchReady(SearchState(hwnd, item.find)) {   ; Enter here could send the search word to the wrong group
            lastName := "(the search box did not open)"
            if WinActive(hwnd)
                Send("^a{Delete}")   ; take the search word out again
            Sleep(1000)
            continue
        }
        Send("{Enter}")
        if !wasAuto || !chkName.Value
            Sleep(900)   ; the chat is not checked, so give it time to open
        if !wasAuto || !chkName.Value || ChatMatches(hwnd, item.group) {
            Sleep(WAIT_CHAT)
            opened := true
            break
        }
        if !WinActive(hwnd)
            return Lost()
        if !auto
            break
    }
    if wasAuto && !auto {
        Say("Paused before sending to " item.group ". Press F7 to continue.")
        return false
    }
    if !opened {
        notFound := true
        Say(auto ? "Nothing pasted. Expected: " item.group "`nWhatsApp shows: " SubStr(StrReplace(lastName, "`n", " "), 1, 90) : "The search box did not open. Press F8 to try again.")
        return false
    }
    if pics.Length {
        if !CopyFiles(pics) || !WinActive(hwnd)
            return Lost()
        Send("^v")
        global retry := true
        Sleep(WAIT_PICTURE)
        if !WinActive(hwnd)
            return Lost()
    }
    if item.text != "" && !PasteText(hwnd, item.text)
        return Lost()
    Say("CHECK the group name, " (pics.Length ? "pictures and caption" : "and the message") ".`nCorrect: F9 to send. Wrong: " (pics.Length ? "close the preview" : "clear the text") ", then F8 or F10.")
    return true
}

Lost() {
    Say("WhatsApp lost focus, so nothing was sent. Press F8 to try again.")
    return false
}

SendCurrent() {
    global busy, pasted
    if busy || auto
        return
    if !pasted {
        Say("Nothing is ready to send. Press F8 first.")
        return
    }
    if SecondsLeft() {
        Say("Not sent. Wait " SecondsLeft() " more seconds, then press F9.")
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
    StartDelay()
    Sleep(pics.Length ? WAIT_SENT_PICTURE : WAIT_SEND)
    more := Advance()
    busy := false
    if more
        Prepare()
}

SkipCurrent() {
    global skipNow
    if auto {
        skipNow := true
        return
    }
    if busy || pos < 1 || pos > queue.Length
        return
    attached := pics.Length && retry
    WriteLog("skipped")
    if Advance() && attached
        Say("Skipped. Close the picture preview in WhatsApp, then press F8 for this group.")
}

WriteLog(status) {
    FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") "`t" queue[pos].id "`t" status "`t" StrReplace(queue[pos].group, "`n", " ") "`n", logPath, "UTF-8")
}
