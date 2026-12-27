import BrushKit
import CoreText
import RealityKit
import SwiftUI

/// What shines on the handle.
struct HandleLights: Hashable {
    let mode: BrushingMode?
    let intensity: Intensity?
    /// The charge in percent.
    let battery: Int?
    /// On the charger, only the battery light is on.
    let isCharging: Bool

    init(_ reading: HandleReading) {
        isCharging = reading.state == .charging
        mode = isCharging ? nil : reading.mode
        intensity = isCharging ? nil : reading.intensity
        battery = reading.battery
    }
}

/// Builds the 3D brush: handle, attached head and studio light. All sizes are in metres.
@MainActor
enum BrushEntity {
    /// The height of the handle with a head.
    static let height: Float = 0.284
    /// The studio light. All brushes share it, because it takes the most time to make.
    private static let environment = Task { try await EnvironmentResource(equirectangular: studio()) }
    /// The loaded models. When a page changes its layout, its brush is a new view, and that view must not load them again.
    private static var handles: [HandleLook: (model: Entity, surface: PhysicallyBasedMaterial)] = [:]
    private static var heads: [HeadLook: (model: Entity, neck: PhysicallyBasedMaterial, bristles: MaterialParameters.Texture)] = [:]

    /// Returns a brush without a head. The centre of the brush is the origin, so that it turns and floats around its middle.
    static func make(_ look: HandleLook) async throws -> Entity {
        // The first use of the light starts its task, so the light and the model load at the same time.
        let environment = environment
        let (handle, surface) = try await handle(look)

        let brush = Entity()
        try await brush.components.set(ImageBasedLightComponent(source: .single(environment.value), intensityExponent: 1.35))
        add(handle, named: "handle", to: brush) { handlePart($0, of: look, surface: surface) }
        return brush
    }

    /// Shows what the handle shows: the light of its mode, its intensity and its battery. With an animation, the battery light
    /// pulses on the charger.
    static func setLights(_ lights: HandleLights, of look: HandleLook, on brush: Entity, isAnimated: Bool) {
        func sign(isLit: Bool) -> PhysicallyBasedMaterial {
            isLit ? glowing(look.light) : material(look.unlitSign, metallic: 0, roughness: 0.5)
        }
        for (index, mode) in [BrushingMode.clean, .whitePlus, .gumHealth, .deepCleanPlus].enumerated() {
            brush.setMaterial(sign(isLit: lights.mode == mode), ofPart: "mode\(index + 1)")
        }
        let steps = lights.intensity.map { $0.rawValue + 1 } ?? 0
        for step in 1 ... 3 { brush.setMaterial(sign(isLit: step <= steps), ofPart: "intensity\(step)") }
        brush.setMaterial(glowing(look.batteryLight(level: lights.battery)), ofPart: "battery")
        setPulse(lights.isCharging && isAnimated, ofPart: "battery", on: brush)
    }

    /// Only a part that pulses has an opacity component, so a second call does not start the pulse again.
    private static func setPulse(_ isOn: Bool, ofPart name: String, on brush: Entity) {
        guard let part = brush.findEntity(named: name), part.components.has(OpacityComponent.self) != isOn else { return }
        part.stopAllAnimations()
        part.components[OpacityComponent.self] = isOn ? OpacityComponent(opacity: 1) : nil
        guard isOn, let pulse = try? AnimationResource.generate(with: FromToByAnimation<Float>(
            from: 1, to: 0.1, duration: 1.2, timing: .easeInOut, bindTarget: .opacity, repeatMode: .autoReverse
        )) else { return }
        part.playAnimation(pulse)
    }

    /// Attaches a head in the place of the one before, or removes it. With an animation, a head comes off upwards.
    static func setHead(_ head: HeadLook?, on brush: Entity, isAnimated: Bool) async throws {
        var model: Entity?
        if let head {
            let (loaded, neck, bristles) = try await self.head(head)
            try Task.checkCancellation()
            model = loaded
            add(model!, named: "head", to: brush) { headPart($0, of: head, neck: neck, bristles: bristles) }
        }
        let old = brush.children.filter { $0.name == "head" && $0 !== model }
        guard isAnimated else { return old.forEach { $0.removeFromParent() } }
        let lift: Float = 0.012
        model?.position.y += lift
        model?.components.set(OpacityComponent(opacity: 0))
        for head in old {
            // The next change must not find it again.
            head.name = ""
            head.components.set(OpacityComponent(opacity: 1))
        }
        Entity.animate(.easeInOut(duration: 0.45)) {
            for head in old {
                head.position.y += lift
                head.components[OpacityComponent.self]?.opacity = 0
            }
            model?.position.y -= lift
            model?.components[OpacityComponent.self]?.opacity = 1
        } completion: {
            old.forEach { $0.removeFromParent() }
        }
    }

