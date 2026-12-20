import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Hyperbox.Ui

// The mail panel beside the app rail (artboards on the
// Sidebar page): a header that names the account choice, Compose, then the mailboxes and folders
// of that choice. All accounts: the Unified Inbox, Starred, Sent, Drafts, the Outbox while it has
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
    property bool contextEnabled: true
    // The panel sits on the window's ground (cowen): never an island of its own.
    readonly property bool island: false
    readonly property int islandGap: 0

    // The account the panel shows, or null for all accounts.
    readonly property var account: single ? accounts[0] : accounts.find(a => a.id === selectedAccount) ?? null
    // Kept for the shell's menu check: the folders are in the panel now, with no menu.
    readonly property bool folderMenuOpen: false

    // The macOS window buttons' room at the panel's top (the panel is at the window's left edge).
    property real buttonsRoom: 0
    // The app on screen: Calendar, else Mail; Settings is open.
    property bool calendar: false
    property bool settingsCurrent: false
    // An update waits for the person: a dot on More, and its words for the tooltip.
    property string moreNote: ""

    signal composeClicked()
    signal mailboxActivated(real account, string key, string folder)
    signal accountToggled(int index, bool open)
    // The account choice (the cowen header): -1 for all accounts, else an index in `accounts`.
    signal scopeRequested(int index)
    signal collapseRequested()
    signal searchRequested()
    signal calendarRequested()
    signal settingsRequested()
    signal addAccountRequested()
    signal moreRequested(Item button)

    // The mailbox list's one Tab stop takes the focus (F6), else Compose.
    function focusCurrent(reason = Qt.TabFocusReason) {
        const stop = entries(scroll.contentItem).find(item => item.tabStop)
        if (stop) stop.forceActiveFocus(reason)
        else compose.forceActiveFocus(reason)
    }
    function focusDestination(reason = Qt.TabFocusReason) { focusCurrent(reason) }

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
        readonly property bool tabStop: current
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

    // The cowen mailbox icons: Drafts is a mail being written.
    function iconOf(row) { return row.key === "drafts" ? "mail-edit" : row.icon }
    // The cowen sidebar's sections: the mailboxes you read, the labels, the other mail.
    readonly property var viewKeys: ["inbox", "starred"]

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

    // One account's mailboxes (S3): those of `keys`, or every mailbox not in `except`.
    component AccountRows: ColumnLayout {
        id: group
        required property var accountData
        property var keys: null
        property var except: []
        Layout.fillWidth: true
        spacing: 2

        Repeater {
            model: (group.accountData?.rows ?? []).filter(row => row.folder === ""
                && (group.keys ? group.keys.includes(row.key) : !group.except.includes(row.key)))
            delegate: Entry {
                required property var modelData
                icon.name: root.iconOf(modelData)
                text: modelData.label
                count: modelData.key === "inbox" && !group.accountData.health ? group.accountData.new ?? 0 : 0
                current: root.isSelected(group.accountData.id, modelData.key, "")
                onClicked: root.mailboxActivated(group.accountData.id, modelData.key, "")
            }
        }
    }

    // An account's folders, nested by path depth (Gmail categories first, as the store lists them).
    component FolderRows: ColumnLayout {
        id: folderRows
        required property var accountData
        // In a group: 12 px in from the head (22 px), a sub-folder 24 px more.
        property bool grouped: false
        Layout.fillWidth: true
        spacing: 1
        Repeater {
            model: (folderRows.accountData?.rows ?? []).filter(row => row.folder !== "")
            delegate: Entry {
                required property var modelData
                label: modelData.folder
                text: modelData.label
                depth: Math.min(modelData.depth, 2)
                leftPadding: folderRows.grouped ? 22 + 20 * depth : [8, 24, 40][depth]
                unread: modelData.count > 0
                current: root.isSelected(folderRows.accountData.id, "", modelData.folder)
                onClicked: root.mailboxActivated(folderRows.accountData.id, "", modelData.folder)
            }
        }
    }

    // The account name's flight to the list (AppShell): how much of the header keeps its space,
    // 0 to 1, and the title hidden while its copy flies. Its parts, for the flight's places.
    property real headerReveal: 1
    property bool titleHidden: false
    readonly property Item titleMark: panelMark
    readonly property Item titleLabel: panelTitle

    contentItem: ColumnLayout {
        opacity: root.island ? 1 : Theme.navOpacity
        spacing: 0

        // The cowen header (48 px, 12 px in, under the window buttons' room): the account (its
        // mark, its name and address; a click lists the accounts), then Collapse and Compose.
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 12
            Layout.topMargin: root.buttonsRoom * root.headerReveal
            Layout.preferredHeight: 48 * root.headerReveal
            clip: root.headerReveal < 1
            spacing: 2
            T.AbstractButton {
                id: accountButton
                objectName: "sidebarAccount"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.rightMargin: 6
                implicitHeight: 40
                leftPadding: 4
                rightPadding: 4
                hoverEnabled: true
                enabled: root.contextEnabled && !root.single
                opacity: root.titleHidden ? 0 : 1
                Accessible.name: qsTr("Account: %1").arg(panelTitle.text)
                onClicked: accountMenu.popup(accountButton, 0, accountButton.height + 4)
                background: Rectangle {
                    radius: Theme.radiusMd
                    color: accountButton.down ? Theme.navPressed : accountButton.hovered ? Theme.navHover : "transparent"
                    FocusRing { visible: accountButton.visualFocus; radius: Theme.radiusMd }
                }
                contentItem: RowLayout {
                    spacing: 12
                    AccountMark {
                        id: panelMark
                        visible: root.account !== null
                        tone: root.account?.tone ?? 1
                        glyph: (root.account?.letter ?? "") !== ""
                        iconPath: root.account?.iconPath ?? ""
                        letter: root.account?.letter ?? ""
                        avatar: root.account?.avatar ?? ""
                    }
                    Rectangle {
                        visible: root.account === null
                        implicitWidth: 28
                        implicitHeight: 28
                        radius: 14
                        color: Theme.surfaceRaised
                        border.color: Theme.line
                        Icon { anchors.centerIn: parent; name: "layers"; size: 14; color: Theme.fg }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 0
                        Label {
                            id: panelTitle
                            objectName: "panelTitle"
                            Layout.fillWidth: true
                            style: Theme.text.labelSm
                            font.weight: 600
                            color: Theme.fg
                            elide: Text.ElideRight
                            text: root.account ? root.account.name : qsTr("All accounts")
                        }
                        Label {
                            Layout.fillWidth: true
                            style: Theme.text.caption
                            font.pixelSize: 11
                            color: root.account?.health ? Theme.danger : Theme.fgSubtle
                            elide: Text.ElideRight
                            text: root.account ? (root.account.health ? root.account.healthText : root.account.address ?? "")
                                : root.accounts.map(a => a.name).join(", ")
                        }
                    }
                }
            }
            IconButton {
                objectName: "sidebarCollapse"
                visible: !root.fill
                size: "sm"
                onNav: true
                icon.name: "chevrons-left"
                text: qsTr("Collapse sidebar")
                kbd: Keymap.hint("workspace.toggleSidebar")
                onClicked: root.collapseRequested()
            }
            IconButton {
                id: compose
                objectName: "sidebarCompose"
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

        // Search, under Compose: a nav row that opens the list's search field.
        SidebarItem {
            objectName: "sidebarSearch"
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Layout.topMargin: 4
            Layout.bottomMargin: 8
            enabled: root.contextEnabled
            onIsland: root.island
            icon.name: "search"
            text: qsTr("Search")
            tip: qsTr("Search mail")
            tipKbd: Keymap.hint("workspace.search")
            onClicked: root.searchRequested()
        }

        Menu {
            id: accountMenu
            objectName: "sidebarAccountMenu"
            MenuItem {
                text: qsTr("All accounts")
                icon.name: "layers"
                onTriggered: root.scopeRequested(-1)
            }
            Instantiator {
                model: root.accounts
                delegate: MenuItem {
                    required property var modelData
                    required property int index
                    text: modelData.name
                    account: modelData.tone
                    meta: modelData.address ?? ""
                    onTriggered: root.scopeRequested(index)
                }
                onObjectAdded: (index, object) => accountMenu.insertItem(index + 1, object)
                onObjectRemoved: (index, object) => accountMenu.removeItem(object)
            }
            MenuSeparator {}
            MenuItem {
                text: qsTr("Add account")
                icon.name: "plus"
                onTriggered: root.addAccountRequested()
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
                anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 4; leftMargin: 8; rightMargin: 8 }
                spacing: 0

                Section {
                    title: qsTr("Views")
                    // All accounts: the Unified Inbox and Starred, across the accounts.
                    Repeater {
                        model: root.account ? [] : [
                            { key: "inbox", label: qsTr("Unified Inbox"), icon: "inbox", count: root.unified },
                            { key: "starred", label: qsTr("Starred"), icon: "star", count: 0 }
                        ]
                        delegate: Entry {
                            required property var modelData
                            icon.name: modelData.icon
                            text: modelData.label
                            count: modelData.count
                            current: root.isSelected(-1, modelData.key, "")
                            onClicked: root.mailboxActivated(-1, modelData.key, "")
                        }
                    }
                    // One account: its Inbox and Starred.
                    AccountRows {
                        visible: root.account !== null
                        accountData: root.account
                        keys: root.viewKeys
                    }
                }

                Section {
                    title: qsTr("Labels")
                    visible: root.account ? (root.account.rows ?? []).some(row => row.folder !== "")
                        : root.accounts.some(a => a.rows.some(row => row.folder !== ""))
                    // One account: its labels (folders), nested by path.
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
                            // The Inbox is not under the head, so no mail counts twice.
                            // A folder that is not counted has -1.
                            count: folders.reduce((n, row) => n + Math.max(0, row.count), 0)
                            onToggled: (open, all) => {
                                if (!all) return root.accountToggled(index, open)
                                for (let i = 0; i < root.accounts.length; i++) root.accountToggled(i, open)
                            }
                            sourceComponent: FolderRows { accountData: accountGroup.modelData; grouped: true }
                        }
                    }
                }

                Section {
                    title: qsTr("Mail")
                    // All accounts: Sent and Drafts across the accounts.
                    Repeater {
                        model: root.account ? [] : [
                            { key: "drafts", label: qsTr("Drafts"), icon: "mail-edit", count: 0 },
                            { key: "sent", label: qsTr("Sent"), icon: "send", count: 0 }
                        ]
                        delegate: Entry {
                            required property var modelData
                            icon.name: modelData.icon
                            text: modelData.label
                            count: modelData.count
                            current: root.isSelected(-1, modelData.key, "")
                            onClicked: root.mailboxActivated(-1, modelData.key, "")
                        }
                    }
                    // One account: Drafts, Sent, Archive, Spam, Trash.
                    AccountRows {
                        visible: root.account !== null
                        accountData: root.account
                        except: root.viewKeys
                    }
                    // The Outbox while it has mail, Scheduled while mail waits for its time.
                    Entry {
                        visible: root.outbox.count > 0
                        icon.name: "clock"
                        text: qsTr("Outbox")
                        count: root.outbox.count
                        countDanger: root.outbox.failed
                        current: root.selectedKey === "outbox"
                        onClicked: root.mailboxActivated(root.account ? root.selectedAccount : -1, "outbox", "")
                    }
                    Entry {
                        visible: (root.outbox.scheduled ?? 0) > 0
                        icon.name: "calendar"
                        text: qsTr("Scheduled")
                        count: root.outbox.scheduled ?? 0
                        current: root.selectedKey === "scheduled"
                        onClicked: root.mailboxActivated(root.account ? root.selectedAccount : -1, "scheduled", "")
                    }
                }

                // The other apps and the app's own pages, where the rail had them.
                Entry {
                    objectName: "sidebarCalendar"
                    icon.name: "calendar"
                    text: qsTr("Calendar")
                    current: root.calendar
                    tip: ""
                    kbd: Keymap.hint("app.goCalendar")
                    onClicked: root.calendarRequested()
                }
                Entry {
                    objectName: "sidebarSettings"
                    icon.name: "settings"
                    text: qsTr("Settings")
                    current: root.settingsCurrent
                    kbd: Keymap.hint("app.settings")
                    onClicked: root.settingsRequested()
                }
                Entry {
                    id: moreEntry
                    objectName: "sidebarMore"
                    icon.name: "more"
                    text: root.moreNote !== "" ? qsTr("More · %1").arg(root.moreNote) : qsTr("More")
                    onClicked: root.moreRequested(moreEntry)
                }
            }
        }
    }
}
