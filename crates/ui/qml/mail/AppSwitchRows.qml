import QtQuick
import QtQuick.Layouts
import Hyperbox.Ui

// The sidebar's foot, the same in Mail and Calendar (where the rail had them): the other app,
// Settings and More.
//     AppSwitchRows { calendar: false; onCalendarRequested: … }
ColumnLayout {
    id: root

    // The app on show: Calendar, else Mail.
    property bool calendar: false
    property bool settingsCurrent: false
    property string moreNote
    property bool onIsland: false
    property bool tabsAvailable: false
    signal newWorkspaceTabRequested(string kind)

    signal mailRequested()
    signal calendarRequested()
    signal settingsRequested()
    signal moreRequested(Item button)

    spacing: 0

    component WorkspaceRow: SidebarItem {
        id: row
        required property string workspace
        TapHandler {
            enabled: root.tabsAvailable
            acceptedButtons: Qt.RightButton
            onTapped: point => {
                workspaceMenu.kind = row.workspace
                workspaceMenu.popup(row, point.position.x, point.position.y)
            }
        }
    }
    Menu {
        id: workspaceMenu
        property string kind
        MenuItem {
            text: qsTr("Open in new tab")
            icon.name: "external"
            onTriggered: root.newWorkspaceTabRequested(workspaceMenu.kind)
        }
    }

    WorkspaceRow {
        workspace: root.calendar ? "mail" : "calendar"
        objectName: root.calendar ? "sidebarMail" : "sidebarCalendar"
        Layout.fillWidth: true
        onIsland: root.onIsland
        icon.name: root.calendar ? "mail" : "calendar"
        text: root.calendar ? qsTr("Mail") : qsTr("Calendar")
        kbd: Keymap.hint(root.calendar ? "app.goMail" : "app.goCalendar")
        onClicked: root.calendar ? root.mailRequested() : root.calendarRequested()
    }
    WorkspaceRow {
        workspace: "settings"
        objectName: "sidebarSettings"
        Layout.fillWidth: true
        onIsland: root.onIsland
        icon.name: "settings"
        text: qsTr("Settings")
        current: root.settingsCurrent
        kbd: Keymap.hint("app.settings")
        onClicked: root.settingsRequested()
    }
    SidebarItem {
        id: more
        objectName: "sidebarMore"
        Layout.fillWidth: true
        onIsland: root.onIsland
        icon.name: "more"
        text: root.moreNote !== "" ? qsTr("More · %1").arg(root.moreNote) : qsTr("More")
        onClicked: root.moreRequested(more)
    }
}
