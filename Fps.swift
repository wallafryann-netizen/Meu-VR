import UIKit
import SceneKit

final class Fps {
    let root = SCNNode()
    private let menu = SCNNode(), world = SCNNode(), scenery = SCNNode(), gun = SCNNode(), sight = SCNNode()
    private let hud = panel(0.5, 0.07, UIColor.clear, "p")
    private var aliens: [(node: SCNNode, hp: Float, speed: Float, size: Float, born: Double)] = []
    private var open = false, playing = false
    private var room = true, weapon = 0, score = 0, life = 5
    private var lastShot = 0.0, lastSpawn = 0.0, lastStep = 0.0
    var active: Bool { open }

    private let weapons: [(name: String, wait: Double, damage: Float, reach: Float, color: UIColor)] = [
        ("Pistola", 0.35, 1, 0, .cyan), ("Rajada", 0.12, 0.5, 0, .green), ("Canhão", 0.9, 4, 0.25, .magenta)]

    private func shape(_ g: SCNGeometry, _ c: UIColor, _ parent: SCNNode, _ x: Float = 0, _ y: Float = 0, _ z: Float = 0) -> SCNNode {
        g.firstMaterial?.diffuse.contents = c
        g.firstMaterial?.lightingModel = .constant
        let n = SCNNode(geometry: g)
        n.position = SCNVector3(x, y, z)
        n.categoryBitMask = 2
        parent.addChildNode(n)
        return n
    }

    init() {
        for n in [menu, world] { root.addChildNode(n) }
        world.addChildNode(scenery)
        world.addChildNode(hud)
        hud.categoryBitMask = 2
        hud.addChildNode(key("Sair", "fpsSair", 0.18, 0, -0.085))
        // cenário aberto: céu, chão, rochas e cristais
        let sky = shape(SCNSphere(radius: 12), UIColor(red: 0.05, green: 0.03, blue: 0.18, alpha: 1), scenery)
        sky.geometry?.firstMaterial?.cullMode = .front
        _ = shape(SCNCylinder(radius: 11, height: 0.02), UIColor(red: 0.25, green: 0.12, blue: 0.3, alpha: 1), scenery, 0, -1.4, 0)
        _ = shape(SCNSphere(radius: 0.9), UIColor(red: 1, green: 0.75, blue: 0.5, alpha: 1), scenery, -4, 4, -8)
        for i in 0..<14 {
            let a = Float(i) * 0.449, d = 4 + Float(i % 3) * 1.6
            let big = CGFloat(0.3 + Float(i % 4) * 0.2)
            let g: SCNGeometry = i % 3 == 0 ? SCNPyramid(width: big * 0.6, height: big * 2.4, length: big * 0.6) : SCNSphere(radius: big)
            _ = shape(g, i % 3 == 0 ? .systemTeal : UIColor(white: 0.2, alpha: 1), scenery, sin(a) * d, -1.4, cos(a) * d)
        }
        _ = shape(SCNTorus(ringRadius: 0.012, pipeRadius: 0.002), .white, sight, 0, 0, -1)
        sight.childNodes.first?.eulerAngles.x = .pi / 2
        root.isHidden = true
    }

    private func drawMenu(_ title: String) {
        menu.childNodes.forEach { $0.removeFromParentNode() }
        menu.addChildNode(panel(1.0, 0.68, glass, "p"))
        menu.addChildNode(key(title, "p", 0.8, 0, 0.26, .clear))
        menu.addChildNode(key("Na minha sala", "fpsSala", 0.42, -0.23, 0.13, room ? blue : glass))
        menu.addChildNode(key("Cenário aberto", "fpsMundo", 0.42, 0.23, 0.13, room ? glass : blue))
        for (i, w) in weapons.enumerated() {
            menu.addChildNode(key(w.name, "fpsArma\(i)", 0.28, Float(i - 1) * 0.31, -0.02, i == weapon ? .systemOrange : glass))
        }
        menu.addChildNode(key("Aperte a pinça para atirar", "p", 0.7, 0, -0.13, .clear))
        menu.addChildNode(key("JOGAR", "fpsJogar", 0.35, -0.2, -0.25, .systemGreen))
        menu.addChildNode(key("Sair", "fpsSair", 0.35, 0.2, -0.25, .systemRed))
    }

