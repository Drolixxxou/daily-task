// Daily Task pour macOS : une vraie fenêtre d'appli + le même petit serveur local que sur Windows.
// Les devoirs sont enregistrés dans ~/Documents/Daily Task/devoirs.json (comme sur Windows).
import Cocoa
import WebKit
import Network
import UserNotifications
import CryptoKit

let siteMaj = "https://drolixxxou.github.io/daily-task/"
let supportDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Daily Task", isDirectory: true)
let pageMaj = supportDir.appendingPathComponent("index.html")

// version écrite dans la page : const APP_VERSION = '2.0.0'
func versionOf(_ d: Data) -> [Int] {
    let s = String(decoding: d.prefix(400_000), as: UTF8.self)
    guard let r = s.range(of: "APP_VERSION = '") else { return [0] }
    let rest = s[r.upperBound...]
    guard let e = rest.firstIndex(of: "'") else { return [0] }
    return rest[..<e].split(separator: ".").map { Int($0) ?? 0 }
}
func plusRecente(_ a: [Int], _ b: [Int]) -> Bool {
    for i in 0..<max(a.count, b.count) { let x = i < a.count ? a[i] : 0, y = i < b.count ? b[i] : 0; if x != y { return x > y } }
    return false
}
func hex(_ d: Data) -> String { SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined() }

// notifications natives : programmées dans le système, elles arrivent même si l'appli est fermée
func notifier(_ titre: String, _ texte: String, id: String = UUID().uuidString, quand: Date? = nil) {
    let c = UNMutableNotificationContent()
    c.title = titre; c.body = texte; c.sound = .default
    var trig: UNNotificationTrigger? = nil
    if let q = quand {
        trig = UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: q), repeats: false)
    }
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: trig))
}

let kPort: UInt16 = 47615
let dataDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents/Daily Task", isDirectory: true)
let dataFile = dataDir.appendingPathComponent("devoirs.json")

func stamp() -> Int64 {
    guard let attrs = try? FileManager.default.attributesOfItem(atPath: dataFile.path),
          let date = attrs[.modificationDate] as? Date else { return 0 }
    return Int64((date.timeIntervalSince1970 * 1000).rounded(.down))
}

