import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons

Item {
    id: root

    property var pluginApi: null

    // Calendar state
    property string meetingTitle: ""
    property string meetingTimeLabel: ""
    property string meetingUrl: ""
    property bool hasMeeting: false
    property bool isFetching: false
    property string fetchError: ""
    property real meetingStartTs: 0  // Unix timestamp of next event start

    readonly property string pluginDir: Qt.resolvedUrl(".").toString().replace("file://", "")
    readonly property var cfg: pluginApi?.pluginSettings ?? ({})
    readonly property var defaults: pluginApi?.manifest?.metadata?.defaultSettings ?? ({})

    readonly property string icsUrl: cfg.icsUrl ?? defaults.icsUrl ?? ""
    readonly property bool isConfigured: icsUrl.length > 0
    readonly property int refreshInterval: cfg.refreshInterval ?? defaults.refreshInterval ?? 300
    readonly property int maxTitleLength: cfg.maxTitleLength ?? defaults.maxTitleLength ?? 30

    Process {
        id: fetchProcess
        command: [
            "python3", root.pluginDir + "fetch_calendar.py", "fetch",
            "--ics-url", root.icsUrl,
            "--max-title", root.maxTitleLength.toString()
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root.isFetching = false
                var raw = this.text.trim()
                if (!raw) { root.hasMeeting = false; root.fetchError = ""; return }
                try {
                    var data = JSON.parse(raw)
                    if (data.error) {
                        root.fetchError = data.error
                        root.hasMeeting = false
                        Logger.w("NextMeeting", "fetch error:", data.error)
                    } else if (data.title) {
                        root.hasMeeting = true
                        root.meetingTitle = data.title
                        root.meetingStartTs = data.start_ts ?? 0
                        root.meetingTimeLabel = root.meetingStartTs > 0 ? root.calcTimeLabel(root.meetingStartTs) : ""
                        root.meetingUrl = data.url ?? ""
                        root.fetchError = ""
                        Logger.d("NextMeeting", "Next:", data.title, root.meetingTimeLabel)
                    } else {
                        root.hasMeeting = false
                        root.meetingTitle = ""
                        root.meetingTimeLabel = ""
                        root.meetingUrl = ""
                        root.fetchError = ""
                    }
                } catch (e) {
                    root.fetchError = "Parse error"
                    Logger.e("NextMeeting", "fetch parse error:", e.message)
                }
            }
        }
    }

    // Re-fetch calendar data on interval
    Timer {
        interval: root.refreshInterval * 1000
        running: root.isConfigured
        repeat: true
        onTriggered: { if (root.isConfigured) { root.isFetching = true; fetchProcess.running = true } }
    }

    // Update time label every minute without re-fetching
    Timer {
        interval: 60000
        running: root.hasMeeting && root.meetingStartTs > 0
        repeat: true
        onTriggered: {
            if (root.meetingStartTs > 0)
                root.meetingTimeLabel = root.calcTimeLabel(root.meetingStartTs)
        }
    }

    function calcTimeLabel(ts) {
        var diffSec = Math.round(ts - Date.now() / 1000)
        if (diffSec < -60)   return "started " + Math.floor(Math.abs(diffSec) / 60) + "m ago"
        if (diffSec < 0)     return "starting now"
        if (diffSec < 60)    return "in <1m"
        if (diffSec < 3600)  return "in " + Math.round(diffSec / 60) + "m"
        var h = Math.floor(diffSec / 3600)
        var m = Math.round((diffSec % 3600) / 60)
        if (diffSec < 86400) return m > 0 ? "in " + h + "h " + m + "m" : "in " + h + "h"
        var d = new Date(ts * 1000)
        return d.toLocaleTimeString([], {hour: "2-digit", minute: "2-digit"})
    }

    function refreshNow() {
        if (root.isConfigured) { root.isFetching = true; fetchProcess.running = true }
    }

    // Called by Panel after saving a new URL
    function onUrlSaved() {
        root.isFetching = true
        fetchProcess.running = true
    }

    Component.onCompleted: {
        Logger.i("NextMeeting", "Main loaded, configured:", root.isConfigured)
        if (root.isConfigured) { root.isFetching = true; fetchProcess.running = true }
    }
}