    func start(_ pov: SCNNode) {
        open = true
        root.isHidden = false
        showMenu(pov, "CAÇA ALIEN")
    }

    private func showMenu(_ pov: SCNNode, _ title: String) {
        playing = false
        clear()
        drawMenu(title)
        menu.isHidden = false
        world.isHidden = true
        let f = pov.simdWorldFront
        let dir = simd_normalize(simd_float3(f.x, 0, f.z) + simd_float3(0, 0, -0.001))
        menu.simdPosition = pov.simdWorldPosition + dir * 1.3
        menu.simdOrientation = simd_quatf(angle: atan2(-dir.x, -dir.z), axis: simd_float3(0, 1, 0))
    }

    private func clear() {
        aliens.forEach { $0.node.removeFromParentNode() }
        aliens = []
        gun.removeFromParentNode()
        sight.removeFromParentNode()
    }

    // devolve false quando o jogador sai
    func tap(_ name: String, _ pov: SCNNode) -> Bool {
        if name == "fpsSair" {
            clear()
            open = false
            playing = false
            root.isHidden = true
            return false
        }
        if name == "fpsSala" { room = true }
        if name == "fpsMundo" { room = false }
        if name.hasPrefix("fpsArma") { weapon = Int(name.dropFirst(7)) ?? 0 }
        if name == "fpsJogar" { play(pov) } else { drawMenu("CAÇA ALIEN") }
        return true
    }

    private func play(_ pov: SCNNode) {
        playing = true
        score = 0
        life = 5
        menu.isHidden = true
        world.isHidden = false
        scenery.isHidden = room
        scenery.simdPosition = pov.simdWorldPosition
        gun.childNodes.forEach { $0.removeFromParentNode() }
        let color = weapons[weapon].color
        _ = shape(SCNBox(width: 0.035, height: 0.045, length: 0.14, chamferRadius: 0.012), .darkGray, gun)
        let barrel = shape(SCNCylinder(radius: weapon == 2 ? 0.022 : 0.01, height: 0.09), color, gun, 0, 0.005, -0.1)
        barrel.eulerAngles.x = .pi / 2
        _ = shape(SCNBox(width: 0.028, height: 0.06, length: 0.03, chamferRadius: 0.008), .gray, gun, 0, -0.045, 0.035)
        _ = shape(SCNSphere(radius: 0.012), .white, gun, -0.01, 0.028, 0.02)
        _ = shape(SCNSphere(radius: 0.012), .white, gun, 0.01, 0.028, 0.02)
        gun.position = SCNVector3(0.09, -0.09, -0.3)
        pov.addChildNode(gun)
        pov.addChildNode(sight)
        lastSpawn = 0
        lastStep = CACurrentMediaTime()
        drawScore()
    }

    private func drawScore() {
        hud.geometry?.firstMaterial?.diffuse.contents = art(750, 105, "Pontos \(score)   Vida \(life)", nil, glass)
    }

    private func spawn(_ pov: SCNNode, _ now: Double) {
        let kind = Int.random(in: 0...(score > 4 ? 2 : 1))
        let size: Float = [0.16, 0.12, 0.26][kind]
        let color: UIColor = [.systemGreen, .systemPurple, .systemRed][kind]
        let n = SCNNode()
        let body: SCNGeometry = kind == 2 ? SCNCapsule(capRadius: CGFloat(size) * 0.7, height: CGFloat(size) * 2.2) : SCNSphere(radius: CGFloat(size))
        _ = shape(body, color, n)
        for x in kind == 1 ? [Float(0)] : [Float(-0.4), 0.4] {
            let eye = shape(SCNSphere(radius: CGFloat(size) * (kind == 1 ? 0.55 : 0.28)), .white, n, x * size, size * 0.3, size * 0.8)
            _ = shape(SCNSphere(radius: CGFloat(size) * 0.13), .black, eye, 0, 0, size * (kind == 1 ? 0.5 : 0.24))
        }
        for x in [Float(-0.5), 0.5] {
            _ = shape(SCNCone(topRadius: 0, bottomRadius: CGFloat(size) * 0.18, height: CGFloat(size) * 0.8), color, n, x * size, size * 1.1, 0)
        }
        // na sala surgem mais à frente; no cenário aberto, de qualquer lado
        let f = pov.simdWorldFront
        let angle = atan2(f.x, f.z) + Float.random(in: room ? -1.3...1.3 : -3.1...3.1)
        let dist = Float.random(in: 2.2...3.2)
        n.simdPosition = pov.simdWorldPosition + simd_float3(sin(angle) * dist, Float.random(in: -0.4...0.3), cos(angle) * dist)
        n.scale = SCNVector3(0.1, 0.1, 0.1)
        n.runAction(.scale(to: 1, duration: 0.4))
        world.addChildNode(n)
        aliens.append((n, [1, 2, 4][kind], [0.3, 0.5, 0.18][kind], size, now))
    }

