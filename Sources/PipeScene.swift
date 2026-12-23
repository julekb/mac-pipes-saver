import AppKit
import SceneKit
import simd

/// Draws the pipes with SceneKit in the glossy Enamel look.
final class PipeScene: PipeCanvas {
    static let palette: [UInt32] = [0xe2452b, 0xf08a24, 0xf2c230, 0x1fa37a, 0x2f62d9, 0x8a3f9e, 0xe9e4d6, 0x35b5c9]

    let scene = SCNScene()
    let cameraNode = SCNNode()
    private let root = SCNNode()
    private var size = Cell(x: 1, y: 1, z: 1)
    private var pieces: [(node: SCNNode, shape: Shape, center: simd_float3)] = []

    // One geometry per colour, shared by every piece, so SceneKit can batch them.
    private var tubes: [SCNGeometry] = []
    private var bends: [SCNGeometry] = []
    private var balls: [SCNGeometry] = []
    private var caps: [SCNGeometry] = []

    init(thickness: Double, shininess: Double) {
        let r = CGFloat(thickness)
        // Towards 0 the highlight fades out; past 0.6 it is at full strength and only gets tighter.
        let highlight = NSColor(white: CGFloat(min(1, shininess / 0.6)), alpha: 1)
        for hex in Self.palette {
            let material = SCNMaterial()
            material.lightingModel = .phong
            material.diffuse.contents = Self.color(hex)
            material.ambient.contents = Self.color(hex)
            material.specular.contents = highlight
            material.shininess = CGFloat(max(0.05, shininess))

            let tube = SCNCylinder(radius: r, height: 1)
            tube.radialSegmentCount = 24
            let ball = SCNSphere(radius: r * 1.42)
            ball.segmentCount = 28
            let cap = SCNSphere(radius: r)
            cap.segmentCount = 24
            let bend = Self.bendGeometry(ring: PipeEngine.bendRadius, radius: thickness)
            for g in [tube, ball, cap, bend] as [SCNGeometry] { g.materials = [material] }
            tubes.append(tube); balls.append(ball); caps.append(cap); bends.append(bend)
        }

        scene.background.contents = NSColor.black
        scene.fogColor = NSColor.black
        scene.fogStartDistance = 13
        scene.fogEndDistance = 36
        scene.rootNode.addChildNode(root)

        let camera = SCNCamera()
        camera.fieldOfView = 48
        camera.projectionDirection = .vertical
        camera.zNear = 0.1
        camera.zFar = 100
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0, 18.5)
        scene.rootNode.addChildNode(cameraNode)

        addLight(.ambient, 280, from: simd_float3(0, 0, 1))
        addLight(.directional, 950, from: simd_float3(-5, 8, 9))
        addLight(.directional, 250, from: simd_float3(7, -4, 3))
    }

    private static func color(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: 1)
    }

    private func addLight(_ type: SCNLight.LightType, _ intensity: CGFloat, from p: simd_float3) {
        let node = SCNNode()
        let light = SCNLight()
        light.type = type
        light.intensity = intensity
        node.light = light
        node.simdPosition = p
        // Lights shine along their own -Z axis.
        node.simdOrientation = simd_quatf(from: simd_float3(0, 0, -1), to: simd_normalize(-p))
        scene.rootNode.addChildNode(node)
    }

    /// A quarter ring in the XY plane from (ring, 0) to (0, ring), centred on the origin.
    private static func bendGeometry(ring: Double, radius: Double) -> SCNGeometry {
        let steps = 12, sides = 24
        var points: [SCNVector3] = [], normals: [SCNVector3] = [], indices: [Int32] = []
        for i in 0...steps {
            let a = Double(i) / Double(steps) * Double.pi / 2
            for j in 0...sides {
                let b = Double(j) / Double(sides) * Double.pi * 2
                let nx = cos(b) * cos(a), ny = cos(b) * sin(a), nz = sin(b)
                normals.append(SCNVector3(nx, ny, nz))
                points.append(SCNVector3(ring * cos(a) + radius * nx, ring * sin(a) + radius * ny, radius * nz))
            }
        }
        let row = Int32(sides + 1)
        for i in 0..<Int32(steps) {
            for j in 0..<Int32(sides) {
                let a = i * row + j, b = a + row
                indices += [a, b, a + 1, b, b + 1, a + 1]
            }
        }
        return SCNGeometry(sources: [SCNGeometrySource(vertices: points), SCNGeometrySource(normals: normals)],
                           elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
    }

    // MARK: PipeCanvas

    func reset(size: Cell) {
        self.size = size
        for piece in pieces { piece.node.removeFromParentNode() }
        pieces.removeAll()
        root.eulerAngles = SCNVector3(Double.random(in: -0.15...0.15), Double.random(in: -0.45...0.45), 0)
    }

    func add(_ shape: Shape, at cell: Cell, color: Int) -> Int {
        let geometry: SCNGeometry
        switch shape {
        case .tube: geometry = tubes[color]
        case .bend: geometry = bends[color]
        case .ball: geometry = balls[color]
        case .cap: geometry = caps[color]
        }
        let center = simd_float3(Float(cell.x) - Float(size.x - 1) / 2,
                                 Float(cell.y) - Float(size.y - 1) / 2,
                                 Float(cell.z) - Float(size.z - 1) / 2)
        let node = SCNNode(geometry: geometry)
        node.isHidden = true
        node.simdPosition = center
        let r = Float(PipeEngine.bendRadius)
        switch shape {
        case .tube(_, _, let d):
            node.simdOrientation = Self.turnUp(to: Self.vector(d))
        case .bend(let from, let to):
            let d = Self.vector(from), n = Self.vector(to)
            let x = -n, z = simd_cross(x, d)
            node.simdOrientation = simd_quatf(simd_float3x3(columns: (x, d, z)))
            node.simdPosition = center - d * r + n * r
        case .cap(let d):
            node.simdPosition = center + Self.vector(d) * 0.5
        case .ball:
            break
        }
        root.addChildNode(node)
        pieces.append((node, shape, center))
        return pieces.count - 1
    }

    func grow(_ index: Int, to amount: Double) {
        let piece = pieces[index]
        if case .tube(let from, let to, let d) = piece.shape {
            let length = max(0.001, (to - from) * amount)
            piece.node.simdScale = simd_float3(1, Float(length), 1)
            piece.node.simdPosition = piece.center + Self.vector(d) * Float(from + length / 2)
        }
        piece.node.isHidden = false
    }

    func hide(_ index: Int) { pieces[index].node.isHidden = true }

    private static func vector(_ c: Cell) -> simd_float3 { simd_float3(Float(c.x), Float(c.y), Float(c.z)) }

    /// Rotates +Y onto an axis. Straight down is handled apart, as it has no unique shortest turn.
    private static func turnUp(to d: simd_float3) -> simd_quatf {
        if d.y < -0.5 { return simd_quatf(angle: Float.pi, axis: simd_float3(1, 0, 0)) }
        return simd_quatf(from: simd_float3(0, 1, 0), to: d)
    }
}
