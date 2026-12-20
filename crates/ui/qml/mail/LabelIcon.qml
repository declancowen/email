import QtQuick
import Hyperbox.Ui

// A label's icon on its tint (the cowen labels): LabelIcon { name: "Travel" }. Light themes: a
// pale tint of the label's color, the glyph in the color. Dark themes: a mid-tone fill, the glyph
// near white.
Rectangle {
    id: root

    property string name
    property int size: 20
    property int glyph: 12
    readonly property var labelTheme: Format.labelTheme(name)
    readonly property bool dark: Theme.island.hslLightness < 0.5

    implicitWidth: size
    implicitHeight: size
    radius: 4
    color: dark ? Qt.tint(Theme.island, Qt.alpha(labelTheme.color, 0.58)) : Qt.tint("white", Qt.alpha(labelTheme.color, 0.16))
    Accessible.ignored: true

    Icon {
        anchors.centerIn: parent
        name: root.labelTheme.icon
        size: root.glyph
        color: root.dark ? Qt.tint("white", Qt.alpha(root.labelTheme.color, 0.14)) : root.labelTheme.color
    }
}