    private func boom(_ p: simd_float3, _ size: Float, _ color: UIColor) {
        let b = shape(SCNSphere(radius: CGFloat(size)), color, world)
        b.simdPosition = p
        b.runAction(.sequence([.group([.scale(to: 2.2, duration: 0.25), .fadeOut(duration: 0.25)]), .removeFromParentNode()]))
    }

    private func shoot(_ pov: SCNNode) {
        let w = weapons[weapon]
        let origin = pov.simdWorldPosition, dir = pov.simdWorldFront
        var best: Int?
        var far: Float = 6
        for (i, a) in aliens.enumerated() {
            let d = a.node.simdPosition - origin
            let t = simd_dot(d, dir)
            if t > 0 && t < far && simd_length(d - dir * t) < a.size + 0.05 + w.reach {
                best = i
                far = t
            }
        }
        // feixe laser da arma até o alvo
        let from = gun.simdConvertPosition(simd_float3(0, 0.005, -0.15), to: nil)
        let v = origin + dir * far - from
        let beam = shape(SCNCylinder(radius: weapon == 2 ? 0.02 : 0.005, height: CGFloat(simd_length(v))), w.color, world)
        beam.simdPosition = from + v / 2
        beam.simdOrientation = simd_quatf(from: simd_float3(0, 1, 0), to: simd_normalize(v))
        beam.runAction(.sequence([.fadeOut(duration: 0.12), .removeFromParentNode()]))
        guard let i = best else { return }
        aliens[i].hp -= w.damage
        boom(aliens[i].node.simdPosition, 0.03, .white)
        if aliens[i].hp <= 0 {
            boom(aliens[i].node.simdPosition, aliens[i].size, w.color)
            aliens[i].node.removeFromParentNode()
            aliens.remove(at: i)
            score += 1
            drawScore()
        }
    }

    func step(_ pov: SCNNode, trigger: Bool) {
        if !playing { return }
        let now = CACurrentMediaTime()
        let dt = Float(min(now - lastStep, 0.1))
        lastStep = now
        if now - lastSpawn > max(2.2 - Double(score) * 0.05, 0.9) && aliens.count < 6 {
            lastSpawn = now
            spawn(pov, now)
        }
        if trigger && now - lastShot > weapons[weapon].wait {
            lastShot = now
            shoot(pov)
        }
        let me = pov.simdWorldPosition
        for i in aliens.indices.reversed() {
            let a = aliens[i]
            let d = me - a.node.simdPosition
            a.node.simdPosition += simd_normalize(d) * a.speed * dt
            a.node.position.y += Float(sin((now - a.born) * 4)) * 0.002
            a.node.simdOrientation = simd_quatf(angle: atan2(d.x, d.z), axis: simd_float3(0, 1, 0))
            if simd_length(d) < 0.55 {
                a.node.removeFromParentNode()
                aliens.remove(at: i)
                life -= 1
                drawScore()
            }
        }
        if life <= 0 { showMenu(pov, "FIM DE JOGO: \(score) pontos"); return }
        // placar fica abaixo da visão
        let f = pov.simdWorldFront
        let dir = simd_normalize(simd_float3(f.x, 0, f.z) + simd_float3(0, 0, -0.001))
        let goal = me + dir * 1.1 + simd_float3(0, -0.45, 0)
        hud.simdPosition += (goal - hud.simdPosition) * 0.04
        hud.simdOrientation = simd_quatf(angle: atan2(-dir.x, -dir.z), axis: simd_float3(0, 1, 0))
    }
}
