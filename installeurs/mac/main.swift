// Daily Task pour macOS : une vraie fenêtre d'appli + le même petit serveur local que sur Windows.
// Les devoirs sont enregistrés dans ~/Documents/Daily Task/devoirs.json (comme sur Windows).
import Cocoa
import WebKit
import Network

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
    private let page: Data

    init(page: Data) { self.page = page }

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
            let d = (try? JSONSerialization.data(withJSONObject: ["dataFile": dataFile.path])) ?? Data("{}".utf8)
            send(c, 200, d, "application/json")
        } else if route == "/api/bye" {
            send(c, 200, Data("{}".utf8), "application/json")
        } else if route == "/" || route == "/index.html" {
            send(c, 200, page, "text/html")
        } else {
            send(c, 404, Data("introuvable".utf8), "text/plain")
        }
    }

    private func send(_ c: NWConnection, _ code: Int, _ body: Data, _ type: String) {
        let reasons = [200: "OK", 400: "Bad Request", 403: "Forbidden", 404: "Not Found"]
        let reason = reasons[code] ?? "Error"
        var out = Data("HTTP/1.1 \(code) \(reason)\r\nContent-Type: \(type); charset=utf-8\r\nContent-Length: \(body.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n".utf8)
        out.append(body)
        c.send(content: out, completion: .contentProcessed({ _ in c.cancel() }))
    }
}

// ------------------------------------------------------------------ l'application
final class AppDelegate: NSObject, NSApplicationDelegate, WKUIDelegate, WKNavigationDelegate, WKDownloadDelegate {
    var window: NSWindow!
    var web: WKWebView!
    var server: LocalServer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        try? FileManager.default.createDirectory(at: dataDir, withIntermediateDirectories: true)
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
