import Foundation
import Loom3DPhysics
import LoomCore
import LoomSIMD

public final class EngineStage {
    let runtime: LoomRuntime
    let scene = Scene3DModel()
    let game = Scene3DGame()
    private(set) var physics: ScenePhysics?
    private let trust: LoomTrust

    public init(_ document: Document, trust: LoomTrust = .app) throws {
        self.trust = trust
        runtime = LoomRuntime(document: document, trust: trust)
        scene.trust = trust
        scene.limits = .forTrust(trust)
        try sync()
    }

    private func container(_ element: Element) -> Element? {
        if element.style.scene3d != .null { return element }
        for child in element.children { if let found = container(child) { return found } }
        return nil
    }

    func sync() throws {
        _ = runtime.flush()
        _ = scene.sync(container(runtime.root)!)
        syncPhysics()
    }

    public func set(_ name: String, _ value: Value) throws {
        runtime.set(name, value)
        try sync()
    }

    private func syncPhysics() {
        guard scene.bodiesChanged else { return }
        scene.bodiesChanged = false
        if physics == nil {
            guard scene.hasBodies, let config = container(runtime.root)?.style.scene3d.asRecord else { return }
            let made = ScenePhysics(trust: trust, gravity: Scene3DModel.vec(config["gravity"], F3(0, -9.81, 0)), handlers: ["arrive3d"])
            made.layerNames = (config["layers"]?.asList ?? []).compactMap(\.asString)
            made.setTiming(timeScale: config["timeScale"]?.asDouble ?? 1, tickHz: nil, ticking: false, cap: scene.limits.ticksPerSecond)
            physics = made
        }
        scene.update()
        physics?.sync(scene)
    }

    public func step(_ dt: Double = 1 / 120) {
        if scene.hasTerrainWork {
            let ready = scene.prepareTerrainHeights()
            syncPhysics()
            guard ready else { return }
            scene.buildTerrainChunks()
        }
        scene.time += dt
        _ = physics?.advance(dt)
        scene.update(dt: Float(dt))
        if scene.batchesDirty { scene.rebuildBatches() }
        if let physics, physics.staticTweens > 0 { physics.placeStaticTweens() }
    }

    func run(_ seconds: Double, rate: Double = 120) {
        for _ in 0..<Int(seconds * rate) { step(1 / rate) }
    }

    public func settle() {
        let deadline = Date().addingTimeInterval(60)
        while scene.hasTerrainWork && Date() < deadline { step(); Thread.sleep(forTimeInterval: 0.001) }
    }

    public var nodeCount: Int { scene.nodes.count }

    public var digest: UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        func mix(_ v: UInt64) { hash = (hash ^ v) &* 0x100000001b3 }
        for n in scene.nodes {
            for m in [n.world, n.instance, n.localMatrix] { for c in 0..<4 { for r in 0..<4 { mix(UInt64(m[c][r].bitPattern)) } } }
            for v in [n.lo, n.hi, n.mesh?.lo ?? .zero, n.mesh?.hi ?? .zero] { for c in 0..<3 { mix(UInt64(v[c].bitPattern)) } }
            mix(UInt64(n.kind.rawValue)); mix(n.shown ? 1 : 0); mix(n.hasBounds ? 1 : 0); mix(UInt64(n.mesh?.triangles ?? 0))
        }
        return hash
    }
}
