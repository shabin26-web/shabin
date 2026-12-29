# Group Message Desk

Sends an announcement with pictures, or a custom message per client from Excel, to many WhatsApp groups. You confirm every message before it goes.

| File | Use |
|---|---|
| `GroupMessageDesk.html` | The app. Double-click to open it in Chrome or Edge. Works offline. |
| `MessageList.xlsx` | Sample list. Replace the rows with your own groups. |
| `WhatsAppHelper.ahk` | Opens each group in WhatsApp Desktop and pastes the message. Needs AutoHotkey v2. |

## Announcement with pictures

1. In the app, choose **Announcement**. Paste the group names, one per line, and save them as a group list to reuse.
2. Write the message once and add up to 5 JPG or PNG pictures. The text becomes the caption.
3. Untick any group to leave it out, then follow steps 4 to 7 below.

Pictures are not kept when the page is closed or refreshed. The app blocks sending until you add them again.

## Client messages from Excel

1. Fill in the Excel list, one row per group. The group name must match WhatsApp exactly. Save the file.
2. Open the app, load the file, and choose or write a format. `{Client}` is replaced by that row's Client value.
3. Fix any blocked rows in Excel and load the file again.
4. Choose **Save send file**.
5. Open WhatsApp Desktop, run `WhatsAppHelper.ahk`, and open the send file.
6. Press **F8**. Check the group name and message, then press **F9** to send and open the next group. **F10** skips, **Esc** stops.
7. In the app, choose **Read helper log** to update the sent marks. The log is saved beside the send file.

If you stop part way, open the same send file again. Groups already sent or skipped are left out.

**Delay:** after each send, the next group is prepared but F9 stays locked until the countdown ends. The default is 15 seconds plus a random extra of up to half. Change it in the helper window.

Without the helper, use **Copy group name**, **Copy message** and **Mark sent** in the app.

## Limits

- "Sent" means F9 was pressed. It does not confirm delivery.
- WhatsApp search opens the first match, so similar group names can open the wrong chat. Always check the name.
- If the search does not open, change `SEARCH_KEYS` at the top of the helper. If your PC is slow, raise the `WAIT_` values.
- The list stays in the browser on your PC until you choose **Clear all data**. Send files and logs hold client details, so delete them when finished. The helper also saves pictures in a `.pictures` folder beside the send file.
- WhatsApp does not allow automated or bulk messaging. Confirming each message and waiting between groups may lower the risk to your number but does not remove it.
- If you skip a group after its picture was pasted, close the picture preview in WhatsApp first.

## Changing the app

Edit `app.src.html`, then run `python build.py path/to/xlsx.mini.min.js`. The Excel reader is SheetJS 0.20.3 (Apache 2.0), from the npm package `@e965/xlsx`.
