import UIKit
import ARKit
import SceneKit
import WebKit
import Vision
import AVFoundation
import GameController
import MediaPlayer
import Network
import PhotosUI

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = VRController()
        window?.makeKeyAndVisible()
        application.isIdleTimerDisabled = true
        return true
    }
}

func art(_ w: CGFloat, _ h: CGFloat, _ text: String, _ icon: String?, _ color: UIColor) -> UIImage {
    let size = CGSize(width: w, height: h)
    return UIGraphicsImageRenderer(size: size).image { _ in
        color.setFill()
        UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: h * 0.28).fill()
        let a: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: icon == nil ? h * 0.42 : h * 0.19, weight: .semibold), .foregroundColor: UIColor.white]
        let s = (text as NSString).size(withAttributes: a)
        var y = (h - s.height) / 2
        if let name = icon, let img = UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: h * 0.36))?.withTintColor(.white, renderingMode: .alwaysOriginal) {
            img.draw(at: CGPoint(x: (w - img.size.width) / 2, y: h * 0.4 - img.size.height / 2))
            y = h * 0.7
        }
        (text as NSString).draw(at: CGPoint(x: (w - s.width) / 2, y: y), withAttributes: a)
    }
}

func panel(_ w: CGFloat, _ h: CGFloat, _ image: Any, _ name: String) -> SCNNode {
    let p = SCNPlane(width: w, height: h)
    p.cornerRadius = min(w, h) * 0.08
    p.firstMaterial?.lightingModel = .constant
    p.firstMaterial?.diffuse.contents = image
    p.firstMaterial?.isDoubleSided = true
    let n = SCNNode(geometry: p)
    n.name = name
    return n
}

let glass = UIColor(red: 0.12, green: 0.13, blue: 0.17, alpha: 0.9)
let blue = UIColor(red: 0.0, green: 0.45, blue: 0.95, alpha: 1)

func key(_ title: String, _ name: String, _ w: CGFloat, _ x: Float, _ y: Float, _ color: UIColor = glass, _ icon: String? = nil, _ h: CGFloat = 0.085) -> SCNNode {
    let n = panel(w, h, art(w * 1500, h * 1500, title, icon, color), name)
    n.position = SCNVector3(x, y, 0.02)
    return n
}

func pillImage() -> UIImage {
    return UIGraphicsImageRenderer(size: CGSize(width: 300, height: 90)).image { _ in
        UIColor(white: 1, alpha: 0.8).setFill()
        UIBezierPath(roundedRect: CGRect(x: 30, y: 33, width: 240, height: 24), cornerRadius: 12).fill()
    }
}

func roundIcon(_ icon: String, _ color: UIColor) -> UIImage {
    let size = CGSize(width: 128, height: 128)
    return UIGraphicsImageRenderer(size: size).image { _ in
        color.setFill()
        UIBezierPath(ovalIn: CGRect(origin: .zero, size: size)).fill()
        let cfg = UIImage.SymbolConfiguration(pointSize: 54, weight: .medium)
        if let i = UIImage(systemName: icon, withConfiguration: cfg)?.withTintColor(.white, renderingMode: .alwaysOriginal) {
            i.draw(at: CGPoint(x: 64 - i.size.width / 2, y: 64 - i.size.height / 2))
        }
    }
}

func circleButton(_ icon: String, _ name: String, _ x: Float, _ y: Float, _ color: UIColor = .clear) -> SCNNode {
    let n = panel(0.082, 0.082, roundIcon(icon, color), name)
    n.position = SCNVector3(x, y, 0.025)
    return n
}

