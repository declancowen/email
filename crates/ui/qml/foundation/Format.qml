pragma Singleton
import QtQuick
import Hyperbox.Ui

// Dates and sizes as people read them in mail: Format.mailTime(seconds), Format.size(bytes).
// Local time zone, and `locale` (the system locale unless set).
QtObject {
    // Captures and tests set en_GB: a 24-hour clock and day-month dates, as the approved screens.
    property var locale: Qt.locale()
    // A fixed "now" (ms) for the demo and captures; null uses the clock.
    property var now: null

    property bool relativeTimestamps: true
    property double clockMs: Date.now()
    readonly property Timer clock: Timer {
        interval: 60000
        repeat: true
        running: Format.now === null
        onTriggered: Format.clockMs = Date.now()
    }

    // Mail date groups use local calendar boundaries, including daylight-saving changes.
    readonly property var mailDayStarts: {
        const today = new Date(now ?? clockMs)
        const weekDay = (today.getDay() - (locale.firstDayOfWeek % 7) + 7) % 7
        const start = offset => new Date(today.getFullYear(), today.getMonth(), today.getDate() - offset).getTime() / 1000
        return [start(0), start(1), start(weekDay), start(weekDay + 7)]
    }
    function mailDateGroup(seconds) {
        if (seconds >= mailDayStarts[0]) return "today"
        if (seconds >= mailDayStarts[1]) return "yesterday"
        if (seconds >= mailDayStarts[2]) return "week"
        if (seconds >= mailDayStarts[3]) return "lastweek"
        return "earlier"
    }

    function displayTime(seconds) {
        const reference = now ?? clockMs
        return relativeTimestamps
            ? RelativeTime.format(seconds, Math.floor(reference / 1000), locale.name)
            : mailTime(seconds, reference)
    }

    function exactTime(seconds) {
        const date = new Date(seconds * 1000)
        const time = locale.timeFormat(Locale.LongFormat).replace(/t+/g, "").trim()
        return locale.toString(date, locale.dateFormat(Locale.LongFormat) + " " + time + " ttt")
    }

    // A Unix time (seconds) as a list row shows it (reading.md "Row dates"): today the time
    // ("09:41"), 1–6 days ago the weekday ("Mon"), 7 days or more this year the month and day
    // ("Nov 5"), another year with the year ("Nov 2, 2025"). `now` (ms) defaults to `Format.now`,
    // then to the clock.
    function mailTime(seconds, now) {
        const date = new Date(seconds * 1000)
        const today = new Date(now ?? this.now ?? Date.now())
        const days = Math.round((startOfDay(today) - startOfDay(date)) / 86400000)
        if (days <= 0)
            return date.toLocaleTimeString(locale, Locale.ShortFormat)
        if (days <= 6)
            return locale.dayName(date.getDay(), Locale.ShortFormat)
        return monthDay(date, date.getFullYear() !== today.getFullYear())
    }

    // "Nov 5" or "Nov 2, 2025", with the locale's month names. English reads month first in
    // every region (the approved screens, en_GB); other languages follow their long date's order.
    function monthDay(date, withYear) {
        const long = locale.dateFormat(Locale.LongFormat).replace(/d{3,}/g, "")
        const dayFirst = !locale.name.startsWith("en") && long.indexOf("d") >= 0 && long.indexOf("d") < long.indexOf("M")
        const format = dayFirst ? (withYear ? "d MMM yyyy" : "d MMM") : (withYear ? "MMM d, yyyy" : "MMM d")
        return locale.toString(date, format)
    }

    // A link as a tooltip shows it: in full up to 90 characters; longer ones (tracking links)
    // keep their first and last 40, with "…" between (as Geary).
    function link(url) {
        const text = url.toString()
        return text.length < 90 ? text : text.slice(0, 40) + "…" + text.slice(-40)
    }

    // A file name as a left-to-right row shows it. An Arabic or Hebrew name reads right to left
    // in its own isolate, and its extension stays on the right: "ملاحظات.txt", never
    // "txt.ملاحظات". Other names are as they are.
    function fileName(name) {
        const text = String(name ?? "")
        if (!/[\u0590-\u08ff\ufb1d-\ufdff\ufe70-\ufeff]/.test(text)) return text
        const dot = text.lastIndexOf(".")
        const base = dot > 0 ? text.slice(0, dot) : text
        return "\u200e\u2068" + base + "\u2069" + (dot > 0 ? text.slice(dot) : "")
    }

    // A local path as a `file:` URL, and back. A Windows path (`C:\x\a b.png`) becomes
    // `file:///C:/x/a%20b.png`; a plain "file://" + path breaks on a drive letter and escapes.
    function fileUrl(path) {
        let text = String(path)
        if (/^[A-Za-z]:[\\/]/.test(text)) text = "/" + text.replace(/\\/g, "/")
        return "file://" + text.split("/").map(p => encodeURIComponent(p).replace(/%3A/g, ":")).join("/")
    }
    function filePath(url) {
        const path = decodeURIComponent(String(url).replace(/^file:\/\//, ""))
        return /^\/[A-Za-z]:/.test(path) ? path.slice(1) : path
    }

    // A file size as "84 KB" (1 KB = 1024 bytes), with a no-break space before the unit.
    function size(bytes) {
        const units = ["B", "KB", "MB", "GB"]
        let value = bytes
        let unit = 0
        while (value >= 1024 && unit < units.length - 1) {
            value /= 1024
            unit += 1
        }
        const shown = unit === 0 || value >= 10 ? Math.round(value) : Math.round(value * 10) / 10
        return locale.toString(shown, "f", shown % 1 === 0 ? 0 : 1) + "\u00a0" + units[unit]
    }

    // An event's length as the event form shows it: "45 min", "1 hr", "1 hr 30 min".
    function eventLength(minutes) {
        const hours = Math.floor(minutes / 60), rest = minutes % 60
        if (hours === 0) return qsTr("%1 min").arg(rest)
        return rest === 0 ? qsTr("%1 hr").arg(hours) : qsTr("%1 hr %2 min").arg(hours).arg(rest)
    }

    // A certificate's date (`YYYY-MM-DD`) as the trust cards show it: "18 Nov 2026"; "" for
    // none (artboards SetupProton, FixBridgeCert).
    function certificateDate(text) {
        const parts = /^(\d{4})-(\d{2})-(\d{2})$/.exec(text ?? "")
        return parts ? locale.toString(new Date(+parts[1], +parts[2] - 1, +parts[3]), "d MMM yyyy") : ""
    }

    // A SHA-256 fingerprint (64 hex digits) as four lines of eight pairs: "B4:2E:91:…".
    function fingerprint(hex) {
        const pairs = String(hex).toUpperCase().match(/../g) ?? []
        const lines = []
        for (let i = 0; i < pairs.length; i += 8) lines.push(pairs.slice(i, i + 8).join(":"))
        return lines.join("\n")
    }

    // A send time to come (Send later), `seconds` after the epoch. `short`, for a list row and a
    // menu: "15:00" today, "Thu 08:00" in the next six days, else "Dec 12". Else words for a
    // sentence: "today at 15:00", "tomorrow at 08:00", "on Monday at 08:00", "on Dec 12 at 08:00".
    // `now` (ms) defaults to the clock, not to `Format.now`: the engine sends at wall time.
    function sendTime(seconds, short, now) {
        const date = new Date(seconds * 1000)
        const today = new Date(now ?? Date.now())
        const days = Math.round((startOfDay(date) - startOfDay(today)) / 86400000)
        const time = date.toLocaleTimeString(locale, Locale.ShortFormat)
        if (short)
            return days <= 0 ? time : days <= 6 ? locale.dayName(date.getDay(), Locale.ShortFormat) + " " + time
                : monthDay(date, date.getFullYear() !== today.getFullYear())
        return days <= 0 ? qsTr("today at %1").arg(time)
            : days === 1 ? qsTr("tomorrow at %1").arg(time)
            : days <= 6 ? qsTr("on %1 at %2").arg(locale.dayName(date.getDay(), Locale.LongFormat)).arg(time)
            : qsTr("on %1 at %2").arg(monthDay(date, date.getFullYear() !== today.getFullYear())).arg(time)
    }

    function startOfDay(date) {
        return new Date(date.getFullYear(), date.getMonth(), date.getDate()).getTime()
    }

    // A label's icon and color (the cowen labels): a known name (or the last part of a nested
    // one, "Work/Finance") has its own; any other a tag in a color that its name picks.
    readonly property var _labelThemes: ({
        blocked: { icon: "prohibit", l: 0.564, c: 0.117, h: 25 },
        bookings: { icon: "calendar-check", l: 0.570, c: 0.089, h: 263 },
        cowen: { icon: "building-2", l: 0.554, c: 0.041, h: 257 },
        devops: { icon: "terminal", l: 0.586, c: 0.084, h: 302 },
        finance: { icon: "landmark", l: 0.604, c: 0.069, h: 157 },
        gmail: { icon: "mail", l: 0.654, c: 0.084, h: 84 },
        invoices: { icon: "receipt", l: 0.598, c: 0.063, h: 187 },
        medical: { icon: "first-aid", l: 0.601, c: 0.098, h: 354 },
        orders: { icon: "package", l: 0.625, c: 0.090, h: 59 },
        property: { icon: "house", l: 0.599, c: 0.083, h: 130 },
        receipt: { icon: "receipt", l: 0.580, c: 0.056, h: 215 },
        receipts: { icon: "receipt", l: 0.580, c: 0.056, h: 215 },
        stays: { icon: "bed", l: 0.561, c: 0.088, h: 279 },
        travel: { icon: "plane", l: 0.578, c: 0.065, h: 241 },
        wedding: { icon: "heart", l: 0.595, c: 0.106, h: 324 },
        promotions: { icon: "tag", l: 0.625, c: 0.090, h: 59 },
        social: { icon: "users", l: 0.570, c: 0.089, h: 263 },
        updates: { icon: "bell", l: 0.598, c: 0.063, h: 187 },
        forums: { icon: "people", l: 0.586, c: 0.084, h: 302 },
    })
    readonly property var _labelHues: [[0.554, 0.041, 257], [0.570, 0.089, 263], [0.604, 0.069, 157], [0.625, 0.090, 59],
        [0.586, 0.084, 302], [0.598, 0.063, 187], [0.601, 0.098, 354], [0.578, 0.065, 241]]
    function labelTheme(name) {
        const key = (name ?? "").trim().toLowerCase()
        const known = _labelThemes[key] ?? _labelThemes[key.split("/").pop()]
        if (known) return { icon: known.icon, color: Oklch.color(known.l, known.c, known.h) }
        let hash = 0
        for (let i = 0; i < key.length; i++) hash = (hash * 31 + key.charCodeAt(i)) | 0
        const hue = _labelHues[Math.abs(hash) % _labelHues.length]
        return { icon: "tag", color: Oklch.color(hue[0], hue[1], hue[2]) }
    }
}
