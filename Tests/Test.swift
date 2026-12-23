import Foundation

func rejects(_ f: () throws -> Void) {
    do { try f(); fatalError("Expected rejection") } catch {}
}

final class Sim: Transport {
    var ids: Bytes = [0x9b,0x35,0x10,0]
    var requests: [Bytes] = []
    var locked = true
    var refuse = false
    var corrupt = false
    var colorMismatch = false
    var key: UInt16 = 4
    var fnKey: UInt16 = 0x7820
    var rgb: Bytes = [1,0,208,79,191,0,255]
    func request(_ q: Bytes) throws -> Bytes {
        requests.append(q)
        switch q {
        case [0,3]: return [locked ? 0 : 2]
        case [0,4]: locked = false
        case [0,5]: locked = true
        case [4,3,0,1,1]: return corrupt ? [0,0] : key.bytes
        case [4,3,1,1,1]: return fnKey.bytes
        case [6,4,3]: return colorMismatch ? [0]+Array(rgb.dropFirst()) : rgb
        case [6,4,5]: break
        default:
            if q.starts(with:[5,3,0,1,1]) && q.count == 7 && !locked && !refuse {
                key = UInt16(q[5]) | UInt16(q[6]) << 8
            } else if q.starts(with:[5,3,1,1,1]) && q.count == 7 && !locked && !refuse {
                fnKey = UInt16(q[5]) | UInt16(q[6]) << 8
            } else if q.starts(with:[6,4,4]) && q.count == 10 {
                rgb = Array(q.dropFirst(3))
            } else { throw Issue("Unexpected or declined report") }
        }
        return []
    }
}

@main struct Tests {
    static let testModel = DropModel.supported.first { $0.folder == "drop/cstm65" }!
    static func main() throws {
        try testDefaultsAndFn()
        try testModels()
        let token: Bytes = [23,45]
        let ok: Bytes = token + [1,2,4,8] + Bytes(repeating:0,count:58)
        let value = try USB.decode(ok,token)
        precondition(value == [4,8])
        rejects { _ = try USB.decode(ok,[8,9]) }
        rejects { _ = try USB.decode([1],token) }
        for bad in [[2,2],[0,0],[1,61]] as [Bytes] {
            var data = ok
            data.replaceSubrange(2...3,with:bad)
            rejects { _ = try USB.decode(data,token) }
        }
        let mock = Sim(), io = Board(mock)
        let caps = [[0,0],[1,1],[4,11],[2,4]].map { Cap(matrix:$0,x:0,y:0,w:nil,h:nil) }
        let base = Profile(board:"test",layers:[[41,4,0x5221,0x7c00],[1,1,1,1]],rgb:mock.rgb)
        let live = Snapshot(name:"Test",caps:caps,effects:[0,1],editable:true,profile:base,model:testModel,lightingWritable:true)
        let other = Snapshot(name:"Other",caps:caps,effects:[0,1],editable:false,profile:base,model:nil,lightingWritable:false)
        rejects { try io.write(base,other) { _ in } }
        var p = base
        for (i,code) in [(0,4),(1,0x7c00),(1,0x7c03),(1,0),(1,1),(2,4),(3,4)] {
            p = base
            p.layers[0][i] = UInt16(code)
            rejects { try io.write(p,live) { _ in } }
        }
        p = base
        p.rgb[1] = 55
        rejects { try live.validate(p) }
        p.rgb = []
        rejects { try live.validate(p) }
        p = base
        p.layers[1] = []
        rejects { try live.validate(p) }
        precondition(mock.requests.isEmpty)
        p = base
        // Existing Play bindings and new Fn assignments use the same toggle.
        for layer in [0,1] {
            let toggles = Keys.choices(layer).filter { Keys.label($0) == "Play/Pause" }
            precondition(toggles == [0x00ae])
        }
        precondition(Keys.label(72) == "Pause/Break" && Keys.label(0xad) == "Stop")
        p.layers[1][1] = Keys.playPause
        try io.write(p,live) { _ in }
        precondition(mock.fnKey == 0xae && mock.key == 4 && mock.locked)
        precondition(mock.requests.contains([5,3,1,1,1,0xae,0]))
        p = base
        p.layers[0][1] = 0x0a16
        precondition(Keys.label(0x0a16) == "⇧⌘S")
        try io.write(p,live) { _ in }
        precondition(mock.locked && mock.key == 0x0a16)
        precondition(mock.requests.contains([5,3,0,1,1,0x16,0x0a]))
        precondition(!mock.requests.contains([6,4,5]))
        mock.refuse = true
        rejects { try io.write(p,live) { _ in } }
        precondition(mock.locked)
        mock.refuse = false
        mock.corrupt = true
        rejects { try io.write(p,live) { _ in } }
        precondition(mock.locked)
        p = base
        p.rgb[2] = 70
        mock.requests = []
        mock.colorMismatch = true
        rejects { try io.write(p,live) { _ in } }
        precondition(!mock.requests.contains([6,4,5]))
        mock.colorMismatch = false
        mock.requests = []
        try io.write(p,live) { _ in }
        precondition(mock.requests == [[6,4,4]+p.rgb,[6,4,3],[6,4,5]])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:url) }
        try JSONEncoder().encode(p).write(to:url)
        let loaded = try Profile.load(url)
        precondition(loaded == p)
        try Data("{}".utf8).write(to:url)
        rejects { _ = try Profile.load(url) }
        rejects { _ = try Descriptor.parse([1,2,3]) }
        print("OK • packets, profile checks, reserved keys, shortcut encoding, write order, relock, RGB verification, JSON")
    }
}

