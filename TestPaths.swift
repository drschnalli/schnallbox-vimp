import Foundation
@main struct TestPaths {
  static func main() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("test paths " + UUID().uuidString)
    defer { try? FileManager.default.removeItem(at:dir) }
    let file = dir.appendingPathComponent("test.json")
    try InstallPaths.save(["wine":"/bin/sh"],to:file)
    try Data(#"{"profiles":{"P11":{"mods":"keep"}}}"#.utf8).write(to:file)
    let game = dir.appendingPathComponent("test game.exe")
    try Data().write(to:game)
    let opts = ["game":game.path,"vodka":dir.path,"wine":"/bin/sh"]
    precondition((try? InstallPaths.check(opts)) == nil)
    for name in [InstallPaths.script, InstallPaths.binary] {
      let url = dir.appendingPathComponent(name)
      try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
      try Data().write(to:url)
    }
    try InstallPaths.save(InstallPaths.check(opts),to:file)
    let out = try InstallPaths.read(file)
    precondition(out["game"] as? String == game.path && out["profiles"] != nil)
    precondition(out["runner_sha256"] as? String == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
    try InstallPaths.save(InstallPaths.check(["vodka":""]),to:file)
    let cleared = try InstallPaths.read(file)
    precondition(cleared["vodka"] == nil && cleared["script_sha256"] == nil && cleared["game"] != nil)
    try Data("broken".utf8).write(to:file)
    precondition((try? InstallPaths.save(opts,to:file)) == nil)
    print("Path selection tests passed")
  }
}
