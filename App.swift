import UIKit
import ARKit
import SceneKit
import WebKit
import Vision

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

let glass = UIColor(red: 0.09, green: 0.1, blue: 0.14, alpha: 0.92)
let blue = UIColor(red: 0.0, green: 0.45, blue: 0.95, alpha: 1)

final class Screen {
    let web = WKWebView(frame: CGRect(x: 0, y: 0, width: 800, height: 500))
    let node = SCNNode()
    let page = panel(0.96, 0.6, UIColor.black, "web")
    var follow = false
    var busy = false

    init() {
        node.addChildNode(page)
        let bar = panel(0.5, 0.055, art(900, 100, "•••  segure para mover  •••", nil, glass), "bar")
        bar.position = SCNVector3(0, 0.345, 0)
        node.addChildNode(bar)
        let items = [("Google", "magnifyingglass"), ("YouTube", "play.rectangle.fill"), ("Wiki", "book.fill"), ("Insta", "camera.fill"), ("Buscar", "keyboard"),
                     ("Voltar", "chevron.left"), ("Parede", "pin.fill"), ("Seguir", "eye.fill"), ("Nova", "plus"), ("Fechar", "xmark"), ("Lentes", "eyeglasses")]
        for (i, item) in items.enumerated() {
            let b = panel(0.14, 0.11, art(220, 172, item.0, item.1, i < 5 ? blue : glass), item.0)
            let row = i < 5 ? 0 : 1
            let x = row == 0 ? Float(i - 2) * 0.155 : (Float(i - 5) - 2.5) * 0.155
            b.position = SCNVector3(x, -0.375 - Float(row) * 0.125, 0.02)
            node.addChildNode(b)
        }
    }

    func load(_ s: String) {
        if let u = URL(string: s) { web.load(URLRequest(url: u)) }
    }

    func refresh() {
        if busy { return }
        busy = true
        web.takeSnapshot(with: nil) { [weak self] img, _ in
            if let img = img { self?.page.geometry?.firstMaterial?.diffuse.contents = img }
            self?.busy = false
        }
    }
}

class VRController: UIViewController {
    let left = ARSCNView()
    let right = SCNView()
    let eye = SCNNode()
    let dots = [UIView(), UIView()]
    var screens: [Screen] = []
    var vr = true
    var placed = false
    var ticks = 0
    var lens = 1
    let lensSizes: [CGFloat] = [360, 376, 394]

