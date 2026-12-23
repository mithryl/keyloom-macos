import Foundation
@main struct Probe {
    static func main() throws {
        let s = try Board(USB()).snapshot()
        print(s.name, s.caps.count, s.profile.layers.count, s.effects.count, s.editable)
        if s.editable && s.profile.board == CSTM65.firmware {
            // Exercise the editor against live state in memory only.
            var draft = s.profile
            var changed = 0
            for layer in draft.layers.indices {
                for i in s.caps.indices where s.canRestore(layer,i,in:draft) {
                    s.restore(layer,i,in:&draft)
                    changed += 1
                }
            }
            try s.validate(draft)
            print("Valid in-memory restore draft for",changed,"custom positions. No device writes.")
        }
    }
}
