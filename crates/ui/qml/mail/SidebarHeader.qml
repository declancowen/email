import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Hyperbox.Ui

// The cowen sidebar header, the same in Mail and Calendar: the account (its mark, its name and
// address; a click lists the accounts and chooses one for both), then Collapse and the page's
// own action (Compose, New event). 48 px high, under the window buttons' room.
//     SidebarHeader { accounts: shell.sidebarAccounts; account: null; actionIcon: "pencil"; actionText: qsTr("Compose") }
RowLayout {
    id: root

    // The accounts as the mail sidebar gets them ({ name, address, tone, letter, iconPath, avatar, health, healthText }).
    property var accounts: []
    // The account on show, or null for all accounts.
    property var account: null
    readonly property bool single: accounts.length === 1
    property bool collapsible: true
    property bool contextEnabled: true
    property real buttonsRoom: 0
    // The header gives up its space as the account name flies to the list (AppShell).
    property real reveal: 1
    property bool titleHidden: false
    property string actionIcon: "pencil"
    property string actionText: qsTr("Compose")
    property string actionKbd
    property bool actionEnabled: true
    property string collapseKbd
    readonly property Item titleMark: panelMark
    readonly property Item titleLabel: panelTitle
    readonly property Item action: actionButton
    readonly property bool menuOpen: accountMenu.visible

    signal scopeRequested(int index)
    signal addAccountRequested()
    signal collapseRequested()
    signal actionClicked()

    Layout.fillWidth: true
    Layout.leftMargin: 8
    Layout.rightMargin: 12
    Layout.topMargin: buttonsRoom * reveal
    Layout.preferredHeight: 48 * reveal
    clip: reveal < 1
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
        visible: root.collapsible
        size: "sm"
        onNav: true
        icon.name: "chevrons-left"
        text: qsTr("Collapse sidebar")
        kbd: root.collapseKbd
        onClicked: root.collapseRequested()
    }
    IconButton {
        id: actionButton
        objectName: "sidebarAction"
        size: "sm"
        onNav: true
        outlined: true
        enabled: root.contextEnabled && root.actionEnabled
        icon.name: root.actionIcon
        text: root.actionText
        kbd: root.actionKbd
        onClicked: root.actionClicked()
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
}
