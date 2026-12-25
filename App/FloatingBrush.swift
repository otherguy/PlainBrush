import BrushKit
import RealityKit
import SwiftUI

/// The brush in 3D. It moves up and down slowly, and stands still with Reduce Motion.
/// A drag turns it a little, so that it shows its depth but never its back.
struct FloatingBrush: View {
    let handle: String
    let color: HandleColor
    /// The charge in percent.
    let battery: Int?
    let head: HeadLook?

    @GestureState(resetTransaction: Transaction(animation: .spring(duration: 0.5, bounce: 0.3))) private var drag = CGSize.zero

    var body: some View {
        BrushScene(handle: handle, color: color, battery: color.batteryLight(level: battery), head: head, drag: drag)
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0).updating($drag) { value, drag, transaction in
                drag = value.translation
                transaction.animation = .interactiveSpring
            })
            .accessibilityHidden(true)
    }
}

private struct BrushScene: View, Animatable {
    let handle: String
    let color: HandleColor
    let battery: CGColor
    let head: HeadLook?
    var drag: CGSize

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Turns with the drag. The brush inside it floats.
    @State private var stand = Entity()
    @State private var isLoaded = false

    nonisolated var animatableData: CGSize.AnimatableData {
        get { drag.animatableData }
        set { drag.animatableData = newValue }
    }

    var body: some View {
        RealityView { content in
            content.camera = .virtual
            content.add(BrushPose.camera())
            content.add(stand)
        } update: { _ in
            stand.orientation = BrushPose.orientation(draggedBy: drag)
        }
        .opacity(isLoaded ? 1 : 0)
        .animation(.easeOut(duration: 0.4), value: isLoaded)
        .task(id: [handle, color, battery, head, reduceMotion] as [AnyHashable]) {
            guard let brush = try? await BrushEntity.make(handle: handle, color: color, battery: battery, head: head) else { return }
            brush.transform = BrushPose.floating(isRaised: false)
            stand.children.replaceAll([brush])
            isLoaded = true
            if !reduceMotion, let animation = try? BrushPose.animation() { brush.playAnimation(animation) }
        }
    }
}

/// Where the camera and the brush are.
@MainActor
enum BrushPose {
    /// The largest turn in each direction, in radians.
    static let largestTurn: Float = 16 * .pi / 180

    static func camera() -> PerspectiveCamera {
        let camera = PerspectiveCamera()
        camera.camera.fieldOfViewInDegrees = 18
        // The brush fills nine tenths of the height of the view.
        camera.position.z = BrushEntity.height / 0.9 / 2 / tan(.pi / 20)
        return camera
    }

    /// The first points of a drag turn the brush the most. After that it resists more and more.
    static func orientation(draggedBy drag: CGSize) -> simd_quatf {
        func turn(_ points: CGFloat) -> Float { largestTurn * tanh(Float(points) / 90) }
        return simd_quatf(angle: turn(drag.height), axis: [1, 0, 0]) * simd_quatf(angle: turn(drag.width), axis: [0, 1, 0])
    }

    static func floating(isRaised: Bool) -> Transform {
        Transform(
            rotation: simd_quatf(angle: -0.12, axis: [0, 0, 1])
                * simd_quatf(angle: isRaised ? 0.3 : 0.18, axis: [0, 1, 0]),
            translation: [0, isRaised ? 0.002 : -0.002, 0]
        )
    }

    static func animation() throws -> AnimationResource {
        try .generate(with: FromToByAnimation(
            from: floating(isRaised: false), to: floating(isRaised: true), duration: 1.5, timing: .easeInOut,
            bindTarget: .transform, repeatMode: .autoReverse
        ))
    }
}

#Preview {
    FloatingBrush(handle: "diamondclean-9000", color: .purple, battery: 82, head: DemoBrush().reading.head.map(HeadLook.init))
        .background(.page)
}
