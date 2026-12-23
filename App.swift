import UIKit
import ARKit
import SceneKit
import WebKit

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

final class Screen {
    let web = WKWebView(frame: CGRect(x: 0, y: 0, width: 800, height: 500))
    let node = SCNNode()
    let plane = SCNPlane(width: 0.96, height: 0.6)
    var fixed = false
    var busy = false

    init() {
        plane.firstMaterial?.lightingModel = .constant
        plane.firstMaterial?.isDoubleSided = true
        node.geometry = plane
        let names = ["Fixar", "Subir", "Descer", "Voltar", "Site", "Buscar", "Nova"]
        for (i, t) in names.enumerated() {
            let p = SCNPlane(width: 0.13, height: 0.07)
            p.firstMaterial?.lightingModel = .constant
            p.firstMaterial?.diffuse.contents = Screen.label(t)
            let b = SCNNode(geometry: p)
            b.name = t
            b.position = SCNVector3(Float(i - 3) * 0.137, -0.35, 0)
            node.addChildNode(b)
        }
    }

    static func label(_ t: String) -> UIImage {
        let size = CGSize(width: 260, height: 140)
        return UIGraphicsImageRenderer(size: size).image { c in
            UIColor(white: 0.15, alpha: 1).setFill()
            c.fill(CGRect(origin: .zero, size: size))
            let a: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 56), .foregroundColor: UIColor.white]
            let s = (t as NSString).size(withAttributes: a)
            (t as NSString).draw(at: CGPoint(x: (size.width - s.width) / 2, y: (size.height - s.height) / 2), withAttributes: a)
        }
    }

    func refresh() {
        if busy { return }
        busy = true
        web.takeSnapshot(with: nil) { [weak self] img, _ in
            if let img = img { self?.plane.firstMaterial?.diffuse.contents = img }
            self?.busy = false
        }
    }
}

