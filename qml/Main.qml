pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import Freesbee.UI
import Qrious

FreesbeeWindow {
    id: window

    required property QriousController controller

    property RegionOverlay activeOverlay: null

    width: 420
    height: 510
    minimumWidth: 380
    minimumHeight: 440
    visible: true
    title: qsTr("QRious")
    appName: qsTr("QRious")
    helpPage: "qrious"
    menus: view.menus

    function closeOverlay() {
        if (window.activeOverlay) {
            window.activeOverlay.close()
            window.activeOverlay.destroy()
            window.activeOverlay = null
        }
    }

    onClosing: {
        window.closeOverlay()
        Qt.quit()
    }

    Connections {
        target: window.controller

        function onHideForCapture() {
            window.visible = false
        }

        function onRestoreAfterCapture() {
            window.closeOverlay()
            window.visible = true
            window.raise()
            window.requestActivate()
        }

        function onStateChanged() {
            if (window.controller.state === "region") {
                if (!window.activeOverlay) {
                    window.activeOverlay = regionOverlayComponent.createObject(null, {
                        controller: window.controller
                    }) as RegionOverlay
                    if (window.activeOverlay) {
                        window.activeOverlay.showFullScreen()
                        window.activeOverlay.raise()
                        window.activeOverlay.requestActivate()
                    }
                }
            } else {
                window.closeOverlay()
            }
        }
    }

    QriousView {
        id: view
        anchors.fill: parent
        controller: window.controller
        focus: true
    }

    Component {
        id: regionOverlayComponent

        RegionOverlay {}
    }
}
