pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Freesbee.UI

ColumnLayout {
    id: root

    property string captureImageUrl: ""
    property int captureWidth: 1
    property int captureHeight: 1
    property var results: []

    signal resultSelected(int index)

    spacing: 12

    // Captured screen preview with numbered Honey (#F5B700) highlights
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 196
        radius: Theme.radiusLg
        color: Theme.panel
        border.color: Theme.border
        border.width: 1
        clip: true

        Image {
            id: previewImage
            anchors.fill: parent
            anchors.margins: 8
            source: root.captureImageUrl
            fillMode: Image.PreserveAspectFit
            smooth: true

            // Painted rect inside Image for accurate normalized box placement
            readonly property real paintedX: (width - paintedWidth) / 2
            readonly property real paintedY: (height - paintedHeight) / 2

            Repeater {
                model: root.results

                delegate: Rectangle {
                    id: box

                    required property var modelData
                    required property int index

                    x: previewImage.paintedX + Number(modelData.nx ?? 0) * previewImage.paintedWidth - 3
                    y: previewImage.paintedY + Number(modelData.ny ?? 0) * previewImage.paintedHeight - 3
                    width: Math.max(22, Number(modelData.nw ?? 0) * previewImage.paintedWidth + 6)
                    height: Math.max(22, Number(modelData.nh ?? 0) * previewImage.paintedHeight + 6)
                    radius: Theme.radiusSm
                    color: Qt.rgba(0.96, 0.72, 0.0, 0.14)
                    border.color: FreesbeeTheme.honey
                    border.width: 2.5

                    Rectangle {
                        x: -8
                        y: -8
                        width: 20
                        height: 20
                        radius: 10
                        color: FreesbeeTheme.honey

                        Text {
                            textFormat: Text.PlainText
                            anchors.centerIn: parent
                            text: String(box.index + 1)
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            color: FreesbeeTheme.navy
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.resultSelected(box.index)
                    }
                }
            }
        }
    }

    Text {
        textFormat: Text.PlainText
        Layout.fillWidth: true
        text: qsTr("%1 QR codes found — click one to inspect").arg(root.results.length)
        font.family: Theme.fontFamily
        font.pixelSize: Theme.textSm
        font.weight: Font.DemiBold
        color: Theme.textSecondary
    }

    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 8
        model: root.results

        delegate: Rectangle {
            id: rowCard

            required property var modelData
            required property int index

            width: ListView.view.width
            height: 60
            radius: Theme.radiusMd
            color: rowHover.hovered ? Theme.surfaceVariant : Theme.surface
            border.color: Theme.border
            border.width: 1

            HoverHandler { id: rowHover }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 12

                Rectangle {
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: 13
                    color: FreesbeeTheme.honey

                    Text {
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: String(rowCard.index + 1)
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        color: FreesbeeTheme.navy
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Badge {
                        pill: true
                        text: String(rowCard.modelData.kind ?? "") === "link"  ? qsTr("Link")
                            : String(rowCard.modelData.kind ?? "") === "otp"   ? qsTr("OTP · 2FA")
                            : String(rowCard.modelData.kind ?? "") === "wifi"  ? qsTr("Wi-Fi")
                            : String(rowCard.modelData.kind ?? "") === "email" ? qsTr("Email")
                            : String(rowCard.modelData.kind ?? "") === "vcard" ? qsTr("Contact")
                            : qsTr("Text")
                        colorScheme: String(rowCard.modelData.kind ?? "") === "link" ? Badge.Color.Info
                                   : String(rowCard.modelData.kind ?? "") === "otp"  ? Badge.Color.Warning
                                   : Badge.Color.Default
                    }

                    Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        text: String(rowCard.modelData.subtitle ?? rowCard.modelData.title ?? "")
                        elide: Text.ElideRight
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSm
                        color: Theme.textPrimary
                    }
                }

                Icon {
                    name: Icons.caretRight
                    size: 16
                    color: Theme.textSecondary
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.resultSelected(rowCard.index)
            }
        }
    }
}
