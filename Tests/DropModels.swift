import Foundation

// Synthetic XAP device. Model facts are independent of the app's matching table.
// No USB, firmware binary, saved profile or personal hardware dump is used.
private struct Fixture {
    let name: String
    let folder: String
    let usb: Bytes
    let rows, cols, count: Int
    let missing: Set<Int>
    let fn: [Int]
    let layout: String

    func descriptor(unlock: [[Int]] = [[0,0]], swapGap: Bool = false) throws -> Bytes {
        var keys = [[String:Any]]()
        for n in 0..<(rows*cols) where !missing.contains(n) {
            let pos = swapGap && n == 1 ? missing.min()! : n
            keys.append(["matrix":[pos/cols,pos%cols],"x":n%cols,"y":n/cols])
        }
        let json: [String:Any] = [
            "keyboard_name":name,"keyboard_folder":folder,
            "matrix_size":["rows":rows,"cols":cols],
            "secure":["unlock_sequence":unlock],
            "layouts":[layout:["layout":keys]]
        ]
        let input = Pipe(), output = Pipe(), gzip = Process()
        gzip.executableURL = URL(fileURLWithPath:"/usr/bin/gzip")
        gzip.arguments = ["-cn"]
        gzip.standardInput = input
        gzip.standardOutput = output
        try gzip.run()
        input.fileHandleForWriting.write(try JSONSerialization.data(withJSONObject:json))
        input.fileHandleForWriting.closeFile()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        gzip.waitUntilExit()
        guard gzip.terminationStatus == 0 else { throw Issue("Test descriptor compression failed.") }
        return Bytes(data)
    }
}

private let examples: [Fixture] = [
    Fixture(name:"CSTM65",folder:"drop/cstm65",usb:[0x9b,0x35,16,0],rows:5,cols:15,count:67,
            missing:[42,56,63,64,65,67,68,69],fn:[4,11],layout:"LAYOUT_65_ansi_blocker"),
    Fixture(name:"CSTM80",folder:"drop/cstm80",usb:[0x9b,0x35,4,0],rows:6,cols:17,count:88,
            missing:[63,65,66,67,79,81,82,84,88,89,90,92,93,94],fn:[5,11],layout:"LAYOUT_tkl_f13_ansi"),
    Fixture(name:"SENSE75",folder:"drop/sense75",usb:[0x9b,0x35,1,0],rows:6,cols:15,count:82,
            missing:[58,72,74,78,79,81,82,86],fn:[5,9],layout:"LAYOUT"),
    Fixture(name:"CTRL V1",folder:"drop/ctrl/v1",usb:[0xd8,4,0xd2,0xee],rows:11,cols:8,count:87,
            missing:[87],fn:[5,5],layout:"LAYOUT_tkl_ansi"),
    Fixture(name:"CTRL V2",folder:"drop/ctrl/v2",usb:[0x9b,0x35,9,0],rows:11,cols:8,count:87,
            missing:[87],fn:[5,5],layout:"LAYOUT_tkl_ansi"),
    Fixture(name:"ALT V1",folder:"drop/alt/v1",usb:[0xd8,4,0xd3,0xee],rows:5,cols:15,count:67,
            missing:[42,46,63,64,65,67,68,69],fn:[4,11],layout:"LAYOUT_65_ansi_blocker"),
    Fixture(name:"ALT V2",folder:"drop/alt/v2",usb:[0x9b,0x35,6,0],rows:5,cols:15,count:67,
            missing:[42,46,63,64,65,67,68,69],fn:[4,11],layout:"LAYOUT_65_ansi_blocker"),
    Fixture(name:"SHIFT V1",folder:"drop/shift/v1",usb:[0xd8,4,0x65,0xee],rows:8,cols:13,count:99,
            missing:[9,12,25,102,103],fn:[7,7],layout:"LAYOUT_1800_ansi"),
    Fixture(name:"SHIFT V2",folder:"drop/shift/v2",usb:[0x9b,0x35,12,0],rows:8,cols:13,count:99,
            missing:[9,12,25,102,103],fn:[7,7],layout:"LAYOUT_1800_ansi")
]

private final class ModelDevice: Transport {
    var ids, blob: Bytes
    let layers: UInt8
    var writableLayers: UInt8
    var rgb: Bytes = [1,0,100,128,129,30,255]
    var systems: UInt8 = 0x7f
    var lightCaps: UInt8 = 62
    var unlocked = false
    var saved = false
    var writes = [Bytes:Bytes]()

    init(_ fixture: Fixture, descriptor: Bytes, count: UInt8) {
        ids = fixture.usb
        blob = descriptor
        layers = count
        writableLayers = count
    }