extension Tests {
    static func testDefaultsAndFn() throws {
        let sim = Sim(), device = Board(sim)
        // Deliberately shuffled. Physical positions must survive remaps and layout order.
        let caps = [[1,1],[1,7],[0,1],[4,6],[4,11],[0,0]].map {
            Cap(matrix:$0,x:0,y:0,w:nil,h:nil)
        }
        let base = Profile(board:CSTM65.firmware,
                           layers:[[4,24,30,44,0x5221,41],[0x7820,1,58,0x7c03,1,53]],rgb:sim.rgb)
        func board(_ saved: Profile) -> Snapshot {
            Snapshot(name:"CSTM65",caps:caps,effects:[0],editable:true,profile:saved,model:testModel,lightingWritable:true)
        }
        let live = board(base)
        precondition(live.physicalName(0) == "Q")
        precondition(live.canRestore(0,0,in:base))
        var draft = base
        live.restore(0,0,in:&draft)
        precondition(draft.layers[0][0] == 20 && draft.layers[1] == base.layers[1])
        precondition(!live.canRestore(0,0,in:draft))
        try device.write(draft,live) { _ in }
        precondition(sim.key == 20 && sim.fnKey == 0x7820 && sim.locked)
        let restored = board(draft)
        let before = draft
        draft.layers[1][0] = 0x0a16
        try device.write(draft,restored) { _ in }
        precondition(sim.key == 20 && sim.fnKey == 0x0a16 && sim.locked)
        let afterSave = board(draft)
        afterSave.restore(1,0,in:&draft)
        precondition(draft == before)
        try device.write(draft,afterSave) { _ in }
        precondition(sim.fnKey == 0x7820 && sim.key == 20 && sim.locked)
        precondition(sim.requests.contains([5,3,1,1,1,0x20,0x78]))
        draft.setModifier(0x800,enabled:true,layer:1,index:1)
        precondition(draft.layers[1][1] == 0x0818 && draft.layers[0][1] == 24)
        try restored.validate(draft)
        restored.restore(1,1,in:&draft)
        precondition(draft == before)
        draft.layers[1][2] = 0xae
        restored.restore(1,2,in:&draft)
        precondition(draft.layers[1][2] == 58)
        for (i,code) in [(0,0x7821),(1,0x7820),(1,0x7c00),(3,4),(4,4),(5,4)] {
            var invalid = before
            invalid.layers[1][i] = UInt16(code)
            rejects { try restored.validate(invalid) }
        }
        let unknown = Profile(board:"unknown",layers:base.layers,rgb:sim.rgb)
        precondition(!board(unknown).canRestore(0,0,in:unknown))
        precondition(board(unknown).protected(1,0))
        var mapped = 0
        for r in 0..<5 {
            for c in 0..<15 {
                for layer in 0..<8 {
                    if let code = CSTM65.binding([r,c],layer:layer) {
                        precondition(Keys.allowed(code,layer:layer) || (layer == 1 && Keys.isLighting(code)))
                        mapped += 1
                    }
                }
            }
        }
        precondition(mapped == 526)
        print("OK • saved Base and Fn restore, inherited shortcuts, exact lighting defaults, protected keys, firmware scope")
    }
}
