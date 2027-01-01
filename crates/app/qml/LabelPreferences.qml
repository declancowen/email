import QtCore
import QtQml
import Hyperbox

// One Main-owned preference store. Account + provider ID keeps equal names in different
// accounts independent and follows display-name updates. These choices affect the sidebar only.
QtObject {
    readonly property var hidden: readMap(file.hidden)
    readonly property var order: readMap(file.order)
    // Explicit JSON preserves arrays as arrays across Qt's QVariant/settings conversion.
    property Settings storage: Settings {
        id: file
        location: AppInfo.settingsFile
        category: "labels"
        property string hidden: "{}"
        property string order: "{}"
    }
    function readMap(text) {
        try {
            const value = JSON.parse(text)
            if (value && typeof value === "object" && !Array.isArray(value)) return value
        } catch (_) {}
        return {}
    }
    function saveHidden(value) { file.hidden = JSON.stringify(value); file.setValue("hidden", file.hidden) }
    function saveOrder(value) { file.order = JSON.stringify(value); file.setValue("order", file.order) }
    function sync() { file.sync() }

    function key(account, row) { return JSON.stringify([account, row.remoteId || row.folder]) }
    function isVisible(account, row) { return hidden?.[key(account, row)] !== true }
    function orderedRows(account) {
        const rows = (account?.rows ?? []).filter(row => row.folder !== "")
        const saved = order?.[String(account?.id)]
        if (!Array.isArray(saved)) return rows
        const rank = new Map(saved.map((id, index) => [id, index]))
        return rows.sort((a, b) => (rank.get(a.remoteId || a.folder) ?? saved.length)
            - (rank.get(b.remoteId || b.folder) ?? saved.length))
    }
    function sidebarRows(account) {
        return (account.rows ?? []).filter(row => row.folder === "")
            .concat(orderedRows(account).filter(row => isVisible(account.id, row)))
    }
    function setVisible(account, row, shown) {
        const next = Object.assign({}, hidden)
        if (shown) delete next[key(account, row)]
        else next[key(account, row)] = true
        saveHidden(next)
    }
    function move(account, row, offset) {
        const rows = orderedRows(account)
        const id = row.remoteId || row.folder
        const from = rows.findIndex(candidate => (candidate.remoteId || candidate.folder) === id)
        const to = from + offset
        if (from < 0 || to < 0 || to >= rows.length) return
        rows.splice(to, 0, rows.splice(from, 1)[0])
        saveOrder(Object.assign({}, order, { [String(account.id)]: rows.map(candidate => candidate.remoteId || candidate.folder) }))
    }
    function reset(account) {
        const next = {}
        for (const entry of Object.keys(hidden ?? {})) {
            try { if (JSON.parse(entry)[0] === account) continue } catch (_) {}
            next[entry] = hidden[entry]
        }
        saveHidden(next)
        const ordering = Object.assign({}, order)
        delete ordering[String(account)]
        saveOrder(ordering)
    }
}
