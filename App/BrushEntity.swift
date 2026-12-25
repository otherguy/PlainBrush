import RealityKit
import SwiftUI

/// Builds the 3D brush: handle, attached head and studio light. All sizes are in metres.
@MainActor
enum BrushEntity {
    /// The height of the handle with a head.
    static let height: Float = 0.284

    /// Returns a brush whose centre is the origin, so that it turns and floats around its middle.
    static func make(handle: String, color: HandleColor, head: String?) async throws -> Entity {
        let brush = Entity()
        for name in [handle, head].compactMap(\.self) {
            let model = try await Entity(named: name)
            model.position.y = -height / 2
            brush.addChild(model)
        }
        let light = Entity()
        try await light.components.set(ImageBasedLightComponent(
            source: .single(EnvironmentResource(equirectangular: studio())), intensityExponent: 1.35
        ))
        brush.addChild(light)
        let surface = try await surface(color)
        brush.forEachDescendant { part in
            guard part.components.has(ModelComponent.self) else { return }
            part.components[ModelComponent.self]?.materials = [material(ofPart: part.name, color: color, surface: surface)]
            part.components.set(ImageBasedLightReceiverComponent(imageBasedLight: light))
        }
        return brush
    }

    private static func material(
        ofPart name: String, color: HandleColor, surface: PhysicallyBasedMaterial
    ) -> PhysicallyBasedMaterial {
        switch name {
        case "body", "buttons": surface
        case "sign": material(.hex(0xBFAE9B), metallic: 0.6, roughness: 0.4)
        case "intensity1", "intensity2", "intensity3", "mode1", "battery": glowing(color.light)
        case "mode2", "mode3", "mode4": material(.hex(0x9A97A3), metallic: 0, roughness: 0.5)
        case "collar", "shaft": material(.hex(0xE3CFC4), metallic: 1, roughness: 0.15)
        case "tufts": material(.hex(0xF2F5F7), metallic: 0, roughness: 0.55)
        case "diamond": material(.hex(0x6B7882), metallic: 0, roughness: 0.55)
        default: material(.hex(0x0B0C0D), metallic: 0, roughness: 0.22, clearcoat: 0.8)
        }
    }

    /// The satin surface of the handle. The models use the height as texture coordinate.
    private static func surface(_ color: HandleColor) async throws -> PhysicallyBasedMaterial {
        let context = bitmap(width: 4, height: 512)
        let gradient = CGGradient(
            colorsSpace: context.colorSpace, colors: color.gradient.map(\.color) as CFArray,
            locations: color.gradient.map(\.height)
        )!
        // The gradient ends at the shoulder, which is lower than the top of the shaft at 0.2 m.
        context.drawLinearGradient(
            gradient, start: .zero, end: CGPoint(x: 0, y: 512 * 0.182 / 0.2), options: .drawsAfterEndLocation
        )
        var surface = material(.hex(0xFFFFFF), metallic: 0.15, roughness: 0.4, clearcoat: 0.3)
        surface.baseColor.texture = try await .init(TextureResource(
            image: context.makeImage()!, options: .init(semantic: .color)
        ))
        return surface
    }

    private static func material(
        _ color: CGColor, metallic: Float, roughness: Float, clearcoat: Float = 0
    ) -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor.tint = .init(cgColor: color)
        material.metallic = .init(floatLiteral: metallic)
        material.roughness = .init(floatLiteral: roughness)
        material.clearcoat = .init(floatLiteral: clearcoat)
        material.clearcoatRoughness = 0.12
        return material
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
}