    private static func handle(_ look: HandleLook) async throws -> (Entity, PhysicallyBasedMaterial) {
        if handles[look] == nil {
            let model = try await Entity(named: look.model)
            handles[look] = try await (model, surface(look, height: model.visualBounds(relativeTo: nil).extents.y))
        }
        let (model, surface) = handles[look]!
        return (model.clone(recursive: true), surface)
    }

    private static func head(_ look: HeadLook) async throws -> (Entity, PhysicallyBasedMaterial, MaterialParameters.Texture) {
        if heads[look] == nil { heads[look] = try await (Entity(named: look.model), neck(look), texture(bristles())) }
        let (model, neck, bristles) = heads[look]!
        return (model.clone(recursive: true), neck, bristles)
    }

    private static func add(
        _ model: Entity, named name: String, to brush: Entity, material: (String) -> PhysicallyBasedMaterial
    ) {
        model.name = name
        model.position.y = -height / 2
        model.forEachDescendant { part in
            guard part.components.has(ModelComponent.self) else { return }
            part.components[ModelComponent.self]?.materials = [material(part.name)]
            part.components.set(ImageBasedLightReceiverComponent(imageBasedLight: brush))
        }
        brush.addChild(model)
    }

    // MARK: Handle

    private static func handlePart(
        _ name: String, of look: HandleLook, surface: PhysicallyBasedMaterial
    ) -> PhysicallyBasedMaterial {
        switch name {
        case "body": surface
        case "buttons": look.buttons.map { material($0, metallic: 0.15, roughness: 0.4, clearcoat: 0.3) } ?? surface
        case "panel" where look.family == .kids: material(look.panel, metallic: 0, roughness: 0.3, clearcoat: 0.4)
        case "panel" where look.family.brand == .oralB: material(look.panel, metallic: 0, roughness: 0.12, clearcoat: 1)
        case "panel": material(look.panel, metallic: 0.55, roughness: 0.4)
        // The clear foot of a DiamondClean Smart.
        case "ring": material(.hex(0xE8E3EE), metallic: 0, roughness: 0.12, clearcoat: 1)
        case "sign": material(look.sign, metallic: 0.6, roughness: 0.4)
        // The frosted light ring of an iO, which is off.
        case "halo": material(.hex(0xD6DAE0), metallic: 0, roughness: 0.45)
        default: material(look.metal, metallic: 1, roughness: 0.15)
        }
    }

    /// The satin surface of the handle. The texture covers the front view of the model.
    private static func surface(_ look: HandleLook, height: Float) async throws -> PhysicallyBasedMaterial {
        // Speckles need as many pixels in the width as in the height.
        let context = look.speckles == nil ? bitmap(width: 4, height: 512) : bitmap(width: 256, height: 1536)
        let gradient = CGGradient(
            colorsSpace: context.colorSpace, colors: look.gradient.map(\.color) as CFArray,
            locations: look.gradient.map(\.height)
        )!
        // The gradient ends at the shoulder, which is 18 mm below the top of the shaft.
        context.drawLinearGradient(
            gradient, start: .zero, end: CGPoint(x: 0, y: CGFloat(context.height) * CGFloat(1 - 0.018 / height)),
            options: .drawsAfterEndLocation
        )
        if let speckles = look.speckles {
            context.setFillColor(speckles)
            for _ in 0 ..< 700 {
                // The picture is flat and the handle is round, so towards the sides the speckles are closer and narrower.
                let angle = CGFloat.random(in: 0 ... .pi), size = CGFloat.random(in: 1.2 ... 4)
                context.fillEllipse(in: CGRect(
                    x: CGFloat(context.width) * (1 + cos(angle)) / 2, y: .random(in: 0 ..< CGFloat(context.height)),
                    width: size * sin(angle), height: size
                ))
            }
        }
        var surface = material(.hex(0xFFFFFF), metallic: 0.15, roughness: 0.4, clearcoat: 0.3)
        surface.baseColor.texture = try await texture(context)
        return surface
    }

    // MARK: Head

    private static func headPart(
        _ name: String, of head: HeadLook, neck: PhysicallyBasedMaterial, bristles: MaterialParameters.Texture
    ) -> PhysicallyBasedMaterial {
        if let index = head.tufts.indices.first(where: { name == "tufts\($0 + 1)" }) {
            var tuft = material(.hex(head.tufts[index]), metallic: 0, roughness: 0.6)
            tuft.baseColor.texture = bristles
            return tuft
        }
        if name == "plate", let plate = head.plate { return material(.hex(plate), metallic: 0, roughness: 0.3, clearcoat: 0.4) }
        return neck
    }

