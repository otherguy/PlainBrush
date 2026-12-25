import BrushKit
import RealityKit
import SwiftUI

/// The brush in 3D, with the lights and the head of the handle. It moves up and down slowly, and stands still with
/// Reduce Motion. A drag turns it a little, so that it shows its depth but never its back.
struct FloatingBrush: View {
    let handle: String
    let color: HandleColor
    let reading: HandleReading

    @State private var drag = CGSize.zero

    var body: some View {
        BrushScene(
            handle: handle, color: color, lights: HandleLights(reading), head: reading.head.map(HeadLook.init), drag: drag
        )
        .contentShape(.rect)
        .gesture(DragWhileScrolling(translation: $drag))
        .accessibilityHidden(true)
    }
}

/// Follows a drag and lets the page scroll or swipe at the same time, because the brush is a large part of the page.
/// `DragGesture` blocks the scroll view.
private struct DragWhileScrolling: UIGestureRecognizerRepresentable {
    @Binding var translation: CGSize

    func makeCoordinator(converter _: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context _: Context) {
        switch pan.state {
        case .began, .changed:
            // The brush moves with the page, so the drag is measured in the window.
            let point = pan.translation(in: nil)
            withAnimation(.interactiveSpring) { translation = CGSize(width: point.x, height: point.y) }
        default:
            withAnimation(.spring(duration: 0.5, bounce: 0.3)) { translation = .zero }
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith _: UIGestureRecognizer) -> Bool { true }
    }
}

private struct BrushScene: View, Animatable {
    let handle: String
    let color: HandleColor
    let lights: HandleLights
    let head: HeadLook?
    var drag: CGSize

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Turns with the drag. The brush inside it floats.
    @State private var stand = Entity()
    @State private var brush: Entity?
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
        .task(id: [handle, color, reduceMotion] as [AnyHashable]) {
            guard let new = try? await BrushEntity.make(handle: handle, color: color), !Task.isCancelled else { return }
            brush = new
        }
        .onChange(of: [brush?.id, lights] as [AnyHashable]) {
            if let brush { BrushEntity.setLights(lights, color: color, on: brush) }
        }
        .task(id: [brush?.id, head] as [AnyHashable]) {
            guard let brush else { return }
            let isShown = brush.parent != nil
            try? await BrushEntity.setHead(head, on: brush, isAnimated: isShown && !reduceMotion)
            guard !isShown, !Task.isCancelled else { return }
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
    FloatingBrush(handle: "diamondclean-9000", color: .purple, reading: DemoBrush().reading)
        .background(.page)
}
