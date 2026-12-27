pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Freesbee.UI

Rectangle {
    id: root

    property string scanState: "ready"
    property string errorMessage: ""

    radius: Theme.radiusLg
    color: Theme.surface
    border.color: Theme.border
    border.width: 1

    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(parent.width - 40, 300)
        spacing: 12

        Image {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 60
            Layout.preferredHeight: 60
            source: "qrc:/qt/qml/Qrious/assets/icons/qrious.svg"
            sourceSize.width: 60
            sourceSize.height: 60
            smooth: true
            opacity: root.scanState === "capturing" ? 0.6 : 1.0
        }

        Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.scanState === "capturing"  ? qsTr("Scanning screen…")
                : root.scanState === "empty_scan" ? qsTr("No QR code found")
                : root.scanState === "error"      ? qsTr("Capture unavailable")
                : qsTr("Ready to scan")
            font.family: Theme.fontFamily
            font.pixelSize: Theme.textLg
            font.weight: Font.DemiBold
            color: Theme.textPrimary
        }

        Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: root.scanState === "capturing"
                  ? qsTr("Looking for QR codes on your screen.")
                : root.scanState === "empty_scan"
                  ? qsTr("Make sure the QR code is fully visible and try Scan Screen or Select Region.")
                : root.scanState === "error"
                  ? root.errorMessage
                  : qsTr("Scan your entire screen automatically, or select a region around a QR code.")
            font.family: Theme.fontFamily
            font.pixelSize: Theme.textSm
            color: root.scanState === "error" ? Theme.error : Theme.textSecondary
        }

        Row {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 8
            spacing: 14
            visible: root.scanState !== "capturing"

            Row {
                spacing: 6

                Rectangle {
                    width: spaceKey.implicitWidth + 12
                    height: 22
                    radius: Theme.radiusSm
                    color: Theme.surfaceVariant
                    border.color: Theme.border
                    border.width: 1

                    Text {
                        id: spaceKey
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: qsTr("Space")
                        font.family: Theme.fontFamilyMono
                        font.pixelSize: 10
                        color: Theme.textPrimary
                    }
                }

                Text {
                    textFormat: Text.PlainText
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Scan Screen")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.textXs
                    color: Theme.textSecondary
                }
            }

            Row {
                spacing: 6

                Rectangle {
                    width: shiftKey.implicitWidth + 12
                    height: 22
                    radius: Theme.radiusSm
                    color: Theme.surfaceVariant
                    border.color: Theme.border
                    border.width: 1

                    Text {
                        id: shiftKey
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: qsTr("Shift+Space")
                        font.family: Theme.fontFamilyMono
                        font.pixelSize: 10
                        color: Theme.textPrimary
                    }
                }

                Text {
                    textFormat: Text.PlainText
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Region")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.textXs
                    color: Theme.textSecondary
                }
            }
        }
    }
}
