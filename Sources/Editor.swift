import SwiftUI

private let ice = Color(red:0.38,green:0.88,blue:0.98)
private let muted = Color(red:0.69,green:0.69,blue:0.77)
private let spectrum = LinearGradient(colors:[ice,Color(red:0.68,green:0.56,blue:1),Color(red:1,green:0.47,blue:0.75)],startPoint:.leading,endPoint:.trailing)

struct Editor: View {
    @StateObject private var session = Session()
    var body: some View {
        VStack(spacing:20) {
            HStack(spacing:12) {
                Image(systemName:"keyboard").font(.system(size:25,weight:.light)).foregroundStyle(ice)
                Text("Keyloom").font(.system(size:21,weight:.semibold,design:.rounded))
                Spacer()
                if let board = session.live {
                    Menu("Profiles") {
                        Button("Save profile…") { session.file(true) }
                        Button("Load profile or backup…") { session.file(false) }.disabled(!board.editable)
                        Button("Show backups in Finder") { NSWorkspace.shared.open(Profile.folder) }
                            .disabled(!FileManager.default.fileExists(atPath:Profile.folder.path))
                    }.fixedSize().disabled(session.busy)
                }
                Button { if session.changed { session.discard = true } else { session.refresh() } }
                label: { Label("Refresh", systemImage:"arrow.clockwise") }.disabled(session.busy)
            }
            if let board = session.live {
                Controls(s:session,board:board).disabled(session.busy)
            } else {
                Spacer()
                Image(systemName:"cable.connector").font(.system(size:48,weight:.thin)).foregroundStyle(ice)
                Text(session.busy ? "Reading the keyboard" : "Waiting for a keyboard").font(.title)
                Text("Connect one XAP 0.3 keyboard over USB.").foregroundStyle(muted)
                Spacer()
            }
            HStack(spacing:14) {
                if session.busy { ProgressView().controlSize(.small) }
                Text(session.message).foregroundStyle(session.error ? .orange : session.busy ? ice : muted)
                    .fixedSize(horizontal:false,vertical:true).textSelection(.enabled)
                Spacer()
                if session.changed && !session.busy {
                    Button("Discard") {
                        if let board = session.live { session.draft = board.profile }
                        if !session.stale { session.message = "Draft discarded." }
                    }.buttonStyle(.plain).foregroundStyle(muted)
                }
                Button {
                    session.confirm = true
                } label: {
                    Text("Apply to keyboard").fontWeight(.semibold).foregroundStyle(.black).padding(.horizontal,20)
                        .frame(height:38).background(spectrum,in:Capsule())
                }.buttonStyle(.plain)
                    .disabled(!session.changed || session.busy || session.stale)
                    .opacity(session.changed && !session.busy && !session.stale ? 1 : 0.42)
            }.frame(minHeight:42)
        }
        .padding(.horizontal,32).padding(.bottom,24).padding(.top,28)
        .frame(minWidth:940,minHeight:735)
        .background(RadialGradient(colors:[Color(red:0.13,green:0.105,blue:0.185),Color(red:0.044,green:0.041,blue:0.063)],center:.topLeading,startRadius:1,endRadius:950))
        .tint(ice)
        .onAppear { session.refresh() }
        .alert("Apply changes to this keyboard?",isPresented:$session.confirm) {
            Button("Cancel",role:.cancel) {}
            Button("Apply") { session.refresh(apply:true) }
        } message: {
            let warning = session.live?.experimental == true
                ? "Experimental support. This model has not been tested on hardware. Check the layout and assignments before continuing. " : ""
            Text(warning + "Save \(session.summary) to the \(session.live?.name ?? "keyboard")? Keyloom will back up the current settings first. For key changes, tap Esc when prompted. Keep the keyboard connected.")
        }
        .alert("Discard the draft and read the keyboard again?",isPresented:$session.discard) {
            Button("Cancel",role:.cancel) {}
            Button("Refresh",role:.destructive) { session.refresh() }
        }
    }
}

