import Foundation

/// Un doigt posé sur le trackpad. x et y vont de 0 à 1, origine en bas à gauche.
struct Touch {
    let id: Int32
    let x: Float
    let y: Float
}

enum Side { case left, right }

/// Décide quand un glissement commence, bouge et se termine.
/// Aucun appel système ici : c'est de la logique pure, donc facile à tester.
final class SliderEngine {
    /// Largeur de chaque bord actif (0.12 = 12 % du trackpad).
    var edgeWidth: Float = 0.12
    /// Mouvement minimal avant que le curseur ne réagisse.
    var deadZone: Float = 0.015

    var onStart: ((Side) -> Void)?
    var onMove: ((Side, Float) -> Void)?
    var onEnd: (() -> Void)?

    private struct Slide {
        let id: Int32
        let side: Side
        var lastY: Float
        var moving = false
    }

    private var slide: Slide?
    private var landingX: [Int32: Float] = [:]
    private var keyHeld = false

    var isSliding: Bool { slide != nil }

    func setKeyHeld(_ held: Bool) {
        keyHeld = held
        if !held { end() }
    }

    func process(_ touches: [Touch]) {
        // On retient où chaque doigt s'est posé : un doigt venu du centre
        // qui dérive vers le bord ne doit rien déclencher.
        let ids = Set(touches.map { $0.id })
        landingX = landingX.filter { ids.contains($0.key) }
        for touch in touches where landingX[touch.id] == nil {
            landingX[touch.id] = touch.x
        }

        if var current = slide {
            guard let touch = touches.first(where: { $0.id == current.id }) else {
                end()
                return
            }
            let delta = touch.y - current.lastY
            if !current.moving {
                guard abs(delta) >= deadZone else { return }
                current.moving = true
                current.lastY = touch.y
                slide = current
                return
            }
            current.lastY = touch.y
            slide = current
            if delta != 0 { onMove?(current.side, delta) }
            return
        }

        guard keyHeld, touches.count == 1, let touch = touches.first,
              let edge = side(at: landingX[touch.id] ?? touch.x) else { return }
        slide = Slide(id: touch.id, side: edge, lastY: touch.y)
        onStart?(edge)
    }

    /// Oublie tout, par exemple si le trackpad se déconnecte.
    func reset() {
        end()
        landingX.removeAll()
    }

    private func side(at x: Float) -> Side? {
        if x <= edgeWidth { return .left }
        if x >= 1 - edgeWidth { return .right }
        return nil
    }

    private func end() {
        guard slide != nil else { return }
        slide = nil
        onEnd?()
    }
}
