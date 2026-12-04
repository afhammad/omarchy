import QtQuick
import Quickshell
import Quickshell.Io
import "services"

// Drives the app library's icon index through its scan: the startup scan
// finds the icon already installed, rescans of an unchanged icon tree leave
// the index alone (swapping it re-evaluates every icon binding), and a rescan
// after an icon is added finds it.
ShellRoot {
  id: root

  readonly property string appsDir: Quickshell.env("HOME") + "/.local/share/icons/hicolor/48x48/apps"
  property string phase: "startup"
  property int swaps: 0
  property int swapsBeforeRescans: 0
  property int rescans: 0
  property int ticks: 0

  AppLibrary { id: library }

  Connections {
    target: library
    function onIconIndexChanged() { root.swaps++ }
  }

  FileView {
    id: resultFile
    path: Quickshell.env("OMARCHY_QML_TEST_RESULT")
    atomicWrites: true
  }

  Process {
    id: addIcon
    command: ["touch", root.appsDir + "/fixture-added.svg"]
    onExited: root.phase = "added"
  }

  function finish(ok, detail) {
    poll.stop()
    resultFile.setText(JSON.stringify({ ok: ok, detail: detail, phase: root.phase, swaps: root.swaps }))
  }

  Timer {
    id: poll
    interval: 100
    repeat: true
    running: true
    onTriggered: {
      if (++root.ticks > 120) return root.finish(false, "timed out")

      if (root.phase === "startup") {
        if (!library.iconIndex["fixture-first"]) return
        root.swapsBeforeRescans = root.swaps
        root.phase = "unchanged"
        return
      }

      if (root.phase === "unchanged") {
        // A request during a scan is dropped, so asking every tick lets
        // several complete scans run over the 1.5s.
        library.refreshIcons()
        if (++root.rescans < 15) return
        if (root.swaps !== root.swapsBeforeRescans)
          return root.finish(false, "a rescan of an unchanged icon tree swapped the index")
        root.phase = "adding"
        addIcon.running = true
        return
      }

      if (root.phase === "added") {
        library.refreshIcons()
        if (library.iconIndex["fixture-added"] && library.iconIndex["fixture-first"])
          root.finish(true, "")
      }
    }
  }
}
