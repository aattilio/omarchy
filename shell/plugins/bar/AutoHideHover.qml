import QtQuick

// Requiring a brief dwell keeps incidental pointer travel across the hidden
// bar's full input strip from revealing it. Clicks remain immediate.
Item {
  id: root

  property bool hovering: false
  signal revealRequested()

  function cancel() {
    revealDelay.stop()
  }

  onEnabledChanged: updateDelay()
  onHoveringChanged: updateDelay()

  function updateDelay() {
    if (enabled && hovering) revealDelay.restart()
    else revealDelay.stop()
  }

  Timer {
    id: revealDelay
    interval: 450
    repeat: false
    onTriggered: {
      if (root.enabled && root.hovering) root.revealRequested()
    }
  }
}