    let queue = DispatchQueue(label: "hand")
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
    var hoverStart = 0.0
    var fired = false

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscapeRight }
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        view.addSubview(left)
        view.addSubview(right)
        right.scene = left.scene
        right.isPlaying = true
        for d in dots {
            d.frame = CGRect(x: 0, y: 0, width: 18, height: 18)
            d.layer.cornerRadius = 9
            d.layer.borderWidth = 2
            d.layer.borderColor = UIColor.white.cgColor
            view.addSubview(d)
        }
        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap(_:))))
        let two = UITapGestureRecognizer(target: self, action: #selector(toggle))
        two.numberOfTouchesRequired = 2
        view.addGestureRecognizer(two)
        addScreen()
        CADisplayLink(target: self, selector: #selector(tick)).add(to: .main, forMode: .common)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.vertical]
        left.session.run(config)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let w = view.bounds.width, h = view.bounds.height
        if vr {
            let d = lensSizes[lens]
            let ew = min(d, w / 2) - 6
            left.frame = CGRect(x: w / 2 - d / 2 - ew / 2, y: 0, width: ew, height: h)
            right.frame = CGRect(x: w / 2 + d / 2 - ew / 2, y: 0, width: ew, height: h)
        } else {
            left.frame = view.bounds
        }
        right.isHidden = !vr
    }

    @objc func toggle() {
        vr.toggle()
        view.setNeedsLayout()
    }

    @objc func tap(_ g: UITapGestureRecognizer) {
        if vr { return }
        let p = g.location(in: left)
        if let h = hit(p) { activate(h) }
    }

    func hit(_ p: CGPoint) -> SCNHitTestResult? {
        return left.hitTest(p, options: nil).first
    }

    func owner(_ n: SCNNode) -> Screen? {
        return screens.first { $0.node === n.parent }
    }

    func addScreen() {
        if screens.count >= 3 { return }
        let s = Screen()
        view.insertSubview(s.web, at: 0)
        s.load("https://www.google.com")
        left.scene.rootNode.addChildNode(s.node)
        screens.append(s)
        place(s, side: screens.count == 1 ? 0 : (screens.count == 2 ? 1.05 : -1.05))
    }

    func place(_ s: Screen, side: Float) {
        guard let pov = left.pointOfView else {
            s.node.position = SCNVector3(side, 0, -1.4)
            return
        }
        s.node.simdPosition = pov.simdConvertPosition(simd_float3(side, 0.05, -1.4), to: nil)
        face(s, pov)
    }

    func face(_ s: Screen, _ pov: SCNNode) {
        let d = pov.simdWorldPosition - s.node.simdPosition
        s.node.simdOrientation = simd_quatf(angle: atan2(d.x, d.z), axis: simd_float3(0, 1, 0))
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
            if let o = req.results?.first {
                func get(_ j: VNHumanHandPoseObservation.JointName) -> CGPoint? {
                    guard let p = try? o.recognizedPoint(j), p.confidence > 0.3 else { return nil }
                    let v = CGPoint(x: p.location.x, y: 1 - p.location.y).applying(t)
                    return CGPoint(x: v.x * size.width, y: v.y * size.height)
                }
                if let a = get(.thumbTip), let b = get(.indexTip), let c = get(.wrist), let d = get(.middleMCP) {
                    point = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
                    ratio = hypot(a.x - b.x, a.y - b.y) / max(hypot(c.x - d.x, c.y - d.y), 1)
                }
            }
            DispatchQueue.main.async {
                self.detecting = false
                self.update(point, ratio)
            }
        }
    }

    func update(_ point: CGPoint?, _ ratio: CGFloat) {
        guard let p = point else {
            if CACurrentMediaTime() - lastSeen > 0.4 {
                hand = nil
                pinching = false
                target = nil
                moving = nil
            }
            return
        }
        lastSeen = CACurrentMediaTime()
        let old = hand ?? p
        let now = CGPoint(x: old.x + (p.x - old.x) * 0.5, y: old.y + (p.y - old.y) * 0.5)
        hand = now
        let was = pinching
        pinching = was ? ratio < 0.5 : ratio < 0.3
        if pinching && !was {
            start = now
            last = now
            dragged = false
            target = hit(now)?.node
            if let n = target, n.name == "bar" { moving = owner(n) }
        } else if pinching {
            if let s = moving, let pov = left.pointOfView {
                s.follow = false
                let z = left.projectPoint(s.node.position).z
                let c = left.projectPoint(s.node.position)
                let next = SCNVector3(c.x + Float(now.x - last.x), c.y + Float(now.y - last.y), z)
                s.node.position = left.unprojectPoint(next)
                face(s, pov)
            } else if let n = target, n.name == "web", let s = owner(n), dragged || abs(now.y - start.y) > 18 {
                dragged = true
                s.web.evaluateJavaScript("window.scrollBy(0,\((last.y - now.y) * 3))")
            }
            last = now
        } else if was {
            if moving == nil && !dragged, let h = hit(start) { activate(h) }
            moving = nil
            target = nil
        }
    }

    func activate(_ h: SCNHitTestResult) {
        guard let name = h.node.name, let s = owner(h.node) else { return }
        switch name {
        case "web":
            let x = (h.localCoordinates.x / 0.96 + 0.5) * 800
            let y = (0.5 - h.localCoordinates.y / 0.6) * 500
            s.web.evaluateJavaScript("var e=document.elementFromPoint(\(x),\(y));if(e){e.click();e.focus()}")
        case "Google": s.load("https://www.google.com")
        case "YouTube": s.load("https://m.youtube.com")
        case "Wiki": s.load("https://pt.wikipedia.org")
        case "Insta": s.load("https://www.instagram.com")
        case "Buscar": search(s)
        case "Voltar": s.web.goBack()
        case "Parede": pin(s)
        case "Seguir": s.follow.toggle()
        case "Nova": addScreen()
        case "Fechar":
            if screens.count > 1 {
                s.web.removeFromSuperview()
                s.node.removeFromParentNode()
                screens.removeAll { $0 === s }
            }
        case "Lentes":
            lens = (lens + 1) % lensSizes.count
            view.setNeedsLayout()
        default: break
        }
    }

    func pin(_ s: Screen) {
        s.follow = false
        guard let pov = left.pointOfView else { return }
        let c = CGPoint(x: left.bounds.midX, y: left.bounds.midY)
        if let q = left.raycastQuery(from: c, allowing: .estimatedPlane, alignment: .vertical),
           let r = left.session.raycast(q).first {
            let m = r.worldTransform
            var n = simd_normalize(simd_float3(m.columns.1.x, m.columns.1.y, m.columns.1.z))
            let pos = simd_float3(m.columns.3.x, m.columns.3.y, m.columns.3.z)
            if simd_dot(n, pov.simdWorldPosition - pos) < 0 { n = -n }
            s.node.simdPosition = pos + n * 0.03
            s.node.simdOrientation = simd_quatf(angle: atan2(n.x, n.z), axis: simd_float3(0, 1, 0))
        }
    }

    func search(_ s: Screen) {
        let back = vr
        if vr { toggle() }
        let a = UIAlertController(title: "Buscar", message: nil, preferredStyle: .alert)
        a.addTextField()
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel) { _ in if back { self.toggle() } })
        a.addAction(UIAlertAction(title: "Ir", style: .default) { _ in
            var u = URLComponents(string: "https://www.google.com/search")!
            u.queryItems = [URLQueryItem(name: "q", value: a.textFields?.first?.text ?? "")]
            s.web.load(URLRequest(url: u.url!))
            if back { self.toggle() }
        })
        present(a, animated: true)
    }

    @objc func tick() {
        guard let pov = left.pointOfView, let frame = left.session.currentFrame else { return }
        ticks += 1
        if !placed, case .normal = frame.camera.trackingState {
            placed = true
            screens.forEach { place($0, side: 0) }
        }
        if let cam = pov.camera {
            if eye.parent == nil {
                pov.addChildNode(eye)
                eye.position = SCNVector3(0.063, 0, 0)
                right.pointOfView = eye
            }
            eye.camera = cam
        }
        right.scene?.background.contents = left.scene.background.contents
        for s in screens where s.follow {
            let goal = pov.simdConvertPosition(simd_float3(0, 0.05, -1.4), to: nil)
            s.node.simdPosition += (goal - s.node.simdPosition) * 0.06
            face(s, pov)
        }
        if ticks % 3 == 0 && !detecting { detect(frame) }
        if ticks % 5 == 0 { screens[(ticks / 5) % screens.count].refresh() }
        cursor()
    }

    // mira da mão; sem mão, usa o olhar (só nos botões)
    func cursor() {
        let p = hand ?? CGPoint(x: left.bounds.midX, y: left.bounds.midY)
        let h = hit(p)
        let node = h?.node
        let button = node?.name != nil && node?.name != "web" && node?.name != "bar"
        if node !== hovered {
            hovered?.scale = SCNVector3(1, 1, 1)
            hovered = node
            hoverStart = CACurrentMediaTime()
            fired = false
            if button { node?.scale = SCNVector3(1.15, 1.15, 1) }
        }
        if hand == nil && vr && button && !fired && CACurrentMediaTime() - hoverStart > 2, let r = h {
            fired = true
            activate(r)
        }
        let color: UIColor = pinching ? .green : (hand != nil ? blue : .clear)
        dots.forEach { $0.backgroundColor = color }
        dots[0].center = CGPoint(x: left.frame.minX + p.x, y: p.y)
        var q = p
        if let r = h {
            let v = right.projectPoint(r.worldCoordinates)
            q = CGPoint(x: CGFloat(v.x), y: CGFloat(v.y))
        }
        dots[1].center = CGPoint(x: right.frame.minX + q.x, y: q.y)
        dots[1].isHidden = !vr
    }
}