    func request(_ q: Bytes) throws -> Bytes {
        switch q {
        case [0,0]: return [0,0,3,0]
        case [0,1]: return [63,0,0,0]
        case [0,2]: return [systems,0,0,0]
        case [0,3]: return [unlocked ? 2 : 0]
        case [0,4]: unlocked = true
        case [0,5]: unlocked = false
        case [1,1]: return [255,3,0,0]
        case [1,2]: return ids + [0,1,0,0,0,0]
        case [1,5]: return UInt16(blob.count).bytes
        case [4,1],[5,1]: return [14,0,0,0]
        case [4,2]: return [layers]
        case [5,2]: return [writableLayers]
        case [6,1]: return [18,0,0,0]
        case [6,4,1]: return [lightCaps,0,0,0]
        case [6,4,2]: return [3,0,0,0,0,0,0,0]
        case [6,4,3]: return rgb
        case [6,4,5]: saved = true
        default:
            if q.starts(with:[1,6]) && q.count == 4 {
                let offset = Int(q[2])+256*Int(q[3])
                return Array(blob.dropFirst(offset).prefix(32))
            } else if q.starts(with:[4,3]) && q.count == 5 {
                return writes[Array(q.dropFirst(2))] ?? [4,0]
            } else if q.starts(with:[5,3]) && q.count == 7 && unlocked {
                writes[Array(q[2...4])] = Array(q.suffix(2))
            } else if q.starts(with:[6,4,4]) && q.count == 10 {
                rgb = Array(q.suffix(7))
            } else { throw Issue("Unexpected XAP command in model simulation.") }
        }
        return []
    }
}

extension Tests {
    static func testModels() throws {
        for f in examples {
            let primary = f.name == "CSTM65"
            let blob = try f.descriptor()
            let dev = ModelDevice(f,descriptor:blob,count:primary ? 8 : 4)
            let board = Board(dev)
            let s = try board.snapshot()
            precondition(s.name == f.name && s.editable && s.experimental == !primary && s.canEditLighting)
            precondition(s.caps.count == f.count && s.fnPosition == f.fn)
            let fn = s.caps.firstIndex { $0.matrix == f.fn }!
            let key = s.caps.firstIndex { $0.matrix == [0,1] }!
            let esc = s.caps.firstIndex { $0.matrix == [0,0] }!
            precondition(s.protected(0,fn) && s.protected(1,esc))
            precondition(!s.hasDefaults && s.defaultBinding(0,key) == nil)
            var draft = s.profile
            draft.layers[1][key] = Keys.playPause
            draft.rgb[2] = 74
            try board.write(draft,s) { _ in }
            let readback = try board.snapshot()
            precondition(dev.saved && !dev.unlocked && readback.profile == draft)
            precondition(dev.writes == [[1,0,1]:[0xae,0]])
            try board.write(s.profile,readback) { _ in }
            let restored = try board.snapshot()
            precondition(restored.profile == s.profile)
            draft.layers[0][fn] = 5
            rejects { try s.validate(draft) }
            let other = Profile(board:"another model",layers:s.profile.layers,rgb:s.profile.rgb)
            rejects { try s.validate(other) }
            dev.ids = examples[primary ? 5 : 0].usb
            let wrong = try board.snapshot()
            precondition(!wrong.editable)
            rejects { try board.write(draft,wrong) { _ in } }
            dev.ids = f.usb
            dev.writableLayers = 1
            let inconsistent = try board.snapshot()
            precondition(!inconsistent.editable)
            dev.writableLayers = dev.layers
            dev.blob = try f.descriptor(swapGap:true)
            let malformed = try board.snapshot()
            precondition(!malformed.editable)
            dev.blob = try f.descriptor(unlock:[[1,0]])
            let unsupported = try board.snapshot()
            precondition(!unsupported.editable)
            dev.blob = blob
            dev.lightCaps = 14
            let limited = try board.snapshot()
            precondition(!limited.canEditLighting && limited.editable == !primary)
            var badRGB = limited.profile
            badRGB.rgb[2] = 42
            rejects { try limited.validate(badRGB) }
            dev.systems = 0x3f
            let keysOnly = try board.snapshot()
            precondition(keysOnly.profile.rgb.isEmpty && keysOnly.editable == !primary)
            if !primary {
                var keys = keysOnly.profile
                keys.layers[1][key] = 5
                try keysOnly.validate(keys)
                keys.layers[0][key] = 0x5224
                rejects { try keysOnly.validate(keys) }
                precondition(!Keys.choices(0,count:4).contains(0x5224))
            }
            print("Simulation OK •",f.name,f.count,"keys")
        }
    }
}