// ------------------------------------------------------------------ serveur local (127.0.0.1 seulement)
final class LocalServer {
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "dailytask.server")
    private let bundled: Data

    init(page: Data) { self.bundled = page }

    // la page téléchargée par la mise à jour, si elle est plus récente que celle livrée avec l'appli
    var page: Data {
        if let d = try? Data(contentsOf: pageMaj), plusRecente(versionOf(d), versionOf(bundled)) { return d }
        return bundled
    }

    func start(ready: @escaping (Bool) -> Void) {
        let params = NWParameters.tcp
        params.requiredInterfaceType = .loopback
        params.allowLocalEndpointReuse = true
        guard let port = NWEndpoint.Port(rawValue: kPort), let l = try? NWListener(using: params, on: port) else {
            ready(false); return
        }
        listener = l
        var answered = false
        l.stateUpdateHandler = { state in
            switch state {
            case .ready:
                if !answered { answered = true; DispatchQueue.main.async { ready(true) } }
            case .failed(_):
                if !answered { answered = true; DispatchQueue.main.async { ready(false) } }
            default:
                break
            }
        }
        l.newConnectionHandler = { [weak self] connection in self?.accept(connection) }
        l.start(queue: queue)
    }

    private func accept(_ c: NWConnection) {
        c.start(queue: queue)
        receive(c, Data())
    }

    private func receive(_ c: NWConnection, _ soFar: Data) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 1 << 16) { [weak self] data, _, done, error in
            guard let self = self else { c.cancel(); return }
            var buf = soFar
            if let d = data { buf.append(d) }
            if let r = buf.range(of: Data([13, 10, 13, 10])) {
                let head = String(decoding: buf.subdata(in: 0..<r.lowerBound), as: UTF8.self)
                let need = LocalServer.contentLength(head)
                if buf.count - r.upperBound >= need {
                    self.respond(c, head: head, body: buf.subdata(in: r.upperBound..<(r.upperBound + need)))
                    return
                }
            }
            if done || error != nil || buf.count > 20_000_000 { c.cancel(); return }
            self.receive(c, buf)
        }
    }

    static func contentLength(_ head: String) -> Int {
        for line in head.components(separatedBy: "\r\n") {
            let parts = line.split(separator: ":", maxSplits: 1)
            if parts.count == 2, parts[0].trimmingCharacters(in: .whitespaces).lowercased() == "content-length" {
                return Int(parts[1].trimmingCharacters(in: .whitespaces)) ?? 0
            }
        }
        return 0
    }

    private func respond(_ c: NWConnection, head: String, body: Data) {
        let lines = head.components(separatedBy: "\r\n")
        let first = (lines.first ?? "").split(separator: " ")
        guard first.count >= 2 else { c.cancel(); return }
        let method = String(first[0])
        let target = String(first[1])
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            if let i = line.firstIndex(of: ":") {
                let key = line[..<i].trimmingCharacters(in: .whitespaces).lowercased()
                headers[key] = line[line.index(after: i)...].trimmingCharacters(in: .whitespaces)
            }
        }
        if let origin = headers["origin"], origin != "http://127.0.0.1:\(kPort)" {
            send(c, 403, Data("interdit".utf8), "text/plain"); return
        }
        var route = target
        var since: Int64? = nil
        if let q = target.firstIndex(of: "?") {
            route = String(target[..<q])
            for pair in target[target.index(after: q)...].split(separator: "&") {
                let kv = pair.split(separator: "=", maxSplits: 1)
                if kv.count == 2 && kv[0] == "since" { since = Int64(String(kv[1])) }
            }
        }

        if route == "/api/data" && method == "GET" {
            let s = stamp()
            if let since = since, since == s {
                send(c, 200, Data("{\"changed\":false}".utf8), "application/json"); return
            }
            var data = (try? Data(contentsOf: dataFile)) ?? Data()
            if String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { data = Data("null".utf8) }
            var out = Data("{\"changed\":true,\"mtime\":\(s),\"data\":".utf8)
            out.append(data)
            out.append(Data("}".utf8))
            send(c, 200, out, "application/json")
        } else if route == "/api/data" && method == "POST" {
            guard (try? JSONSerialization.jsonObject(with: body, options: [.fragmentsAllowed])) != nil else {
                send(c, 400, Data("json invalide".utf8), "text/plain"); return
            }
            do {
                try FileManager.default.createDirectory(at: dataDir, withIntermediateDirectories: true)
                try body.write(to: dataFile, options: .atomic)
                send(c, 200, Data("{\"mtime\":\(stamp())}".utf8), "application/json")
            } catch {
                send(c, 500, Data("erreur".utf8), "text/plain")
            }
        } else if route == "/api/info" {
            let d = (try? JSONSerialization.data(withJSONObject: ["dataFile": dataFile.path, "plateforme": "mac"])) ?? Data("{}".utf8)
            send(c, 200, d, "application/json")
        } else if route == "/api/notifier" && method == "POST" {
            let j = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] ?? [:]
            notifier(j["titre"] as? String ?? "Daily Task", j["texte"] as? String ?? "")
            send(c, 200, Data("{\"ok\":true}".utf8), "application/json")
        } else if route == "/api/rappels" && method == "POST" {
            // remplace tous les rappels programmés par ceux envoyés par la page (60 maximum : limite du système = 64)
            let liste = (try? JSONSerialization.jsonObject(with: body)) as? [[String: Any]] ?? []
            let centre = UNUserNotificationCenter.current()
            centre.removeAllPendingNotificationRequests()
            for r in liste.prefix(60) {
                guard let ts = r["ts"] as? Double, ts / 1000 > Date().timeIntervalSince1970 else { continue }
                notifier(r["titre"] as? String ?? "Daily Task", r["texte"] as? String ?? "", id: r["id"] as? String ?? UUID().uuidString, quand: Date(timeIntervalSince1970: ts / 1000))
            }
            send(c, 200, Data("{\"ok\":true}".utf8), "application/json")
        } else if route == "/api/maj" && method == "POST" {
            majTelecharger { ok, info in
                let d = (try? JSONSerialization.data(withJSONObject: ok ? ["ok": true, "version": info] : ["ok": false, "erreur": info])) ?? Data()
                self.send(c, ok ? 200 : 500, d, "application/json")
            }
        } else if route == "/api/bye" {
            send(c, 200, Data("{}".utf8), "application/json")
        } else if route == "/" || route == "/index.html" {
            send(c, 200, page, "text/html")
        } else {
            send(c, 404, Data("introuvable".utf8), "text/plain")
        }
    }

    // mise à jour : version.json + index.html depuis le site, avec vérification de l'empreinte SHA-256
    private func majTelecharger(_ fini: @escaping (Bool, String) -> Void) {
        let s = URLSession(configuration: .ephemeral)
        let t = Int(Date().timeIntervalSince1970)
        s.dataTask(with: URL(string: siteMaj + "version.json?\(t)")!) { d, _, e in
            guard let d = d, let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
                  let f = j["fichiers"] as? [String: String], let attendu = f["index.html"], let v = j["version"] as? String else { fini(false, e?.localizedDescription ?? "version.json illisible"); return }
            s.dataTask(with: URL(string: siteMaj + "app/index.html?\(t)")!) { p, _, e2 in
                guard let p = p, hex(p) == attendu else { fini(false, e2?.localizedDescription ?? "empreinte incorrecte"); return }
                do { try FileManager.default.createDirectory(at: supportDir, withIntermediateDirectories: true); try p.write(to: pageMaj, options: .atomic); fini(true, v) }
                catch { fini(false, "écriture impossible") }
            }.resume()
        }.resume()
    }

    private func send(_ c: NWConnection, _ code: Int, _ body: Data, _ type: String) {
        let reasons = [200: "OK", 400: "Bad Request", 403: "Forbidden", 404: "Not Found", 500: "Internal Server Error"]
        let reason = reasons[code] ?? "Error"
        var out = Data("HTTP/1.1 \(code) \(reason)\r\nContent-Type: \(type); charset=utf-8\r\nContent-Length: \(body.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n".utf8)
        out.append(body)
        c.send(content: out, completion: .contentProcessed({ _ in c.cancel() }))
    }
}

