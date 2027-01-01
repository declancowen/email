import QtCore
import QtQuick
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// Older profiles can contain Classic. Main migrates that preference, persists Islands, and
// leaves an existing Inverted choice intact when the window is created again.
Item {
    id: test
    readonly property bool busy: driver.busy
    Settings { id: saved; location: AppInfo.settingsFile; category: "appearance" }
    Component { id: mainMaker; Main { x: 40; y: 40; width: 1280; height: 800; flags: Qt.Window | Qt.FramelessWindowHint } }
    property var main: null
    property var closed: null
    readonly property var settings: main?.contentItem.children[0].children.find(c => c.item && c.item.removeDialog)?.item ?? null
    function check(ok, why) { if (!ok) throw new Error(why) }
    function load(layout) {
        saved.setValue("layout", layout)
        saved.sync()
        main = mainMaker.createObject(test)
    }
    function unload() {
        closed = main
        main.close()
        main.destroy()
        main = null
    }
    StepDriver {
        id: driver
        windows: main ? [main] : []
        steps: [
            { what: "start with a saved Classic profile", then: () => load("classic") },
            { what: "the migrated window opens", until: () => main?.visible,
              then: () => main.openSettingsSection(qsTr("Appearance")) },
            { what: "Classic becomes standard Islands", until: () => !!settings && settings.parent.opacity === 1 && !settings.pages.stack.busy,
              then: () => {
                  check(settings.appearance.layout === "islands" && Theme.islands && !Theme.inverted,
                        "Classic migrates to Islands in the application")
                  check(!settings.invertedControl.checked, "the theme switch reflects standard Islands")
                  main.closeSettings()
              } },
            { what: "close the migrated window", until: () => !settings.visible, then: unload },
            { what: "the migrated preference is persisted", until: () => closed === null,
              then: () => {
                  saved.sync()
                  check(saved.value("layout", "") === "islands", "the saved Classic value is replaced")
                  load("inverted")
              } },
            { what: "the saved Inverted window opens", until: () => main?.visible,
              then: () => main.openSettingsSection(qsTr("Appearance")) },
            { what: "Inverted remains a theme choice", until: () => !!settings && settings.parent.opacity === 1 && !settings.pages.stack.busy,
              then: () => {
                  check(settings.appearance.layout === "inverted" && Theme.islands && Theme.inverted,
                        "a saved Inverted choice is preserved")
                  check(settings.invertedControl.checked, "the switch reflects the saved inversion")
                  main.closeSettings()
              } },
            { what: "close the Inverted window", until: () => !settings.visible, then: unload },
            { what: "the saved inversion survives teardown", until: () => closed === null,
              then: () => {
                  saved.sync()
                  check(saved.value("layout", "") === "inverted", "inversion is not migrated away")
              } }
        ]
    }
}
