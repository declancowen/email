import QtQuick
import Hyperbox.Ui

// A label's icon in its color (the cowen labels): LabelIcon { label: "Travel" }. Dark themes lift
// the color toward white so the glyph keeps its contrast.
Icon {
    id: root

    property string label
    readonly property var labelTheme: Format.labelTheme(label)

    size: 16
    name: labelTheme.icon
    color: Theme.island.hslLightness < 0.5 ? Qt.tint(labelTheme.color, Qt.alpha("white", 0.3)) : labelTheme.color
    Accessible.ignored: true
}
