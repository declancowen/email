import QtQuick
import QtQuick.Layouts
import Hyperbox.Ui

// Settings > Labels: sidebar visibility and order for each account. Hidden labels remain here;
// these controls change only the sidebar, not the labels or their messages on the server.
ColumnLayout {
    id: root

    property LabelPreferences preferences: null
    property var accounts: []

    Layout.fillWidth: true
    spacing: 48

    SettingGroup {
        visible: root.accounts.length === 0
        SettingCard {
            SettingRow {
                title: qsTr("No accounts connected")
                description: qsTr("Add an account in Settings > Accounts to manage its labels.")
            }
        }
    }

    // Counts keep the controls alive when the account data or saved order changes.
    Repeater {
        model: root.accounts.length
        delegate: SettingGroup {
            id: accountGroup
            required property int index
            readonly property var accountData: root.accounts[index] ?? { id: -1, name: "", rows: [] }
            readonly property var labels: root.preferences ? root.preferences.orderedRows(accountData)
                : (accountData.rows ?? []).filter(row => row.folder !== "")
            objectName: "labelSettingsAccount"
            title: accountData.name
            subtitle: accountData.address ?? ""

            function move(at, offset) {
                const destination = at + offset
                const item = labels[at]
                if (!root.preferences || !item || destination < 0 || destination >= labels.length) return
                root.preferences.move(accountData, item, offset)
                // A retained delegate now holds another label. Keep keyboard moves on the label
                // that moved, including the move that reaches the first or last position.
                Qt.callLater(() => {
                    const row = labelRows.itemAt(destination)
                    if (!row) return
                    const button = offset < 0 ? row.upButton : row.downButton
                    if (button.enabled) {
                        button.quietFocus = true
                        button.forceActiveFocus(Qt.OtherFocusReason)
                    } else row.visibilitySwitch.forceActiveFocus(Qt.OtherFocusReason)
                })
            }

            SettingCard {
                SettingRow {
                    visible: accountGroup.labels.length === 0
                    title: qsTr("No labels")
                    description: qsTr("Labels from this account appear here after it syncs.")
                }
                Repeater {
                    id: labelRows
                    model: accountGroup.labels.length
                    delegate: SettingRow {
                        id: labelRow
                        required property int index
                        readonly property var modelData: accountGroup.labels[index] ?? { folder: "", label: "" }
                        readonly property alias visibilitySwitch: shown
                        readonly property alias upButton: moveUp
                        readonly property alias downButton: moveDown
                        objectName: "labelSettingsRow"
                        title: modelData.label
                        titleLabel.wrapMode: Text.Wrap
                        leadingSize: 20
                        leading: LabelIcon {
                            anchors.centerIn: parent
                            label: labelRow.modelData.label
                            size: 18
                        }

                        IconButton {
                            id: moveUp
                            objectName: "labelMoveUp"
                            size: "sm"
                            onCard: true
                            icon.name: "arrow-up"
                            text: qsTr("Move %1 up").arg(labelRow.title)
                            enabled: root.preferences !== null && labelRow.index > 0
                            onClicked: accountGroup.move(labelRow.index, -1)
                        }
                        IconButton {
                            id: moveDown
                            objectName: "labelMoveDown"
                            size: "sm"
                            onCard: true
                            icon.name: "arrow-down"
                            text: qsTr("Move %1 down").arg(labelRow.title)
                            enabled: root.preferences !== null && labelRow.index < accountGroup.labels.length - 1
                            onClicked: accountGroup.move(labelRow.index, 1)
                        }
                        Switch {
                            id: shown
                            objectName: "labelVisibility"
                            Layout.leftMargin: 8
                            hideLabel: true
                            transitionDuration: Theme.duration.fast
                            text: qsTr("Show %1 in the sidebar").arg(labelRow.title)
                            checked: root.preferences ? root.preferences.isVisible(accountGroup.accountData.id, labelRow.modelData) : true
                            enabled: root.preferences !== null
                            onToggled: root.preferences.setVisible(accountGroup.accountData.id, labelRow.modelData, checked)
                        }
                    }
                }
                SettingRow {
                    visible: accountGroup.labels.length > 0
                    title: qsTr("Default labels")
                    description: qsTr("Show all labels and restore their default order.")
                    Button {
                        objectName: "labelReset"
                        size: "sm"
                        text: qsTr("Reset")
                        Accessible.name: qsTr("Reset labels for %1").arg(accountGroup.accountData.name)
                        enabled: root.preferences !== null
                        onClicked: root.preferences.reset(accountGroup.accountData.id)
                    }
                }
            }
        }
    }
}
