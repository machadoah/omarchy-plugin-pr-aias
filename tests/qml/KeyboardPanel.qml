import QtQuick
import qs.Commons
import qs.Commons as Commons

// Offscreen stand-in for qs.Ui's KeyboardPanel. The real component is a
// layer-shell window; this keeps the same contract (lazy content, fitted size,
// focus target, owner close routing) as a plain item so the plugin's real
// Panel.qml can be driven without a compositor or a bar window.
Item {
  id: root

  property Item anchorItem: null
  property QtObject bar: null
  property var owner: null
  property bool open: false
  property Item focusTarget: null
  property real contentWidth: Style.space(640)
  property real contentHeight: Style.space(660)
  property Component content: null
  property bool contentRequested: false
  property bool popoutSwitching: false
  property bool popoutSwitchClosing: false
  property bool centerOnBar: false
  property int padding: Style.spacing.popupPadding
  readonly property var coordinatorKey: owner || root
  readonly property Item loadedContent: loader.item
  readonly property real loadedContentHeight: loader.item ? loader.item.implicitHeight : 0
  readonly property real verticalContentInset: padding * 2

  function ensureContent() {
    if (content) contentRequested = true
    return loader.item
  }

  function close() {
    if (owner && "close" in owner) owner.close()
    else root.open = false
  }

  function fittedContentWidth(width, cap) {
    var desired = Math.max(1, Number(width) || 1)
    return Math.round(cap !== undefined && Number(cap) > 0 ? Math.min(desired, Number(cap)) : desired)
  }

  function fittedContentHeight(implicitHeight, cap) {
    var desired = Math.max(verticalContentInset, (Number(implicitHeight) || 0) + verticalContentInset)
    return Math.round(cap !== undefined && Number(cap) > 0 ? Math.min(desired, Number(cap)) : desired)
  }

  width: contentWidth
  height: contentHeight

  Loader {
    id: loader
    anchors.fill: parent
    active: root.open || root.contentRequested
    sourceComponent: root.content
  }
}
