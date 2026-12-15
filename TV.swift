import SwiftUI
import AppKit
import GameController

enum TVAction: Hashable { case up,down,left,right,ok,back,star,reload,prev,next }
struct InputEdges {
    var held = Set<TVAction>()
    var next = 0.0
    mutating func read(_ keys:Set<TVAction>, _ time:Double) -> TVAction? {
        defer { held = keys }
        guard keys.count == 1, let k = keys.first else { return nil }
        if !held.contains(k) { next = time + 0.4; return k }
        if (k == .up || k == .down) && time >= next { next = time + 0.105; return k }
        return nil
    }
}
final class PadMonitor: ObservableObject {
    var keyboard: Any?
    var queued:TVAction?
    var edges = InputEdges()
    var armed = false
    var last: (TVAction,Double)?
    var restore: NSRect?
    func begin() {
        guard keyboard == nil else { return }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.35) { [weak self] in
        guard let self, self.keyboard != nil else { return }
        if let w = NSApp.windows.first(where: {$0.isVisible && $0.canBecomeMain}), let screen = w.screen, !w.styleMask.contains(.fullScreen) {
            self.restore = w.frame
            w.setFrame(screen.visibleFrame, display:true)
        }
        }
        keyboard = NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] e in
            guard e.modifierFlags.intersection([.command,.option,.control]).isEmpty,
                  e.window == NSApp.mainWindow, NSApp.isActive else { return e }
            let keys:[UInt16:TVAction] = [126:.up,125:.down,123:.left,124:.right,36:.ok,76:.ok,53:.back,49:.star,15:.reload,116:.prev,121:.next]
            guard let action = keys[e.keyCode] else {return e}
            if !e.isARepeat || action == .up || action == .down { self?.queued=action }
            return nil
        }
    }
    func emit(_ action:TVAction,_ handle:(TVAction)->Void) {
        let t = ProcessInfo.processInfo.systemUptime
        if let last, last.0 == action, t-last.1 < (action == .ok ? 0.34 : 0.085) { return }
        last = (action,t)
        handle(action)
    }
    func poll(_ handle:(TVAction)->Void) {
        guard NSApp.isActive, NSApp.keyWindow?.isMainWindow == true else {armed=false;queued=nil;return}
        if let queued {self.queued=nil;emit(queued,handle);return}
        var keys = Set<TVAction>()
        for p in GCController.controllers().compactMap({$0.extendedGamepad}) {
            if p.dpad.up.isPressed || p.leftThumbstick.yAxis.value > 0.62 {keys.insert(.up)}
            if p.dpad.down.isPressed || p.leftThumbstick.yAxis.value < -0.62 {keys.insert(.down)}
            if p.dpad.left.isPressed || p.leftShoulder.isPressed {keys.insert(.left)}
            if p.dpad.right.isPressed || p.rightShoulder.isPressed {keys.insert(.right)}
            if p.buttonA.isPressed {keys.insert(.ok)}
            if p.buttonB.isPressed {keys.insert(.back)}
            if p.buttonX.isPressed {keys.insert(.star)}
            if p.buttonY.isPressed {keys.insert(.reload)}
            if p.leftTrigger.value > 0.65 {keys.insert(.prev)}
            if p.rightTrigger.value > 0.65 {keys.insert(.next)}
        }
        if keys.isEmpty {armed=true}
        if armed, let k=edges.read(keys,ProcessInfo.processInfo.systemUptime) {emit(k,handle)}
    }
    func stop() {
        if let keyboard {NSEvent.removeMonitor(keyboard)}
        keyboard=nil
        if let restore {NSApp.mainWindow?.setFrame(restore, display:true)}
        restore=nil
    }
}

