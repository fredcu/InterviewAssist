import SwiftUI
import AppKit

/// The overlay's own window panel, found by type. Drag handles act on it directly.
private var overlayWindow: NSWindow? { NSApp.windows.first(where: { $0 is OverlayWindow }) }

/// Which edges a handle moves. A borderless panel only gets a hairline native resize zone,
/// so the overlay draws its own: thick strips along the four edges and larger corner squares.
struct ResizeEdges: OptionSet {
    let rawValue: Int
    static let left = ResizeEdges(rawValue: 1)
    static let right = ResizeEdges(rawValue: 2)
    static let top = ResizeEdges(rawValue: 4)
    static let bottom = ResizeEdges(rawValue: 8)
}

/// Drag strips around the whole overlay card, plus a visible grip in the two bottom corners.
struct ResizeHandles: View {
    private let edge: CGFloat = 10
    private let corner: CGFloat = 20

    var body: some View {
        ZStack {
            // Edges first; corners are added last so they sit on top and win the overlap.
            strip(.top, .top, pointer: .top, height: edge)
            strip(.bottom, .bottom, pointer: .bottom, height: edge)
            strip(.left, .leading, pointer: .leading, width: edge)
            strip(.right, .trailing, pointer: .trailing, width: edge)
            square([.left, .top], .topLeading, pointer: .topLeading)
            square([.right, .top], .topTrailing, pointer: .topTrailing)
            square([.left, .bottom], .bottomLeading, pointer: .bottomLeading, grip: "arrow.down.left")
            square([.right, .bottom], .bottomTrailing, pointer: .bottomTrailing, grip: "arrow.down.right")
        }
    }

    private func strip(_ edges: ResizeEdges, _ alignment: Alignment, pointer: FrameResizePosition,
                       width: CGFloat? = nil, height: CGFloat? = nil) -> some View {
        ResizeHandle(edges: edges, pointer: pointer)
            .frame(width: width, height: height)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }

    private func square(_ edges: ResizeEdges, _ alignment: Alignment, pointer: FrameResizePosition,
                        grip: String? = nil) -> some View {
        ResizeHandle(edges: edges, pointer: pointer)
            .overlay {
                if let grip {
                    Image(systemName: grip)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: corner, height: corner)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }
}

private struct ResizeHandle: View {
    let edges: ResizeEdges
    let pointer: FrameResizePosition

    /// Window frame and mouse position (screen coordinates) when the drag began.
    @State private var start: (frame: NSRect, mouse: NSPoint)?

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .pointerStyle(.frameResize(position: pointer))
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .onChanged { _ in resize() }
                    .onEnded { _ in start = nil }
            )
    }

    /// Measured against the screen mouse position, not the view, because the view moves with the window
    /// when the left or top edge is dragged.
    private func resize() {
        guard let window = overlayWindow else { return }
        let mouse = NSEvent.mouseLocation
        if start == nil { start = (window.frame, mouse) }
        guard let start else { return }
        let dx = mouse.x - start.mouse.x
        let dy = mouse.y - start.mouse.y

        func clamp(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { min(max(v, lo), hi) }
        let width = clamp(start.frame.width + (edges.contains(.right) ? dx : edges.contains(.left) ? -dx : 0),
                          window.minSize.width, window.maxSize.width)
        let height = clamp(start.frame.height + (edges.contains(.top) ? dy : edges.contains(.bottom) ? -dy : 0),
                           window.minSize.height, window.maxSize.height)

        // The edge opposite the one being dragged stays where it was.
        var frame = start.frame
        frame.size = NSSize(width: width, height: height)
        if edges.contains(.left) { frame.origin.x = start.frame.maxX - width }
        if edges.contains(.bottom) { frame.origin.y = start.frame.maxY - height }
        window.setFrame(frame, display: true)
    }
}

/// Header background that moves the whole window when dragged. `isMovableByWindowBackground` does not
/// reach through the SwiftUI content, so this does it the same way as the resize handles: from the
/// screen mouse position. The small capsule is only a cue for where to grab.
struct WindowMoveHandle: View {
    /// Window origin and mouse position (screen coordinates) when the drag began.
    @State private var start: (origin: NSPoint, mouse: NSPoint)?

    var body: some View {
        ZStack {
            Color.clear.contentShape(Rectangle())
            Capsule()
                .fill(Color.white.opacity(0.28))
                .frame(width: 44, height: 4)
                .allowsHitTesting(false)
        }
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .global)
                .onChanged { _ in move() }
                .onEnded { _ in start = nil }
        )
        .help("Drag to move")
    }

    private func move() {
        guard let window = overlayWindow else { return }
        let mouse = NSEvent.mouseLocation
        if start == nil { start = (window.frame.origin, mouse) }
        guard let start else { return }
        window.setFrameOrigin(NSPoint(x: start.origin.x + mouse.x - start.mouse.x,
                                      y: start.origin.y + mouse.y - start.mouse.y))
    }
}
