import Foundation

extension Profile {
    static var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Keyloom/Backups", isDirectory: true)
    }
    func backup() throws {
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of:":",with:"-")
        let url = Self.folder.appendingPathComponent("\(stamp)-\(UUID().uuidString.prefix(6)).json")
        try JSONEncoder().encode(self).write(to:url,options:.withoutOverwriting)
        guard try Self.load(url) == self else { throw Issue("Backup verification failed.") }
    }
    static func load(_ url: URL) throws -> Profile {
        guard let size = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize, size <= 128*1024 else {
            throw Issue("Profile is too large.")
        }
        return try JSONDecoder().decode(Profile.self,from:Data(contentsOf:url))
    }
}

extension Board {
    func apply(_ draft: Profile, to original: Snapshot, status: @escaping (String)->Void) throws -> Snapshot {
        try original.validate(draft)
        let live = try snapshot()
        guard live.caps == original.caps, live.profile == original.profile else {
            throw Issue("The board changed. Refresh and review before applying.")
        }
        try live.validate(draft)
        if draft == live.profile { return live }
        try live.profile.backup()
        try write(draft, live, status:status)
        let after = try snapshot()
        guard after.profile == draft else { throw Issue("Readback differs. Refresh and review your backup.") }
        return after
    }

    // Called only after a live identity, layout, profile and backup check.
    func write(_ draft: Profile, _ live: Snapshot, status: (String)->Void) throws {
        try live.validate(draft)
        let keysChanged = draft.layers != live.profile.layers
        var relock = false
        defer { if relock { _ = try? io.request([0,5]) } }
        if keysChanged {
            status("Tap Esc on the \(live.name) now to approve key changes.")
            relock = true
            if try read([0,3],1) != [2] {
                _ = try io.request([0,4])
                let deadline = ProcessInfo.processInfo.systemUptime + 5
                while try read([0,3],1) != [2] {
                    guard ProcessInfo.processInfo.systemUptime < deadline else {
                        throw Issue("Unlock timed out. Apply again and tap Esc within five seconds.")
                    }
                    Thread.sleep(forTimeInterval:0.075)
                }
            }
            status("Writing and checking key assignments…")
            for layer in draft.layers.indices {
                for i in live.caps.indices where live.profile.layers[layer][i] != draft.layers[layer][i] {
                    let code = draft.layers[layer][i]
                    let cap = live.caps[i]
                    _ = try io.request([5,3,UInt8(layer)] + cap.address + code.bytes)
                    guard try key(layer,cap) == code else { throw Issue("Key verification failed. Check your backup.") }
                }
            }
            _ = try io.request([0,5])
            guard try read([0,3],1) == [0] else { throw Issue("Reconnect the keyboard to confirm it is locked.") }
            relock = false
        }
        if draft.rgb != live.profile.rgb {
            status("Checking the lighting on your keyboard…")
            _ = try io.request([6,4,4]+draft.rgb)
            guard try read([6,4,3],7) == draft.rgb else { throw Issue("The board adjusted the lighting values. Refresh to check them.") }
            _ = try io.request([6,4,5])
        }
    }
}
