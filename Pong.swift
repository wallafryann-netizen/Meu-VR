import UIKit
import SceneKit
import MultipeerConnectivity

final class Pong: NSObject, MCSessionDelegate, MCNearbyServiceAdvertiserDelegate, MCNearbyServiceBrowserDelegate {
    let node = SCNNode()
    let pad = panel(2.2, 1.4, UIColor.clear, "base")
    let me = Pong.racket(.systemRed)
    let other = Pong.racket(.systemBlue)
    let ball = SCNNode(geometry: SCNSphere(radius: 0.028))
    let label = panel(0.8, 0.11, UIColor.clear, "p")

    static func box(_ w: CGFloat, _ h: CGFloat, _ l: CGFloat, _ c: UIColor, _ y: Float, _ z: Float) -> SCNNode {
        let n = SCNNode(geometry: SCNBox(width: w, height: h, length: l, chamferRadius: 0.004))
        n.geometry?.firstMaterial?.diffuse.contents = c
        n.position = SCNVector3(0, y, z)
        n.categoryBitMask = 2
        return n
    }
    static func racket(_ c: UIColor) -> SCNNode {
        let n = SCNNode()
        let head = SCNNode(geometry: SCNCylinder(radius: 0.085, height: 0.018))
        head.geometry?.firstMaterial?.diffuse.contents = c
        head.eulerAngles.x = .pi / 2
        let grip = box(0.032, 0.1, 0.022, .brown, -0.12, 0)
        head.categoryBitMask = 2
        n.addChildNode(head)
        n.addChildNode(grip)
        return n
    }
    var vx: Float = 0.004, vz: Float = 0.011
    var score = [0, 0]
    let peer = MCPeerID(displayName: "MeuVR-\(Int.random(in: 1000...9999))")
    lazy var session = MCSession(peer: peer, securityIdentity: nil, encryptionPreference: .required)
    lazy var adv = MCNearbyServiceAdvertiser(peer: peer, discoveryInfo: nil, serviceType: "meuvr-pong")
    lazy var browser = MCNearbyServiceBrowser(peer: peer, serviceType: "meuvr-pong")
    var host = true

    override init() {
        super.init()
        // mesa azul com linhas, rede e pés
        node.addChildNode(Pong.box(0.94, 0.03, 1.44, .white, -0.022, 0))
        node.addChildNode(Pong.box(0.9, 0.03, 1.4, UIColor(red: 0.03, green: 0.3, blue: 0.62, alpha: 1), -0.018, 0))
        node.addChildNode(Pong.box(0.008, 0.002, 1.4, .white, -0.002, 0))
        node.addChildNode(Pong.box(1.0, 0.09, 0.008, UIColor(white: 1, alpha: 0.65), 0.04, 0))
        for x in [Float(-0.4), 0.4] {
            for z in [Float(-0.6), 0.6] {
                let leg = Pong.box(0.04, 0.45, 0.04, .darkGray, -0.25, z)
                leg.position.x = x
                node.addChildNode(leg)
            }
        }
        for n in [me, other, ball, label, pad] {
            n.categoryBitMask = n === pad ? 1 : 2
            node.addChildNode(n)
        }
        pad.geometry?.firstMaterial?.writesToDepthBuffer = false
        ball.geometry?.firstMaterial?.diffuse.contents = UIColor.orange
        me.position = SCNVector3(0, 0.1, 0.72)
        other.position = SCNVector3(0, 0.1, -0.72)
        label.position = SCNVector3(0, 0.42, -0.7)
        pad.position = SCNVector3(0, 0.15, 0.74)
        node.addChildNode(SCNNode())
        node.childNodes.last?.light = SCNLight()
        node.childNodes.last?.light?.type = .omni
        node.childNodes.last?.position = SCNVector3(0.3, 1.0, 0.6)
        let exit = key("Sair", "sair", 0.18, 0.65, 0.35)
        node.addChildNode(exit)
        node.isHidden = true
        session.delegate = self
        adv.delegate = self
        browser.delegate = self
    }

