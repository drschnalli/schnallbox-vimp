import AppKit
import SwiftUI

struct Server: Codable, Identifiable {
  let id, name, version, reason: String
  let players, capacity: Int
  let official: Bool
}
func run(_ args: [String]) throws -> Data {
  let p = Process()
  let pipe = Pipe()
  p.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
  p.arguments = ["-B", Bundle.main.resourceURL!.appendingPathComponent("catalog.py").path]
  if !args.isEmpty {
    p.arguments = ["-B", Bundle.main.resourceURL!.appendingPathComponent("launch.py").path] + args
  }
  p.standardOutput = pipe
  p.standardError = pipe
  var env = ProcessInfo.processInfo.environment
  for key in ["console", "output", "rate", "fg", "display"] {
    env["SCHNALLBOX_" + key.uppercased()] = UserDefaults.standard.string(forKey: "graphics." + key)
  }
  p.environment = env
  try p.run()
  let data = pipe.fileHandleForReading.readDataToEndOfFile()
  p.waitUntilExit()
  if p.terminationStatus != 0 {
    let msg = String(decoding: data, as: UTF8.self)
    throw NSError(
      domain: "Schnallbox", code: 1, userInfo: [NSLocalizedDescriptionKey: String(msg.suffix(300))])
  }
  return data
}
struct Browser: View {
  @State private var couch = CommandLine.arguments.contains("--tv")
  @State private var showPaths = false
  @State private var showSettings = false
  @AppStorage("graphics.console") var console = "series-s"
  @AppStorage("graphics.output") var output = "1920x1080"
  @AppStorage("graphics.fg") var fg = "2x"
  @AppStorage("graphics.rate") var rate = "30"
  var subtitle: String {
    let profile = console == "series-x" ? "Series X" : "Series S"
    return profile + " · " + String(output.split(separator: "x").last ?? "") + "p · " + rate
      + " FPS · " + (fg == "off" ? "FG aus" : "FG 2×")
  }
  @State private var servers: [Server] = []
  @State private var search = ""
  @State private var filter = 0
  @State private var status = "Serverliste wird geladen …"
  @State private var loading = false
  @State private var joining = false
  @State private var failure = false
  @State private var message = ""
  @State private var chosen: Server?
  @AppStorage("favorites") var stars = ""
  var saved: Set<String> { Set(stars.split(separator: ",").map(String.init)) }
  var visible: [Server] {
    servers.filter { s in
      (filter == 0 || (filter == 1 && s.reason.isEmpty) || (filter == 2 && saved.contains(s.id)))
        && (search.isEmpty
          || [s.name, s.id, s.version].contains { $0.localizedCaseInsensitiveContains(search) })
    }.sorted { a, b in
      if saved.contains(a.id) != saved.contains(b.id) { return saved.contains(a.id) }
      if a.players != b.players { return a.players > b.players }
      return a.name < b.name
    }
  }
  func refresh() {
    guard !loading && !joining && chosen == nil && !showSettings && !showPaths else { return }
    loading = true
    DispatchQueue.global().async {
      do {
        let list = try JSONDecoder().decode([Server].self, from: run([]))
        DispatchQueue.main.async {
          servers = list
          loading = false
          failure = false
          status =
            "Aktualisiert um " + Date().formatted(date: .omitted, time: .standard)
            + "  ·  alle 30 s"
        }
      } catch {
        DispatchQueue.main.async {
          loading = false
          failure = true
          status = "Liste nicht erreichbar · Daten veraltet"
        }
      }
    }
  }
  func join(_ s: Server) {
    joining = true
    message = "Prüfe Server und Spielstatus …"
    DispatchQueue.global().async {
      do {
        _ = try run(["--join", s.id, s.version])
        DispatchQueue.main.async {
          joining = false
          message = "VODKA gestartet · " + s.name + " · Verbindung im Spiel prüfen"
        }
      } catch {
        DispatchQueue.main.async {
          joining = false
          message = error.localizedDescription
        }
      }
    }
  }
  func row(_ s: Server) -> some View {
    HStack(spacing: 14) {
      Button {
        var f = saved
        if !f.insert(s.id).inserted { f.remove(s.id) }
        stars = f.sorted().joined(separator: ",")
      } label: {
        Image(systemName: saved.contains(s.id) ? "star.fill" : "star").foregroundStyle(
          saved.contains(s.id) ? Color.yellow : Color.secondary)
      }.buttonStyle(.plain).help("Favorit umschalten")
      VStack(alignment: .leading, spacing: 4) {
        Text(verbatim: s.name).font(.headline).lineLimit(1)
        Text((s.official ? "Offiziell" : "Community") + "  ·  " + s.id).font(.caption)
          .foregroundStyle(.secondary).textSelection(.enabled)
      }
      Spacer()
      Text("\(s.players) / \(s.capacity)").monospacedDigit().foregroundStyle(
        s.players > 0 ? Color.mint : Color.secondary
      ).frame(width: 82)
      Text(verbatim: s.version).font(.system(.caption, design: .monospaced)).frame(width: 115)
      if s.reason.isEmpty {
        Button(s.version.contains("beta") ? "Beta-Test" : "Beitreten") { chosen = s }
          .buttonStyle(.borderedProminent).tint(s.version.contains("beta") ? .indigo : .teal)
          .disabled(joining || failure).frame(width: 120)
      } else {
        Text(s.reason).foregroundStyle(.secondary).frame(width: 120)
      }
    }.padding(.vertical, 8).padding(.horizontal, 12)
  }
  var body: some View {
    Group {
      if couch {
        TVBrowser(title:"VI:MP", profile:subtitle,entries:visible,status:status,message:message,
                  blocked:failure || loading,busy:joining,launch:{s,_ in join(s)},refresh:refresh,exit:{couch=false},stars:$stars)
      } else { desktop }
    }
      .onAppear {
        NSApp.activate(ignoringOtherApps: true)
        refresh()
      }
      .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { _ in refresh() }
      .alert(
        "Mit Server verbinden?",
        isPresented: Binding(get: { chosen != nil }, set: { if !$0 { chosen = nil } }),
        presenting: chosen
      ) { s in
        Button("Abbrechen", role: .cancel) {}
        Button("VODKA starten") { join(s) }
      } message: { s in
        Text(
          verbatim: s.name + "\n" + s.id + " · " + s.version + "\n"
            + (s.official ? "Offizieller Server." : "Community-Server mit eigenen Spielskripten.")
            + (s.version.contains("beta")
              ? "\nExperimenteller Client, auf dem Mac noch nicht im Spiel geprüft." : ""))
      }
  }
  var desktop: some View {
    VStack(spacing: 16) {
      HStack(spacing: 14) {
        Image(systemName: "steeringwheel").font(.largeTitle).foregroundStyle(.mint)
        VStack(alignment: .leading) {
          Text("VI:MP").foregroundStyle(.mint).font(.title.bold())
          Text(subtitle).lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(.secondary)
        }
        Spacer()
        VStack(alignment: .trailing) {
          Text("\(servers.count) Server   ·   \(servers.reduce(0){$0+$1.players}) Spieler").bold()
          Text(status).font(.caption).foregroundStyle(failure ? Color.orange : Color.secondary)
        }
        Button {
          refresh()
        } label: {
          Image(systemName: "arrow.clockwise")
        }.disabled(loading || joining).keyboardShortcut("r")
      }
      HStack {
        Button("Pfade") { showPaths = true }.disabled(joining).sheet(isPresented: $showPaths) { PathsPanel() }
        Button {
          showSettings = true
        } label: {
          Label("Grafik", systemImage: "slider.horizontal.3")
        }.disabled(joining).keyboardShortcut(",", modifiers: .command)
          .sheet(isPresented: $showSettings) { LaunchSettings() }
        Button("TV-Modus") { search=""; filter=0;couch=true }.disabled(joining)
        TextField("Server, Adresse oder Version", text: $search).textFieldStyle(.roundedBorder)
        Picker("", selection: $filter) {
          Text("Alle").tag(0)
          Text("Frei").tag(1)
          Text("★ Favoriten").tag(2)
        }.labelsHidden().pickerStyle(.segmented).frame(width: 310)
      }
      let results = visible
      ScrollView {
        LazyVStack(spacing: 0) {
          if results.isEmpty {
            VStack(spacing: 12) {
              Text(loading ? "Suche Server …" : failure ? "Serverliste nicht erreichbar" : "Keine Treffer")
              if !loading {
                if failure { Button("Erneut versuchen") { refresh() } }
                else if filter != 0 || !search.isEmpty {
                  Button("Alle Server anzeigen") { search = ""; filter = 0 }
                }
              }
            }.frame(maxWidth: .infinity).padding(32)
          }
          ForEach(results) { s in
            row(s)
            Divider()
          }
        }
      }.background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 12))
      HStack {
        Text(
          message.isEmpty
            ? "Stable 0.3.2   ·   Beta 0.3.2-beta.1   ·   0.3.1   ·   lokale Profile" : message
        ).font(.callout).textSelection(.enabled)
        Spacer()
      }
    }.padding(22).frame(minWidth: 820, minHeight: 520).preferredColorScheme(.dark)
  }
}
@main struct Schnallbox: App {
  var body: some Scene {
    Window("Schnallbox – VI:MP", id: "browser") { Browser() }.defaultSize(width: 930, height: 680)
  }
}

