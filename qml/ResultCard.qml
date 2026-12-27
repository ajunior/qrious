pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Freesbee.UI

Rectangle {
    id: root

    property var result: ({})

    signal copyRequested(string text)
    signal openUrlRequested(string url)

    property bool showRaw: false
    property bool secretRevealed: false

    readonly property string kind: String(result.kind ?? "text")
    readonly property string rawText: String(result.raw ?? "")
    readonly property string titleText: String(result.title ?? "")
    readonly property string thumbUrl: String(result.thumbUrl ?? "")

    onResultChanged: {
        showRaw = false
        secretRevealed = false
    }

    radius: Theme.radiusLg
    color: Theme.surface
    border.color: Theme.border
    border.width: 1

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 14

        // Header: cropped QR thumbnail + kind badges + Parsed|Raw toggle
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 54
                Layout.preferredHeight: 54
                radius: Theme.radiusSm
                color: "#FFFFFF"
                border.color: Theme.border
                border.width: 1
                clip: true

                Image {
                    anchors.fill: parent
                    anchors.margins: 3
                    source: root.thumbUrl
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                Row {
                    spacing: 6

                    Badge {
                        pill: true
                        text: root.kind === "link"  ? qsTr("Link")
                            : root.kind === "otp"   ? qsTr("OTP · 2FA")
                            : root.kind === "wifi"  ? qsTr("Wi-Fi")
                            : root.kind === "email" ? qsTr("Email")
                            : root.kind === "vcard" ? qsTr("Contact")
                            : qsTr("Text")
                        colorScheme: root.kind === "link"  ? Badge.Color.Info
                                   : root.kind === "otp"   ? Badge.Color.Warning
                                   : root.kind === "wifi"  ? Badge.Color.Success
                                   : Badge.Color.Default
                    }

                    Badge {
                        pill: true
                        visible: root.kind === "link"
                        text: String(root.result.scheme ?? "HTTP")
                        colorScheme: Boolean(root.result.isSecure)
                                     ? Badge.Color.Success
                                     : Badge.Color.Warning
                    }
                }

                Text {
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: root.titleText
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.textLg
                    font.weight: Font.Bold
                    color: Theme.textPrimary
                }
            }

            SegmentedControl {
                Layout.preferredHeight: 28
                model: [qsTr("Parsed"), qsTr("Raw")]
                currentIndex: root.showRaw ? 1 : 0
                onSelectionChanged: index => { root.showRaw = (index === 1) }
            }
        }

        Divider { Layout.fillWidth: true }

        // Body (scrollable when payload is long)
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: bodyColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: bodyColumn
                width: parent.width
                spacing: 12

                // ── Raw view (or plain Text kind) ────────────────────────────
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: root.showRaw || root.kind === "text"

                    Text {
                        textFormat: Text.PlainText
                        text: root.showRaw ? qsTr("RAW PAYLOAD") : qsTr("CONTENT")
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        color: Theme.textSecondary
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Math.max(84, rawEdit.implicitHeight + 20)
                        radius: Theme.radiusMd
                        color: Theme.surfaceVariant
                        border.color: Theme.border
                        border.width: 1

                        TextEdit {
                            id: rawEdit
                            textFormat: TextEdit.PlainText
                            anchors.fill: parent
                            anchors.margins: 10
                            text: root.rawText
                            readOnly: true
                            selectByMouse: true
                            wrapMode: TextEdit.WrapAnywhere
                            font.family: Theme.fontFamilyMono
                            font.pixelSize: Theme.textSm
                            color: Theme.textPrimary
                        }
                    }
                }

                // ── Parsed: Link ─────────────────────────────────────────────
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    visible: !root.showRaw && root.kind === "link"

                    Text {
                        textFormat: Text.PlainText
                        text: qsTr("DESTINATION URL")
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        color: Theme.textSecondary
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Math.max(60, urlEdit.implicitHeight + 20)
                        radius: Theme.radiusMd
                        color: Theme.surfaceVariant
                        border.color: Theme.border
                        border.width: 1

                        TextEdit {
                            id: urlEdit
                            textFormat: TextEdit.PlainText
                            anchors.fill: parent
                            anchors.margins: 10
                            text: String(root.result.url ?? "")
                            readOnly: true
                            selectByMouse: true
                            wrapMode: TextEdit.WrapAnywhere
                            font.family: Theme.fontFamilyMono
                            font.pixelSize: Theme.textSm
                            color: Theme.textPrimary
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        visible: Boolean(root.result.hasUserInfo) || Boolean(root.result.isPunycode)
                        implicitHeight: warnText.implicitHeight + 16
                        radius: Theme.radiusSm
                        color: Theme.warningSubtle

                        Text {
                            id: warnText
                            textFormat: Text.PlainText
                            anchors.fill: parent
                            anchors.margins: 8
                            wrapMode: Text.WordWrap
                            text: qsTr("Inspect carefully: this URL uses embedded credentials or internationalized (punycode) characters.")
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.textXs
                            color: Theme.warning
                        }
                    }

                    Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        text: qsTr("Links are never opened automatically.")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textXs
                        color: Theme.textSecondary
                    }
                }

                // ── Parsed: OTP / 2FA ────────────────────────────────────────
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    visible: !root.showRaw && root.kind === "otp"

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        visible: String(root.result.account ?? "") !== ""

                        Text {
                            textFormat: Text.PlainText
                            text: qsTr("ACCOUNT")
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: Theme.textSecondary
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: Theme.radiusSm
                            color: Theme.surfaceVariant
                            border.color: Theme.border
                            border.width: 1

                            Text {
                                textFormat: Text.PlainText
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                                text: String(root.result.account ?? "")
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.textSm
                                color: Theme.textPrimary
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            textFormat: Text.PlainText
                            text: qsTr("SECRET KEY")
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: Theme.textSecondary
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            radius: Theme.radiusSm
                            color: Theme.surfaceVariant
                            border.color: Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 6
                                spacing: 8

                                Text {
                                    textFormat: Text.PlainText
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: root.secretRevealed
                                          ? String(root.result.secret ?? "")
                                          : "••••  ••••  ••••  ••••"
                                    font.family: Theme.fontFamilyMono
                                    font.pixelSize: Theme.textSm
                                    color: Theme.textPrimary
                                }

                                Button {
                                    text: root.secretRevealed ? qsTr("Hide") : qsTr("Reveal")
                                    size: Button.Size.Sm
                                    variant: Button.Variant.Ghost
                                    onClicked: root.secretRevealed = !root.secretRevealed
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            textFormat: Text.PlainText
                            text: qsTr("PARAMETERS")
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: Theme.textSecondary
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: Theme.radiusSm
                            color: Theme.surfaceVariant
                            border.color: Theme.border
                            border.width: 1

                            Text {
                                textFormat: Text.PlainText
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: Text.AlignVCenter
                                text: String(root.result.otpType ?? "TOTP") === "HOTP"
                                      ? qsTr("HOTP · %1 · %2 digits · counter %3")
                                            .arg(String(root.result.algorithm ?? "SHA1"))
                                            .arg(Number(root.result.digits ?? 6))
                                            .arg(Number(root.result.counter ?? 0))
                                      : qsTr("TOTP · %1 · %2 digits · %3s")
                                            .arg(String(root.result.algorithm ?? "SHA1"))
                                            .arg(Number(root.result.digits ?? 6))
                                            .arg(Number(root.result.period ?? 30))
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.textSm
                                color: Theme.textPrimary
                            }
                        }
                    }
                }

                // ── Parsed: Wi-Fi ────────────────────────────────────────────
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    visible: !root.showRaw && root.kind === "wifi"

                    Text {
                        textFormat: Text.PlainText
                        text: qsTr("SECURITY: %1").arg(String(root.result.security ?? "WPA") === "Open"
                                                  ? qsTr("Open") : String(root.result.security ?? "WPA"))
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        color: Theme.textSecondary
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: Theme.radiusSm
                        color: Theme.surfaceVariant
                        border.color: Theme.border
                        border.width: 1
                        visible: String(root.result.password ?? "") !== ""

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 6
                            spacing: 8

                            Text {
                                textFormat: Text.PlainText
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: root.secretRevealed
                                      ? String(root.result.password ?? "")
                                      : "••••••••••••"
                                font.family: Theme.fontFamilyMono
                                font.pixelSize: Theme.textSm
                                color: Theme.textPrimary
                            }

                            Button {
                                text: root.secretRevealed ? qsTr("Hide") : qsTr("Reveal")
                                size: Button.Size.Sm
                                variant: Button.Variant.Ghost
                                onClicked: root.secretRevealed = !root.secretRevealed
                            }
                        }
                    }
                }

                // ── Parsed: Email ────────────────────────────────────────────
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: !root.showRaw && root.kind === "email"

                    Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        visible: String(root.result.subject ?? "") !== ""
                        text: qsTr("Subject: %1").arg(String(root.result.subject ?? ""))
                        wrapMode: Text.WordWrap
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSm
                        font.weight: Font.DemiBold
                        color: Theme.textPrimary
                    }

                    Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        visible: String(root.result.body ?? "") !== ""
                        text: String(root.result.body ?? "")
                        wrapMode: Text.WordWrap
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSm
                        color: Theme.textSecondary
                    }
                }

                // ── Parsed: vCard ────────────────────────────────────────────
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: !root.showRaw && root.kind === "vcard"

                    Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        visible: String(root.result.organization ?? "") !== ""
                        text: qsTr("Organization: %1").arg(String(root.result.organization ?? ""))
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSm
                        color: Theme.textSecondary
                    }
                    Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        visible: String(root.result.phone ?? "") !== ""
                        text: qsTr("Phone: %1").arg(String(root.result.phone ?? ""))
                        font.family: Theme.fontFamilyMono
                        font.pixelSize: Theme.textSm
                        color: Theme.textPrimary
                    }
                    Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        visible: String(root.result.email ?? "") !== ""
                        text: qsTr("Email: %1").arg(String(root.result.email ?? ""))
                        font.family: Theme.fontFamilyMono
                        font.pixelSize: Theme.textSm
                        color: Theme.textPrimary
                    }
                }
            }
        }

        // Action buttons at bottom of card
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // Primary action
            Button {
                Layout.fillWidth: true
                variant: Button.Variant.Filled
                radius: Theme.radiusMd
                text: root.kind === "link"  ? qsTr("Open in Browser")
                    : root.kind === "otp"   ? qsTr("Copy Secret")
                    : root.kind === "wifi" && String(root.result.password ?? "") !== ""
                                            ? qsTr("Copy Password")
                    : root.kind === "email" ? qsTr("Copy Address")
                    : qsTr("Copy Text")
                iconName: root.kind === "link" ? Icons.arrowSquareOut : Icons.copy
                onClicked: {
                    if (root.kind === "link")
                        root.openUrlRequested(String(root.result.url ?? ""))
                    else if (root.kind === "otp")
                        root.copyRequested(String(root.result.secret ?? ""))
                    else if (root.kind === "wifi" && String(root.result.password ?? "") !== "")
                        root.copyRequested(String(root.result.password ?? ""))
                    else if (root.kind === "email")
                        root.copyRequested(String(root.result.address ?? ""))
                    else
                        root.copyRequested(root.rawText)
                }
            }

            // Secondary action (for Link, OTP, Wi-Fi, Email, vCard)
            Button {
                Layout.fillWidth: true
                visible: root.kind !== "text"
                variant: Button.Variant.Neutral
                radius: Theme.radiusMd
                text: root.kind === "link" ? qsTr("Copy Link")
                    : root.kind === "otp"  ? qsTr("Copy otpauth URI")
                    : qsTr("Copy Raw")
                iconName: Icons.copy
                onClicked: root.copyRequested(root.rawText)
            }
        }
    }
}