private struct Controls: View {
    @ObservedObject var s: Session
    let board: Snapshot
    var rgb: Bytes { s.draft.rgb }
    var light: Color {
        guard rgb.count == 7, rgb[0] != 0 else { return .gray }
        return Color(hue:Double(rgb[2])/255,saturation:Double(rgb[3])/255,brightness:Double(rgb[4])/255)
    }
    var body: some View {
        VStack(spacing:19) {
            HStack(alignment:.center,spacing:12) {
                VStack(alignment:.leading,spacing:6) {
                    Text(board.name).font(.system(size:30,weight:.medium,design:.rounded))
                    HStack(spacing:7) {
                        Circle().fill(s.stale ? Color.orange : ice).frame(width:6,height:6)
                        Text(s.stale ? "Refresh required" : "USB   /   XAP 0.3   /   \(board.caps.count) keys")
                            .font(.system(size:11,design:.monospaced)).foregroundStyle(muted)
                    }
                }
                if board.experimental {
                    Label("Hardware untested",systemImage:"exclamationmark.triangle")
                        .font(.caption.weight(.medium)).foregroundStyle(.orange)
                        .help("Experimental support based on published layouts and simulations.")
                }
                Spacer()
                Text("Layer").foregroundStyle(muted)
                Picker("Layer",selection:Binding(get:{ s.layer },set:{ layer in
                    s.layer = layer
                    s.lighting = false
                })) {
                    ForEach(s.draft.layers.indices,id:\.self) { n in
                        Text(n == 0 ? "Base" : n == 1 ? "Fn shortcuts" : String(n)).tag(n)
                    }
                }.pickerStyle(.segmented).labelsHidden().frame(width:min(560,CGFloat(s.draft.layers.count)*46 + 84))
            }
            keyboard
            HStack {
                Picker("Edit",selection:$s.lighting) {
                    if !rgb.isEmpty { Text("Lighting").tag(true) }
                    Text("Key assignments").tag(false)
                }.pickerStyle(.segmented).labelsHidden().frame(width:256)
                Spacer()
                if !s.lighting && board.hasDefaults {
                    HStack(spacing:5) {
                        Circle().fill(ice).frame(width:6,height:6)
                        Text("Customized")
                        Circle().fill(.orange).frame(width:6,height:6).padding(.leading,7)
                        Text("Unsaved")
                    }.font(.caption).foregroundStyle(muted)
                    Spacer()
                }
                Text(s.changed ? "Draft   /   "+s.summary : board.editable ? "On keyboard" : "Read only")
                    .font(.callout).foregroundStyle(s.changed ? ice : muted)
            }
            Group {
                if s.lighting && rgb.count == 7 {
                    lighting.disabled(!board.canEditLighting)
                } else { bindings }
            }
            .disabled(!board.editable || s.stale)
            .frame(maxWidth:.infinity,minHeight:128,alignment:.leading)
            .padding(20).background(.white.opacity(0.045),in:RoundedRectangle(cornerRadius:18))
            .overlay(RoundedRectangle(cornerRadius:18).stroke(.white.opacity(0.07)))
        }
    }

