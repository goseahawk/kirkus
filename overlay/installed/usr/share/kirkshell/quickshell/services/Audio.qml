pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Speakers, microphone and app volumes (PipeWire)
Singleton {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool ready: Pipewire.ready && sink !== null

    readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
    readonly property real micVolume: source && source.audio ? source.audio.volume : 0
    readonly property bool micMuted: source && source.audio ? source.audio.muted : false

    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
    readonly property var sources: Pipewire.nodes.values.filter(n => !n.isSink && !n.isStream && n.audio && !(n.name || "").endsWith(".monitor"))
    // Apps playing sound
    readonly property var streams: Pipewire.nodes.values.filter(n => n.isSink && n.isStream && n.audio)

    PwObjectTracker {
        objects: [root.sink, root.source].concat(root.sinks).concat(root.sources).concat(root.streams).filter(o => o)
    }

    function setVolume(v) {
        if (!sink || !sink.audio) return;
        sink.audio.muted = false;
        sink.audio.volume = Math.max(0, Math.min(1, v));
    }

    function toggleMute() {
        if (sink && sink.audio) sink.audio.muted = !sink.audio.muted;
    }

    function setMicVolume(v) {
        if (!source || !source.audio) return;
        source.audio.muted = false;
        source.audio.volume = Math.max(0, Math.min(1, v));
    }

    function toggleMicMute() {
        if (source && source.audio) source.audio.muted = !source.audio.muted;
    }

    function nameOf(node) {
        if (!node) return "";
        return node.description || node.nickname || node.name;
    }

    function streamName(node) {
        const p = node.properties || {};
        return p["application.name"] || node.description || node.name || "";
    }

    function streamIcon(node) {
        const p = node.properties || {};
        return p["application.icon-name"] || p["application.process.binary"] || "";
    }

    function volumeIcon(v, m) {
        if (m || v <= 0.001) return "volume-x";
        return "volume-level-" + (v < 0.34 ? 0 : v < 0.67 ? 1 : 2);
    }

    function micIcon(v, m) {
        return m || v <= 0.001 ? "mic-off" : "mic";
    }
}
