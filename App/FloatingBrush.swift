import BrushKit
import RealityKit
import SwiftUI

/// The brush in 3D, with the lights and the head of the handle. It moves up and down slowly, and a drag turns it a little, so that
/// it shows its depth but never its back. With Reduce Motion, it stands still.
struct FloatingBrush: View {
    let color: HandleColor
    let reading: HandleReading

    @State private var drag = CGSize.zero

    var body: some View {
        BrushScene(
            look: HandleLook(reading, color: color), lights: HandleLights(reading),
            head: reading.model?.brand == .oralB ? HeadLook(withOralB: color) : reading.head.map(HeadLook.init), drag: drag
        )
        .contentShape(.rect)
        .gesture(DragWhileScrolling(translation: $drag))
        .accessibilityIgnoresInvertColors()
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
    let look: HandleLook
    let lights: HandleLights
    let head: HeadLook?
    var drag: CGSize

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Turns with the drag. The brush inside it floats.
    @State private var stand = Entity()
    @State private var brush: Entity?
    // What the brush has now, because the tasks start again each time that the view appears.
    @State private var made: [AnyHashable] = []
    @State private var attachedHead: HeadLook?
    @State private var isLoaded = false

    /// A change of one of these makes a new brush.
    private var wanted: [AnyHashable] { [look, reduceMotion] }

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
            stand.orientation = BrushPose.orientation(draggedBy: reduceMotion ? .zero : drag)
        }
        .opacity(isLoaded ? 1 : 0)
        .animation(.easeOut(duration: 0.4), value: isLoaded)
        .task(id: wanted) {
            guard made != wanted, let new = try? await BrushEntity.make(look), !Task.isCancelled else { return }
            made = wanted
            attachedHead = nil
            brush = new
        }
        .onChange(of: [brush?.id, lights] as [AnyHashable]) {
            if let brush { BrushEntity.setLights(lights, of: look, on: brush, isAnimated: !reduceMotion) }
        }
        .task(id: [brush?.id, head] as [AnyHashable]) {
            guard let brush, !Task.isCancelled else { return }
            let isShown = brush.parent != nil
            guard !isShown || head != attachedHead else { return }
            // No error means that the brush has the head, also when a newer task has cancelled this one.
            if await (try? BrushEntity.setHead(head, on: brush, isAnimated: isShown && !reduceMotion)) != nil { attachedHead = head }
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
        // The brush fills nearly the height of the view. The rest is for its movement.
        camera.position.z = BrushEntity.height / 0.95 / 2 / tan(.pi / 20)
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
    FloatingBrush(color: .purple, reading: DemoBrush().reading)
        .background(.page)
}

// Several models, in each of their colors.
#Preview("Handles") { Handles() }
#Preview("Handles, dark") { Handles().preferredColorScheme(.dark) }

private struct Handles: View {
    private let readings = ["HX960X", "HX962X", "HX999X", "HX6340", "iO 9", "iO 10"].map { number in
        var reading = DemoBrush(ringID: nil).reading
        reading.modelNumber = number
        return reading
    }

    var body: some View {
        Grid {
            ForEach(readings, id: \.modelNumber) { reading in
                GridRow {
                    ForEach(reading.model?.family.colors ?? [], id: \.self) { FloatingBrush(color: $0, reading: reading) }
                }
            }
        }
        .background(.page)
    }
}
