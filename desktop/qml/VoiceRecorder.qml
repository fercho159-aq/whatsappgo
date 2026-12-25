import QtQuick
import QtMultimedia
import QtCore

Item {
    id: root

    readonly property bool recording: recorder.recorderState === MediaRecorder.RecordingState
    signal finished(url path)
    signal failed(string message)
    property bool sendWhenStopped: false
    // Only macOS asks the reader before a program may listen, and Qt leaves
    // the asking to the program. Made by name because Qt 6.5 lacks the type.
    readonly property var permission: Qt.platform.os === "osx"
        ? Qt.createQmlObject("import QtCore\nMicrophonePermission {}", root) : null
    readonly property bool allowed: !permission || permission.status === Qt.PermissionStatus.Granted

    function start() {
        sendWhenStopped = true
        if (!allowed) {
            if (permission.status === Qt.PermissionStatus.Undetermined) {
                permission.request()
            } else {
                sendWhenStopped = false
                failed(qsTr("WhatsAppGo is not allowed to use the microphone. Allow it in System Settings, under Privacy & Security."))
            }
            return
        }
        recorder.outputLocation = StandardPaths.writableLocation(StandardPaths.TempLocation)
                + "/whatsappgo-voice-" + Date.now()
                + (recorder.mediaFormat.fileFormat === MediaFormat.Ogg ? ".ogg" : ".m4a")
        recorder.record()
    }

    // The answer can come after the reader has left the conversation, and
    // cancel() has then already dropped the recording.
    function resume() {
        if (sendWhenStopped && !recording)
            start()
    }
    Connections {
        target: root.permission
        function onStatusChanged() { Qt.callLater(root.resume) }
    }

    function stop() {
        recorder.stop()
    }

    function cancel() {
        // Set this before stop(): a stop can synchronously emit the state change.
        sendWhenStopped = false
        recorder.stop()
    }

    AudioInput { id: microphone }

    MediaRecorder {
        id: recorder
        mediaFormat.fileFormat: MediaFormat.Ogg
        mediaFormat.audioCodec: MediaFormat.AudioCodec.Opus
        Component.onCompleted: {
            // Apple's media framework cannot write Ogg Opus. Asked for it, Qt
            // wrote AAC under the .ogg name, which the recipient cannot play.
            if (!mediaFormat.isSupported(MediaFormat.Encode)) {
                mediaFormat.fileFormat = MediaFormat.Mpeg4Audio
                mediaFormat.audioCodec = MediaFormat.AudioCodec.AAC
            }
        }
        onRecorderStateChanged: {
            if (recorderState === MediaRecorder.StoppedState) {
                const shouldSend = root.sendWhenStopped
                root.sendWhenStopped = false
                if (shouldSend && actualLocation)
                    root.finished(actualLocation)
            }
        }
        onErrorOccurred: (error, errorString) => root.failed(errorString)
    }

    CaptureSession {
        audioInput: root.allowed ? microphone : null
        recorder: recorder
    }
}
