import Foundation

// Hardware facts from keyboards/drop in Massdrop's XAP branch and QMK.
// Gaps are unused switches, flattened as row * columns + column.
// In particular, the 67-key ALT and CSTM65 have different matrices.
struct DropModel {
    let name: String
    let folder: String
    let vendor: UInt16
    let product: UInt16
    let layout: String
    let rows: Int
    let columns: Int
    let gaps: Set<Int>
    let fn: [Int]

    var experimental: Bool { folder != "drop/cstm65" }
    var usb: Bytes { vendor.bytes + product.bytes }

    static let supported: [DropModel] = {
        var models = [
            DropModel(name:"CSTM65",folder:"drop/cstm65",vendor:0x359b,product:0x0010,
                      layout:"LAYOUT_65_ansi_blocker",rows:5,columns:15,gaps:[42,56,63,64,65,67,68,69],fn:[4,11]),
            DropModel(name:"CSTM80",folder:"drop/cstm80",vendor:0x359b,product:0x0004,
                      layout:"LAYOUT_tkl_f13_ansi",rows:6,columns:17,
                      gaps:[63,65,66,67,79,81,82,84,88,89,90,92,93,94],fn:[5,11]),
            DropModel(name:"SENSE75",folder:"drop/sense75",vendor:0x359b,product:0x0001,
                      layout:"LAYOUT",rows:6,columns:15,gaps:[58,72,74,78,79,81,82,86],fn:[5,9])
        ]
        for revision in 1...2 {
            let vendor: UInt16 = revision == 1 ? 0x04d8 : 0x359b
            models += [
                DropModel(name:"CTRL V\(revision)",folder:"drop/ctrl/v\(revision)",vendor:vendor,
                          product:revision == 1 ? 0xeed2 : 0x0009,
                          layout:"LAYOUT_tkl_ansi",rows:11,columns:8,gaps:[87],fn:[5,5]),
                DropModel(name:"ALT V\(revision)",folder:"drop/alt/v\(revision)",vendor:vendor,
                          product:revision == 1 ? 0xeed3 : 0x0006,
                          layout:"LAYOUT_65_ansi_blocker",rows:5,columns:15,
                          gaps:[42,46,63,64,65,67,68,69],fn:[4,11]),
                DropModel(name:"SHIFT V\(revision)",folder:"drop/shift/v\(revision)",vendor:vendor,
                          product:revision == 1 ? 0xee65 : 0x000c,
                          layout:"LAYOUT_1800_ansi",rows:8,columns:13,gaps:[9,12,25,102,103],fn:[7,7])
            ]
        }
        return models
    }()

    func matches(_ info: Descriptor, _ caps: [Cap]) -> Bool {
        guard info.matrix_size.rows == rows, info.matrix_size.cols == columns,
              info.secure?.unlock_sequence == [[0,0]],
              caps.count == rows * columns - gaps.count,
              caps.contains(where: { $0.matrix == [0,0] && $0.x == 0 && $0.y == 0 }),
              caps.contains(where: { $0.matrix == fn }) else { return false }
        // Descriptor.keys already checks uniqueness and bounds.
        return caps.allSatisfy { !gaps.contains($0.matrix[0] * columns + $0.matrix[1]) }
    }
}
