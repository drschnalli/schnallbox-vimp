import SwiftUI
import AppKit
import CryptoKit

enum InstallPaths {
  static let binary = "target/x86_64-pc-windows-gnullvm/release/vodka.exe"
  static let script = "tools/macos/vodka.sh"
  #if PRIVATE_PROFILE
  static let personal = true
  #else
  static let personal = false
  #endif
  static let file = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("Library/Application Support/Schnallbox/VIMP")
    .appendingPathComponent(personal ? "paths.json" : "config.json")

  static func read(_ url: URL) throws -> [String:Any] {
    guard FileManager.default.fileExists(atPath:url.path) else { return [:] }
    guard let dict = try JSONSerialization.jsonObject(with: Data(contentsOf:url)) as? [String:Any]
      else { throw CocoaError(.fileReadCorruptFile) }
    return dict
  }

  static func save(_ changes: [String:String], to url: URL) throws {
    var dict = try read(url)
    for (key,value) in changes {
      if value.isEmpty { dict.removeValue(forKey:key) } else { dict[key] = value }
    }
    let dir = url.deletingLastPathComponent()
    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
    let data = try JSONSerialization.data(withJSONObject:dict,options:[.prettyPrinted,.sortedKeys,.withoutEscapingSlashes])
    try data.write(to:url,options:.atomic)
    try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:url.path)
  }

  static func check(_ changes: [String:String]) throws -> [String:String] {
    var out = changes
    func fail(_ msg:String) -> NSError { NSError(domain:"Paths",code:1,userInfo:[NSLocalizedDescriptionKey:msg]) }
    func regular(_ url:URL) -> Bool { (try? url.resourceValues(forKeys:[.isRegularFileKey]).isRegularFile) == true }
    if let path = changes["game"], !path.isEmpty {
      let game = URL(fileURLWithPath:path)
      guard path.hasPrefix("/"), game.pathExtension.lowercased()=="exe",regular(game) else { throw fail("Bitte die Spiel-EXE auswählen.") }
    }
    if let path = changes["wine"], !path.isEmpty {
      guard path.hasPrefix("/"),regular(URL(fileURLWithPath:path)),FileManager.default.isExecutableFile(atPath:path) else { throw fail("Bitte das ausführbare Wine-Programm auswählen.") }
    }
    if let path = changes["vodka"] {
      out["runner_sha256"] = ""
      out["script_sha256"] = ""
      if !path.isEmpty {
        let root = URL(fileURLWithPath:path)
        for (key,name) in [("runner_sha256",binary),("script_sha256",script)] {
          let url = root.appendingPathComponent(name)
          guard path.hasPrefix("/"), regular(url) else { throw fail("Im VODKA-Ordner fehlt " + name) }
          out[key] = SHA256.hash(data:try Data(contentsOf:url,options:.mappedIfSafe)).map{ String(format:"%02x",$0) }.joined()
        }
      }
    }
    return out
  }
}

struct PathsPanel: View {
  @Environment(\.dismiss) var dismiss
  @State private var values:[String:String] = [:]
  @State private var changes:[String:String] = [:]
  @State private var error = ""
  @State private var loaded = false
  let personal = InstallPaths.personal

  func row(_ key:String,_ title:String) -> some View {
    HStack {
      VStack(alignment:.leading,spacing:4) {
        Text(title).bold()
        let path = changes[key] ?? values[key] ?? ""
        Text(path.isEmpty ? (personal ? "Lokale Vorgabe" : "Noch nicht gewählt") : path)
          .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle).help(path)
      }
      Spacer()
      Button("Wählen …") {
        let p = NSOpenPanel()
        p.canChooseDirectories = key == "vodka"
        p.canChooseFiles = !p.canChooseDirectories
        p.message = title
        if p.runModal() == .OK, let url = p.url { changes[key] = url.path }
      }
      Button { changes[key] = "" } label: { Image(systemName:"arrow.uturn.backward") }
        .help(personal ? "Lokale Vorgabe verwenden" : "Pfad entfernen")
    }
  }

  var body: some View {
    VStack(alignment:.leading,spacing:16) {
      Text("Spiel & Installation").font(.title2.bold())
      row("game","GTA • Spiel-EXE")
      row("vodka","VODKA macOS • Ordner mit fertigem Build")
      if !personal { row("wine","Wine • ausführbare Datei") }
      Divider()
      Text("Wähle nur vertrauenswürdige Installationen. Beim Start führt die App das Skript im gewählten Ordner aus. Nach einem Update den Ordner erneut wählen.")
      if !personal { Text("Das VI:MP-Profil mit geprüften DLL-Prüfsummen wird separat in config.json eingerichtet. Die Pfade hier bleiben lokal.") }
      Link("VODKA macOS • Installation auf GitHub",destination:URL(string:"https://github.com/mathiash98/vodka-macos")!)
      if !error.isEmpty { Text(error).foregroundStyle(.red).textSelection(.enabled) }
      HStack {
        Spacer()
        Button("Abbrechen"){dismiss()}.keyboardShortcut(.cancelAction)
        Button("Speichern"){
          do {
            try InstallPaths.save(InstallPaths.check(changes),to:InstallPaths.file)
            dismiss()
          } catch { self.error = error.localizedDescription }
        }.keyboardShortcut(.defaultAction).disabled(!loaded || changes.isEmpty)
      }
    }.padding(24).frame(width:570).fixedSize(horizontal:false,vertical:true)
    .onAppear {
      do {
        values = try InstallPaths.read(InstallPaths.file).compactMapValues{$0 as? String}
        loaded = true
      } catch { self.error = error.localizedDescription }
    }
  }
}
