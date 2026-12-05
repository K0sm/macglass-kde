pragma Singleton
import QtQuick
import org.kde.plasma.plasma5support as P5Support

// System readouts for the desktop HUD (same sources as the violet theme's PerfPanel:
// /proc, df, lm-sensors, nvidia-smi).
Item {
    id: root

    property real cpu: 0
    property real ram: 0
    property real memoryUsedGiB: 0
    property real memoryTotalGiB: 0
    property real netDownKib: 0
    property real netUpKib: 0
    property real disk: 0
    property string diskUsed: "—"
    property string uptime: "—"
    property real loadAverage: 0
    property real cpuTemp: NaN
    property real gpu: NaN
    property real gpuTemp: NaN
    property real gpuPower: NaN
    property real vram: NaN
    property real vramUsedGiB: NaN
    property real vramTotalGiB: NaN
    property real psuPower: NaN
    property real caseTemp: NaN
    property var previousCpu: null
    property var previousNet: null

    function rounded(value) { return isNaN(value) ? "—" : Math.round(value); }

    function formatRate(kib) {
        if (isNaN(kib)) return "—";
        if (kib >= 1024 * 1024) return (kib / 1024 / 1024).toFixed(1) + "G";
        if (kib >= 1024) return (kib / 1024).toFixed(kib >= 10240 ? 0 : 1) + "M";
        return Math.round(kib) + "K";
    }

    function formatGiB(value) { return isNaN(value) ? "—" : value.toFixed(value >= 10 ? 0 : 1); }

    function firstInput(feature) {
        if (!feature) return NaN;
        for (const key in feature)
            if (key.endsWith("_input")) return Number(feature[key]);
        return NaN;
    }

    function parseStats(raw) {
        const blocks = raw.split("---VIOLET---");
        if (blocks.length < 7) return;

        const cpuParts = blocks[0].trim().split(/\s+/).slice(1).map(Number);
        if (cpuParts.length >= 4) {
            const idle = cpuParts[3] + (cpuParts[4] || 0);
            const total = cpuParts.reduce((a, b) => a + (b || 0), 0);
            if (previousCpu) {
                const totalDelta = total - previousCpu.total;
                const idleDelta = idle - previousCpu.idle;
                if (totalDelta > 0) cpu = Math.max(0, Math.min(1, (totalDelta - idleDelta) / totalDelta));
            }
            previousCpu = { total: total, idle: idle };
        }

        let memTotal = 0, memAvailable = 0;
        for (const line of blocks[1].split("\n")) {
            if (line.startsWith("MemTotal:")) memTotal = parseInt((line.match(/\d+/) || [0])[0]);
            if (line.startsWith("MemAvailable:")) memAvailable = parseInt((line.match(/\d+/) || [0])[0]);
        }
        if (memTotal > 0) {
            ram = Math.max(0, Math.min(1, 1 - memAvailable / memTotal));
            memoryTotalGiB = memTotal / 1048576;
            memoryUsedGiB = (memTotal - memAvailable) / 1048576;
        }

        let rx = 0, tx = 0;
        const netLines = blocks[2].split("\n");
        for (let n = 2; n < netLines.length; ++n) {
            const line = netLines[n].trim();
            if (!line || line.startsWith("lo:")) continue;
            const fields = line.split(/\s+/);
            if (fields.length >= 10) {
                rx += parseInt(fields[1]) || 0;
                tx += parseInt(fields[9]) || 0;
            }
        }
        const stamp = Date.now();
        if (previousNet) {
            const seconds = (stamp - previousNet.stamp) / 1000;
            if (seconds > 0) {
                netDownKib = Math.max(0, (rx - previousNet.rx) / 1024 / seconds);
                netUpKib = Math.max(0, (tx - previousNet.tx) / 1024 / seconds);
            }
        }
        previousNet = { rx: rx, tx: tx, stamp: stamp };

        const upSeconds = parseFloat(blocks[3]) || 0;
        const days = Math.floor(upSeconds / 86400);
        const hours = Math.floor((upSeconds % 86400) / 3600);
        uptime = days > 0 ? days + "G " + hours + "H" : hours + "H " + Math.floor((upSeconds % 3600) / 60) + "M";
        loadAverage = parseFloat(blocks[4]) || 0;

        const diskFields = blocks[5].trim().split(/\s+/);
        if (diskFields.length >= 6) {
            disk = (parseInt(diskFields[4]) || 0) / 100;
            diskUsed = diskFields[2];
        }
    }

    function parseSensors(raw) {
        const blocks = raw.split("---VIOLETGPU---");
        try {
            const sensorData = JSON.parse(blocks[0] || "{}");
            for (const chip in sensorData) {
                if (chip.startsWith("coretemp-"))
                    cpuTemp = firstInput(sensorData[chip]["Package id 0"]);
                if (chip.startsWith("corsairpsu-")) {
                    psuPower = firstInput(sensorData[chip]["power total"]);
                    caseTemp = firstInput(sensorData[chip]["case temp"]);
                }
            }
        } catch (error) {
            cpuTemp = NaN;
        }

        const values = (blocks[1] || "").trim().split("\n")[0].split(",");
        if (values.length >= 5) {
            gpu = Number(values[0]) / 100;
            const usedMiB = Number(values[1]);
            const totalMiB = Number(values[2]);
            vramUsedGiB = usedMiB / 1024;
            vramTotalGiB = totalMiB / 1024;
            vram = totalMiB > 0 ? usedMiB / totalMiB : NaN;
            gpuTemp = Number(values[3]);
            gpuPower = Number(values[4]);
        }
    }

    // the same probes as the alley shell, run by Plasma's executable engine; only while the column is visible
    readonly property string statsCmd: "sh -c " + JSON.stringify("head -1 /proc/stat; echo ---VIOLET---; head -5 /proc/meminfo; echo ---VIOLET---; cat /proc/net/dev; echo ---VIOLET---; cut -d' ' -f1 /proc/uptime; echo ---VIOLET---; cut -d' ' -f1 /proc/loadavg; echo ---VIOLET---; df -hP / | tail -1; echo ---VIOLET---")
    readonly property string sensorCmd: "sh -c " + JSON.stringify("LC_ALL=C sensors -j 2>/dev/null; echo ---VIOLETGPU---; nvidia-smi --query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw --format=csv,noheader,nounits 2>/dev/null")
    property bool active: true
    P5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: (source, data) => {
            const out = data["stdout"] || "";
            if (source === root.statsCmd) root.parseStats(out);
            else if (source === root.sensorCmd) root.parseSensors(out);
            disconnectSource(source);
        }
    }
    Timer {
        interval: 2000; running: root.active; repeat: true; triggeredOnStart: true
        onTriggered: exec.connectSource(root.statsCmd)
    }
    Timer {
        interval: 5000; running: root.active; repeat: true; triggeredOnStart: true
        onTriggered: exec.connectSource(root.sensorCmd)
    }
}
