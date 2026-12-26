import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import QtQuick

Scope {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter

    // The pairing question on screen, or null: { id, kind, name, code }.
    // Kinds are listed in scripts/bluetooth-agent.py.
    property var pairingRequest: null

    // Answer the open question; `value` is the typed code, if it asked for one.
    function answerPairing(accept, value) {
        if (!pairingRequest)
            return;
        const id = pairingRequest.id;
        pairingRequest = null;
        agent.write(JSON.stringify({ id: id, accept: accept, value: value ?? "" }) + "\n");
    }

    // BlueZ needs an agent to pair any device that uses a code or confirmation.
    Process {
        id: agent

        running: true
        command: ["/usr/bin/python3", "-I", Quickshell.shellPath("scripts/bluetooth-agent.py")]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                let message;
                try {
                    message = JSON.parse(line);
                } catch (e) {
                    return;
                }
                if (message.event === "request")
                    root.pairingRequest = message;
                else if (message.event === "done" && root.pairingRequest?.id === message.id)
                    root.pairingRequest = null;
            }
        }
        onExited: {
            root.pairingRequest = null;
            restartTimer.start();
        }
    }

    Timer {
        id: restartTimer
        interval: 5000
        onTriggered: agent.running = true
    }
}
