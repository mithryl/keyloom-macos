import Foundation

typealias Bytes = [UInt8]
struct Issue: LocalizedError {
    let message: String
    init(_ s: String) { message = s }
    var errorDescription: String? { message }
}

protocol Transport {
    var ids: Bytes { get }
    func request(_ body: Bytes) throws -> Bytes
}

final class USB: Transport {
    let handle: OpaquePointer
    let ids: Bytes
    init() throws {
        var status: Int32 = 0
        guard let board = connectBoard(&status) else {
            switch status {
            case 1: throw Issue("Connect a USB keyboard running XAP, then refresh.")
            case 2: throw Issue("Connect just one XAP keyboard at a time.")
            case 3: throw Issue("This keyboard uses an unsupported USB report format.")
            default: throw Issue(String(format:"USB access failed (%08X). Reconnect the keyboard and close other configurators.", status))
            }
        }
        handle = board
        ids = [0,1].flatMap { UInt16(truncatingIfNeeded: usbID(board, $0)).bytes }
    }
    deinit { disconnectBoard(handle) }

    func request(_ body: Bytes) throws -> Bytes {
        guard body.count <= 61 else { throw Issue("USB request too long.") }
        let token = Bytes([UInt8.random(in: 1...254), UInt8.random(in: 1...254)])
        let packet = token + [UInt8(body.count)] + body + Bytes(repeating: 0, count: 61-body.count)
        var reply = Bytes(repeating: 0, count: 64)
        let rc = exchangeReport(handle, packet, &reply)
        guard rc == 0 else { throw Issue("Keyboard stopped responding. Reconnect and refresh before applying changes.") }
        return try Self.decode(reply, token)
    }

    static func decode(_ reply: Bytes, _ token: Bytes) throws -> Bytes {
        guard reply.count == 64, reply.prefix(2).elementsEqual(token), reply[3] <= 60 else {
            throw Issue("Invalid XAP response.")
        }
        guard reply[2] == 1 else {
            throw Issue(reply[2] & 2 != 0 ? "Keyboard locked. Apply again and tap Esc." : "The firmware declined this request.")
        }
        return Array(reply[4..<(4+Int(reply[3]))])
    }
}

extension UInt16 {
    var bytes: Bytes { [UInt8(truncatingIfNeeded: self), UInt8(self >> 8)] }
}

struct Cap: Decodable, Equatable {
    let matrix: [Int]
    let x, y: Double
    let w, h: Double?
    var width: Double { w ?? 1 }
    var height: Double { h ?? 1 }
    var address: Bytes { matrix.map { UInt8($0) } }
}
struct Descriptor: Decodable {
    struct Layout: Decodable { let layout: [Cap] }
    struct Secure: Decodable { let unlock_sequence: [[Int]]? }
    struct Size: Decodable { let rows, cols: Int }
    let keyboard_name: String
    let keyboard_folder: String
    let matrix_size: Size
    let layouts: [String:Layout]
    let secure: Secure?
    static func parse(_ bytes: Bytes) throws -> Self {
        var output = Bytes(repeating: 0, count: 256*1024)
        let count = inflateConfig(bytes, Int32(bytes.count), &output, Int32(output.count))
        guard count > 0 else { throw Issue("The keyboard layout could not be decompressed.") }
        return try JSONDecoder().decode(Self.self, from: Data(output.prefix(Int(count))))
    }
    func keys(preferred name: String = "LAYOUT") throws -> [Cap] {
        guard let caps = (layouts[name] ?? layouts.sorted(by: { $0.key < $1.key }).first?.value)?.layout,
              (1...150).contains(caps.count), Set(caps.map(\.matrix)).count == caps.count,
              (1...32).contains(matrix_size.rows), (1...32).contains(matrix_size.cols),
              caps.allSatisfy({ key in
                  key.matrix.count == 2 && (0..<matrix_size.rows).contains(key.matrix[0])
                  && (0..<matrix_size.cols).contains(key.matrix[1])
                  && key.x >= 0 && key.y >= 0 && key.width >= 0.5 && key.height >= 0.5
                  && key.x+key.width <= 32 && key.y+key.height <= 12
              }) else { throw Issue("Unsupported physical layout.") }
        return caps
    }
}

struct Profile: Codable, Equatable {
    let board: String
    var layers: [[UInt16]]
    var rgb: Bytes
}

struct Snapshot {
    let name: String
    let caps: [Cap]
    let effects: [Int]
    let editable: Bool
    let profile: Profile
    let model: DropModel?
    let lightingWritable: Bool

    var experimental: Bool { model?.experimental == true }
    var canEditLighting: Bool { editable && lightingWritable && profile.rgb.count == 7 }
    var hasDefaults: Bool { editable && profile.board == CSTM65.firmware }
    var fnPosition: [Int]? { model?.fn }

