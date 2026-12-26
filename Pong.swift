import UIKit
import SceneKit
import MultipeerConnectivity

final class Pong: NSObject, MCSessionDelegate, MCNearbyServiceAdvertiserDelegate, MCNearbyServiceBrowserDelegate {
    let node = panel(1.0, 0.7, glass, "base")
    let me = panel(0.2, 0.035, blue, "p")
    let other = panel(0.2, 0.035, UIColor.orange, "p")
    let ball = SCNNode(geometry: SCNSphere(radius: 0.022))
    let label = panel(0.5, 0.07, UIColor.clear, "p")
    var vx: Float = 0.006, vy: Float = 0.007
    var score = [0, 0]
    let peer = MCPeerID(displayName: "MeuVR-\(Int.random(in: 1000...9999))")
    lazy var session = MCSession(peer: peer, securityIdentity: nil, encryptionPreference: .required)
    lazy var adv = MCNearbyServiceAdvertiser(peer: peer, discoveryInfo: nil, serviceType: "meuvr-pong")
    lazy var browser = MCNearbyServiceBrowser(peer: peer, serviceType: "meuvr-pong")
    var host = true

    override init() {
        super.init()
        for n in [me, other, ball, label] {
            n.categoryBitMask = 2
            node.addChildNode(n)
        }
        ball.geometry?.firstMaterial?.lightingModel = .constant
        me.position = SCNVector3(0, -0.3, 0.02)
        other.position = SCNVector3(0, 0.3, 0.02)
        label.position = SCNVector3(0, 0.02, 0.01)
        let exit = key("Sair", "sair", 0.14, 0.42, 0.4)
        node.addChildNode(exit)
        node.isHidden = true
        session.delegate = self
        adv.delegate = self
        browser.delegate = self
    }

    func open() {
        node.isHidden = false
        score = [0, 0]
        ball.position = SCNVector3(0, 0, 0.03)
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
        if let x = x { me.position.x = min(max(x, -0.4), 0.4) }
        if !host { send([me.position.x]); return }
        if session.connectedPeers.isEmpty {
            other.position.x += min(max(ball.position.x - other.position.x, -0.0045), 0.0045)
        }
        var p = ball.position
        p.x += vx
        p.y += vy
        if abs(p.x) > 0.47 { vx = -vx }
        for paddle in [me, other] {
            let y = paddle.position.y
            if abs(p.y - y) < 0.03 && abs(p.x - paddle.position.x) < 0.12 && (y < 0) == (vy < 0) {
                vy = -vy * 1.04
                vx = (p.x - paddle.position.x) * 0.08
            }
        }
        if abs(p.y) > 0.35 {
            score[p.y > 0 ? 0 : 1] += 1
            vy = p.y > 0 ? -0.007 : 0.007
            p = SCNVector3(0, 0, 0.03)
            show()
        }
        ball.position = p
        send([p.x, p.y, me.position.x, Float(score[0]), Float(score[1])])
    }

    func session(_ s: MCSession, didReceive data: Data, fromPeer: MCPeerID) {
        guard let v = try? JSONDecoder().decode([Float].self, from: data) else { return }
        DispatchQueue.main.async {
            if v.count == 1 {
                self.other.position.x = v[0]
            } else if v.count == 5 {
                self.ball.position = SCNVector3(v[0], -v[1], 0.03)
                self.other.position.x = v[2]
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
