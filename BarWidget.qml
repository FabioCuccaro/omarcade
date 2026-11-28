import QtQuick
import qs.Ui

// Bar icon that starts OmArcade (bin/omarcade), or focuses its window
// if it is already open. The game itself is a LÖVE app in game/.
BarWidget {
  id: root
  moduleName: "io.github.fabiocuccaro.omarcade"

  readonly property string pluginDir: String(Qt.resolvedUrl(".")).replace(/^file:\/\//, "").replace(/\/$/, "")
  readonly property string launcher: pluginDir + "/bin/omarcade"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    tooltipText: "OmArcade"
    iconComponent: Component {
      // A tiny console: body outline, a 3x2 dot-matrix display and one knob.
      // Drawn in the bar's foreground so it follows the Omarchy theme.
      Item {
        readonly property real stroke: Math.max(1.5, width / 12)
        readonly property real dot: Math.max(1.5, width / 9)
        Rectangle {
          anchors.fill: parent
          anchors.margins: parent.stroke / 2
          radius: width * 0.18
          color: "transparent"
          border.width: parent.stroke
          border.color: button.foreground
        }
        Repeater {
          model: 6
          Rectangle {
            width: parent.dot
            height: parent.dot
            radius: width / 2
            x: parent.width * (0.27 + (index % 3) * 0.23) - width / 2
            y: parent.height * (0.32 + Math.floor(index / 3) * 0.2) - height / 2
            color: button.foreground
          }
        }
        Rectangle {
          width: parent.width * 0.2
          height: width
          radius: width / 2
          x: parent.width * 0.27 - width / 2
          y: parent.height * 0.74 - height / 2
          color: button.foreground
        }
      }
    }
    onPressed: function(b) {
      if (root.bar) root.bar.run("'" + root.launcher.replace(/'/g, "'\\''") + "'")
    }
  }
}
