import SwiftUI
import UniformTypeIdentifiers

@main struct KeyloomApp: App {
    var body: some Scene {
        Window("Keyloom",id:"main") {
            Editor().preferredColorScheme(.dark)
        }.windowStyle(.hiddenTitleBar).defaultSize(width:1050,height:770)
    }
}

@MainActor final class Session: ObservableObject {
    @Published var live: Snapshot?
    @Published var draft = Profile(board:"",layers:[],rgb:[])
    @Published var busy = false
    @Published var message = ""
    @Published var error = false
    @Published var layer = 0
    @Published var selected = 1
    @Published var lighting = true
    @Published var confirm = false
    @Published var discard = false
    @Published var stale = false

    var changed: Bool { live.map { draft != $0.profile } ?? false }
    var summary: String {
        guard let s = live else { return "" }
        let edits = zip(s.profile.layers.joined(), draft.layers.joined()).filter { $0 != $1 }.count
        var types = [String]()
        if edits > 0 { types.append("\(edits) key assignment" + (edits == 1 ? "" : "s")) }
        if s.profile.rgb != draft.rgb { types.append("lighting") }
        return types.joined(separator:" and ")
    }
    func refresh(apply: Bool = false) {
        guard !busy else { return }
        busy = true
        error = false
        let previous = live, edits = draft
        message = apply ? "Verifying the board and saving a backup…" : "Reading your keyboard…"
        DispatchQueue.global(qos:.userInitiated).async {
            let result = Result { () throws -> Snapshot in
                let device = try Board(USB())
                if apply, let previous {
                    return try device.apply(edits,to:previous) { text in
                        DispatchQueue.main.async { self.message = text }
                    }
                }
                return try device.snapshot()
            }
            DispatchQueue.main.async {
                self.busy = false
                switch result {
                case .success(let board):
                    self.stale = false
                    if !apply {
                        self.layer = 0
                        self.selected = min(1,board.caps.count-1)
                        self.lighting = board.canEditLighting
                    }
                    self.live = board
                    self.draft = board.profile
                    self.message = apply ? "Saved and verified on the keyboard." :
                        (board.editable ? "Select a key or click Fn to edit shortcuts." : "Read only. This model, layout or firmware did not pass the compatibility checks.")
                case .failure(let issue):
                    self.stale = true
                    self.error = true
                    self.message = issue.localizedDescription + (apply ? " Refresh before retrying." : "")
                }
            }
        }
    }

    func file(_ save: Bool) {
        guard let board = live else { return }
        do {
            if save {
                let panel = NSSavePanel()
                panel.nameFieldStringValue = "Keyloom profile.json"
                panel.allowedContentTypes = [.json]
                if panel.runModal() == .OK, let url = panel.url {
                    try JSONEncoder().encode(draft).write(to:url,options:.atomic)
                    message = "Profile saved locally."
                }
            } else {
                let panel = NSOpenPanel()
                panel.directoryURL = Profile.folder
                panel.allowedContentTypes = [.json]
                panel.allowsMultipleSelection = false
                if panel.runModal() == .OK, let url = panel.url {
                    let value = try Profile.load(url)
                    try board.validate(value)
                    draft = value
                    message = "Profile loaded. Review before applying."
                }
            }
            error = false
        } catch {
            self.error = true
            message = error.localizedDescription
        }
    }
}
