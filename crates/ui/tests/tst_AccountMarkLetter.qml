import QtQuick
import QtTest
import Hyperbox.Ui
import "support"

// Test the rendered ink, not the text's line box: account initials stay centered on their disc
// at sidebar and reader sizes, including narrow and wide letters and a font change.
Item {
    id: test
    width: 320
    height: 100
    readonly property bool busy: driver.busy
    readonly property var samples: [
        ["G", 12], ["G", 14], ["G", 20], ["G", 28], ["W", 20], ["I", 20], ["F", 20]
    ]
    TestResult { id: result }
    Row {
        x: 20; y: 20; spacing: 18
        Repeater {
            id: marks
            model: test.samples.length
            AccountMark {
                required property int index
                glyph: true
                letter: test.samples[index][0]
                size: test.samples[index][1]
                color: "#007f99"
            }
        }
    }
    function checkCenters() {
        const image = result.grabImage(test)
        const scale = image.width / test.width
        for (let i = 0; i < marks.count; i++) {
            const mark = marks.itemAt(i)
            const at = mark.mapToItem(test, 0, 0)
            const width = Math.round(mark.width * scale), height = Math.round(mark.height * scale)
            let left = width, right = -1, top = height, bottom = -1
            for (let y = 0; y < height; y++) {
                for (let x = 0; x < width; x++) {
                    // The light initial against a dark teal disc and transparent surroundings.
                    if (image.red(Math.round(at.x * scale) + x, Math.round(at.y * scale) + y) < 170) continue
                    left = Math.min(left, x); right = Math.max(right, x)
                    top = Math.min(top, y); bottom = Math.max(bottom, y)
                }
            }
            if (right < left) throw new Error("No initial rendered: " + mark.letter)
            const dx = Math.abs((left + right + 1 - width) / 2)
            const dy = Math.abs((top + bottom + 1 - height) / 2)
            if (dx > scale || dy > scale)
                throw new Error(mark.letter + " at " + mark.size + " px is off center by " + dx + ", " + dy + " image px")
        }
    }
    StepDriver {
        id: driver
        steps: [
            { what: "light initials against dark discs", then: () => { Theme.current = "light"; Theme.layout = "islands" } },
            { what: "initials centered on their discs", then: () => test.checkCenters() },
            { what: "use another supported font", then: () => Theme.uiFont = "Arial" },
            { what: "initials remain centered after the font changes", then: () => test.checkCenters() },
            { what: "resize a retained account mark", then: () => marks.itemAt(0).size = 28 },
            { what: "initial remains centered after resizing", then: () => test.checkCenters() }
        ]
    }
}