    var keyboard: some View {
        GeometryReader { geo in
            let cols = board.caps.map { $0.x+$0.width }.max() ?? 16
            let rows = board.caps.map { $0.y+$0.height }.max() ?? 5
            let unit = min(geo.size.width/cols,geo.size.height/rows)
            ZStack(alignment:.topLeading) {
                ForEach(board.caps.indices,id:\.self) { i in
                    let cap = board.caps[i]
                    let code = s.draft.layers[s.layer][i]
                    keyButton(i,code:code)
                        .frame(width:max(1,unit*cap.width-4),height:max(1,unit*cap.height-4))
                        .offset(x:unit*cap.x+2,y:unit*cap.y+2)
                }
            }.frame(width:unit*cols,height:unit*rows,alignment:.topLeading)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
        }
        .frame(minHeight:235,idealHeight:270,maxHeight:395)
        .padding(12).background(.black.opacity(0.8),in:RoundedRectangle(cornerRadius:17))
        .padding(5).background(LinearGradient(colors:[.white.opacity(0.23),.white.opacity(0.065)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:22))
        .shadow(color:light.opacity(0.12),radius:24,y:7)
    }

    func trigger(_ i: Int, layer: Int) -> String {
        let key = board.physicalName(i)
        return layer == 0 ? key : layer == 1 ? "Fn + " + key : "Layer \(layer) + " + key
    }

    func select(_ i: Int, layer: Int) {
        withAnimation(.spring(duration:0.23)) {
            s.layer = layer
            s.selected = i
            s.lighting = false
        }
    }

    func keyButton(_ i: Int, code: UInt16) -> some View {
        let layer = s.layer
        let isFn = board.editable && board.caps[i].matrix == board.fnPosition
        let active = isFn ? layer == 1 : !s.lighting && i == s.selected
        let edited = code != board.profile.layers[layer][i]
        let physical = board.physicalName(i)
        let label = Keys.label(code)
        let subtitle = isFn || code == 1 || physical == label ? nil : physical
        let shortcut = trigger(i,layer:layer)
        return Button {
            if isFn { select(s.selected,layer:layer == 1 ? 0 : 1) }
            else { select(i,layer:layer) }
        } label: {
            KeyFace(name:isFn ? "Fn" : code == 1 ? physical : label, subtitle:subtitle,
                    playPause:code == Keys.playPause,
                    active:active, edited:edited, inherited:!isFn && code == 1,
                    custom:board.canRestore(layer,i,in:s.draft), light:light)
        }
        .buttonStyle(.plain)
        .help(isFn ? "Switch between Base and Fn shortcuts" : shortcut + " → " + label)
        .accessibilityLabel(isFn ? "Toggle Fn shortcuts" : shortcut + " sends " + label)
        .contextMenu {
            if board.editable && !isFn {
                Button("Edit " + physical) { select(i,layer:0) }
                Button("Edit Fn + " + physical) { select(i,layer:1) }
                if board.hasDefaults {
                    Divider()
                    Button("Restore default for " + shortcut) {
                        select(i,layer:layer)
                        board.restore(layer,i,in:&s.draft)
                    }.disabled(s.stale || !board.canRestore(layer,i,in:s.draft))
                }
            }
        }
    }

    func channel(_ n:Int) -> Binding<Double> {
        Binding(get:{Double(rgb[n])},set:{s.draft.rgb[n] = UInt8($0.rounded())})
    }
    func slider(_ name:String,_ n:Int) -> some View {
        HStack {
            Text(name).foregroundStyle(muted).frame(width:72,alignment:.leading)
            Slider(value:channel(n),in:0...255).accessibilityLabel(name)
            Text("\(Int((Double(rgb[n])*100/255).rounded()))%").monospacedDigit().frame(width:42,alignment:.trailing)
        }
    }
    var picker: Binding<Color> {
        Binding(get:{light},set:{ value in
            guard let color = NSColor(value).usingColorSpace(.sRGB) else { return }
            var h: CGFloat=0, sat: CGFloat=0, v: CGFloat=0, a: CGFloat=0
            color.getHue(&h,saturation:&sat,brightness:&v,alpha:&a)
            s.draft.rgb[0] = 1
            s.draft.rgb.replaceSubrange(2...4,with:[h,sat,v].map { UInt8(clamping:Int(($0*255).rounded())) })
        })
    }
    var lighting: some View {
        HStack(spacing:28) {
            VStack(alignment:.leading,spacing:15) {
                Toggle("Backlight",isOn:Binding(get:{rgb[0] != 0},set:{s.draft.rgb[0] = $0 ? 1 : 0})).toggleStyle(.switch)
                Picker("Effect", selection:Binding(get:{Int(rgb[1])},set:{s.draft.rgb[1] = UInt8($0)})) {
                    ForEach(board.effects,id:\.self) { i in Text(Keys.effect(i)).tag(i) }
                }.frame(maxWidth:270)
                HStack(spacing:9) {
                    ColorPicker("Color",selection:picker,supportsOpacity:false).labelsHidden().help("Choose a custom color")
                    ForEach([0,23,42,88,127,151,186,224,255],id:\.self) { hue in
                        Button {
                            s.draft.rgb[0] = 1
                            s.draft.rgb[2] = UInt8(hue)
                            s.draft.rgb[3] = hue == 255 ? 0 : 230
                            if s.draft.rgb[4] == 0 { s.draft.rgb[4] = 160 }
                        } label: {
                            Circle().fill(Color(hue:Double(hue)/255,saturation:hue == 255 ? 0 : 0.85,brightness:1)).frame(width:18,height:18)
                        }.buttonStyle(.plain).accessibilityLabel(hue == 255 ? "White" : "Hue \(hue)")
                    }
                }
            }
            Divider().frame(height:115)
            VStack(spacing:7) {
                slider("Hue",2)
                slider("Saturation",3)
                slider("Brightness",4)
                slider("Speed",5).disabled(rgb[1] == 0)
            }
        }
    }
    var bindings: some View {
        let i = s.selected
        let layer = s.layer
        let current = s.draft.layers[layer][i]
        let saved = board.profile.layers[layer][i]
        let original = board.defaultBinding(layer,i)
        let source = s.draft.modifierSource(layer,i)
        let physical = board.physicalName(i)
        let action = current == 1 && layer == 1 ? "Inherit " + Keys.label(s.draft.layers[0][i]) : Keys.label(current)
        return HStack(spacing:24) {
            VStack(alignment:.leading,spacing:9) {
                if layer <= 1 && board.editable {
                    Picker("Trigger",selection:$s.layer) {
                        Text(physical).tag(0)
                        Text("Fn + " + physical).tag(1)
                    }.pickerStyle(.segmented).labelsHidden().accessibilityLabel("Shortcut trigger")
                } else {
                    Text(trigger(i,layer:layer)).foregroundStyle(ice)
                }
                Text(action).font(.system(size:24,weight:.medium,design:.rounded))
                    .lineLimit(1).minimumScaleFactor(0.58)
                Text("Saved   " + Keys.label(saved)).foregroundStyle(muted)
                if let original {
                    Text("Default   " + Keys.label(original)).foregroundStyle(muted)
                }
            }.frame(width:202,alignment:.leading)
            Divider().frame(height:112)
            if board.protected(layer,i) {
                Text("This position is reserved for unlocking, Fn or a firmware action. Choose another key.")
                    .foregroundStyle(muted)
            } else {
                VStack(alignment:.leading,spacing:14) {
                    HStack(spacing:10) {
                        assignmentMenu(i,layer:layer,current:current)
                        if let original {
                            Button("Restore default") { board.restore(layer,i,in:&s.draft) }
                                .disabled(!board.canRestore(layer,i,in:s.draft))
                                .help("Restore " + Keys.label(original) + " on this layer")
                        }
                        Button("Undo edit") { s.draft.layers[layer][i] = saved }
                            .disabled(current == saved)
                            .help("Return to the assignment saved on the keyboard")
                    }
                    HStack(spacing:8) {
                        ForEach(Keys.mods.indices,id:\.self) { n in
                            let mod = Keys.mods[n]
                            Toggle(mod.1+" "+["Control","Option","Shift","Command"][n],isOn:Binding(
                                get:{ (source ?? 0) & mod.0 != 0 },
                                set:{ enabled in s.draft.setModifier(mod.0,enabled:enabled,layer:layer,index:i) }
                            )).toggleStyle(.button)
                        }
                    }.disabled(source == nil)
                    Text(layer == 1
                         ? "Hold Fn and press " + physical + " to use this shortcut. Inherit follows Base."
                         : layer == 0 ? "Choose Fn + " + physical + " to give this key a second action."
                         : "Inherit uses the active layer below this one.")
                        .font(.callout).foregroundStyle(muted)
                }
            }
        }
    }

    func assignmentMenu(_ i: Int, layer: Int, current: UInt16) -> some View {
        Menu("Assign key") {
            let choices = Keys.choices(layer,count:s.draft.layers.count)
            if layer > 0 {
                Button("Inherit from lower layer") { s.draft.layers[layer][i] = 1 }
                Divider()
            }
            ForEach(["Letters","Numbers & punctuation","Navigation & controls","Function keys","Numeric keypad","Media","Modifiers","Layers"],id:\.self) { group in
                Menu(group) {
                    ForEach(choices.filter { $0 != 1 && category($0) == group },id:\.self) { key in
                        Button(Keys.label(key)) {
                            let mods = (4...115).contains(key) && current < 0x1000 ? current & 0xf00 : 0
                            s.draft.layers[layer][i] = key | mods
                        }
                    }
                }
            }
        }.frame(width:145)
    }
    func category(_ code: UInt16) -> String {
        switch code {
        case 4...29: return "Letters"
        case 30...39,45...56: return "Numbers & punctuation"
        case 58...69,104...115: return "Function keys"
        case 83...99: return "Numeric keypad"
        case 168...174: return "Media"
        case 224...231: return "Modifiers"
        case 1,0x5221...0x522f: return "Layers"
        default: return "Navigation & controls"
        }
    }
}

private struct KeyFace: View {
    let name: String
    let subtitle: String?
    let playPause, active, edited, inherited, custom: Bool
    let light: Color
    @StateObject private var hover = Hover()
    private var hovered: Bool { hover.active }
    var body: some View {
        VStack(spacing:1) {
            if let subtitle {
                Text(subtitle).font(.system(size:9,weight:.medium)).opacity(0.78)
            }
            if playPause {
                Image(systemName:"playpause.fill").font(.system(size:14))
            } else {
                Text(name).font(.system(size:14,weight:.medium,design:.rounded))
            }
        }
            .lineLimit(1).minimumScaleFactor(0.48).padding(.horizontal,3)
            .foregroundStyle(active ? .black : inherited ? muted : .white)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(LinearGradient(colors:active ? [ice,.cyan] : [Color(white:hovered ? 0.33 : 0.21),Color(white:0.12)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:7))
            .overlay(RoundedRectangle(cornerRadius:7).stroke(.white.opacity(hovered ? 0.4 : 0.12)))
            .padding(.bottom,3).background(light.opacity(0.78),in:RoundedRectangle(cornerRadius:7))
            .overlay(alignment:.topTrailing) { if edited || custom { Circle().fill(edited ? Color.orange : ice).frame(width:6,height:6).padding(5) } }
            .shadow(color:light.opacity(0.35),radius:3,y:1)
            .scaleEffect(hovered ? 1.035 : 1)
            .animation(.spring(duration:0.2),value:hovered).onHover { hover.active = $0 }
    }
}
private final class Hover: ObservableObject { @Published var active = false }
