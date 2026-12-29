# Group Message Desk

Sends an announcement with pictures, or a custom message per client from Excel, to many WhatsApp groups. You can confirm each message or send the whole list in one run.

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

## Client messages

1. In the app, choose **Client messages**. Choose **Type a new list**, or open your Excel file. The group name must match WhatsApp exactly.
2. Edit the table directly. **Add group** adds a row and **Add detail** adds a column such as VAT No. Click a detail in step 2 to put it in the message: `{Client}` is replaced by that row's Client value.
3. Fill in any blocked rows. **Save list to Excel** keeps a copy; edits in the app do not change your original file.
4. Choose **Save send file**.
5. Open WhatsApp Desktop, run `WhatsAppHelper.ahk`, and open the send file.
6. Press **F7** to send the whole list without stopping. Do not use the PC until it finishes. F7 pauses, **F10** skips, **Esc** stops.
   Or go one by one: press **F8**. Check the group name and message, then press **F9** to send and open the next group. **F10** skips.
7. In the app, choose **Read helper log** to update the sent marks. The log is saved beside the send file.

If you stop part way, open the same send file again. Groups already sent or skipped are left out.

**Search keyword:** add a column named `Search keyword` to search WhatsApp with a short word instead of the full group name. Keep the group name in `Group`, as shown at the top of the chat. The code before it, such as `C001-`, can be left out. The app blocks a keyword that also matches another group in your list, but it cannot see groups outside the list.

**Name check:** when sending the whole list, the helper reads the open chat's name from the top of the WhatsApp window and pastes nothing if it does not match `Group`. It tries the search 3 times, then leaves that group and carries on. The groups it could not find are listed at the end; correct their names or keywords and save a new send file, or open the same file again to retry them. After 3 failed groups in a row it pauses. If it fails on every group even though the right chat is open, your WhatsApp does not give the name. You can untick the check, but then a wrong match will be sent without warning.

**Delay:** each message shows for 1 to 1.5 seconds before it is sent, or before F9 unlocks when going one by one. Change **Seconds between groups** in the helper window; 0 is the fastest.

**Speed:** the `WAIT_` settings at the top of the helper are in milliseconds. If captions go missing, raise `WAIT_PICTURE`. If groups are missed, raise `WAIT_RESULT`.

Without the helper, use **Copy group name**, **Copy message** and **Mark sent** in the app.

## Limits

- "Sent" means the helper pressed Enter. It does not confirm delivery.
- WhatsApp search opens the first match, so similar group names can open the wrong chat. Always check the name.
- If the search does not open, change `SEARCH_KEYS` at the top of the helper. If your PC is slow, raise the `WAIT_` values.
- The list stays in the browser on your PC until you choose **Clear all data**. Send files and logs hold client details, so delete them when finished. The helper also saves pictures in a `.pictures` folder beside the send file.
- WhatsApp does not allow automated or bulk messaging. Sending the whole list unattended carries more risk of a ban. Going one by one may lower the risk to your number but does not remove it.
- If you skip a group after its picture was pasted, close the picture preview in WhatsApp first.

## Changing the app

Edit `app.src.html`, then run `python build.py path/to/xlsx.mini.min.js`. The Excel reader is SheetJS 0.20.3 (Apache 2.0), from the npm package `@e965/xlsx`.