    func validate(_ draft: Profile) throws {
        guard editable, model != nil, draft.board == profile.board,
              draft.layers.map(\.count) == profile.layers.map(\.count) else {
            throw Issue("Profile does not match this board and firmware.")
        }
        if draft.rgb != profile.rgb {
            guard canEditLighting, draft.rgb.count == 7, draft.rgb[0] <= 1,
                  effects.contains(Int(draft.rgb[1])), draft.rgb[6] == profile.rgb[6] else {
                throw Issue("Lighting is unsupported or incompatible with this profile.")
            }
        }
        for layer in draft.layers.indices {
            for i in caps.indices where draft.layers[layer][i] != profile.layers[layer][i] {
                let value = draft.layers[layer][i]
                let stockLight = value == defaultBinding(layer,i) && Keys.isLighting(value)
                guard !protected(layer,i), Keys.allowed(value, layer: layer, count:profile.layers.count) || stockLight else {
                    throw Issue("Profile contains an unsupported binding or changes a protected key.")
                }
            }
        }
    }

    func protected(_ layer: Int, _ index: Int) -> Bool {
        let position = caps[index].matrix
        if position == [0,0] || position == fnPosition { return true }
        if profile.board == CSTM65.firmware && defaultBinding(layer,index) == nil { return true }
        let code = profile.layers[layer][index]
        if code == defaultBinding(layer,index) && Keys.isLighting(code) { return false }
        return code >= 0x2000 && !(0x5221...0x522f).contains(code)
    }
}

final class Board {
    let io: Transport
    init(_ transport: Transport) { io = transport }
    func read(_ path: Bytes, _ length: Int) throws -> Bytes {
        let result = try io.request(path)
        guard result.count == length else { throw Issue("Unexpected response length from keyboard.") }
        return result
    }
    func word(_ path: Bytes) throws -> UInt16 {
        let b = try read(path,2)
        return UInt16(b[0]) | UInt16(b[1]) << 8
    }
    func key(_ layer: Int, _ cap: Cap) throws -> UInt16 {
        try word([4,3,UInt8(layer)] + cap.address)
    }
    func snapshot() throws -> Snapshot {
        guard try read([0,0],4) == [0,0,3,0] else { throw Issue("XAP 0.3 firmware is required.") }
        let systems = try read([0,2],4)[0]
        guard systems & 0x12 == 0x12,
              try read([1,1],4)[0] & 0x64 == 0x64, try read([4,1],4)[0] & 0x0c == 0x0c else {
            throw Issue("This device needs XAP 0.3 with a readable keymap.")
        }
        let identity = try io.request([1,2])
        guard identity.count >= 6, identity.prefix(4).elementsEqual(io.ids) else { throw Issue("USB identity mismatch.") }
        let length = Int(try word([1,5]))
        guard (1...32768).contains(length) else { throw Issue("Unsupported layout size.") }
        var blob = Bytes()
        while blob.count < length {
            let part = try io.request([1,6] + UInt16(blob.count).bytes)
            guard !part.isEmpty else { throw Issue("Incomplete layout data.") }
            blob += part.prefix(length-blob.count)
        }
        let info = try Descriptor.parse(blob)
        let model = DropModel.supported.first { $0.usb == io.ids && $0.folder == info.keyboard_folder }
        var caps = try info.keys(preferred:model?.layout ?? "LAYOUT")
        // Give new profiles stable key ordering even if firmware reorders the descriptor.
        // Keep the original CSTM65 profile format unchanged.
        if model?.experimental == true {
            caps.sort { $0.matrix.lexicographicallyPrecedes($1.matrix) }
        }
        let count = Int(try read([4,2],1)[0])
        guard (1...16).contains(count) else { throw Issue("Unsupported layer count.") }
        var effects = [Int](), lighting = Bytes()
        var lightCaps: UInt8 = 0
        if systems & 64 != 0, try read([6,1],4)[0] & 16 != 0 {
            lightCaps = try read([6,4,1],4)[0]
            if lightCaps & 12 == 12 {
                let bits = try read([6,4,2],8)
                effects = (0..<64).filter { (bits[$0/8] >> ($0%8)) & 1 == 1 }
                lighting = try read([6,4,3],7)
            }
        }
        let writableRGB = lightCaps & 62 == 62 && lighting.count == 7 &&
            lighting[0] <= 1 && effects.contains(Int(lighting[1]))
        var editable = false
        if let model, model.matches(info,caps), (2...16).contains(count),
           info.layouts[model.layout] != nil || info.layouts.count == 1,
           model.experimental || (count == 8 && writableRGB),
           systems & 32 != 0, try read([0,1],4)[0] & 56 == 56,
           try read([5,1],4)[0] & 12 == 12, try read([5,2],1)[0] == count {
            editable = true
        }
        let layers = try (0..<count).map { n in try caps.map { try key(n,$0) } }
        let tag = info.keyboard_folder + "/" + identity.map { String(format:"%02x",$0) }.joined()
        return Snapshot(name:model?.name ?? info.keyboard_name,caps:caps,effects:effects,editable:editable,
                        profile:Profile(board:tag,layers:layers,rgb:lighting),model:model,lightingWritable:writableRGB)
    }
}
