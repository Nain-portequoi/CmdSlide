import AppKit
import SwiftUI

final class HUDModel: ObservableObject {
    @Published var icon = "speaker.wave.2.fill"
    @Published var value: Float?
}

struct HUDView: View {
    @ObservedObject var model: HUDModel

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: model.icon)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 26)
            if let value = model.value {
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.15))
                        Capsule().fill(Color.primary.opacity(0.85))
                            .frame(width: geometry.size.width * CGFloat(value))
                    }
                }
                .frame(height: 8)
                Text("\(Int((value * 100).rounded())) %")
                    .font(.system(size: 14, weight: .medium).monospacedDigit())
                    .frame(width: 50, alignment: .trailing)
            } else {
                Text("Non réglable sur cet appareil")
                    .font(.system(size: 14, weight: .medium))
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 18)
        .frame(width: 290, height: 52)
        .background(.regularMaterial, in: Capsule())
    }
}

/// Petite pastille affichée en bas de l'écran pendant le réglage.
final class HUD {
    private let model = HUDModel()
    private let panel: NSPanel
    private var hideWork: DispatchWorkItem?

    init() {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 290, height: 52),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.contentView = NSHostingView(rootView: HUDView(model: model))
    }

    func show(icon: String, value: Float?) {
        hideWork?.cancel()
        model.icon = icon
        model.value = value
        guard !panel.isVisible else { return }
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        if let area = screen?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: area.midX - panel.frame.width / 2, y: area.minY + 60))
        }
        panel.orderFrontRegardless()
    }

    func hideSoon() {
        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.panel.orderOut(nil) }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }
}