// ------------------------------------------------------------------ l'application
final class AppDelegate: NSObject, NSApplicationDelegate, WKUIDelegate, WKNavigationDelegate, WKDownloadDelegate, UNUserNotificationCenterDelegate {
    var window: NSWindow!
    var web: WKWebView!
    var server: LocalServer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        try? FileManager.default.createDirectory(at: dataDir, withIntermediateDirectories: true)
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        let pageURL = Bundle.main.url(forResource: "index", withExtension: "html")
        let page = pageURL.flatMap { try? Data(contentsOf: $0) } ?? Data("<h1>index.html introuvable</h1>".utf8)

        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1120, height: 840),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "Daily Task"
        window.minSize = NSSize(width: 520, height: 460)
        window.center()
        window.setFrameAutosaveName("DailyTaskFenetre")

        let config = WKWebViewConfiguration()
        web = WKWebView(frame: window.contentView!.bounds, configuration: config)
        web.autoresizingMask = [.width, .height]
        web.uiDelegate = self
        web.navigationDelegate = self
        window.contentView = web
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        let s = LocalServer(page: page)
        server = s
        s.start { [weak self] ok in
            guard let self = self else { return }
            if ok {
                self.web.load(URLRequest(url: URL(string: "http://127.0.0.1:\(kPort)/")!))
            } else if let u = pageURL {
                // le port est pris : l'appli marche quand même, avec une sauvegarde dans la fenêtre
                self.web.loadFileURL(u, allowingReadAccessTo: u.deletingLastPathComponent())
            }
        }
    }

    // afficher aussi les notifications quand l'appli est au premier plan
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    // menus : sans le menu Édition, Cmd+C / Cmd+V ne marchent pas dans les champs de texte
    func buildMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(NSMenuItem(title: "À propos de Daily Task", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: ""))
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(NSMenuItem(title: "Masquer Daily Task", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"))
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(NSMenuItem(title: "Quitter Daily Task", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appItem.submenu = appMenu

        let editItem = NSMenuItem()
        main.addItem(editItem)
        let edit = NSMenu(title: "Édition")
        edit.addItem(NSMenuItem(title: "Annuler", action: Selector(("undo:")), keyEquivalent: "z"))
        let redo = NSMenuItem(title: "Rétablir", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(redo)
        edit.addItem(NSMenuItem.separator())
        edit.addItem(NSMenuItem(title: "Couper", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        edit.addItem(NSMenuItem(title: "Copier", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        edit.addItem(NSMenuItem(title: "Coller", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        edit.addItem(NSMenuItem(title: "Tout sélectionner", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editItem.submenu = edit

        let winItem = NSMenuItem()
        main.addItem(winItem)
        let win = NSMenu(title: "Fenêtre")
        win.addItem(NSMenuItem(title: "Réduire", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"))
        win.addItem(NSMenuItem(title: "Fermer", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        winItem.submenu = win

        NSApp.mainMenu = main
        NSApp.windowsMenu = win
    }

    // ---- boîtes de dialogue de la page
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.beginSheetModal(for: window) { r in completionHandler(r == .OK ? panel.urls : nil) }
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let a = NSAlert()
        a.messageText = message
        a.runModal()
        completionHandler()
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let a = NSAlert()
        a.messageText = message
        a.addButton(withTitle: "OK")
        a.addButton(withTitle: "Annuler")
        completionHandler(a.runModal() == .alertFirstButtonReturn)
    }

    // ---- liens et téléchargements (bouton « Exporter mes devoirs »)
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 preferences: WKWebpagePreferences,
                 decisionHandler: @escaping (WKNavigationActionPolicy, WKWebpagePreferences) -> Void) {
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download, preferences); return
        }
        if let u = navigationAction.request.url, navigationAction.navigationType == .linkActivated,
           let scheme = u.scheme, scheme == "https" || (scheme == "http" && u.host != "127.0.0.1") {
            NSWorkspace.shared.open(u)
            decisionHandler(.cancel, preferences); return
        }
        decisionHandler(.allow, preferences)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = suggestedFilename
        panel.beginSheetModal(for: window) { r in
            if r == .OK, let u = panel.url {
                try? FileManager.default.removeItem(at: u)
                completionHandler(u)
            } else {
                completionHandler(nil)
            }
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