final class Screen: NSObject, WKNavigationDelegate, WKUIDelegate {
    let web: WKWebView = {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        // toca no botão "pular anúncio" quando ele aparecer
        let skip = "setInterval(function(){var b=document.querySelector('.ytp-ad-skip-button,.ytp-ad-skip-button-modern,.ytp-skip-ad-button');if(b)b.click()},500)"
        cfg.userContentController.addUserScript(WKUserScript(source: skip, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        cfg.applicationNameForUserAgent = "Version/18.0 Mobile/15E148 Safari/604.1"
        // se o iOS pausar este vídeo porque outro começou, tenta retomar
        let keep = "try{navigator.audioSession.type='ambient'}catch(e){};window._want=true;document.addEventListener('play',function(){try{navigator.audioSession.type='ambient'}catch(e){}},true);document.addEventListener('pause',function(e){var v=e.target;if(window._want&&!v.ended)setTimeout(function(){v.play()},400)},true)"
        cfg.userContentController.addUserScript(WKUserScript(source: keep, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let mse = "if(/kick\\.com|twitch\\.tv/.test(location.host)){var o=HTMLMediaElement.prototype.canPlayType;HTMLMediaElement.prototype.canPlayType=function(t){return /mpegurl/i.test(t)?'':o.call(this,t)};if(!window.MediaSource&&window.ManagedMediaSource){window.MediaSource=window.ManagedMediaSource;document.addEventListener('loadstart',function(e){e.target.disableRemotePlayback=true},true)}}"
        cfg.userContentController.addUserScript(WKUserScript(source: mse, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        let view = WKWebView(frame: CGRect(x: 0, y: 0, width: 640, height: 400), configuration: cfg)
        let hosts = ["doubleclick\\.net", "googlesyndication\\.com", "googleadservices\\.com", "adservice\\.google", "youtube\\.com/pagead", "youtube\\.com/api/stats/ads", "amazon-adsystem\\.com", "adnxs\\.com", "taboola\\.com", "outbrain\\.com", "criteo\\.com"]
        var rules: [[String: Any]] = hosts.map { ["trigger": ["url-filter": $0], "action": ["type": "block"]] }
        rules.append(["trigger": ["url-filter": ".*"], "action": ["type": "css-display-none", "selector": ".adsbygoogle, ins.adsbygoogle, #tads, ytm-promoted-sparkles-web-renderer, ytm-promoted-video-renderer, ytm-companion-ad-renderer, ytd-ad-slot-renderer"]])
        if let data = try? JSONSerialization.data(withJSONObject: rules), let json = String(data: data, encoding: .utf8) {
            WKContentRuleListStore.default().compileContentRuleList(forIdentifier: "ads", encodedContentRuleList: json) { list, _ in
                if let list = list { view.configuration.userContentController.add(list) }
            }
        }
        return view
    }()
    let node = SCNNode()
    let page = panel(1.12, 0.7, UIColor.black, "web")
    var busy = false
    var pinned = false
    var full = false
    let video = panel(1, 1, UIColor.black, "video")
    var videoBusy = false
    var theaterOff = ""
    var theater: Bool {
        let u = web.url?.absoluteString ?? ""
        return u.contains("/watch") && u != theaterOff
    }
    var misses = 0
    var onFrame: ((UIImage) -> Void)?
    let pcButton = circleButton("desktopcomputer", "pc", 0, -0.42)
    var image: UIImage?
    func showPC(_ on: Bool) {
        pcButton.geometry?.firstMaterial?.diffuse.contents = roundIcon("desktopcomputer", on ? .systemGreen : .clear)
    }
    var desktop = false
    var warned = false
    var onBlocked: (() -> Void)?
    override init() {
        super.init()
        web.navigationDelegate = self
        web.uiDelegate = self
        node.addChildNode(page)
        video.categoryBitMask = 2
        video.isHidden = true
        page.addChildNode(video)
        let top = panel(0.3, 0.09, pillImage(), "bar")
        top.position = SCNVector3(0, 0.405, 0.02)
        node.addChildNode(top)
        node.addChildNode(key("", "base", 1.14, 0, -0.42, glass, nil, 0.105))
        let tools: [(String, String)] = [("playpause.fill", "play"), ("speaker.wave.2.fill", "som"), ("film", "cinema"), ("rectangle.inset.filled", "direto"), ("", "pc"),
            ("circle.lefthalf.filled", "opaco"), ("pin.fill", "Parede"), ("minus", "menor"), ("plus", "maior"), ("arrow.up.left.and.arrow.down.right", "Cheia"), ("xmark", "Fechar")]
        for (i, t) in tools.enumerated() where t.1 != "pc" {
            node.addChildNode(circleButton(t.0, t.1, (Float(i) - 5) * 0.095, -0.42))
        }
        node.addChildNode(pcButton)
    }
    // a captura da página não inclui vídeo, então os quadros são copiados à parte
    func frameVideo() {
        if image != nil { return }
        if videoBusy { return }
        videoBusy = true
        let code = "(function(){var v=Array.from(document.querySelectorAll('video')).filter(function(v){return v.videoWidth&&v.currentTime>0}).sort(function(a,b){return b.clientWidth*b.clientHeight-a.clientWidth*a.clientHeight})[0];if(!v)return null;if(window._lt===v.currentTime)return 0;window._lt=v.currentTime;var r=v.getBoundingClientRect();var k=Math.min(r.width/v.videoWidth,r.height/v.videoHeight);var w=v.videoWidth*k,h=v.videoHeight*k;var c=window._c||(window._c=document.createElement('canvas'));c.width=640;c.height=Math.round(640*h/w);try{var g=c.getContext('2d');g.drawImage(v,0,0,c.width,c.height);var u=c.toDataURL('image/jpeg',0.6);if(u.length<5000)return null;return [u,(r.left+r.width/2)/innerWidth,(r.top+r.height/2)/innerHeight,w/innerWidth,h/innerHeight]}catch(e){return e.name}})()"
        web.evaluateJavaScript(code) { [weak self] result, _ in
            DispatchQueue.global(qos: .userInitiated).async {
                var ready: UIImage?
                if let a = result as? [Any], let url = a.first as? String, let part = url.split(separator: ",").last,
                   let data = Data(base64Encoded: String(part)) {
                    let image = UIImage(data: data)
                    ready = image?.preparingForDisplay() ?? image
                }
                DispatchQueue.main.async { self?.apply(result, ready) }
            }
        }
    }
    func apply(_ result: Any?, _ ready: UIImage?) {
            self.videoBusy = false
            if (result as? Int) == 0 { return }
            if result is String, !self.warned {
                self.warned = true
                self.onBlocked?()
            }
            guard let a = result as? [Any], a.count == 5, let img = ready,
                  let plane = self.video.geometry as? SCNPlane else {
                self.misses += 1
                if self.misses > 60 { self.video.isHidden = true }
                return
            }
            self.misses = 0
            self.onFrame?(img)
            let n = a.dropFirst().map { CGFloat(($0 as? NSNumber)?.doubleValue ?? 0) }
            var w = n[2] * 1.12, h = n[3] * 0.7
            var x = (n[0] - 0.5) * 1.12, y = (0.5 - n[1]) * 0.7
            if self.full || self.theater {
                let ratio = w / max(h, 0.01)
                w = min(1.12, 0.7 * ratio)
                h = w / ratio
                x = 0
                y = 0
            }
            plane.width = w
            plane.height = h
            plane.cornerRadius = 0
            plane.firstMaterial?.diffuse.contents = img
            self.video.position = SCNVector3(Float(x), Float(y), 0.004)
            self.video.isHidden = abs(y) > 0.35
    }
    func load(_ s: String) {
        if let u = URL(string: s) { web.load(URLRequest(url: u)) }
    }
    // links e vídeos ficam no app, sem abrir o YouTube ou outros apps
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, preferences: WKWebpagePreferences) async -> (WKNavigationActionPolicy, WKWebpagePreferences) {
        let host = navigationAction.request.url?.host ?? ""
        let pc = desktop || host.contains("twitch.tv") || host.contains("kick.com")
        preferences.preferredContentMode = pc ? .desktop : .mobile
        showPC(pc)
        webView.customUserAgent = pc ? "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15" : nil
        let scheme = navigationAction.request.url?.scheme ?? ""
        if !["http", "https", "about", "blob", "data"].contains(scheme) { return (.cancel, preferences) }
        // "permitir sem abrir o app correspondente"
        return (WKNavigationActionPolicy(rawValue: WKNavigationActionPolicy.allow.rawValue + 2) ?? .allow, preferences)
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        webView.load(navigationAction.request)
        return nil
    }
    func js(_ s: String) { web.evaluateJavaScript(s) }
    func refresh() {
        if image != nil { return }
        if busy { return }
        busy = true
        let c = WKSnapshotConfiguration()
        c.afterScreenUpdates = false
        c.snapshotWidth = 400
        web.takeSnapshot(with: c) { [weak self] img, _ in
            DispatchQueue.global(qos: .userInitiated).async {
                let ready = img?.preparingForDisplay() ?? img
                DispatchQueue.main.async {
                    if let ready = ready { self?.page.geometry?.firstMaterial?.diffuse.contents = ready }
                    self?.busy = false
                }
            }
        }
    }
}

class VRController: UIViewController {
    let left = ARSCNView()
    let right = ARSCNView()
    let cover = UIView()
    let boxes = [UIView(), UIView()]
    var trail: [(t: Double, p: CGPoint)] = []
    var opened = 0
    var pinchTime = 0.0
    let dots = [UIView(), UIView()]
    let toasts = [UILabel(), UILabel()]
    let dock = SCNNode()
    let hub = SCNNode()
    let pong = Pong()
    var tip: CGPoint?
    var knuckle: CGPoint?
    var leftHand = false
    var online = true
    let network = NWPathMonitor()
    var direct: Screen?
    let cinema = SCNNode()
    let film = panel(3.2, 1.8, UIColor.black, "film")
    var cine: Screen?
    let back = UIButton(type: .system)
    let glows = [CAShapeLayer(), CAShapeLayer()]
    let rays = [CAShapeLayer(), CAShapeLayer()]
    let music = SCNNode()
    let song = panel(0.6, 0.09, UIColor.clear, "base")
    let player = MPMusicPlayerController.systemMusicPlayer
    let hints = ["Google": "Google", "YouTube": "YouTube", "Twitch": "Twitch", "Kick": "Kick", "Jogos": "Jogos", "Insta": "Instagram", "Teclado": "Teclado", "Voltar": "Voltar", "Nova": "Nova tela", "Centro": "Centralizar", "Lentes": "Lentes", "VR": "Sair do VR", "Música": "Música", "Desenho": "Desenho", "escolher": "Escolher música", "play": "Play / Pausa", "pular": "Pular anúncio", "som": "Ativar som", "cinema": "Cinema VR", "direto": "Ver em 2D", "pc": "Modo PC", "opaco": "Transparência", "Parede": "Fixar na parede", "menor": "Diminuir", "maior": "Aumentar", "Cheia": "Tela cheia", "Fechar": "Fechar"]
    var grabbed: SCNNode?
    let keys = SCNNode()
    let field = panel(0.9, 0.09, UIColor.black, "field")
    var text = ""
    var screens: [Screen] = []
    var active: Screen?
    var vr = true
    var placed = false
    var ticks = 0
    var lens = 1
    let status = panel(0.34, 0.06, UIColor.clear, "base")
    var frames = 0
    var since = 0.0
    var light = false
    var saved: simd_float4x4?

    let queue = DispatchQueue(label: "hand", qos: .userInteractive)
    var detecting = false
    var hand: CGPoint?
    var pinching = false
    var lastSeen = 0.0
    var target: SCNNode?
    var start = CGPoint.zero
    var last = CGPoint.zero
    var dragged = false
    var moving: Screen?
    var hovered: SCNNode?
    var padWas = [false, false, false, false]
    var r1Was = false

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscapeRight }
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var canBecomeFirstResponder: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        cover.backgroundColor = .black
        view.addSubview(cover)
        // cada câmera fica dentro de uma caixa; a caixa define a posição na tela
        for (box, eye) in zip(boxes, [left, right]) {
            box.clipsToBounds = true
            box.addSubview(eye)
            view.addSubview(box)
        }
        for (box, glow) in zip(boxes, glows) {
            glow.fillColor = UIColor(white: 1, alpha: 0.45).cgColor
            glow.strokeColor = UIColor(red: 0.6, green: 0.85, blue: 1, alpha: 0.8).cgColor
            glow.lineWidth = 1.5
            glow.lineCap = .round
            glow.lineJoin = .round
            box.layer.addSublayer(glow)
        }
        for (box, ray) in zip(boxes, rays) {
            ray.fillColor = nil
            ray.strokeColor = UIColor(white: 1, alpha: 0.75).cgColor
            ray.lineWidth = 2
            box.layer.addSublayer(ray)
        }
        right.scene = left.scene
        right.session = left.session
        for i in 0...1 {
            dots[i].frame = CGRect(x: 0, y: 0, width: 18, height: 18)
            dots[i].layer.cornerRadius = 9
            dots[i].layer.borderWidth = 2
            dots[i].layer.borderColor = UIColor.white.cgColor
            toasts[i].textColor = .white
            toasts[i].font = .boldSystemFont(ofSize: 12)
            toasts[i].textAlignment = .center
            view.addSubview(dots[i])
            view.addSubview(toasts[i])
        }
        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap(_:))))
        view.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(hold(_:))))
        left.contentScaleFactor = 2.25
        right.contentScaleFactor = 2.25
        left.antialiasingMode = .multisampling2X
        right.antialiasingMode = .multisampling2X
        UIDevice.current.isBatteryMonitoringEnabled = true
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        buildMenus()
        status.position = SCNVector3(-0.67, 0, 0.025)
        dock.addChildNode(status)
        buildCinema()
        network.pathUpdateHandler = { [weak self] p in DispatchQueue.main.async { self?.online = p.status == .satisfied } }
        network.start(queue: queue)
        music.addChildNode(panel(0.72, 0.3, glass, "base"))
        song.position = SCNVector3(0, 0.07, 0.02)
        music.addChildNode(song)
        for (i, b) in [("backward.fill", "anterior"), ("playpause.fill", "tocar"), ("forward.fill", "proxima"), ("magnifyingglass", "escolher"), ("xmark", "fecharMusica")].enumerated() {
            music.addChildNode(circleButton(b.0, b.1, (Float(i) - 2) * 0.13, -0.06))
        }
        music.addChildNode(grip(-0.2))
        music.isHidden = true
        left.scene.rootNode.addChildNode(music)
        dock.scale = SCNVector3(0.75, 0.75, 0.75)
        addScreen()
        CADisplayLink(target: self, selector: #selector(tick)).add(to: .main, forMode: .common)
    }

    // alça fina para arrastar o painel
    func grip(_ y: Float) -> SCNNode {
        // área de toque grande com um risco fino desenhado no meio
        let size = CGSize(width: 400, height: 90)
        let pill = UIGraphicsImageRenderer(size: size).image { _ in
            UIColor(white: 1, alpha: 0.7).setFill()
            UIBezierPath(roundedRect: CGRect(x: 40, y: 32, width: 320, height: 26), cornerRadius: 13).fill()
        }
        let n = panel(0.4, 0.09, pill, "grip")
        n.position = SCNVector3(0, y, 0.02)
        return n
    }

    // contorno luminoso da mão
    func aura(_ fingers: [[CGPoint]]) {
        let lines = UIBezierPath()
        if fingers.count == 5 {
            for f in fingers.prefix(2) {
                if let t = f.last { lines.append(UIBezierPath(ovalIn: CGRect(x: t.x - 5, y: t.y - 5, width: 10, height: 10))) }
            }
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        glows.forEach { $0.path = lines.cgPath }
        CATransaction.commit()
    }

    func drawRay() {
        let ray = UIBezierPath()
        if let k = knuckle, let p = hand {
            ray.move(to: k)
            ray.addLine(to: p)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        rays.forEach { $0.path = ray.cgPath }
        CATransaction.commit()
    }

    // mostra a página real, sem VR: é onde Twitch e Kick exibem imagem
    func showDirect(_ s: Screen) {
        direct = s
        vr = false
        view.gestureRecognizers?.forEach { $0.isEnabled = false }
        s.web.frame = view.bounds.insetBy(dx: 50, dy: 0)
        view.addSubview(s.web)
        back.setTitle("✕", for: .normal)
        back.titleLabel?.font = .boldSystemFont(ofSize: 24)
        back.frame = CGRect(x: view.bounds.width - 48, y: 8, width: 44, height: 44)
        back.addTarget(self, action: #selector(closeDirect), for: .touchUpInside)
        view.addSubview(back)
    }

    @objc func closeDirect() {
        guard let s = direct else { return }
        s.web.frame = CGRect(x: 0, y: 0, width: 640, height: 400)
        view.insertSubview(s.web, at: 0)
        back.removeFromSuperview()
        view.gestureRecognizers?.forEach { $0.isEnabled = true }
        direct = nil
        vr = true
    }

    func gameIcon(_ emoji: String, _ title: String, _ color: UIColor) -> UIImage {
        let size = CGSize(width: 400, height: 400)
        return UIGraphicsImageRenderer(size: size).image { c in
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 90).addClip()
            let colors = [color.cgColor, UIColor(white: 0.08, alpha: 1).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: nil, colors: colors, locations: nil) {
                c.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 400, y: 400), options: [])
            }
            (emoji as NSString).draw(at: CGPoint(x: 100, y: 45), withAttributes: [.font: UIFont.systemFont(ofSize: 190)])
            let a: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 58, weight: .heavy), .foregroundColor: UIColor.white]
            let w = (title as NSString).size(withAttributes: a).width
            (title as NSString).draw(at: CGPoint(x: (400 - w) / 2, y: 295), withAttributes: a)
        }
    }

    // sala escura com telão e poltronas; um único vídeo visto pelas duas lentes
    func buildCinema() {
        func solid(_ g: SCNGeometry, _ c: UIColor, _ x: Float, _ y: Float, _ z: Float) {
            g.firstMaterial?.lightingModel = .constant
            g.firstMaterial?.diffuse.contents = c
            g.firstMaterial?.isDoubleSided = true
            let n = SCNNode(geometry: g)
            n.position = SCNVector3(x, y, z)
            n.categoryBitMask = 2
            cinema.addChildNode(n)
        }
        solid(SCNSphere(radius: 9), UIColor(red: 0.04, green: 0.02, blue: 0.03, alpha: 1), 0, 0, 0)
        solid(SCNBox(width: 3.4, height: 2, length: 0.02, chamferRadius: 0), UIColor(white: 0.16, alpha: 1), 0, 0.25, -3.04)
        for x in [Float(-2.1), 2.1] {
            solid(SCNBox(width: 0.6, height: 2.6, length: 0.1, chamferRadius: 0.05), UIColor(red: 0.35, green: 0.02, blue: 0.05, alpha: 1), x, 0.2, -3)
        }
        for row in 0..<3 {
            for i in -3...3 {
                solid(SCNBox(width: 0.45, height: 0.45, length: 0.14, chamferRadius: 0.1), UIColor(red: 0.22, green: 0.03, blue: 0.05, alpha: 1), Float(i) * 0.55, -1.15 - Float(row) * 0.05, -1.1 - Float(row) * 0.55)
            }
        }
        film.position = SCNVector3(0, 0.25, -3)
        film.categoryBitMask = 2
        (film.geometry as? SCNPlane)?.cornerRadius = 0
        cinema.addChildNode(film)
        cinema.addChildNode(key("Play / Pausa", "play", 0.3, -0.34, -0.55))
        cinema.addChildNode(key("Sair do cinema", "sairCinema", 0.3, 0.34, -0.55, blue))
        for n in cinema.childNodes where n.geometry is SCNPlane && n.name != "film" { n.position.z = -1.2 }
        cinema.isHidden = true
        left.scene.rootNode.addChildNode(cinema)
    }

    func enterCinema(_ s: Screen) {
        exitFull()
        guard let pov = left.pointOfView else { return }
        cine = s
        s.js("window._lt=-1")
        active = s
        place(cinema, 0, 0, 0)
        cinema.simdPosition = pov.simdWorldPosition
        cinema.isHidden = false
        (screens.map { $0.node } + [dock, keys, hub]).forEach { $0.isHidden = true }
        film.geometry?.firstMaterial?.diffuse.contents = s.page.geometry?.firstMaterial?.diffuse.contents
        s.onFrame = { [weak self] img in
            guard let self = self, let plane = self.film.geometry as? SCNPlane else { return }
            plane.height = 3.2 * img.size.height / img.size.width
            plane.firstMaterial?.diffuse.contents = img
        }
    }

    func exitCinema() {
        guard let s = cine else { return }
        s.onFrame = nil
        cine = nil
        cinema.isHidden = true
        screens.forEach { $0.node.isHidden = false }
        dock.isHidden = false
    }

    func buildMenus() {
        let apps: [(String, String, UIColor)] = [("Google", "magnifyingglass", blue), ("YouTube", "play.fill", .systemRed), ("Twitch", "bubble.left.fill", .systemPurple), ("Kick", "k.square.fill", .systemGreen), ("Jogos", "gamecontroller.fill", .systemIndigo), ("Insta", "camera.fill", .systemPink),
            ("Teclado", "keyboard", .systemPurple), ("Voltar", "arrow.left", glass), ("Nova", "plus", .systemGreen), ("Centro", "scope", .systemOrange), ("Lentes", "eyeglasses", glass), ("VR", "visionpro", glass), ("Música", "music.note", .systemRed), ("Desenho", "photo", .systemBrown)]
        let shelf = panel(1.72, 0.125, glass, "base")
        (shelf.geometry as? SCNPlane)?.cornerRadius = 0.062
        dock.addChildNode(shelf)
        for (i, a) in apps.enumerated() {
            let b = panel(0.082, 0.082, appIcon(a.1, a.2 == glass ? .darkGray : a.2), a.0)
            b.position = SCNVector3(-0.42 + Float(i) * 0.093, 0, 0.025)
            dock.addChildNode(b)
        }
        for (r, row) in ["qwertyuiop", "asdfghjklç", "zxcvbnm.-@"].enumerated() {
            for (i, c) in row.enumerated() {
                keys.addChildNode(key(String(c).uppercased(), "k" + String(c), 0.085, (Float(i) - 4.5) * 0.094, -Float(r) * 0.094))
            }
        }
        keys.addChildNode(key("espaço", "k ", 0.45, -0.14, -0.282))
        keys.addChildNode(key("apagar", "del", 0.2, -0.47 + 0.72, -0.282))
        keys.addChildNode(key("Ir", "go", 0.18, 0.45, -0.282, blue))
        field.position = SCNVector3(0, 0.1, 0.02)
        keys.addChildNode(field)
        keys.isHidden = true
        dock.addChildNode(grip(-0.13))
        hub.addChildNode(panel(0.9, 0.5, glass, "base"))
        hub.addChildNode(key("GAME HUB", "base", 0.45, 0, 0.18, .clear))
        for (i, g) in [("Ping-pong", "circle.fill"), ("Blocos", "cube.fill"), ("Sinuca", "8.circle.fill")].enumerated() {
            hub.addChildNode(key(g.0, i == 0 ? "pong" : "jogo", 0.25, Float(i - 1) * 0.28, -0.03, .systemIndigo, g.1, 0.25))
        }
        hub.addChildNode(key("Fechar", "fecharHub", 0.17, 0.32, 0.18))
        hub.addChildNode(grip(-0.28))
        let cards: [(String, String, UIColor)] = [("🏓", "Ping-pong", .systemRed), ("🎵", "Blocos", .systemPurple), ("🎱", "Sinuca", .systemGreen)]
        for (n, c) in zip(hub.childNodes.filter { $0.name == "pong" || $0.name == "jogo" }, cards) {
            n.geometry?.firstMaterial?.diffuse.contents = gameIcon(c.0, c.1, c.2)
        }
        hub.isHidden = true
        left.scene.rootNode.addChildNode(hub)
        left.scene.rootNode.addChildNode(pong.node)
        left.scene.rootNode.addChildNode(dock)
        left.scene.rootNode.addChildNode(keys)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        becomeFirstResponder()
        runAR()
    }

    // no modo leve as mãos não sobrepõem as telas e o app gasta bem menos
    func runAR() {
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.vertical]
        if !light && ARWorldTrackingConfiguration.supportsFrameSemantics(.personSegmentation) {
            config.frameSemantics = .personSegmentation
        }
        left.preferredFramesPerSecond = light ? 30 : 60
        right.preferredFramesPerSecond = light ? 30 : 60
        left.session.run(config)
    }

    func toggleFull(_ s: Screen) {
        if let t = saved {
            s.node.simdTransform = t
            saved = nil
            s.full = false
        } else {
            saved = s.node.simdTransform
            s.full = true
            s.node.simdScale = simd_float3(repeating: 1)
            place(s.node, 0, 0.02, 1.15)
        }
        screens.forEach { $0.node.isHidden = s.full && $0 !== s }
        dock.isHidden = s.full
        keys.isHidden = true
    }

    func exitFull() {
        if let s = screens.first(where: { $0.full }) { toggleFull(s) }
    }

    // reaplicado a cada quadro para as duas imagens não saírem do lugar
    func layout() {
        let w = view.bounds.width, h = view.bounds.height
        cover.frame = view.bounds
        var a = view.bounds
        var b = view.bounds
        if vr {
            let d: CGFloat = [360, 376, 394][lens]
            let ew = min(d, w / 2) - 8
            let eh = min(h - 24, ew)
            a = CGRect(x: w / 2 - d / 2 - ew / 2, y: (h - eh) / 2, width: ew, height: eh)
            b = a.offsetBy(dx: d, dy: 0)
        }
        boxes[0].frame = a
        boxes[1].frame = b
        boxes[1].isHidden = !vr
        if left.frame != boxes[0].bounds { left.frame = boxes[0].bounds }
        if right.frame != boxes[1].bounds { right.frame = boxes[1].bounds }
        for (i, v) in boxes.enumerated() {
            v.layer.cornerRadius = 0
            toasts[i].frame = CGRect(x: v.frame.minX, y: v.frame.minY + 8, width: v.frame.width, height: 18)
            toasts[i].isHidden = v.isHidden
        }
    }

    func toast(_ s: String) {
        toasts.forEach { $0.text = s }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.toasts.forEach { if $0.text == s { $0.text = "" } }
        }
    }

    func middle() -> CGPoint { CGPoint(x: left.bounds.midX, y: left.bounds.midY) }

    @objc func tap(_ g: UITapGestureRecognizer) {
        press(vr ? (hand ?? middle()) : g.location(in: left))
    }

    @objc func hold(_ g: UILongPressGestureRecognizer) {
        if g.state == .began { vr.toggle() }
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        guard let k = presses.first?.key else { return }
        toast("Joystick: tecla \(k.keyCode.rawValue)")
        switch k.keyCode {
        case .keyboardReturnOrEnter, .keyboardSpacebar: press(hand ?? middle())
        case .keyboardUpArrow: active?.js("window.scrollBy(0,-300)")
        case .keyboardDownArrow: active?.js("window.scrollBy(0,300)")
        case .keyboardEscape, .keyboardLeftArrow: active?.web.goBack()
        default: break
        }
    }

    func gamepad() {
        guard let pad = GCController.controllers().first?.extendedGamepad else { return }
        let now = [pad.buttonA.isPressed, pad.buttonB.isPressed, pad.buttonX.isPressed, pad.buttonY.isPressed]
        if now[0] && !padWas[0] { press(hand ?? middle()) }
        if now[1] && !padWas[1] { active?.web.goBack() }
        if now[2] && !padWas[2] { recenter() }
        if now[3] && !padWas[3] { keys.isHidden.toggle() }
        padWas = now
        let r1 = pad.rightShoulder.isPressed
        if r1 && !r1Was, let a = active { toggleFull(a) }
        r1Was = r1
        let y = pad.leftThumbstick.yAxis.value + pad.dpad.yAxis.value
        if abs(y) > 0.3 && ticks % 4 == 0 { active?.js("window.scrollBy(0,\(-y * 60))") }
    }

    func addScreen() {
        if screens.count >= 3 { return }
        let s = Screen()
        view.insertSubview(s.web, at: 0)
        // a nova abre na sua frente e as outras vão para os lados
        for (i, o) in screens.filter({ !$0.pinned }).enumerated() { side(o, i == 0 ? -0.95 : 0.95) }
        s.load("https://www.google.com")
        left.scene.rootNode.addChildNode(s.node)
        screens.append(s)
        s.onBlocked = { [weak self] in self?.toast("Este vídeo bloqueia a cópia: use Ver em 2D") }
        active = s
        side(s, 0)
        toast("Telas abertas: \(screens.count) de 3")
    }

    // posiciona à frente, sempre nivelado com o chão
    func place(_ n: SCNNode, _ side: Float, _ up: Float, _ dist: Float) {
        guard let pov = left.pointOfView else { return }
        let f = pov.simdWorldFront
        let fwd = simd_normalize(simd_float3(f.x, 0, f.z) + simd_float3(0, 0, -0.0001))
        let side3 = simd_float3(-fwd.z, 0, fwd.x)
        n.simdPosition = pov.simdWorldPosition + fwd * dist + side3 * side + simd_float3(0, up, 0)
        n.simdOrientation = simd_quatf(angle: atan2(-fwd.x, -fwd.z), axis: simd_float3(0, 1, 0))
    }

    func recenter() {
        exitCinema()
        exitFull()
        for (i, s) in screens.enumerated() {
            s.pinned = false
            side(s, [0, -0.95, 0.95][i])
        }
        place(dock, 0, -0.4, 1.25)
        place(keys, 0, -0.3, 1.0)
    }

    func detect(_ frame: ARFrame) {
        detecting = true
        let buffer = frame.capturedImage
        let size = left.bounds.size
        let t = frame.displayTransform(for: .landscapeRight, viewportSize: size)
        queue.async {
            let req = VNDetectHumanHandPoseRequest()
            req.maximumHandCount = 1
            try? VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .up, options: [:]).perform([req])
            var point: CGPoint?
            var ratio: CGFloat = 1
            var fingers: [[CGPoint]] = []
            var pointer: CGPoint?
            if let o = req.results?.first {
                func get(_ j: VNHumanHandPoseObservation.JointName) -> CGPoint? {
                    guard let p = try? o.recognizedPoint(j), p.confidence > 0.2 else { return nil }
                    let v = CGPoint(x: p.location.x, y: 1 - p.location.y).applying(t)
                    return CGPoint(x: v.x * size.width, y: v.y * size.height)
                }
                let chains: [[VNHumanHandPoseObservation.JointName]] = [[.wrist, .thumbCMC, .thumbMP, .thumbIP, .thumbTip], [.wrist, .indexMCP, .indexPIP, .indexDIP, .indexTip], [.wrist, .middleMCP, .middlePIP, .middleDIP, .middleTip], [.wrist, .ringMCP, .ringPIP, .ringDIP, .ringTip], [.wrist, .littleMCP, .littlePIP, .littleDIP, .littleTip]]
                fingers = chains.map { $0.compactMap { get($0) } }
                // só o indicador esticado = rolagem
                func open(_ t: VNHumanHandPoseObservation.JointName, _ m: VNHumanHandPoseObservation.JointName) -> Bool? {
                    guard let w = get(.wrist), let a = get(t), let b = get(m) else { return nil }
                    return hypot(a.x - w.x, a.y - w.y) > hypot(b.x - w.x, b.y - w.y) * 1.15
                }
                let apart = get(.thumbTip).flatMap { t in get(.indexTip).map { hypot($0.x - t.x, $0.y - t.y) } } ?? 999
                if apart > 70 && open(.indexTip, .indexPIP) == true && open(.middleTip, .middlePIP) == false && open(.ringTip, .ringPIP) != true { pointer = get(.indexMCP) }
                if let a = get(.thumbTip), let b = get(.indexTip), let c = get(.wrist), let d = get(.indexMCP) {
                    point = d
                    ratio = hypot(a.x - b.x, a.y - b.y) / max(hypot(c.x - d.x, c.y - d.y), 1)
                }
            }
            DispatchQueue.main.async {
                self.detecting = false
                self.leftHand = req.results?.first?.chirality == .left
                self.aura(fingers)
                if !self.pinching, let t = pointer {
                    self.knuckle = t
                    self.scroll(self.aim(t))
                } else {
                    self.tip = nil
                    self.update(point, ratio)
                }
            }
        }
    }

    func side(_ s: Screen, _ x: Float) {
        s.node.simdScale = simd_float3(repeating: 1)
        place(s.node, x, 0.08, 1.4)
        face(s)
    }

    func face(_ s: Screen) {
        guard let pov = left.pointOfView else { return }
        let d = pov.simdWorldPosition - s.node.simdPosition
        s.node.simdOrientation = simd_quatf(angle: atan2(d.x, d.z), axis: simd_float3(0, 1, 0))
    }

    func update(_ point: CGPoint?, _ ratio: CGFloat) {
        let time = CACurrentMediaTime()
        guard let raw = point else {
            if time - lastSeen > 0.5 {
                if pinching { letGo() }
                pinching = false
                hand = nil
                knuckle = nil
            }
            return
        }
        lastSeen = time
        knuckle = raw
        let p = aim(raw)
        let old = hand ?? p
        let k = min(max(hypot(p.x - old.x, p.y - old.y) / 110, 0.1), 0.65)
        let now = CGPoint(x: old.x + (p.x - old.x) * k, y: old.y + (p.y - old.y) * k)
        hand = now
        trail.append((time, p))
        trail.removeAll { time - $0.t > 0.3 }
        if !pinching && ratio < 0.38 {
            pinching = true
            opened = 0
            pinchTime = time
            let aim = trail.first { time - $0.t < 0.18 }?.p ?? now
            start = aim
            last = now
            dragged = false
            moving = nil
            target = left.hitTest(aim, options: [.categoryBitMask: 1]).first?.node
            grabbed = nil
            if let n = target, n.name == "bar" { moving = screens.first { $0.node === n.parent } }
            if let n = target, n.name == "grip" || (n.name == "base" && (n.parent === dock || n.parent === hub || n.parent === music)) { grabbed = n.parent }
        } else if pinching {
            // só solta após dois quadros com a mão aberta
            opened = ratio > 0.6 ? opened + 1 : 0
            if opened >= 2 {
                pinching = false
                letGo()
                return
            }
            if moving == nil, !dragged, target?.name == "web", time - pinchTime > 0.6 {
                moving = screens.first { $0.node === target?.parent }
                toast("Tela agarrada")
            }
            if let g = grabbed, let pov = left.pointOfView {
                let c = left.projectPoint(g.position)
                g.position = left.unprojectPoint(SCNVector3(c.x + Float(now.x - last.x), c.y + Float(now.y - last.y), c.z))
                let d = pov.simdWorldPosition - g.simdPosition
                g.simdOrientation = simd_quatf(angle: atan2(d.x, d.z), axis: simd_float3(0, 1, 0))
            } else if let s = moving {
                s.pinned = false
                let c = left.projectPoint(s.node.position)
                s.node.position = left.unprojectPoint(SCNVector3(c.x + Float(now.x - last.x), c.y + Float(now.y - last.y), c.z))
                face(s)
            } else if target?.name == "web", dragged || abs(now.y - start.y) > 18 {
                dragged = true
                active?.js("window.scrollBy(0,\((last.y - now.y) * 3))")
            }
            last = now
        }
    }

    // soltar; com um gesto rápido a tela é arremessada para a parede
    func letGo() {
        defer {
            grabbed = nil
            moving = nil
            target = nil
        }
        guard let s = moving else {
            if !dragged && grabbed == nil { press(start) }
            return
        }
        guard let a = trail.first, let b = trail.last, b.t > a.t else { return }
        let dt = CGFloat(b.t - a.t)
        let v = CGPoint(x: (b.p.x - a.p.x) / dt, y: (b.p.y - a.p.y) / dt)
        if hypot(v.x, v.y) < 220 { return }
        let aim = CGPoint(x: min(max(b.p.x + v.x * 0.2, 0), left.bounds.width), y: min(max(b.p.y + v.y * 0.2, 0), left.bounds.height))
        stick(s, aim)
    }

    func scroll(_ t: CGPoint) {
        lastSeen = CACurrentMediaTime()
        hand = t
        if let old = tip, let n = left.hitTest(t, options: [.categoryBitMask: 1]).first?.node, n.name == "web",
           let s = screens.first(where: { $0.node === n.parent }) {
            active = s
            s.js("window.scrollBy(0,\((old.y - t.y) * 3.5))")
        }
        tip = t
    }

    func statusImage(_ time: String, _ level: Float) -> UIImage {
        let size = CGSize(width: 510, height: 90)
        let battery = level < 0 || level > 0.87 ? "battery.100" : (level > 0.62 ? "battery.75" : (level > 0.37 ? "battery.50" : "battery.25"))
        return UIGraphicsImageRenderer(size: size).image { _ in
            let a: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 52, weight: .semibold), .foregroundColor: UIColor.white]
            (time as NSString).draw(at: CGPoint(x: 40, y: 13), withAttributes: a)
            var x: CGFloat = 250
            for name in [online ? "wifi" : "wifi.slash", battery] {
                if let i = UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: 46))?.withTintColor(.white, renderingMode: .alwaysOriginal) {
                    i.draw(at: CGPoint(x: x, y: 45 - i.size.height / 2))
                    x += i.size.width + 36
                }
            }
        }
    }

    func appIcon(_ icon: String, _ color: UIColor) -> UIImage {
        let size = CGSize(width: 128, height: 128)
        return UIGraphicsImageRenderer(size: size).image { c in
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 34).addClip()
            color.setFill()
            c.fill(CGRect(origin: .zero, size: size))
            let colors = [UIColor(white: 1, alpha: 0.3).cgColor, UIColor(white: 0, alpha: 0.15).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: nil, colors: colors, locations: nil) {
                c.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 128), options: [])
            }
            if let i = UIImage(systemName: icon, withConfiguration: UIImage.SymbolConfiguration(pointSize: 54, weight: .semibold))?.withTintColor(.white, renderingMode: .alwaysOriginal) {
                i.draw(at: CGPoint(x: 64 - i.size.width / 2, y: 64 - i.size.height / 2))
            }
        }
    }

    func showSong() {
        let title = player.nowPlayingItem?.title ?? "Escolha uma música no app Música"
        song.geometry?.firstMaterial?.diffuse.contents = art(900, 135, String(title.prefix(34)), nil, .clear)
    }

    func pickPhoto() {
        if screens.count >= 3 {
            toast("Feche uma tela antes")
            return
        }
        exitFull()
        vr = false
        var cfg = PHPickerConfiguration()
        cfg.filter = .images
        let picker = PHPickerViewController(configuration: cfg)
        picker.delegate = self
        picker.modalPresentationStyle = .fullScreen
        present(picker, animated: true)
    }

    // amplia o movimento: a mão fica embaixo e o fio alcança a tela toda
    func aim(_ k: CGPoint) -> CGPoint {
        let w = left.bounds.width, h = left.bounds.height
        let rest = w * (leftHand ? 0.3 : 0.7)
        return CGPoint(x: min(max(w / 2 + (k.x - rest) * 1.7, 0), w), y: min(max(h / 2 + (k.y - h * 0.7) * 1.7, 0), h))
    }

    func press(_ p: CGPoint) {
        guard let h = left.hitTest(p, options: [.categoryBitMask: 1]).first, let name = h.node.name else { return }
        let owner = screens.first { $0.node === h.node.parent } ?? (h.node.parent === cinema ? cine : nil)
        if let o = owner { active = o }
        h.node.runAction(.sequence([.scale(to: 0.92, duration: 0.07), .scale(to: 1, duration: 0.1)]))
        if name.hasPrefix("k") { type(text + String(name.dropFirst())); return }
        if screens.isEmpty && ["Google", "YouTube", "Twitch", "Kick", "Insta"].contains(name) { addScreen() }
        switch name {
        case "web" where active?.theater == true:
            active?.theaterOff = active?.web.url?.absoluteString ?? ""
            active?.video.isHidden = true
            active?.js("window._lt=-1")
            toast("Página visível")
        case "web" where active?.image == nil:
            let x = (h.localCoordinates.x / 1.12 + 0.5) * 800
            let y = (0.5 - h.localCoordinates.y / 0.7) * 500
            let tap = "(function(x,y){var q='a,button,input,textarea,select,[role=button],[onclick]';var e=null;[0,12,24,36].some(function(r){return [[0,0],[1,0],[-1,0],[0,1],[0,-1]].some(function(d){var n=document.elementFromPoint(x+d[0]*r,y+d[1]*r);e=e||n;var c=n&&n.closest(q);if(c){e=c;return true}return false})});if(!e)return '';e.click();e.focus();return e.tagName})(\(x)*innerWidth/800,\(y)*innerHeight/500)"
            active?.web.evaluateJavaScript(tap) { [weak self] r, _ in
                guard let self = self, let tag = r as? String, tag == "INPUT" || tag == "TEXTAREA", self.keys.isHidden else { return }
                self.keys.isHidden = false
                self.place(self.keys, 0, -0.3, 1.0)
            }
        case "Google": active?.load("https://www.google.com")
        case "YouTube": active?.load("https://m.youtube.com")
        case "Twitch": active?.load("https://www.twitch.tv")
        case "Kick": active?.load("https://kick.com")
        case "Jogos", "fecharHub":
            hub.isHidden.toggle()
            if !hub.isHidden { place(hub, 0, 0, 1.1) }
        case "jogo": toast("Jogo em breve")
        case "pong":
            hub.isHidden = true
            place(pong.node, 0, -0.35, 1.4)
            pong.open()
        case "sair": pong.close()
        case "play": owner?.js("var v=document.querySelector('video');if(v){window._want=v.paused;v.paused?v.play():v.pause()}")
        case "opaco":
            if let p = owner?.page {
                p.opacity = p.opacity > 0.8 ? 0.65 : (p.opacity > 0.5 ? 0.4 : (p.opacity > 0.3 ? 0.2 : 1))
                toast("Opacidade \(Int((p.opacity * 100).rounded()))%")
            }
        case "Música":
            music.isHidden = false
            place(music, 0, -0.05, 1.1)
            MPMediaLibrary.requestAuthorization { _ in DispatchQueue.main.async { self.showSong() } }
        case "tocar":
            player.playbackState == .playing ? player.pause() : player.play()
            showSong()
        case "anterior": player.skipToPreviousItem()
        case "proxima": player.skipToNextItem()
        case "escolher":
            exitFull()
            vr = false
            let picker = MPMediaPickerController(mediaTypes: .music)
            picker.delegate = self
            picker.showsCloudItems = true
            present(picker, animated: true)
        case "fecharMusica": music.isHidden = true
        case "Desenho": pickPhoto()
        case "som": owner?.js("var p=document.getElementById('movie_player');if(p&&p.unMute){p.unMute();p.setVolume(100)};try{navigator.audioSession.type='ambient'}catch(e){};document.querySelectorAll('video').forEach(function(v){v.muted=false;v.volume=1;window._want=true;v.play()})")
        case "pc":
            if let o = owner {
                o.desktop.toggle()
                o.warned = false
                o.web.reload()
                toast(o.desktop ? "Modo computador" : "Modo celular")
            }
        case "cinema": if let o = owner { enterCinema(o) }
        case "sairCinema": exitCinema()
        case "direto": if let s = owner { showDirect(s) }
        case "Insta": active?.load("https://www.instagram.com")
        case "Teclado": keys.isHidden.toggle()
        case "Voltar": active?.web.goBack()
        case "Nova": addScreen()
        case "Centro": recenter()
        case "Leve":
            light.toggle()
            runAR()
            toast(light ? "Modo leve ligado" : "Modo leve desligado")
        case "Cheia": if let s = owner { toggleFull(s) }
        case "menor", "maior":
            if let s = owner {
                let k = min(max(s.node.simdScale.x * (name == "maior" ? 1.15 : 0.87), 0.6), 2.5)
                s.node.simdScale = simd_float3(repeating: k)
            }
        case "Lentes": lens = (lens + 1) % 3
        case "VR": vr.toggle()
        case "del": type(String(text.dropLast()))
        case "go": submit()
        case "Parede": if let s = owner { pin(s) }
        case "Fechar":
            if let s = owner {
                exitFull()
                s.web.removeFromSuperview()
                s.node.removeFromParentNode()
                screens.removeAll { $0 === s }
                active = screens.first
            }
        default: break
        }
    }

    func type(_ t: String) {
        text = t
        field.geometry?.firstMaterial?.diffuse.contents = art(1350, 135, t, nil, .black)
    }

    // escreve no campo tocado na página; sem campo, pesquisa no Google
    func submit() {
        guard let s = active, let d = try? JSONEncoder().encode([text]), let arr = String(data: d, encoding: .utf8) else { return }
        let q = text
        // um endereço (ex.: site.com.br) abre direto
        if q.contains("."), !q.contains(" "), !q.contains("@") {
            s.load("https://" + q)
            type("")
            keys.isHidden = true
            return
        }
        s.web.evaluateJavaScript("(function(){var e=document.activeElement;if(!e||!/INPUT|TEXTAREA/.test(e.tagName))return false;document.execCommand('insertText',false,\(arr)[0]);if(e.form)e.form.requestSubmit();return true})()") { r, _ in
            if (r as? Bool) != true {
                var u = URLComponents(string: "https://www.google.com/search")!
                u.queryItems = [URLQueryItem(name: "q", value: q)]
                s.web.load(URLRequest(url: u.url!))
            }
        }
        type("")
        keys.isHidden = true
    }

    func pin(_ s: Screen) {
        stick(s, middle())
    }

    func stick(_ s: Screen, _ p: CGPoint) {
        guard let pov = left.pointOfView else { return }
        let kinds: [ARRaycastQuery.Target] = [.existingPlaneGeometry, .estimatedPlane]
        for kind in kinds {
            if let q = left.raycastQuery(from: p, allowing: kind, alignment: .vertical),
               let r = left.session.raycast(q).first {
                let m = r.worldTransform
                var n = simd_normalize(simd_float3(m.columns.1.x, 0, m.columns.1.z))
                let pos = simd_float3(m.columns.3.x, m.columns.3.y, m.columns.3.z)
                if simd_dot(n, pov.simdWorldPosition - pos) < 0 { n = -n }
                // recusa paredes longe ou perto demais; ao longe, a tela cresce para continuar legível
                let dist = simd_distance(pos, pov.simdWorldPosition)
                if dist < 0.6 || dist > 3.5 { continue }
                let size = min(max(dist / 1.4, 1), 1.8)
                SCNTransaction.begin()
                SCNTransaction.animationDuration = 0.35
                s.node.simdPosition = pos + n * 0.03
                s.node.simdScale = simd_float3(repeating: size)
                s.node.simdOrientation = simd_quatf(angle: atan2(n.x, n.z), axis: simd_float3(0, 1, 0))
                SCNTransaction.commit()
                s.pinned = true
                toast("Tela na parede")
                return
            }
        }
        toast("Parede não encontrada: olhe ao redor devagar")
    }

    func visible(_ s: Screen) -> Bool {
        guard let pov = left.pointOfView else { return true }
        return left.isNode(s.page, insideFrustumOf: pov)
    }

    @objc func tick() {
        layout()
        frames += 1
        let time = CACurrentMediaTime()
        if time - since >= 2 {
            frames = 0
            since = time
            let f = DateFormatter()
            f.dateFormat = "HH:mm"
            let level = UIDevice.current.batteryLevel
            if !music.isHidden { showSong() }
            status.geometry?.firstMaterial?.diffuse.contents = statusImage(f.string(from: Date()), level)
        }
        guard let frame = left.session.currentFrame else { return }
        ticks += 1
        if !placed, case .normal = frame.camera.trackingState {
            placed = true
            recenter()
        }
        // com o iPhone quente, trabalha pela metade
        let slow = ProcessInfo.processInfo.thermalState.rawValue >= 2 ? 2 : 1
        if ticks % ((hand == nil ? 4 : 2) * slow) == 0 && !detecting { detect(frame) }
        // a tela em uso atualiza rápido, as outras devagar e só quando visíveis
        // durante a pinça, a tela responde mais rápido
        if let a = active, visible(a), ticks % ((pinching ? 2 : (a.video.isHidden ? 3 : 10)) * slow) == 0 { a.refresh() }
        if ticks % (20 * slow) == 0 && !screens.isEmpty {
            let o = screens[(ticks / (20 * slow)) % screens.count]
            if o !== active && !o.node.isHidden && visible(o) { o.refresh() }
        }
        if ticks % (light ? 4 : 2) == 0 {
            let list = cine.map { [$0] } ?? screens.filter { !$0.node.isHidden && visible($0) }
            list.forEach { $0.frameVideo() }
        }
        drawRay()
        gamepad()
        var x: Float?
        if !pong.node.isHidden, let p = hand, let h = left.hitTest(p, options: [.categoryBitMask: 1]).first, h.node === pong.pad { x = Float(h.localCoordinates.x) }
        pong.step(x)
        let p = hand ?? middle()
        var node = left.hitTest(p, options: [.categoryBitMask: 1]).first?.node
        if node?.name == "web" || node?.name == "base" { node = nil }
        if node !== hovered {
            hovered?.runAction(.scale(to: 1, duration: 0.12))
            node?.runAction(.scale(to: 1.15, duration: 0.12))
            hovered = node
            if let n = node?.name, let hint = hints[n] { toast(hint) }
        }
        for (i, v) in boxes.enumerated() {
            dots[i].backgroundColor = pinching ? .green : (hand != nil ? blue : .clear)
            dots[i].center = CGPoint(x: v.frame.minX + p.x, y: v.frame.minY + p.y)
            dots[i].isHidden = v.isHidden
        }
    }
}

extension VRController: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        vr = true
        guard let item = results.first?.itemProvider, item.canLoadObject(ofClass: UIImage.self) else { return }
        item.loadObject(ofClass: UIImage.self) { object, _ in
            DispatchQueue.main.async {
                guard let img = object as? UIImage else { return }
                self.addScreen()
                guard let s = self.active, let plane = s.page.geometry as? SCNPlane else { return }
                s.image = img
                let ratio = img.size.width / img.size.height
                plane.width = min(1.12, 0.7 * ratio)
                plane.height = plane.width / ratio
                plane.cornerRadius = 0
                plane.firstMaterial?.diffuse.contents = img
            }
        }
    }
}

extension VRController: MPMediaPickerControllerDelegate {
    func mediaPicker(_ picker: MPMediaPickerController, didPickMediaItems collection: MPMediaItemCollection) {
        player.setQueue(with: collection)
        player.play()
        mediaPickerDidCancel(picker)
        showSong()
    }
    func mediaPickerDidCancel(_ picker: MPMediaPickerController) {
        picker.dismiss(animated: true)
        vr = true
    }
}
