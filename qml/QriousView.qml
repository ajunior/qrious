pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Freesbee.UI
import Qrious

Item {
    id: root

    required property QriousController controller

    property string toastText: ""

    focus: true

    // Freesbee top-bar menus (Mahina MenuBar format).
    readonly property var menus: [
        {
            label: qsTr("Scan"),
            items: [
                { label: qsTr("Scan Screen"), shortcut: "Space", action: function() { root.controller.scanScreen() } },
                { label: qsTr("Select Region"), shortcut: "Shift+Space", action: function() { root.controller.scanRegion() } },
                { separator: true },
                { label: qsTr("Clear Session History"), action: function() { root.controller.clearHistory() } }
            ]
        },
        {
            label: qsTr("View"),
            items: [
                {
                    label: Theme.dark ? qsTr("Light Mode") : qsTr("Dark Mode"),
                    action: function() { Theme.dark = !Theme.dark }
                }
            ]
        },
        {
            label: qsTr("Help"),
            items: [
                { label: qsTr("About QRious"), action: function() { aboutDialog.open() } }
            ]
        }
    ]

    Keys.onPressed: event => {
        if (aboutDialog.visible)
            return
        if (event.key === Qt.Key_Space) {
            if (event.modifiers & Qt.ShiftModifier)
                root.controller.scanRegion()
            else
                root.controller.scanScreen()
            event.accepted = true
        }
    }

    Connections {
        target: root.controller

        function onCopiedFeedback(label) {
            root.toastText = label
            toastTimer.restart()
        }
    }

    Timer {
        id: toastTimer
        interval: 1800
        onTriggered: root.toastText = ""
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 14

        // Top 2-action bar: Scan Screen + Select Region
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Button {
                Layout.fillWidth: true
                Layout.preferredWidth: 3
                text: qsTr("Scan Screen")
                iconName: Icons.scan
                variant: Button.Variant.Filled
                radius: Theme.radiusMd
                loading: root.controller.state === "capturing"
                onClicked: root.controller.scanScreen()
            }

            Button {
                Layout.fillWidth: true
                Layout.preferredWidth: 2
                text: qsTr("Select Region")
                iconName: Icons.selection
                variant: Button.Variant.Neutral
                radius: Theme.radiusMd
                enabled: root.controller.state !== "capturing"
                onClicked: root.controller.scanRegion()
            }
        }

        // Main content area
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            EmptyState {
                anchors.fill: parent
                visible: root.controller.state === "ready"
                      || root.controller.state === "capturing"
                      || root.controller.state === "empty_scan"
                      || root.controller.state === "error"
                scanState: root.controller.state
                errorMessage: root.controller.errorMessage
            }

            ResultCard {
                anchors.fill: parent
                visible: root.controller.state === "result"
                result: root.controller.currentResult
                onCopyRequested: text => root.controller.copyText(text)
                onOpenUrlRequested: url => root.controller.openUrl(url)
            }

            MultiResultView {
                anchors.fill: parent
                visible: root.controller.state === "multi"
                captureImageUrl: root.controller.captureImageUrl
                captureWidth: root.controller.captureWidth
                captureHeight: root.controller.captureHeight
                results: root.controller.multiResults
                onResultSelected: index => root.controller.selectMultiResult(index)
            }
        }

        // In-memory session history strip (shown when at least one code was scanned)
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6
            visible: root.controller.history.length > 0

            RowLayout {
                Layout.fillWidth: true

                Text {
                    textFormat: Text.PlainText
                    text: qsTr("Recent this session")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.textXs
                    font.weight: Font.DemiBold
                    color: Theme.textSecondary
                }

                Item { Layout.fillWidth: true }

                Text {
                    textFormat: Text.PlainText
                    text: qsTr("Clear")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.textXs
                    color: Theme.textSecondary

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.controller.clearHistory()
                    }
                }
            }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                contentWidth: historyRow.implicitWidth
                contentHeight: 30
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Row {
                    id: historyRow
                    spacing: 8

                    Repeater {
                        model: root.controller.history

                        delegate: Rectangle {
                            id: chip

                            required property var modelData
                            required property int index

                            readonly property bool active: root.controller.state === "result"
                                                        && root.controller.activeHistoryIndex === index

                            height: 28
                            width: Math.min(chipText.implicitWidth, 140) + 20
                            radius: Theme.radiusSm
                            color: active ? Theme.surfaceVariant : Theme.surface
                            border.color: active ? Theme.primary : Theme.border
                            border.width: active ? 1.2 : 1

                            Text {
                                id: chipText
                                textFormat: Text.PlainText
                                anchors.centerIn: parent
                                text: String(chip.modelData.title ?? "")
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                width: Math.min(implicitWidth, 140)
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.textXs
                                font.weight: chip.active ? Font.DemiBold : Font.Normal
                                color: Theme.textPrimary
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.controller.selectHistoryItem(chip.index)
                            }
                        }
                    }
                }
            }
        }

        // Subtle footer: stateless note + discreet About trigger
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: root.controller.history.length === 0
                      ? qsTr("Stateless — scanned codes clear on quit.")
                      : qsTr("Stateless — in memory only.")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.textXs
                color: Theme.textDisabled
                elide: Text.ElideRight
            }

            Item {
                implicitWidth: aboutRow.implicitWidth
                implicitHeight: aboutRow.implicitHeight

                Row {
                    id: aboutRow
                    spacing: 4

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: Icons.info
                        size: 13
                        color: aboutHover.hovered ? Theme.textPrimary : Theme.textSecondary
                    }

                    Text {
                        textFormat: Text.PlainText
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("About")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textXs
                        font.weight: Font.Medium
                        color: aboutHover.hovered ? Theme.textPrimary : Theme.textSecondary
                    }
                }

                HoverHandler { id: aboutHover }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: aboutDialog.open()
                }
            }
        }
    }

    AboutDialog {
        id: aboutDialog
        appVersion: root.controller.appVersion
        onOpenUrlRequested: url => root.controller.openUrl(url)
    }

    // Brief floating copy confirmation pill
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        visible: root.toastText !== ""
        height: 30
        width: toastRow.implicitWidth + 22
        radius: Theme.radiusFull
        color: Theme.primary

        Row {
            id: toastRow
            anchors.centerIn: parent
            spacing: 6

            Icon {
                name: Icons.check
                size: 13
                color: Theme.textOnPrimary
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                textFormat: Text.PlainText
                text: root.toastText
                font.family: Theme.fontFamily
                font.pixelSize: Theme.textXs
                font.weight: Font.DemiBold
                color: Theme.textOnPrimary
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
