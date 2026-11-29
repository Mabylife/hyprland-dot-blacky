pragma Singleton

import Quickshell
import Quickshell.Networking
import QtQuick

// Wi-Fi 掃描開關的唯一擁有者。Quickshell 在 scannerEnabled 開著時每 10 秒叫 NM 掃一次，
// 掃描中網卡會短暫離開目前頻道，網路會卡。以前每個 Picker 各自用 Binding 寫這個屬性，
// 兩個清單（bar 懸浮選單、控制中心）重疊開關時，Binding 停用會「還原」成別人設的值，
// 掃描可能卡在一直開著。現在誰要掃描就 hold，全部放掉才關
Singleton {
    id: root

    property var holders: []
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null

    function hold(who, on) {
        const h = holders.filter(x => x !== who);
        if (on) h.push(who);
        holders = h;
    }

    Binding {
        when: root.wifi !== null
        target: root.wifi
        property: "scannerEnabled"
        value: root.holders.length > 0
    }
}