class VRController: UIViewController {
    let left = ARSCNView()
    let right = SCNView()
    let eye = SCNNode()
    let cursor = UILabel()
    let cursor2 = UILabel()
    var screens: [Screen] = []
    var vr = false
    var ticks = 0
    var gazeKey = ""
    var gazeStart = 0.0
    var fired = false
    let sites = ["https://www.google.com", "https://m.youtube.com", "https://pt.wikipedia.org", "https://www.instagram.com", "https://mail.google.com"]
    var siteIndex = 0

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscapeRight }
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.addSubview(left)
        view.addSubview(right)
        right.scene = left.scene
        right.isPlaying = true
        right.isHidden = true
        for c in [cursor, cursor2] {
            c.text = "◎"
            c.textColor = .white
            c.font = .systemFont(ofSize: 28)
            c.textAlignment = .center
            c.isHidden = true
            view.addSubview(c)
        }
        let one = UITapGestureRecognizer(target: self, action: #selector(tap(_:)))
        let two = UITapGestureRecognizer(target: self, action: #selector(toggle))
        two.numberOfTouchesRequired = 2
        view.addGestureRecognizer(one)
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
            left.frame = CGRect(x: 0, y: 0, width: w / 2, height: h)
            right.frame = CGRect(x: w / 2, y: 0, width: w / 2, height: h)
        } else {
            left.frame = view.bounds
        }
        right.isHidden = !vr
        cursor.isHidden = !vr
        cursor2.isHidden = !vr
        cursor.frame = CGRect(x: w / 4 - 20, y: h / 2 - 20, width: 40, height: 40)
        cursor2.frame = CGRect(x: 3 * w / 4 - 20, y: h / 2 - 20, width: 40, height: 40)
    }

    @objc func toggle() {
        vr.toggle()
        view.setNeedsLayout()
    }

    @objc func tap(_ g: UITapGestureRecognizer) {
        if !vr { press(at: g.location(in: left)) }
    }

    func addScreen() {
        if screens.count >= 3 { return }
        let s = Screen()
        view.insertSubview(s.web, at: 0)
        s.web.load(URLRequest(url: URL(string: sites[0])!))
        left.scene.rootNode.addChildNode(s.node)
        s.node.position = SCNVector3(Float(screens.count) * 1.05, 0, -1.3)
        s.fixed = !screens.isEmpty
        screens.append(s)
    }

    @objc func tick() {
        guard let pov = left.pointOfView else { return }
        ticks += 1
        if let cam = pov.camera {
            if eye.parent == nil {
                pov.addChildNode(eye)
                eye.position = SCNVector3(0.064, 0, 0)
                right.pointOfView = eye
            }
            eye.camera = cam
        }
        right.scene?.background.contents = left.scene.background.contents
        for s in screens where !s.fixed {
            let target = pov.simdConvertPosition(simd_float3(0, 0, -1.3), to: nil)
            s.node.simdPosition += (target - s.node.simdPosition) * 0.06
            s.node.simdOrientation = simd_slerp(s.node.simdOrientation, pov.simdWorldOrientation, 0.06)
        }
        // atualiza uma janela por vez para não esquentar
        if ticks % 6 == 0 { screens[(ticks / 6) % screens.count].refresh() }
        if vr { gaze() }
    }

    func gaze() {
        let p = CGPoint(x: left.bounds.midX, y: left.bounds.midY)
        var key = ""
        if let h = left.hitTest(p, options: nil).first {
            let c = h.localCoordinates
            key = "\(ObjectIdentifier(h.node))" + (h.node.name ?? "\(Int(c.x * 12)),\(Int(c.y * 12))")
        }
        let now = CACurrentMediaTime()
        if key != gazeKey {
            gazeKey = key
            gazeStart = now
            fired = false
        }
        let progress = now - gazeStart
        let color: UIColor = key.isEmpty ? .white : (progress > 1 ? .green : .yellow)
        cursor.textColor = color
        cursor2.textColor = color
        if !key.isEmpty && !fired && progress > 1.8 {
            fired = true
            press(at: p)
        }
    }

    func press(at p: CGPoint) {
        guard let h = left.hitTest(p, options: nil).first else { return }
        if let s = screens.first(where: { $0.node === h.node }) {
            let x = (h.localCoordinates.x / Float(s.plane.width) + 0.5) * Float(s.web.bounds.width)
            let y = (0.5 - h.localCoordinates.y / Float(s.plane.height)) * Float(s.web.bounds.height)
            s.web.evaluateJavaScript("var e=document.elementFromPoint(\(x),\(y));if(e){e.click();e.focus()}")
            return
        }
        guard let name = h.node.name, let s = screens.first(where: { $0.node === h.node.parent }) else { return }
        switch name {
        case "Fixar": pin(s, button: h.node)
        case "Subir": s.web.evaluateJavaScript("window.scrollBy(0,-350)")
        case "Descer": s.web.evaluateJavaScript("window.scrollBy(0,350)")
        case "Voltar": s.web.goBack()
        case "Site":
            siteIndex = (siteIndex + 1) % sites.count
            s.web.load(URLRequest(url: URL(string: sites[siteIndex])!))
        case "Buscar": search(s)
        case "Nova":
            addScreen()
            if let n = screens.last, let pov = left.pointOfView {
                n.node.simdPosition = pov.simdConvertPosition(simd_float3(0.8, 0, -1.3), to: nil)
                n.node.simdOrientation = pov.simdWorldOrientation
                n.fixed = true
            }
        default: break
        }
    }

    func pin(_ s: Screen, button: SCNNode) {
        s.fixed.toggle()
        button.geometry?.firstMaterial?.diffuse.contents = Screen.label(s.fixed ? "Soltar" : "Fixar")
        if !s.fixed { return }
        // se houver parede detectada na mira, gruda nela
        let c = CGPoint(x: left.bounds.midX, y: left.bounds.midY)
        if let q = left.raycastQuery(from: c, allowing: .estimatedPlane, alignment: .vertical),
           let r = left.session.raycast(q).first, let pov = left.pointOfView {
            let m = r.worldTransform
            var n = simd_normalize(simd_float3(m.columns.1.x, m.columns.1.y, m.columns.1.z))
            let pos = simd_float3(m.columns.3.x, m.columns.3.y, m.columns.3.z)
            if simd_dot(n, pov.simdWorldPosition - pos) < 0 { n = -n }
            s.node.simdPosition = pos + n * 0.02
            s.node.simdOrientation = simd_quatf(angle: atan2(n.x, n.z), axis: simd_float3(0, 1, 0))
        }
    }

    func search(_ s: Screen) {
        if vr { toggle() }
        let a = UIAlertController(title: "Buscar", message: nil, preferredStyle: .alert)
        a.addTextField()
        a.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        a.addAction(UIAlertAction(title: "Ir", style: .default) { _ in
            var u = URLComponents(string: "https://www.google.com/search")!
            u.queryItems = [URLQueryItem(name: "q", value: a.textFields?.first?.text ?? "")]
            s.web.load(URLRequest(url: u.url!))
        })
        present(a, animated: true)
    }
}
name: MeuVR
options:
  bundleIdPrefix: com.wc
targets:
  MeuVR:
    type: application
    platform: iOS
    scheme: {}
    deploymentTarget: "16.0"
    sources: [App.swift]
    settings:
      SWIFT_VERSION: "5.0"
      TARGETED_DEVICE_FAMILY: "1"
      GENERATE_INFOPLIST_FILE: YES
      CURRENT_PROJECT_VERSION: "1"
      MARKETING_VERSION: "1.0"
      INFOPLIST_KEY_NSCameraUsageDescription: "A camera mostra o ambiente em realidade mista."
      INFOPLIST_KEY_UILaunchScreen_Generation: YES
      INFOPLIST_KEY_UISupportedInterfaceOrientations: UIInterfaceOrientationLandscapeRight
      INFOPLIST_KEY_UIRequiresFullScreen: YES
