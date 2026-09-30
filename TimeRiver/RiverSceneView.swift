import SwiftUI
import RealityKit
import Combine
import os

/// RealityKit's non-AR renderer preserves iOS 17 support without a camera session.
struct RiverSceneView: UIViewRepresentable {
    @Environment(\.colorScheme) private var colorScheme
    let progress: Double
    var scrollProgress: Double = 0
    var active = true
    var reducedMotion = false

    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        view.environment.background = .color(.clear)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        view.renderOptions = [.disableMotionBlur, .disableDepthOfField, .disableCameraGrain]
        context.coordinator.install(in: view)
        return view
    }
    func updateUIView(_ view: ARView, context: Context) { context.coordinator.update(self) }
    static func dismantleUIView(_ view: ARView, coordinator: Coordinator) {
        coordinator.subscription?.cancel()
        coordinator.subscription = nil
        view.scene.anchors.removeAll()
    }

    @MainActor final class Coordinator {
        private static let logger = Logger(subsystem: "com.neoland.TimeRiver", category: "RiverScene")
        #if DEBUG
        private static var createdViews = 0
        #endif
        private weak var view: ARView?
        private let anchor = AnchorEntity(world: .zero)
        private let landscape = Entity()
        private let water = ModelEntity()
        private let waterWalls = ModelEntity()
        private let camera = PerspectiveCamera()
        private let sun = DirectionalLight()
        private let fill = DirectionalLight()
        private var night: Bool?
        private var glints: [ModelEntity] = []
        private var vegetation: [(Entity, Float)] = []
        private var settings: RiverSceneView?
        private var target: Float = 0
        private var displayed: Float = 0
        private var renderedStep = -1
        private var clock: Float = 0
        private var accumulated: Double = 0
        var subscription: Cancellable?
        private var waterMaterials: [SimpleMaterial] = []

        func install(in view: ARView) {
            self.view = view
            anchor.addChild(landscape)
            anchor.addChild(camera)
            landscape.addChild(water)
            landscape.addChild(waterWalls)
            view.scene.addAnchor(anchor)
            camera.camera.fieldOfViewInDegrees = 34
            sun.light.color = UIColor(red: 1, green: 0.93, blue: 0.81, alpha: 1)
            sun.light.intensity = 2200
            sun.shadow = DirectionalLightComponent.Shadow(maximumDistance: 40, depthBias: 2)
            sun.look(at: .zero, from: [-8, 15, 9], relativeTo: nil)
            anchor.addChild(sun)
            fill.light.color = UIColor(red: 0.76, green: 0.87, blue: 1, alpha: 1)
            fill.light.intensity = 900
            fill.look(at: .zero, from: [6, 9, -7], relativeTo: nil)
            anchor.addChild(fill)
            do {
                // 沙色河床、草甸与高坡；暖砂岩地层避免整体罩上一层灰绿。
                let colors: [UInt32] = [0xDBCC9F, 0x9ACA83, 0x6FAE72, 0xB4CB98, 0xC4A775, 0xE9D5AE, 0xA98760]
                let materials = colors.map { SimpleMaterial(color: Self.color($0), roughness: 0.92, isMetallic: false) }
                let terrain = ModelEntity(mesh: try resource(RiverGeometry.terrain(), name: "Sculpted valley"), materials: materials)
                landscape.addChild(terrain)
                buildDetails()
            } catch {
                Self.logger.error("Unable to create river terrain: \(error.localizedDescription)")
                // Keep a visible native scene if procedural mesh creation fails.
                let base = ModelEntity(mesh: .generateBox(size: [10, 0.6, 10], cornerRadius: 0.5),
                                       materials: [SimpleMaterial(color: Self.color(0x94AF83), roughness: 1, isMetallic: false)])
                landscape.addChild(base)
            }
            updateCamera(0)
            #if DEBUG
            Self.createdViews += 1
            if ProcessInfo.processInfo.arguments.contains("--preview-diagnostics") {
                try? "createdViews=\(Self.createdViews) renderer=RealityKit".write(toFile: NSTemporaryDirectory() + "river-scene-lifetime.txt", atomically: true, encoding: .utf8)
            }
            #endif
        }
        private static func color(_ hex: UInt32) -> UIColor {
            UIColor(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
                    blue: CGFloat(hex & 255) / 255, alpha: 1)
        }
        private func resource(_ mesh: RiverGeometry.Mesh, name: String) throws -> MeshResource {
            var descriptor = MeshDescriptor(name: name)
            descriptor.positions = MeshBuffers.Positions(mesh.positions)
            descriptor.normals = MeshBuffers.Normals(mesh.normals)
            descriptor.primitives = .triangles(mesh.indices)
            descriptor.materials = .perFace(mesh.materials)
            return try MeshResource.generate(from: [descriptor])
        }
        private func buildDetails() {
            let trunkMesh = MeshResource.generateBox(size: [0.075, 0.55, 0.075], cornerRadius: 0.025)
            let trunkMaterial = SimpleMaterial(color: Self.color(0x806B54), roughness: 1, isMetallic: false)
            let crownMesh = MeshResource.generateSphere(radius: 0.33)
            let leaves = [0x287458, 0x449465, 0x83B66D].map { SimpleMaterial(color: Self.color(UInt32($0)), roughness: 0.9, isMetallic: false) }
            for i in 0..<76 {
                let x = sin(Float(i) * 43.17) * 4.4, z = cos(Float(i) * 17.31) * 4.35
                let y = RiverGeometry.height(x, z)
                guard abs(x - RiverGeometry.channel(z)) > 1.35, y < 2.45, y > 0.42 else { continue }
                let tree = Entity()
                tree.position = [x, y - 0.03, z]
                let size: Float = 0.7 + Float(i % 5) * 0.11
                tree.scale = .init(repeating: size)
                let trunk = ModelEntity(mesh: trunkMesh, materials: [trunkMaterial])
                trunk.position.y = 0.24
                tree.addChild(trunk)
                // Overlapping tapered crowns give each evergreen a layered silhouette.
                for tier in 0..<3 {
                    let crown = ModelEntity(mesh: crownMesh, materials: [leaves[(i + tier) % leaves.count]])
                    let taper = 1 - Float(tier) * 0.22
                    crown.scale = [taper, 1.25 - Float(tier) * 0.1, taper]
                    crown.position = [tier == 1 ? 0.07 : 0, 0.48 + Float(tier) * 0.25, 0]
                    tree.addChild(crown)
                }
                landscape.addChild(tree)
                vegetation.append((tree, y))
            }
            let rockMesh = MeshResource.generateSphere(radius: 0.22)
            let stone = SimpleMaterial(color: Self.color(0xDDD3B8), roughness: 1, isMetallic: false)
            for i in 0..<24 {
                let z = -4.3 + Float(i) * 0.36
                let x = RiverGeometry.channel(z) + (i.isMultiple(of: 2) ? -1 : 1) * (1.16 + Float(i % 3) * 0.14)
                let y = RiverGeometry.height(x, z)
                let rock = ModelEntity(mesh: rockMesh, materials: [stone])
                rock.position = [x, y, z]
                rock.scale = [1.3, 0.65, 0.9]
                rock.orientation = simd_quatf(angle: Float(i), axis: [0, 1, 0])
                landscape.addChild(rock)
            }
            let foam = UnlitMaterial(color: Self.color(0xB0DFD2))
            let glintMesh = MeshResource.generateBox(size: [0.16, 0.008, 0.018], cornerRadius: 0.004)
            for _ in 0..<26 {
                let glint = ModelEntity(mesh: glintMesh, materials: [foam])
                landscape.addChild(glint)
                glints.append(glint)
            }
        }
        func update(_ incoming: RiverSceneView) {
            var value = incoming
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--river-reduced-motion") { value.reducedMotion = true }
            #endif
            let first = settings == nil
            settings = value
            updateAppearance(value.colorScheme == .dark)
            target = value.progress.isFinite ? Float(min(5, max(0, value.progress))) : 0
            #if DEBUG
            if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "--river-stage"),
               ProcessInfo.processInfo.arguments.indices.contains(index + 1),
               let stage = Float(ProcessInfo.processInfo.arguments[index + 1]), stage.isFinite {
                target = min(5, max(0, stage))
            }
            #endif
            if first || value.reducedMotion || !value.active { displayed = target; refreshWater() }
            updateCamera(value.reducedMotion ? 0 : Float(min(1, max(0, value.scrollProgress))))
            animateDetails()
            if value.active && !value.reducedMotion, subscription == nil, let view {
                subscription = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
                    self?.tick(event.deltaTime)
                }
            } else if !value.active || value.reducedMotion {
                subscription?.cancel()
                subscription = nil
                accumulated = 0
            }
            diagnostics()
        }
        // 更新现有灯光与材质，切换外观不重建场景、不重置计时或水量。
        private func updateAppearance(_ isNight: Bool) {
            guard night != isNight else { return }
            night = isNight
            sun.light.color = Self.color(isNight ? 0xB8D5ED : 0xFFF4DF)
            sun.light.intensity = isNight ? 850 : 2200
            fill.light.color = Self.color(isNight ? 0x82B9D8 : 0xDDEFFF)
            fill.light.intensity = isNight ? 380 : 850
            view?.environment.lighting.intensityExponent = isNight ? -0.6 : 0
            let colors: [UInt32] = isNight
                ? [0x409BAA, 0x28788F, 0x1B526F]
                : [0x76CECD, 0x35AABF, 0x237DAB]
            waterMaterials = colors.map {
                SimpleMaterial(color: Self.color($0), roughness: 0.28, isMetallic: false)
            }
            if var model = water.model { model.materials = waterMaterials; water.model = model }
            if var model = waterWalls.model { model.materials = waterMaterials; waterWalls.model = model }
            let foam = UnlitMaterial(color: Self.color(isNight ? 0x83C9D9 : 0xDCF8F3))
            for glint in glints {
                if var model = glint.model { model.materials = [foam]; glint.model = model }
            }
        }
        private func tick(_ delta: TimeInterval) {
            accumulated += min(delta, 0.1)
            guard accumulated >= 1.0 / 30 else { return }
            let dt = Float(accumulated)
            accumulated = 0
            let previousSecond = Int(clock)
            clock += dt
            displayed += (target - displayed) * (1 - exp(-dt * 4.8))
            if abs(target - displayed) < 0.005 { displayed = target }
            refreshWater()
            animateDetails()
            if Int(clock) != previousSecond { diagnostics() }
        }
        private func refreshWater() {
            let step = Int((displayed * 40).rounded())
            guard step != renderedStep else { return }
            let mesh = RiverGeometry.waterMesh(progress: Float(step) / 40)
            if mesh.positions.isEmpty {
                water.isEnabled = false
                waterWalls.isEnabled = false
                renderedStep = step
            } else {
                do {
                    water.model = ModelComponent(mesh: try resource(mesh, name: "Growing water"), materials: waterMaterials)
                    water.isEnabled = true
                    let walls = RiverGeometry.waterWalls(progress: Float(step) / 40)
                    waterWalls.isEnabled = !walls.positions.isEmpty
                    if !walls.positions.isEmpty {
                        waterWalls.model = ModelComponent(mesh: try resource(walls, name: "Water cutaway"), materials: waterMaterials)
                    }
                    renderedStep = step
                } catch { Self.logger.error("Unable to update river water: \(error.localizedDescription)") }
            }
            for (tree, ground) in vegetation {
                let w = RiverGeometry.water(tree.position.x, tree.position.z, progress: displayed)
                tree.isEnabled = w.mask > 0 || w.level < ground + 0.12
            }
        }
        private func updateCamera(_ scroll: Float) {
            let angle = Float.pi / 4 + scroll * 0.30
            let distance: Float = 18
            camera.look(at: [0, 0.5, 0], from: [sin(angle) * distance, 13.6 + scroll * 5, cos(angle) * distance], relativeTo: nil)
        }
        private func animateDetails() {
            let quiet = settings?.reducedMotion == true
            landscape.position.y = quiet ? 0 : sin(clock * 0.7) * 0.025
            for (i, glint) in glints.enumerated() {
                let z = -4.5 + (Float(i) * 0.913 + (quiet ? 0 : clock * 0.12)).truncatingRemainder(dividingBy: 9)
                let x = RiverGeometry.channel(z) + sin(Float(i) * 31) * (0.1 + RiverGeometry.smooth(3, 5, displayed) * 3.8)
                let w = RiverGeometry.water(x, z, progress: displayed)
                glint.isEnabled = displayed > 0.3 && w.mask < -0.12 && w.level > RiverGeometry.height(x, z) + 0.07
                glint.position = [x, w.level + 0.028, z]
            }
        }
        private func diagnostics() {
            #if DEBUG
            guard ProcessInfo.processInfo.arguments.contains("--preview-diagnostics") else { return }
            let message = "renderer=RealityKit night=\(night == true) progress=\(target) active=\(settings?.active ?? false) reducedMotion=\(settings?.reducedMotion ?? false) animationSubscribed=\(subscription != nil) clock=\(clock) renderedStep=\(renderedStep)"
            try? message.write(toFile: NSTemporaryDirectory() + "river-scene.txt", atomically: true, encoding: .utf8)
            #endif
        }
    }
}
