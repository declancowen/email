import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Hyperbox.Ui

// The mail panel (artboards on the Sidebar page; cowen's sidebar): the search field while a search
// is open, the views and labels of the account choice, the accounts, and the other apps at its
// foot. Search and Compose are on the tab strip's line above it (Main.qml), or in its own
// top row in a narrow window. All accounts: the Unified Inbox, Starred, Sent, Drafts, the Outbox while it has
// mail, Scheduled while mail waits for its time (Send later), and each account's folders in a
// group. One account: its mailboxes, then its folders.
//     Sidebar {
//         accounts: [{ id: 1, name: "Gmail", tone: 1, address: "you@example.com", new: 2, open: true,
//                      rows: [{ key: "inbox", folder: "", label: "Inbox", icon: "inbox", depth: 0, count: 2 }, …] }]
//         selectedAccount: -1; selectedKey: "inbox"
//         onMailboxActivated: (account, key, folder) => …
//     }
// One number per account (notifications.md "Where the count shows"): on its Inbox. Drafts and
// folders show no number: a folder with unread mail shows its name in weight 600.
T.Pane {
    id: root

    // [{ id, name, tone, address, new, rows, open, health, healthText }]; `rows` as `Mailboxes.json`.
    property var accounts: []
    // The selected mailbox: the account (-1 for all accounts), the key (`inbox`, `starred`, `sent`,
    // `drafts`, `outbox`, `scheduled`, `archive`, `spam`, `trash`), or a folder name. The account is also the
    // account choice that the rail shows.
    property real selectedAccount: -1
    property string selectedKey: "inbox"
    property string selectedFolder: ""
    // The Unified Inbox's new mail (the total of the accounts'), and the Outbox ({ count, failed,
    // scheduled }: `scheduled` counts the mail that waits for its time).
    property int unified: 0
    property var outbox: ({ count: 0, failed: false, scheduled: 0 })
    // One account only (S8): its mailboxes are the panel, and "Unified Inbox" never shows.
    readonly property bool single: accounts.length === 1
    // The narrow window's first page (S10): the panel fills the space beside the rail.
    property bool fill: false
    property int leadingInset: 4
    property bool contextEnabled: true
    // The panel sits on the window's ground (cowen): never an island of its own.
    readonly property bool island: false
    readonly property int islandGap: 0

    // The account the panel shows, or null for all accounts.
    readonly property var account: single ? accounts[0] : accounts.find(a => a.id === selectedAccount) ?? null
    // Kept for the shell's menu check: the folders are in the panel now, with no menu.
    readonly property bool folderMenuOpen: tabMenu.visible

    // The macOS window buttons' room at the panel's top, in a narrow window (no tab strip).
    property real buttonsRoom: 0
    // The list's search field shows here, in `searchSlot`, while a search is open.
    property bool hostsSearch: false
    property bool searchOpen: false
    // The shell supplies the same reversible motion as its sidebar. Keep intent separate so
    // the field can take focus while opening and stops taking input as soon as it closes.
    property real searchProgress: searchOpen ? 1 : 0
    readonly property Item searchSlot: searchPlace
    // The app on screen: Calendar, else Mail; Settings is open.
    property bool calendar: false
    property bool settingsCurrent: false
    // An update waits for the person: a dot on More, and its words for the tooltip.
    property string moreNote: ""

    signal composeClicked()
    signal mailboxActivated(real account, string key, string folder)
    signal accountToggled(int index, bool open)
    // The account choice (Accounts): -1 for all accounts, else an index in `accounts`.
    signal scopeRequested(int index)
    property bool tabsAvailable: false
    signal newWorkspaceTabRequested(string kind)
    signal newTabRequested(real account, string key, string folder, string title, string icon)
    signal searchRequested()
    signal calendarRequested()
    signal settingsRequested()
    signal addAccountRequested()
    signal moreRequested(Item button)

    // The mailbox list's one Tab stop takes the focus (F6).
    function focusCurrent(reason = Qt.TabFocusReason) {
        tabEntry?.forceActiveFocus(reason)
    }
    function focusDestination(reason = Qt.TabFocusReason) { focusCurrent(reason) }
    // An open label can be hidden in Settings or opened from search while hidden. The first
    // visible mailbox then remains the sidebar's Tab/F6 destination.
    readonly property var tabEntry: {
        const rows = entries(scroll.contentItem)
        return rows.find(item => item.current) ?? rows[0] ?? null
    }

    implicitWidth: Theme.sidebarWidth
    Layout.preferredWidth: fill ? -1 : Theme.sidebarWidth
    Layout.fillWidth: fill
    Layout.fillHeight: true
    padding: 0
    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Mailboxes")

    background: Item {
        Rectangle {
            anchors { fill: parent; topMargin: root.islandGap; bottomMargin: root.islandGap; rightMargin: root.islandGap }
            radius: root.island ? Theme.radiusMd : 0
            color: root.island ? Theme.island : Theme.navGround
        }
        Separator {
            visible: !Theme.islands && !root.fill
            vertical: true
            anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
        }
    }

    function isSelected(account, key, folder) {
        return selectedAccount === account && selectedFolder === folder && (folder !== "" || selectedKey === key)
    }

    // The visible rows under `item`, top to bottom.
    function entries(item) {
        const items = []
        const collect = item => {
            for (const child of item.children) {
                if (child instanceof SidebarItem && child.visible) items.push(child)
                else collect(child)
            }
        }
        collect(item)
        return items
    }

    // Up and Down move the focus between the rows; Home and End go to the first and last.
    function moveFocus(from, step) {
        const items = entries(scroll.contentItem)
        const i = items.indexOf(from)
        const next = step === -Infinity ? 0 : step === Infinity ? items.length - 1 : i + step
        if (next >= 0 && next < items.length) items[next].forceActiveFocus(Qt.TabFocusReason)
    }

    // The mailbox list is one Tab stop (roving): the current row. The arrows move inside it.
    component Entry: SidebarItem {
        id: entry
        property var tabDestination: null
        TapHandler {
            enabled: root.tabsAvailable && entry.tabDestination !== null
            acceptedButtons: Qt.RightButton
            onTapped: point => {
                tabMenu.entry = entry
                tabMenu.popup(entry, point.position.x, point.position.y)
            }
        }
        readonly property bool tabStop: root.tabEntry === entry
        Layout.fillWidth: true
        onIsland: root.island
        focusPolicy: tabStop || activeFocus ? Qt.TabFocus : Qt.NoFocus
        Keys.onUpPressed: root.moveFocus(this, -1)
        Keys.onDownPressed: root.moveFocus(this, 1)
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Home) root.moveFocus(this, -Infinity)
            else if (event.key === Qt.Key_End) root.moveFocus(this, Infinity)
            else return
            event.accepted = true
        }
    }

    Menu {
        id: tabMenu
        property Item entry
        MenuItem {
            text: qsTr("Open in new tab")
            icon.name: "external"
            onTriggered: {
                const entry = tabMenu.entry
                const target = entry?.tabDestination
                if (target)
                    root.newTabRequested(target.account, target.key, target.folder, entry.text,
                        entry.label ? Format.labelTheme(entry.label).icon : entry.icon.name)
            }
        }
    }

    // The cowen mailbox icons: Drafts is a mail being written.
    function iconOf(row) { return row.key === "drafts" ? "mail-edit" : row.icon }

    // A section (the cowen sidebar): a caret and its title (12 px, 500, fg-subtle), its rows under
    // it; a click folds it.
    component Section: ColumnLayout {
        id: section
        property string title
        property bool open: true
        default property alias rows: sectionRows.data
        Layout.fillWidth: true
        Layout.bottomMargin: 12
        spacing: 4
        T.AbstractButton {
            id: sectionHead
            Layout.fillWidth: true
            implicitHeight: 20
            leftPadding: 8
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            onClicked: section.open = !section.open
            Accessible.name: section.title
            contentItem: RowLayout {
                spacing: 4
                Icon {
                    name: section.open ? "chevron-down" : "chevron-right"
                    size: 10
                    color: sectionHead.hovered ? Theme.fg : Theme.fgSubtle
                }
                Label {
                    Layout.fillWidth: true
                    style: Theme.text.labelSm
                    color: sectionHead.hovered ? Theme.fg : Theme.fgSubtle
                    text: section.title
                }
            }
        }
        ColumnLayout {
            id: sectionRows
            visible: section.open
            Layout.fillWidth: true
            spacing: 2
        }
    }

    // One account's mailboxes (S3).
    component AccountRows: ColumnLayout {
        id: group
        required property var accountData
        Layout.fillWidth: true
        spacing: 2

        Repeater {
            model: (group.accountData?.rows ?? []).filter(row => row.folder === "")
            delegate: Entry {
                required property var modelData
                icon.name: root.iconOf(modelData)
                text: modelData.label
                tabDestination: ({ account: group.accountData.id, key: modelData.key, folder: "" })
                current: root.isSelected(group.accountData.id, modelData.key, "")
                onClicked: root.mailboxActivated(group.accountData.id, modelData.key, "")
            }
        }
    }

    // Full paths distinguish equal leaf names. The user's saved order is flat, so each row
    // has the same inset even when a child is moved away from its parent.
    component FolderRows: ColumnLayout {
        id: folderRows
        required property var accountData
        // In an account group: 12 px in from its head.
        property bool grouped: false
        Layout.fillWidth: true
        spacing: 1
        Repeater {
            model: (folderRows.accountData?.rows ?? []).filter(row => row.folder !== "")
            delegate: Entry {
                required property var modelData
                label: modelData.folder
                tabDestination: ({ account: folderRows.accountData.id, key: "", folder: modelData.folder })
                text: modelData.folder
                depth: 0
                leftPadding: folderRows.grouped ? 22 : 8
                unread: modelData.count > 0
                current: root.isSelected(folderRows.accountData.id, "", modelData.folder)
                onClicked: root.mailboxActivated(folderRows.accountData.id, "", modelData.folder)
            }
        }
    }

    contentItem: ColumnLayout {
        opacity: root.island ? 1 : Theme.navOpacity
        spacing: 0

        // A narrow window has no tab strip: Search and Compose head the page.
        RowLayout {
            visible: root.fill
            Layout.fillWidth: true
            Layout.topMargin: root.buttonsRoom
            Layout.preferredHeight: 48
            Layout.rightMargin: 12
            spacing: 4
            Item { Layout.fillWidth: true }
            IconButton {
                size: "sm"
                onNav: true
                icon.name: "search"
                text: qsTr("Search mail")
                kbd: Keymap.hint("workspace.search")
                onClicked: root.searchRequested()
            }
            IconButton {
                size: "sm"
                onNav: true
                outlined: true
                enabled: root.contextEnabled
                icon.name: "pencil"
                text: qsTr("Compose")
                kbd: Keymap.hint("mail.compose")
                onClicked: root.composeClicked()
            }
        }

        // The list's search field (ListPane `searchHost`), while a search is open.
        Item {
            id: searchReveal
            objectName: "sidebarSearchReveal"
            readonly property real amount: root.hostsSearch ? Math.max(0, Math.min(1, root.searchProgress)) : 0
            visible: root.hostsSearch && (root.searchOpen || amount > 0)
            enabled: root.searchOpen
            clip: amount < 1
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Layout.topMargin: 8 * amount
            Layout.bottomMargin: 4 * amount
            implicitHeight: Math.round(Theme.controlMd * amount)
            Item {
                id: searchPlace
                anchors { left: parent.left; right: parent.right }
                height: Theme.controlMd
                y: parent.height - height
                opacity: searchReveal.amount
            }
        }

        // .hb-sidebar__scroll: padding 0 8px 8px, with a 24 px fade at its bottom edge.
        Flickable {
            id: scroll
            enabled: root.contextEnabled
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: column.implicitHeight + 16
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: false

            WheelScroller { flickable: scroll }

            Rectangle {
                id: fadeEdge
                parent: scroll
                visible: scroll.contentHeight > scroll.height && !scroll.atYEnd
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 24
                z: 1
                readonly property color ground: root.island ? Theme.island : Theme.navGround
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(fadeEdge.ground, 0) }
                    GradientStop { position: 1; color: fadeEdge.ground }
                }
            }

            ColumnLayout {
                id: column
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: root.leadingInset; leftMargin: 8; rightMargin: 8 }
                spacing: 0

                // The views (cowen): always open, with no head. All accounts: the Unified Inbox,
                // Starred, Drafts and Sent across the accounts; one account: its mailboxes.
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 12
                    spacing: 2
                    Repeater {
                        model: root.account ? [] : [
                            { key: "inbox", label: qsTr("Unified Inbox"), icon: "inbox" },
                            { key: "starred", label: qsTr("Starred"), icon: "star" },
                            { key: "drafts", label: qsTr("Drafts"), icon: "mail-edit" },
                            { key: "sent", label: qsTr("Sent"), icon: "send" }
                        ]
                        delegate: Entry {
                            required property var modelData
                            icon.name: modelData.icon
                            text: modelData.label
                            tabDestination: ({ account: -1, key: modelData.key, folder: "" })
                            current: root.isSelected(-1, modelData.key, "")
                            onClicked: root.mailboxActivated(-1, modelData.key, "")
                        }
                    }
                    AccountRows {
                        visible: root.account !== null
                        accountData: root.account
                    }
                    // The Outbox while it has mail, Scheduled while mail waits for its time.
                    Entry {
                        visible: root.outbox.count > 0
                        icon.name: "clock"
                        text: qsTr("Outbox")
                        count: root.outbox.count
                        countDanger: root.outbox.failed
                        tabDestination: ({ account: root.account?.id ?? -1, key: "outbox", folder: "" })
                        current: root.selectedKey === "outbox"
                        onClicked: root.mailboxActivated(root.account ? root.selectedAccount : -1, "outbox", "")
                    }
                    Entry {
                        visible: (root.outbox.scheduled ?? 0) > 0
                        icon.name: "calendar"
                        text: qsTr("Scheduled")
                        count: root.outbox.scheduled ?? 0
                        tabDestination: ({ account: root.account?.id ?? -1, key: "scheduled", folder: "" })
                        current: root.selectedKey === "scheduled"
                        onClicked: root.mailboxActivated(root.account ? root.selectedAccount : -1, "scheduled", "")
                    }
                }

                Section {
                    title: qsTr("Labels")
                    visible: root.account ? (root.account.rows ?? []).some(row => row.folder !== "")
                        : root.accounts.some(a => a.rows.some(row => row.folder !== ""))
                    // One account: its labels, with full paths and the saved sidebar order.
                    FolderRows {
                        visible: root.account !== null
                        accountData: root.account
                    }
                    // All accounts: each account's labels in a group that opens and closes (S11).
                    // A count, not the accounts: the shell builds `accounts` again on each toggle and
                    // each new mail, and a list model would make every group again, in its end state,
                    // with no motion.
                    Repeater {
                        id: groups
                        model: root.account ? 0 : root.accounts.length
                        delegate: SidebarGroup {
                            id: accountGroup
                            required property int index
                            readonly property var modelData: root.accounts[index] ?? { rows: [] }
                            readonly property var folders: modelData.rows.filter(row => row.folder !== "")
                            visible: folders.length > 0
                            previous: index > 0 ? groups.itemAt(index - 1) : null
                            flickable: scroll
                            onIsland: root.island
                            animate: root.visible
                            text: modelData.name
                            tone: modelData.tone
                            iconPath: modelData.iconPath ?? ""
                            letter: modelData.letter ?? ""
                            avatar: modelData.avatar ?? ""
                            open: modelData.open ?? false
                            onToggled: (open, all) => {
                                if (!all) return root.accountToggled(index, open)
                                for (let i = 0; i < root.accounts.length; i++) root.accountToggled(i, open)
                            }
                            sourceComponent: FolderRows { accountData: accountGroup.modelData; grouped: true }
                        }
                    }
                }

                // The accounts: all of them (the Unified Inbox) or one, its count or its problem.
                // A count model: the shell builds `accounts` again on each new mail.
                Section {
                    title: qsTr("Accounts")
                    Entry {
                        visible: !root.single
                        objectName: "sidebarAllAccounts"
                        tabDestination: ({ account: -1, key: "inbox", folder: "" })
                        icon.name: "layers"
                        text: qsTr("All accounts")
                        count: root.unified
                        scope: root.account === null
                        onClicked: root.scopeRequested(-1)
                    }
                    Repeater {
                        model: root.accounts.length
                        delegate: Entry {
                            required property int index
                            readonly property var accountData: root.accounts[index] ?? ({})
                            tone: Math.max(1, accountData.tone ?? 1)
                            letter: accountData.letter ?? ""
                            iconPath: accountData.iconPath ?? ""
                            avatar: accountData.avatar ?? ""
                            text: accountData.name ?? ""
                            count: accountData.health ? 0 : accountData.new ?? 0
                            health: accountData.health ?? ""
                            healthText: accountData.healthText ?? ""
                            scope: root.account?.id === accountData.id
                            tabDestination: ({ account: accountData.id, key: "inbox", folder: "" })
                            onClicked: root.scopeRequested(index)
                        }
                    }
                    Entry {
                        objectName: "sidebarAddAccount"
                        icon.name: "plus"
                        text: qsTr("Add account")
                        onClicked: root.addAccountRequested()
                    }
                }
            }
        }

        AppSwitchRows {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Layout.bottomMargin: 8
            calendar: root.calendar
            tabsAvailable: root.tabsAvailable
            onNewWorkspaceTabRequested: kind => root.newWorkspaceTabRequested(kind)
            settingsCurrent: root.settingsCurrent
            moreNote: root.moreNote
            onIsland: root.island
            onCalendarRequested: root.calendarRequested()
            onSettingsRequested: root.settingsRequested()
            onMoreRequested: button => root.moreRequested(button)
        }
    }
}