    func open() {
        node.isHidden = false
        score = [0, 0]
        ball.position = SCNVector3(0, 0.1, 0)
        show()
        adv.startAdvertisingPeer()
        browser.startBrowsingForPeers()
    }

    func close() {
        node.isHidden = true
        adv.stopAdvertisingPeer()
        browser.stopBrowsingForPeers()
        session.disconnect()
        host = true
    }

    func show() {
        let who = session.connectedPeers.isEmpty ? "contra o app" : "online"
        label.geometry?.firstMaterial?.diffuse.contents = art(900, 126, "\(score[0])  x  \(score[1])   \(who)", nil, .clear)
    }

    func send(_ v: [Float]) {
        if session.connectedPeers.isEmpty { return }
        if let d = try? JSONEncoder().encode(v) { try? session.send(d, toPeers: session.connectedPeers, with: .unreliable) }
    }

    // x: posição da mão sobre a mesa
    func step(_ x: Float?) {
        if node.isHidden { return }
        if let x = x { me.position.x = min(max(x * 1.3, -0.5), 0.5) }
        if !host { send([me.position.x]); return }
        if session.connectedPeers.isEmpty {
            other.position.x += min(max(ball.position.x - other.position.x, -0.006), 0.006)
        }
        var p = ball.position
        p.x += vx
        p.z += vz
        if abs(p.x) > 0.43 { vx = -vx }
        for racket in [me, other] {
            let z = racket.position.z
            if abs(p.z - z) < 0.025 && abs(p.x - racket.position.x) < 0.14 && (z > 0) == (vz > 0) {
                vz = -vz * 1.04
                vx = (p.x - racket.position.x) * 0.07
            }
        }
        if abs(p.z) > 0.82 {
            score[p.z < 0 ? 0 : 1] += 1
            vz = p.z < 0 ? 0.011 : -0.011
            vx = Float.random(in: -0.005...0.005)
            p = SCNVector3(0, 0.1, 0)
            show()
        }
        // quique: a bola sobe e desce entre um lado e outro
        p.y = 0.028 + abs(cos(p.z * 3.6)) * 0.14
        ball.position = p
        send([p.x, p.z, me.position.x, Float(score[0]), Float(score[1])])
    }

    func session(_ s: MCSession, didReceive data: Data, fromPeer: MCPeerID) {
        guard let v = try? JSONDecoder().decode([Float].self, from: data) else { return }
        DispatchQueue.main.async {
            if v.count == 1 {
                self.other.position.x = -v[0]
            } else if v.count == 5 {
                self.ball.position = SCNVector3(-v[0], 0.028 + abs(cos(v[1] * 3.6)) * 0.14, -v[1])
                self.other.position.x = -v[2]
                let new = [Int(v[4]), Int(v[3])]
                if new != self.score { self.score = new; self.show() }
            }
        }
    }
    func session(_ s: MCSession, peer: MCPeerID, didChange state: MCSessionState) {
        DispatchQueue.main.async {
            self.score = [0, 0]
            if state == .notConnected { self.host = true }
            self.show()
        }
    }
    func session(_ s: MCSession, didReceive stream: InputStream, withName: String, fromPeer: MCPeerID) {}
    func session(_ s: MCSession, didStartReceivingResourceWithName: String, fromPeer: MCPeerID, with: Progress) {}
    func session(_ s: MCSession, didFinishReceivingResourceWithName: String, fromPeer: MCPeerID, at: URL?, withError: Error?) {}
    func advertiser(_ a: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer id: MCPeerID, withContext: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        host = false
        invitationHandler(true, session)
    }
    func browser(_ b: MCNearbyServiceBrowser, foundPeer id: MCPeerID, withDiscoveryInfo: [String: String]?) {
        if peer.displayName < id.displayName { b.invitePeer(id, to: session, withContext: nil, timeout: 10) }
    }
    func browser(_ b: MCNearbyServiceBrowser, lostPeer: MCPeerID) {}
}
