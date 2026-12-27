pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import Freesbee.UI
import Qrious

// Top-level full-screen frozen-screenshot overlay for dragging a selection box
// around a QR code. Created with parent=null so Wayland compositors never bind
// it to a hidden main window.
Window {
    id: overlay

    required property QriousController controller

    title: qsTr("Select Region")
    transientParent: null
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    color: "#000000"

    property bool dragging: false
    property real startX: 0
    property real startY: 0
    property real endX: 0
    property real endY: 0

    readonly property real selX: Math.min(startX, endX)
    readonly property real selY: Math.min(startY, endY)
    readonly property real selW: Math.abs(endX - startX)
    readonly property real selH: Math.abs(endY - startY)

    onClosing: closeEvent => {
        closeEvent.accepted = true
        if (overlay.controller.state === "region")
            overlay.controller.cancelRegion()
    }

    Item {
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: overlay.controller.cancelRegion()

        Image {
            id: bgImage
            anchors.fill: parent
            source: overlay.controller.captureImageUrl
            fillMode: Image.PreserveAspectFit
            smooth: true
        }

        // Translucent dark scrim over the frozen screenshot
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0.05, 0.10, 0.15, 0.45)
        }

        // Crisp Honey selection box
        Rectangle {
            visible: overlay.dragging && overlay.selW > 4 && overlay.selH > 4
            x: overlay.selX
            y: overlay.selY
            width: overlay.selW
            height: overlay.selH
            color: Qt.rgba(0.96, 0.72, 0.0, 0.12)
            border.color: FreesbeeTheme.honey
            border.width: 2
            radius: 4
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.CrossCursor

            onPressed: mouse => {
                overlay.dragging = true
                overlay.startX = mouse.x
                overlay.startY = mouse.y
                overlay.endX = mouse.x
                overlay.endY = mouse.y
            }

            onPositionChanged: mouse => {
                if (overlay.dragging) {
                    overlay.endX = mouse.x
                    overlay.endY = mouse.y
                }
            }

            onReleased: {
                if (!overlay.dragging)
                    return
                overlay.dragging = false

                const px = (bgImage.width - bgImage.paintedWidth) / 2
                const py = (bgImage.height - bgImage.paintedHeight) / 2
                if (bgImage.paintedWidth <= 0 || bgImage.paintedHeight <= 0) {
                    overlay.controller.cancelRegion()
                    return
                }

                const nx = (overlay.selX - px) / bgImage.paintedWidth
                const ny = (overlay.selY - py) / bgImage.paintedHeight
                const nw = overlay.selW / bgImage.paintedWidth
                const nh = overlay.selH / bgImage.paintedHeight
                overlay.controller.decodeRegion(nx, ny, nw, nh)
            }
        }

        // Top instruction pill (above MouseArea so Cancel is always clickable)
        Rectangle {
            z: 10
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 28
            height: 38
            width: hintRow.implicitWidth + 24
            radius: Theme.radiusFull
            color: Qt.rgba(0.08, 0.16, 0.24, 0.94)
            border.color: FreesbeeTheme.honey
            border.width: 1

            Row {
                id: hintRow
                anchors.centerIn: parent
                spacing: 12

                Text {
                    textFormat: Text.PlainText
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Drag around a QR code · Press Esc to cancel")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.textSm
                    font.weight: Font.Medium
                    color: "#FFFFFF"
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    height: 24
                    width: cancelText.implicitWidth + 16
                    radius: Theme.radiusFull
                    color: Qt.rgba(1, 1, 1, 0.14)

                    Text {
                        id: cancelText
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: qsTr("Cancel")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textXs
                        font.weight: Font.DemiBold
                        color: "#FFFFFF"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: overlay.controller.cancelRegion()
                    }
                }
            }
        }
    }
}
