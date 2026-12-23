// Standard physical positions for Drop's 65% ANSI matrix. Look up by row
// and column, never by array order or the user's current key assignment.
enum CSTM65 {
    static let firmware = "drop/cstm65/9b351000000141f5781c"
    static let fn = [4,11]
    private static let base: [[UInt16?]] = [
        [41,30,31,32,33,34,35,36,37,38,39,45,46,42,76],
        [43,20,26,8,21,23,28,24,12,18,19,47,48,49,74],
        [57,4,22,7,9,10,11,13,14,15,51,52,nil,40,75],
        [225,29,27,6,25,5,17,16,54,55,56,nil,229,82,78],
        [224,227,226,nil,nil,nil,44,nil,nil,nil,230,0x5221,80,81,79]
    ]

    // Only ordinary keys and reversible stock lighting actions are restorable.
    // Never synthesize a reset, bootloader, rollover or vendor command.
    private static let shortcuts: [UInt16:UInt16] = [
        41:53, 76:0xa8, 74:77, 75:0xa9, 78:0xaa,
        19:70, 47:71, 48:72, 82:75, 80:74, 81:78, 79:77,
        224:0x5222, 230:101,
        20:0x7820, 26:0x7827, 8:0x7829, 21:0x7823, 23:0x7825,
        4:0x7821, 22:0x7828, 7:0x782a, 9:0x7824, 10:0x7826,
        29:0x782b, 27:0x782c, 6:0x782d, 25:0x782e
    ]

    static func binding(_ position: [Int], layer: Int) -> UInt16? {
        guard position.count == 2, base.indices.contains(position[0]),
              base[position[0]].indices.contains(position[1]),
              let key = base[position[0]][position[1]] else { return nil }
        switch layer {
        case 0: return key
        case 1:
            if (30...39).contains(key) { return key + 28 }
            if key == 45 || key == 46 { return key + 23 }
            if key == 44 || key == 17 { return nil }
            return shortcuts[key] ?? 1
        case 2:
            // Built-in configuration actions on Fn + left Control.
            if [30,31,32,33,42,18,49,44].contains(key) { return nil }
            return 1
        case 3...7: return 1
        default: return nil
        }
    }
}

extension Snapshot {
    func defaultBinding(_ layer: Int, _ i: Int) -> UInt16? {
        guard editable, profile.board == CSTM65.firmware else { return nil }
        return CSTM65.binding(caps[i].matrix,layer:layer)
    }

    func physicalName(_ i: Int) -> String {
        Keys.label(defaultBinding(0,i) ?? profile.layers[0][i])
    }

    func canRestore(_ layer: Int, _ i: Int, in draft: Profile) -> Bool {
        guard !protected(layer,i), let code = defaultBinding(layer,i) else { return false }
        return code != draft.layers[layer][i]
    }

    func restore(_ layer: Int, _ i: Int, in draft: inout Profile) {
        guard canRestore(layer,i,in:draft), let code = defaultBinding(layer,i) else { return }
        draft.layers[layer][i] = code
    }
}

extension Profile {
    // A transparent Fn position uses its Base binding until explicitly changed.
    func modifierSource(_ layer: Int, _ i: Int) -> UInt16? {
        let value = layers[layer][i]
        let source = layer == 1 && value == 1 ? layers[0][i] : value
        guard source < 0x1000, (4...115).contains(source & 255) else { return nil }
        return source
    }

    mutating func setModifier(_ flag: UInt16, enabled: Bool, layer: Int, index: Int) {
        guard let code = modifierSource(layer,index) else { return }
        layers[layer][index] = enabled ? code | flag : code & ~flag
    }
}
