import Foundation

enum Keys {
    // KC_MEDIA_PLAY_PAUSE lets the active player own the playback state.
    static let playPause: UInt16 = 0x00ae
    static let names: [UInt16:String] = {
        var map: [UInt16:String] = [
            0:"Off",1:"Inherit",40:"Return",41:"Esc",42:"⌫",43:"Tab",44:"Space",45:"-",46:"=",
            47:"[",48:"]",49:"\\",51:";",52:"'",53:"`",54:",",55:".",56:"/",57:"Caps",
            70:"Print",71:"Scroll",72:"Pause/Break",73:"Ins",74:"Home",75:"PgUp",76:"Del",
            77:"End",78:"PgDn",79:"→",80:"←",81:"↓",82:"↑",
            83:"Num",84:"KP /",85:"KP *",86:"KP −",87:"KP +",88:"KP ↵",98:"KP 0",99:"KP .",101:"Menu",
            0xa8:"Mute",0xa9:"Vol +",0xaa:"Vol −",0xab:"Next",0xac:"Prev",0xad:"Stop",playPause:"Play/Pause",
            224:"⌃",225:"⇧",226:"⌥",227:"⌘",228:"R⌃",229:"R⇧",230:"R⌥",231:"R⌘"
        ]
        for (n,char) in "ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890".enumerated() { map[UInt16(n+4)] = String(char) }
        for n in 1...24 { map[UInt16(n <= 12 ? 57+n : 91+n)] = "F\(n)" }
        for n in 1...9 { map[UInt16(88+n)] = "KP \(n)" }
        for n in 1...15 { map[UInt16(0x5220+n)] = n == 1 ? "Fn" : "Fn \(n)" }
        return map
    }()
    static let mods: [(UInt16,String)] = [(0x100,"⌃"),(0x400,"⌥"),(0x200,"⇧"),(0x800,"⌘")]
    static let special: [UInt16:String] = [
        0x7820:"Light",0x7821:"Effect",0x7823:"Hue +",0x7824:"Hue −",0x7825:"Sat +",0x7826:"Sat −",
        0x7827:"LED +",0x7828:"LED −",0x7829:"Faster",0x782a:"Slower",0x782b:"Solid",
        0x782c:"Pulse",0x782d:"Cycle",0x782e:"Swirl",0x7c03:"Reset",0x7c00:"Boot",0x7013:"NKRO"
    ]
    static func isLighting(_ code: UInt16) -> Bool {
        (0x7820...0x782e).contains(code) && special[code] != nil
    }
    static func label(_ code: UInt16) -> String {
        if let name = names[code] ?? special[code] { return name }
        if code < 0x1000, let key = names[code & 255] {
            return mods.filter { code & $0.0 != 0 }.map { $0.1 }.joined() + key
        }
        return String(format:"%04X",code)
    }
    static func allowed(_ code: UInt16, layer: Int, count: Int = 8) -> Bool {
        if (0x5221...0x522f).contains(code) {
            let target = Int(code-0x5220)
            return target > layer && target < count
        }
        let key = code & 255
        guard code < 0x1000, names[key] != nil, key != 0, key != 1 || layer > 0 else { return false }
        return code < 256 || (4...115).contains(key)
    }
    static func choices(_ layer: Int, count: Int = 8) -> [UInt16] {
        names.keys.filter { allowed($0,layer:layer,count:count) }.sorted()
    }
    static let effectNames = [
        "Solid","Letters & modifiers","Vertical gradient","Horizontal gradient","Breathing","Saturation band",
        "Brightness band","Pinwheel saturation","Pinwheel brightness","Spiral saturation","Spiral brightness",
        "Color cycle","Horizontal wave","Vertical wave","Inward wave","Dual inward wave","Rainbow chevron",
        "Pinwheel","Spiral","Dual beacon","Rainbow beacon","Rainbow pinwheels","Raindrops","Jellybean rain",
        "Breathing hue","Pendulum","Hue wave","Pixel fractal","Pixel flow","Pixel rain","Typing heatmap",
        "Digital rain","Simple reactive","Reactive","Wide reactive","Multiple wide","Cross","Multiple cross",
        "Nexus","Multiple nexus","Splash","Multi splash","Solid splash","Solid multi splash"
    ]
    static func effect(_ i: Int) -> String {
        effectNames.indices.contains(i) ? effectNames[i] : "Effect \(i)"
    }
}