struct LaunchSettings: View {
  @AppStorage("graphics.console") var console = "series-s"
  @AppStorage("graphics.output") var output = "1920x1080"
  @AppStorage("graphics.fg") var fg = "2x"
  @AppStorage("graphics.rate") var rate = "30"
  @AppStorage("graphics.display") var display = "windowed"
  @Environment(\.dismiss) var dismiss
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Grafik & Anzeige").font(.title.bold())
      Text("Gilt für den nächsten Start. Änderungen werden automatisch gespeichert.")
        .foregroundStyle(.secondary)
      Form {
        Picker("Konsolenprofil", selection: $console) {
          Text("Series S").tag("series-s")
          Text("Series X").tag("series-x")
        }
        Picker("Ausgabe", selection: $output) {
          Text("1280 × 720").tag("1280x720")
          Text("1920 × 1080").tag("1920x1080")
          Text("2560 × 1440").tag("2560x1440")
        }
        Picker("FPS-Ziel vor FG", selection: $rate) {
          ForEach(["20", "30", "40", "60"], id: \.self) { Text($0).tag($0) }
        }
        Picker("MetalFX Frame Generation", selection: $fg) {
          Text("Aus").tag("off")
          Text("2×").tag("2x")
        }
        Picker("Anzeige", selection: $display) {
          Text("Fenster").tag("windowed")
          Text("Randlos").tag("borderless")
        }
      }
      Text(
        "Die interne Auflösung kann abweichen. FG erzeugt Zwischenbilder. Das FPS-Ziel ist keine garantierte Bildrate."
      ).font(.callout)
      if console == "series-x" || output == "2560x1440" {
        Label(
          "Höherer Speicherbedarf möglich, besonders bei Series X.",
          systemImage: "exclamationmark.triangle"
        ).foregroundStyle(.orange)
      }
      HStack {
        Button("Zurücksetzen") {
          console = "series-s"
          output = "1920x1080"
          fg = "2x"
          rate = "30"
          display = "windowed"
        }
        Spacer()
        Button("Fertig") { dismiss() }.keyboardShortcut(.defaultAction)
      }
    }.padding(24).frame(width: 490)
  }
}

extension Server {
 var tvID:String { id+"|"+version }
 var tvDetail:String { (official ? "Offiziell":"Community")+" · "+version }
 var tvHint:String { "VI:MP erhält die gewählte Serveradresse. Nur vertrauenswürdigen Servern beitreten." }
 var tvButton:String { "A  Beitreten" }
}
