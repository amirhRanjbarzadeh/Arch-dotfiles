import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"
import "../styles"

// Bluetooth pairing question, shown in the island while `request` is set
// (see BluetoothService.pairingRequest). Closing the panel declines it.
Item {
    id: root

    property var request: null
    signal answered(bool accept, string value)

    readonly property string kind: request?.kind ?? ""
    readonly property bool needsInput: kind === "pin" || kind === "passkey"
    // Yes/no questions, with no code involved.
    readonly property bool permission: kind === "pair" || kind === "service"

    implicitWidth: 270
    implicitHeight: content.implicitHeight + 2 * Theme.popupPadding

    function submit() {
        if (!needsInput || codeField.acceptableInput)
            answered(true, codeField.text);
    }

    function reset() {
        codeField.text = "";
        if (visible && needsInput)
            codeField.forceActiveFocus();
    }

    onVisibleChanged: reset()
    onRequestChanged: reset()

    Card {
        anchors.fill: parent

        ColumnLayout {
            id: content

            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 10

            Text {
                text: root.kind === "service" ? "Bluetooth connection" : "Bluetooth pairing"
                color: Theme.text
                font.pixelSize: 13
                font.bold: true
            }

            Text {
                Layout.fillWidth: true
                text: root.request?.name ?? ""
                // The device picks its own name: never treat it as markup.
                textFormat: Text.PlainText
                color: Theme.accent
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: {
                    switch (root.kind) {
                    case "confirm":
                        return "Does this code match the one on the device?";
                    case "display":
                        return "Type this code on the device, then press Enter.";
                    case "pin":
                        return "Enter the device's PIN. If it has none, try 0000.";
                    case "passkey":
                        return "Enter the code shown on the device.";
                    case "service":
                        return "Allow this device to connect from now on?";
                    default:
                        return "Allow this device to pair?";
                    }
                }
                color: Theme.subtle
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                visible: text !== ""
                text: root.request?.code ?? ""
                textFormat: Text.PlainText
                color: Theme.text
                font.pixelSize: 24
                font.bold: true
                font.letterSpacing: 4
            }

            TextField {
                id: codeField

                Layout.fillWidth: true
                implicitHeight: 34
                visible: root.needsInput

                placeholderText: root.kind === "pin" ? "PIN" : "Code"
                placeholderTextColor: Theme.muted
                color: Theme.text
                selectionColor: Theme.accent
                selectedTextColor: Theme.accentText
                // Passkeys are up to 6 digits, older PINs up to 16 characters.
                validator: RegularExpressionValidator {
                    regularExpression: root.kind === "passkey" ? /[0-9]{1,6}/ : /[ -~]{1,16}/
                }

                background: Rectangle {
                    radius: 7
                    color: Theme.surface
                    border.width: 1
                    border.color: codeField.activeFocus ? Theme.accent : Theme.border
                }

                onAccepted: root.submit()
                Keys.onEscapePressed: root.answered(false, "")
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Item {
                    Layout.fillWidth: true
                }

                ActionButton {
                    text: root.permission ? "Deny" : "Cancel"
                    onClicked: root.answered(false, "")
                }

                // Nothing to accept here while the code is typed on the device.
                ActionButton {
                    primary: true
                    visible: root.kind !== "display"
                    text: root.permission ? "Allow" : "Pair"
                    enabled: !root.needsInput || codeField.acceptableInput
                    onClicked: root.submit()
                }
            }
        }
    }
}
