pragma Singleton
import QtQuick

QtObject {
    property string preferredMode: "system"

    // The overlay itself may be visible while empty. Only a focused popup
    // should own Escape; passive tooltips must not block back navigation.
    function popupOwnsFocus(overlay, focusItem) {
        if (!overlay)
            return false
        for (let item = focusItem; item; item = item.parent) {
            if (item === overlay)
                return true
        }
        return false
    }

    // WhatsApp names the platform in its own empty state ("WhatsApp for
    // Windows"), so this application does the same rather than claiming Linux
    // everywhere.
    readonly property string platformName: {
        switch (Qt.platform.os) {
        case "windows": return qsTr("Windows")
        case "osx": return qsTr("Mac")
        default: return qsTr("Linux")
        }
    }

    readonly property string requestedMode: {
        const args = Qt.application.arguments
        for (let i = 0; i < args.length; ++i) {
            if (args[i] === "--theme" && i + 1 < args.length)
                return ["light", "dark", "system"].indexOf(args[i + 1]) >= 0 ? args[i + 1] : ""
            if (args[i].indexOf("--theme=") === 0) {
                const value = args[i].slice(8)
                return ["light", "dark", "system"].indexOf(value) >= 0 ? value : ""
            }
        }
        return ""
    }
    readonly property string mode: requestedMode || preferredMode
    readonly property bool dark: mode === "dark" || (mode === "system" && Application.styleHints.colorScheme === Qt.Dark)

    readonly property color brand: "#25D366"
    // Neutral system greys around one green. The primary is dark enough in the
    // light theme for white text on it, and bright enough in the dark theme to
    // be read as text itself, so its label colour flips with the theme.
    readonly property color primary: dark ? "#30D158" : "#0E7A42"
    readonly property color primaryText: dark ? "#06210F" : "#FFFFFF"
    readonly property color primaryContainer: dark ? "#17402A" : "#D8F0E1"
    // QML reserves onXxx names for signal handlers.
    readonly property color primaryContainerText: dark ? "#D6F5E3" : "#0A3D22"
    readonly property color navigation: dark ? "#242426" : "#F2F2F7"
    readonly property color navigationSelected: dark ? "#3A3A3C" : "#DCDCE1"
    readonly property color navigationHover: dark ? "#2F2F32" : "#E8E8ED"
    readonly property color navigationPressed: dark ? "#48484A" : "#D1D1D6"
    readonly property color surface: dark ? "#1C1C1E" : "#FFFFFF"
    readonly property color surfaceRaised: dark ? "#2C2C2E" : "#FFFFFF"
    readonly property color surfaceMuted: dark ? "#2C2C2E" : "#E9E9EB"
    readonly property color chatBackground: dark ? "#1C1C1E" : "#FFFFFF"
    readonly property color emptyBackground: dark ? "#1C1C1E" : "#FFFFFF"
    readonly property color composer: dark ? "#1C1C1E" : "#FFFFFF"
    readonly property color input: dark ? "#2C2C2E" : "#FFFFFF"
    readonly property color text: dark ? "#F2F2F7" : "#0A0A0A"
    readonly property color textMuted: dark ? "#A1A1A8" : "#5F5F64"
    // The small marks along a chat row - pinned, muted, and the rest. WhatsApp
    // Web draws these a shade lighter than its secondary text.
    readonly property color iconMuted: dark ? "#A1A1A8" : "#5F5F64"
    readonly property color unreadSeparator: dark ? "#2C2C2E" : "#E9E9EB"
    readonly property color unreadSeparatorBand: "transparent"
    readonly property color border: dark ? "#3A3A3C" : "#D1D1D6"
    readonly property color icon: dark ? "#C7C7CC" : "#48484A"
    readonly property color avatar: dark ? "#48484A" : "#D1D1D6"
    readonly property color avatarText: dark ? "#F2F2F7" : "#3A3A3C"
    readonly property color danger: dark ? "#FF8A84" : "#C50014"
    readonly property color dangerText: dark ? "#2B0503" : "#FFFFFF"
    readonly property color attachmentDocument: dark ? "#A78BFA" : "#7C4DFF"
    readonly property color documentPdf: "#D9003A"
    readonly property color attachmentMedia: dark ? "#60A5FA" : "#1677FF"
    readonly property color attachmentCamera: dark ? "#FB7185" : "#F43F75"
    readonly property color attachmentAudio: dark ? "#FB923C" : "#F35A2C"
    readonly property color attachmentContact: dark ? "#38BDF8" : "#0284C7"
    readonly property color attachmentPoll: dark ? "#FBBF24" : "#D97706"
    readonly property color attachmentEvent: dark ? "#FB7185" : "#E11D48"
    readonly property color attachmentSticker: dark ? "#34D399" : "#059669"
    // Each writer's name in a group is in one of these, the same one every
    // time for the same person, so who said what can be followed at a glance.
    // The terminal client has the same list (senderColours) and picks the same
    // way. Every one reads at 4.5:1 or better on both bubbles.
    readonly property var senderColorsLight: ["#B5266B", "#0866B0", "#A84F00", "#6A3FB5", "#007457",
        "#B3261E", "#00718A", "#8A5A00", "#5B6B00", "#9C2FA8"]
    readonly property var senderColorsDark: ["#F07AB0", "#53A6F0", "#F0A04B", "#B49AF5", "#3DD6A3",
        "#F28B82", "#4DD0E1", "#E8C547", "#B5D33D", "#E18AEF"]
    // FNV-1a over the address, as Go's hash/fnv does over its bytes. Addresses
    // are ASCII, so its characters are its bytes.
    function senderColor(jid) {
        const text = String(jid || "")
        let hash = 0x811c9dc5
        for (let i = 0; i < text.length; ++i)
            hash = Math.imul(hash ^ text.charCodeAt(i), 0x01000193) >>> 0
        const colors = dark ? senderColorsDark : senderColorsLight
        return colors[hash % colors.length]
    }
    readonly property color incomingBubble: dark ? "#2C2C2E" : "#E9E9EB"
    // The reader's own bubble is one saturated green in both themes, so what is
    // drawn on it needs its own colours: Theme.text and Theme.textMuted follow
    // the window, not the bubble. White reads at 5.4:1 here, the muted tone at
    // 4.6:1, and the read mark at 3.8:1, which is enough for a graphic.
    readonly property color outgoingBubble: "#0E7A42"
    readonly property color outgoingText: "#FFFFFF"
    readonly property color outgoingTextMuted: "#D6F5E3"
    readonly property color outgoingLink: "#FFFFFF"
    readonly property color outgoingInset: "#0B6235"
    readonly property color outgoingReadReceipt: "#8FE3FF"
    readonly property color replyBackground: dark ? "#363638" : "#DCDCE1"
    // WhatsApp Web's `--icon-ack`, measured from the live client. It carries the
    // same value in both themes, which is why this one is not a light/dark pair.
    readonly property color readReceipt: "#007BFC"
    // The handle on a voice note: green until the recording has been listened
    // to, then blue. Each is at least 3:1 on the grey bubble, and the blue also
    // on a selected or pressed row, where readReceipt is not.
    readonly property color voiceUnplayed: primary
    readonly property color voicePlayed: dark ? "#4FC3F7" : "#0A6FC2"
    // A link inside a bubble is drawn a shade deeper than the accent green so it
    // stays legible on the outgoing bubble's pale fill.
    readonly property color link: dark ? "#30D158" : "#0B6E3B"
    // Chat-filter pills. The live client draws one hairline for every state and
    // marks the selected filter with the fill and a darker green label.
    readonly property color filterChipBorder: dark ? "#3B4A54" : "#33000000"
    readonly property color filterChipSelectedText: dark ? "#D6F5E3" : "#0A3D22"
    readonly property color selectedRow: dark ? "#3A3A3C" : "#DCDCE1"
    readonly property color hoverRow: dark ? "#2F2F32" : "#E8E8ED"
    readonly property color pressedRow: dark ? "#48484A" : "#D1D1D6"
    readonly property color scrollbarHandle: dark ? "#6C6C70" : "#8E8E93"
    readonly property color scrollbarHandleHover: dark ? "#A1A1A8" : "#6C6C70"
    // macOS has no Noto Color Emoji, and asking for a family that is missing
    // makes Qt walk every installed font before it falls back.
    readonly property string emojiFontFamily: Qt.platform.os === "osx" ? "Apple Color Emoji" : "Noto Color Emoji"

    // Controls, then cards and rows, then bubbles and dialogs.
    readonly property int radiusSmall: 6
    readonly property int radiusMedium: 10
    readonly property int radiusLarge: 18
    // Everything sits on a 4 px grid.
    readonly property int spacingSmall: 4
    readonly property int spacing: 8
    readonly property int spacingMedium: 12
    readonly property int spacingLarge: 16
    readonly property int spacingXLarge: 24
    // Fine print, secondary, controls, body, titles, page titles.
    readonly property int fontMeta: 11
    readonly property int fontSmall: 12
    readonly property int fontControl: 13
    readonly property int fontBody: 15
    readonly property int fontTitle: 17
    readonly property int fontLargeTitle: 22

    // Qt already maps Ctrl to Command and Alt to Option on macOS, so only the
    // words shown to the reader have to follow.
    readonly property bool mac: Qt.platform.os === "osx"
    readonly property string commandKey: mac ? "\u2318" : "Ctrl+"

    // Qt spells a local file as file:///path: three slashes, forward slashes
    // throughout, and the leading slash kept in front of a Windows drive
    // letter. Concatenating "file://" with a path produced file://C:\Users\...
    // on Windows, where C reads as a host name, so every cached image, avatar
    // and video failed to open.
    function fileUrl(path) {
        const value = String(path || "")
        if (!value)
            return ""
        // Two characters at least, so a "C:" drive letter is not read as a
        // URL scheme.
        if (/^[a-z][a-z0-9+.-]+:/i.test(value))
            return value
        const slashed = value.replace(/\\/g, "/")
        return slashed.charAt(0) === "/" ? "file://" + slashed : "file:///" + slashed
    }

    // The inverse: a dropped or chosen file arrives as a URL and the daemon
    // wants a path.
    function localPath(url) {
        const value = String(url || "")
        if (value.indexOf("file://") !== 0)
            return decodeURIComponent(value)
        const path = decodeURIComponent(value.substring("file://".length))
        return /^\/[A-Za-z]:/.test(path) ? path.substring(1) : path
    }

    function escapeHtml(value) {
        return String(value || "")
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;")
            .replace(/\"/g, "&quot;")
            .replace(/'/g, "&#39;")
    }

    function emojiMarkup(safe) {
        const atom = "(?:[\\uD83C-\\uDBFF][\\uDC00-\\uDFFF]|[\\u2600-\\u27BF])(?:\\uFE0F|\\uFE0E)?(?:\\uD83C[\\uDFFB-\\uDFFF])?"
        const flags = "(?:\\uD83C[\\uDDE6-\\uDDFF]){2}"
        const cluster = new RegExp("(" + flags + "|" + atom + "(?:\\u200D" + atom + ")*)", "g")
        return safe.replace(cluster, "<span style=\"font-family:'" + emojiFontFamily + "'\">$1</span>")
    }

    function richTextSegment(value) {
        return emojiMarkup(escapeHtml(value)).replace(/\n/g, "<br>")
    }

    function emojiRichText(value) {
        return richTextSegment(value)
    }

    // A quoted message is an excerpt, not a copy. Someone answering a long list
    // should see enough of it to know what they replied to, and the reply
    // itself should stay the size of a reply.
    //
    // The cap is applied to the text before it becomes rich text, because Qt
    // honours neither maximumLineCount nor elide once textFormat is RichText.
    readonly property int quotedExcerptLines: 5
    readonly property int quotedExcerptCharacters: 320
    function quotedExcerpt(value) {
        return excerpt(value, quotedExcerptLines, quotedExcerptCharacters)
    }

    // A message long enough to fill the window is shown as an excerpt with a
    // way to open it, so one wall of text cannot push the conversation around
    // it off the screen. The reader asks for the rest; nothing is hidden from
    // them, and the same cap is used whichever way the text runs.
    readonly property int bodyExcerptLines: 12
    readonly property int bodyExcerptCharacters: 700
    function bodyExcerpt(value) {
        return excerpt(value, bodyExcerptLines, bodyExcerptCharacters)
    }

    // Returns value unchanged when it already fits, so a caller can tell that
    // it was shortened by comparing the two.
    function excerpt(value, maximumLines, maximumCharacters) {
        const source = String(value === undefined || value === null ? "" : value)
        const lines = source.split("\n")
        let kept = lines.slice(0, maximumLines).join("\n")
        let trimmed = lines.length > maximumLines
        if (kept.length > maximumCharacters) {
            kept = kept.slice(0, maximumCharacters)
            trimmed = true
        }
        // A cut that lands mid-word reads as a typo, so step back to the last
        // break when one is close enough to the end to be the same word.
        if (trimmed) {
            const lastBreak = Math.max(kept.lastIndexOf(" "), kept.lastIndexOf("\n"))
            if (lastBreak > kept.length - 16 && lastBreak > 0)
                kept = kept.slice(0, lastBreak)
            kept = kept.replace(/\s+$/, "") + "\u2026"
        }
        return kept
    }

    // linkColor and underlined let a surface that is not the chat background
    // ask for readable links: a status is drawn on solid teal, where the chat
    // link green is close to invisible.
    function linkifiedLine(source, linkColor, underlined) {
        const urlPattern = /https?:\/\/[^\s<>\"']+/gi
        let rendered = ""
        let cursor = 0
        let match
        while ((match = urlPattern.exec(source)) !== null) {
            let url = match[0]
            let suffix = ""
            while (url.length > 0 && /[.,!?;:]/.test(url[url.length - 1])) {
                suffix = url[url.length - 1] + suffix
                url = url.slice(0, -1)
            }
            if (url.endsWith(")") && (url.match(/\)/g) || []).length > (url.match(/\(/g) || []).length) {
                suffix = ")" + suffix
                url = url.slice(0, -1)
            }
            rendered += richTextSegment(source.slice(cursor, match.index))
            const color = linkColor || link
            const decoration = underlined ? "underline" : "none"
            rendered += "<a href=\"" + escapeHtml(url) + "\" style=\"color:" + color + ";text-decoration:" + decoration + "\">" + richTextSegment(url) + "</a>"
            rendered += richTextSegment(suffix)
            cursor = match.index + match[0].length
        }
        return rendered + richTextSegment(source.slice(cursor))
    }

    function messageRichText(value, linkColor, underlined) {
        const lines = String(value || "").split("\n")
        const rendered = []
        for (let i = 0; i < lines.length; ++i) {
            const quoted = lines[i].startsWith("▎") || /^\s*>\s?/.test(lines[i])
            if (!quoted) {
                rendered.push(linkifiedLine(lines[i], linkColor, underlined) || "&nbsp;")
                continue
            }
            const content = lines[i].startsWith("▎")
                ? lines[i].slice(1).replace(/^\s/, "")
                : lines[i].replace(/^\s*>\s?/, "")
            rendered.push("<span style=\"color:" + (linkColor || primary) + "\">▎</span>&nbsp;"
                + (linkifiedLine(content, linkColor, underlined) || "&nbsp;"))
        }
        return rendered.join("<br>")
    }

    // Work on plain-text spans, never replace inside HTML or a link's href.
    function mentionParts(value, mentions) {
        const text = String(value || "")
        const names = {}
        for (const member of (mentions || [])) {
            if (/^[0-9]+@(s\.whatsapp\.net|lid)$/.test(member.jid || "") && member.name)
                names["@" + member.jid.split("@")[0]] = member
        }
        const pattern = /@[0-9]+/g
        // QML's JS engine does not support Unicode property escapes. A
        // conservative separator set handles Hebrew/Arabic names as well.
        const boundary = /[\s()[\]{},.!?;:'"“”‘’<>*~`+\-]/
        const result = []
        let cursor = 0, match
        while ((match = pattern.exec(text)) !== null) {
            const start = match.index, end = start + match[0].length
            if (!names[match[0]] || (start > 0 && !boundary.test(text[start - 1]))
                    || (end < text.length && !boundary.test(text[end])))
                continue
            // A numeric @ segment inside a URL is not a display-name slot.
            const prefix = text.slice(0, start).split(/\s/).pop()
            if (/https?:\/\//i.test(prefix))
                continue
            if (start > cursor) result.push({ text: text.slice(cursor, start), mention: false })
            const member = names[match[0]]
            result.push({ text: "@" + member.name, mention: true, jid: member.jid, name: member.name })
            cursor = end
        }
        if (cursor < text.length) result.push({ text: text.slice(cursor), mention: false })
        return result
    }

    function mentionDisplayText(value, mentions) {
        return mentionParts(value, mentions).map(part => part.text).join("")
    }

    function mentionRichText(value, mentions, focusedMention, linkColor, underlined) {
        let index = 0
        return mentionParts(value, mentions).map(part => {
            if (!part.mention) return messageRichText(part.text, linkColor, underlined)
            const decoration = index++ === focusedMention ? "underline" : "none"
            return "<a href=\"whatsappgo-mention:" + part.jid + "\" style=\"color:" + (linkColor || primary)
                + ";font-weight:600;text-decoration:" + decoration + "\">" + richTextSegment(part.text) + "</a>"
        }).join("")
    }

    function emojiClusterPattern() {
        const atom = "(?:[\\uD83C-\\uDBFF][\\uDC00-\\uDFFF]|[\\u2600-\\u27BF])(?:\\uFE0F|\\uFE0E)?(?:\\uD83C[\\uDFFB-\\uDFFF])?"
        const flags = "(?:\\uD83C[\\uDDE6-\\uDDFF]){2}"
        return new RegExp("(" + flags + "|" + atom + "(?:\\u200D" + atom + ")*)", "g")
    }

    function isEmojiOnly(value) {
        const compact = String(value || "").replace(/\s/g, "")
        if (!compact)
            return false
        return compact.replace(emojiClusterPattern(), "").length === 0
    }

    // How many emoji the message is, counting a flag or a joined sequence such
    // as a family as the single character a reader sees.
    function emojiCount(value) {
        const compact = String(value || "").replace(/\s/g, "")
        if (!compact)
            return 0
        const matches = compact.match(emojiClusterPattern())
        return matches ? matches.length : 0
    }
}