struct TVBrowser: View {
    let title:String, profile:String, entries:[Server], status:String, message:String
    let blocked:Bool, busy:Bool, launch:(Server,Bool)->Void, refresh:()->Void, exit:()->Void
    @Binding var stars:String
    @State private var tab=1
    @State private var selection=""
    @State private var pending:Server?
    @State private var disk:Double?
    @State private var selectedAt=Date.distantPast
    @StateObject private var pad=PadMonitor()
    var saved:Set<String> {Set(stars.split(separator:",").map(String.init))}
    var list:[Server] { entries.filter{tab==0 || (tab==1 && $0.reason.isEmpty) || (tab==2 && saved.contains($0.id))} }
    var selected:Server? {list.first{$0.tvID == selection} ?? list.first}
    let mint=Color(red:0.31,green:0.98,blue:0.81)
    func act(_ k:TVAction) {
        guard !busy else {return}
        if let pending {
            if k == .back {self.pending=nil}
            if k == .ok && Date().timeIntervalSince(selectedAt)>0.34 && !blocked && (disk ?? 999)>=10 {
                self.pending=nil
                launch(pending,(disk ?? 999)<18)
            }
            return
        }
        switch k {
        case .back: exit()
        case .reload: refresh()
        case .left,.right: tab=(tab+(k == .left ? 2:1))%3;selection=""
        case .up,.down,.prev,.next:
            let i=list.firstIndex{$0.tvID==selection} ?? 0
            let delta=k == .up ? -1 : k == .down ? 1 : k == .prev ? -5 : 5
            if !list.isEmpty {selection=list[min(max(0,i+delta),list.count-1)].tvID}
        case .star:
            if let s=selected {var f=saved;if !f.insert(s.id).inserted {f.remove(s.id)};stars=f.sorted().joined(separator:",");selection=s.tvID}
        case .ok:
            guard !blocked,let s=selected,s.reason.isEmpty else {return}
            disk=(try? FileManager.default.attributesOfFileSystem(forPath:NSHomeDirectory())[.systemFreeSize] as? NSNumber)?.doubleValue.mapGB
            selectedAt=Date();pending=s
        }
    }
    func control(_ label:String,_ action:TVAction,_ highlight:Bool=false)->some View {
        Button {act(action)} label:{
            Text(label).font(.system(size:18,weight:.semibold)).padding(.horizontal,16).frame(minHeight:52)
              .foregroundStyle(highlight ? Color.black:Color.white)
              .background(highlight ? mint:Color.white.opacity(0.10),in:RoundedRectangle(cornerRadius:13))
        }.buttonStyle(.plain)
    }
    var body:some View {
        GeometryReader { geo in
            let scale=max(1,min(geo.size.width/1120,geo.size.height/650))
            let width=min(geo.size.width/scale-54,1430)
            let rows=list
            let active=selected?.tvID
            let height=max(66,min(112,(geo.size.height/scale-286)/6))
            ZStack {
                LinearGradient(colors:[Color(red:0.035,green:0.135,blue:0.18),Color(red:0.05,green:0.06,blue:0.11)],startPoint:.topLeading,endPoint:.bottomTrailing).ignoresSafeArea()
                VStack(spacing:14){
                    HStack {
                        Image(systemName:"gamecontroller.fill").foregroundStyle(mint)
                        Text(title).bold()
                        Text("Server").foregroundStyle(.secondary)
                        Spacer()
                        Text(profile).font(.system(size:17,weight:.medium))
                    }.font(.system(size:31))
                    HStack {
                        ForEach(0..<3) { i in
                            Button {tab=i;selection=""} label:{
                                Text(["Alle","Frei","★ Favoriten"][i]).font(.system(size:19,weight:.bold)).padding(.horizontal,21).frame(height:52)
                                    .background(tab==i ? mint:Color.white.opacity(0.08),in:Capsule()).foregroundStyle(tab==i ? Color.black:Color.white)
                            }.buttonStyle(.plain)
                        }
                        Spacer()
                        Text("\(rows.count) Einträge").foregroundStyle(.secondary)
                        control("Y  Aktualisieren",.reload)
                    }
                    ScrollViewReader { reader in
                        ScrollView {
                            LazyVStack(spacing:8) {
                                if rows.isEmpty { Text(blocked ? status : tab==2 ? "Mit X speicherst du einen Favoriten." : "Keine Einträge").padding(30) }
                                ForEach(rows,id:\.tvID) { s in
                                    Button {selection=s.tvID} label:{
                                        HStack(spacing:18){
                                            Image(systemName:saved.contains(s.id) ? "star.fill":"star").foregroundStyle(saved.contains(s.id) ? Color.yellow:Color.secondary)
                                            VStack(alignment:.leading,spacing:4){
                                                Text(verbatim:s.name).font(.system(size:height>85 ? 25:21,weight:.bold)).lineLimit(1)
                                                Text(verbatim:s.tvDetail+"   ·   "+s.id).font(.system(size:16)).foregroundStyle(.secondary).lineLimit(1)
                                            }
                                            Spacer()
                                            Text("\(s.players) / \(s.capacity)").monospacedDigit()
                                            Text(s.reason.isEmpty ? "Frei" : s.reason).foregroundStyle(s.reason.isEmpty ? mint:.orange).frame(width:142)
                                        }.font(.system(size:19,weight:.semibold)).padding(.horizontal,20).frame(height:height)
                                        .background(active==s.tvID ? mint.opacity(0.15):Color.white.opacity(0.05),in:RoundedRectangle(cornerRadius:15))
                                        .overlay(RoundedRectangle(cornerRadius:15).stroke(active==s.tvID ? mint:.clear,lineWidth:3))
                                        .padding(2).contentShape(Rectangle())
                                    }.buttonStyle(.plain).id(s.tvID)
                                }
                            }
                        }.onChange(of:active){ id in if let id {reader.scrollTo(id)} }
                        .onChange(of:rows.map(\.tvID)){ ids in
                            if !ids.contains(selection) {selection=ids.first ?? ""}
                            if !selection.isEmpty {reader.scrollTo(selection)}
                        }
                    }
                    Text(verbatim:blocked || message.isEmpty ? status : message).foregroundStyle(blocked ? Color.orange:.secondary).lineLimit(2).frame(maxWidth:.infinity,alignment:.leading)
                    HStack {
                        control("B  Desktop",.back)
                        control("X  Favorit",.star)
                        Spacer()
                        Text("◀ ▶  Filter    ↑ ↓  Server").font(.system(size:16)).foregroundStyle(.secondary)
                        control("A  Auswählen",.ok,true).disabled(blocked || selected?.reason != "")
                    }
                }.frame(width:width).padding(.vertical,20).disabled(pending != nil || busy)
                if let s=pending {
                    Color.black.opacity(0.76).ignoresSafeArea()
                    VStack(spacing:18) {
                        Text(verbatim:s.name).font(.largeTitle.bold()).lineLimit(2)
                        Text(verbatim:s.id+"   ·   "+s.tvDetail).foregroundStyle(mint)
                        Text(s.tvHint).multilineTextAlignment(.center)
                        if let disk,disk<18 {
                            Text(String(format:"SSD frei  %.1f GiB · ",disk)+(disk<10 ? "Zu wenig Platz zum Starten." : "Cache und Swap können weiter wachsen. Trotzdem starten?")).foregroundStyle(.orange)
                        }
                        HStack{control("B  Abbrechen",.back);control(s.tvButton,.ok,true).disabled(blocked || (disk ?? 999)<10)}
                    }.font(.title3).padding(36).frame(width:min(width,710)).background(Color(red:0.08,green:0.13,blue:0.18),in:RoundedRectangle(cornerRadius:24))
                }
            }.frame(width:geo.size.width/scale,height:geo.size.height/scale).scaleEffect(scale,anchor:.topLeading).foregroundStyle(.white).preferredColorScheme(.dark)
        }.frame(minWidth:900,minHeight:540)
        .onAppear {selection=list.first?.tvID ?? "";pad.begin()}
        .onDisappear {pad.stop()}
        .onReceive(Timer.publish(every:1.0/30,on:.main,in:.common).autoconnect()){_ in pad.poll(act)}
    }
}
private extension Double { var mapGB: Double {self / 1073741824} }