    /// The glossy neck with its letters. The texture covers the front view of the head, which is 19 mm wide and 99.6 mm high.
    private static func neck(_ head: HeadLook) async throws -> PhysicallyBasedMaterial {
        let scale: CGFloat = 16
        let context = bitmap(width: Int(19 * scale), height: Int(99.6 * scale))
        context.setFillColor(.hex(head.isBlack ? 0x0B0C0D : 0xF1F3F3))
        context.fill(CGRect(x: 0, y: 0, width: context.width, height: context.height))
        let system = CTFontCreateUIFontForLanguage(.emphasizedSystem, 6.6 * scale, nil)!
        let letters = CTLineCreateWithAttributedString(NSAttributedString(string: head.letters, attributes: [
            .init(kCTFontAttributeName as String): CTFontCreateCopyWithSymbolicTraits(system, 0, nil, .traitItalic, .traitItalic) ?? system,
            .init(kCTForegroundColorAttributeName as String): CGColor.hex(head.isBlack ? 0xC3C8CC : 0x5C646B)
        ]))
        let bounds = CTLineGetImageBounds(letters, context)
        // The neck is wide enough for two letters 10 mm above its foot.
        context.textPosition = CGPoint(x: 9.5 * scale - bounds.midX, y: 10 * scale - bounds.midY)
        CTLineDraw(letters, context)
        var neck = material(.hex(0xFFFFFF), metallic: 0, roughness: 0.22, clearcoat: 0.8)
        neck.baseColor.texture = try await texture(context)
        return neck
    }

    /// The bristles of a tuft: dots for their ends, and lines that become darker towards the plate for their sides.
    /// `glb_to_usda.py` describes the map.
    private static func bristles() -> CGContext {
        let context = bitmap(width: 33 * 16, height: 35 * 16)
        // From here on, all sizes are in millimetres.
        context.scaleBy(x: 16, y: 16)
        func gray(_ value: CGFloat) -> CGColor { CGColor(gray: value, alpha: 1) }
        context.setFillColor(gray(0.82))
        context.fill(CGRect(x: 0, y: 0, width: 33, height: 35))
        for row in 0 ..< 100 {
            let line = CGRect(x: 20, y: CGFloat(row) * 0.35, width: 13, height: 0.35)
            for column in 0 ..< 57 {
                let left = (CGFloat(column) + (row.isMultiple(of: 2) ? 0 : 0.5)) * 0.35
                context.setFillColor(gray(.random(in: 0.94 ... 1)))
                context.fillEllipse(in: CGRect(x: left, y: line.minY, width: 0.33, height: 0.33))
            }
            let shade = CGFloat.random(in: 0.86 ... 1)
            context.saveGState()
            context.clip(to: line)
            context.drawLinearGradient(
                CGGradient(
                    colorsSpace: CGColorSpaceCreateDeviceGray(), colors: [gray(shade * 0.3), gray(shade)] as CFArray, locations: nil
                )!, start: line.origin, end: CGPoint(x: line.minX + 9, y: line.minY), options: .drawsAfterEndLocation
            )
            context.restoreGState()
        }
        return context
    }

    // MARK: Materials

    private static func material(
        _ color: CGColor, metallic: Float, roughness: Float, clearcoat: Float = 0
    ) -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor.tint = .init(cgColor: color)
        material.metallic = .init(floatLiteral: metallic)
        material.roughness = .init(floatLiteral: roughness)
        material.clearcoat = .init(floatLiteral: clearcoat)
        material.clearcoatRoughness = 0.12
        // Without a colour of its own, a new material keeps the glow of the one that it replaces.
        material.emissiveColor.color = .black
        return material
    }

    private static func texture(_ context: CGContext) async throws -> MaterialParameters.Texture {
        try await .init(TextureResource(image: context.makeImage()!, options: .init(semantic: .color)))
    }

    private static func glowing(_ color: CGColor) -> PhysicallyBasedMaterial {
        var material = material(color, metallic: 0, roughness: 0.4)
        material.emissiveColor.color = .init(cgColor: color)
        material.emissiveIntensity = 1.5
        return material
    }

    /// A light room with two bright panels, which give the long highlights on a glossy handle.
    private static func studio() -> CGImage {
        let context = bitmap(width: 512, height: 256)
        func fill(_ rect: CGRect, _ gray: CGFloat, blur: CGFloat = 0) {
            context.setShadow(offset: .zero, blur: blur, color: CGColor(gray: gray, alpha: 1))
            context.setFillColor(CGColor(gray: gray, alpha: 1))
            context.fill(rect)
        }
        fill(CGRect(x: 0, y: 0, width: 512, height: 256), 0.55)
        fill(CGRect(x: 0, y: 170, width: 512, height: 86), 0.85, blur: 40)
        fill(CGRect(x: 80, y: 40, width: 34, height: 150), 1, blur: 14)
        fill(CGRect(x: 400, y: 40, width: 14, height: 130), 0.95, blur: 14)
        return context.makeImage()!
    }

    private static func bitmap(width: Int, height: Int) -> CGContext {
        CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )!
    }
}

private extension Entity {
    func forEachDescendant(_ body: (Entity) -> Void) {
        for child in children {
            body(child)
            child.forEachDescendant(body)
        }
    }

    func setMaterial(_ material: PhysicallyBasedMaterial, ofPart name: String) {
        findEntity(named: name)?.components[ModelComponent.self]?.materials = [material]
    }
}
