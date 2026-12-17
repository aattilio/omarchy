import QtQuick
import Quickshell

ShellRoot {
  id: root

  readonly property string resultPath: Quickshell.env("OMARCHY_QML_TEST_RESULT")
  readonly property string rootPath: Quickshell.env("OMARCHY_PATH")
  property int reveals: 0
  property var failures: []
  property var hoverReveal: null
  Item { id: host; width: 10; height: 10 }

  PanelWindow {
    visible: true
    color: "transparent"
    anchors { top: true; left: true }
    implicitWidth: 1
    implicitHeight: 1
  }

  function check(condition, message) {
    if (!condition) failures = failures.concat([String(message)])
  }

  function finish() {
    var payload = JSON.stringify({ ok: failures.length === 0, failures: failures })
    Quickshell.execDetached(["bash", "-lc", "printf '%s' '" + payload + "' > '" + resultPath + "'"])
    quitter.start()
  }

  Connections {
    target: root.hoverReveal
    function onRevealRequested() { root.reveals += 1 }
  }

  Timer {
    interval: 1
    running: true
    onTriggered: {
      var component = Qt.createComponent("file://" + root.rootPath + "/shell/plugins/bar/AutoHideHover.qml", Component.PreferSynchronous)
      if (component.status !== Component.Ready) {
        root.failures = ["AutoHideHover failed to load: " + component.errorString()]
        root.finish()
        return
      }
      root.hoverReveal = component.createObject(host, { enabled: true, hovering: false })
      if (!root.hoverReveal) {
        root.failures = ["AutoHideHover failed to instantiate"]
        root.finish()
        return
      }
      root.hoverReveal.hovering = true
      shortHover.start()
    }
  }

  Timer {
    id: shortHover
    interval: 100
    onTriggered: {
      root.hoverReveal.hovering = false
      afterShortHover.start()
    }
  }

  Timer {
    id: afterShortHover
    interval: 500
    onTriggered: {
      root.check(root.reveals === 0, "brief pointer travel does not reveal the bar")
      root.hoverReveal.hovering = true
      beforeReveal.start()
    }
  }

  Timer {
    id: beforeReveal
    interval: 300
    onTriggered: {
      root.check(root.reveals === 0, "hover alone does not reveal the bar before the dwell delay")
      afterReveal.start()
    }
  }

  Timer {
    id: afterReveal
    interval: 220
    onTriggered: {
      root.check(root.reveals === 1, "a sustained edge hover reveals the bar after the dwell delay")
      root.hoverReveal.hovering = false
      root.hoverReveal.enabled = false
      root.hoverReveal.hovering = true
      disabledHover.start()
    }
  }

  Timer {
    id: disabledHover
    interval: 500
    onTriggered: {
      root.check(root.reveals === 1, "disabling autohide cancels a pending hover reveal")
      root.finish()
    }
  }

  Timer {
    id: quitter
    interval: 100
    onTriggered: Qt.quit()
  }
}
