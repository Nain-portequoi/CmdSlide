import AppKit

/// Détecte ⌘ droite et bloque le pointeur pendant un glissement.
///
/// L'app ne s'abonne qu'aux touches de modification (⌘, ⌥, ⇧…) et aux
/// mouvements de souris. Elle ne reçoit jamais les lettres que tu tapes.
final class KeyAndCursor {
    /// Bit de ⌘ droite dans les drapeaux d'un événement (NX_DEVICERCMDKEYMASK).
    /// Autres choix : ⌘ gauche 0x08, ⌥ droite 0x40, ⌥ gauche 0x20.
    static let keyMask: UInt64 = 0x10

    var onKeyChange: ((Bool) -> Void)?

    private var tap: CFMachPort?
    private var held = false
    private var frozenAt: CGPoint?

    /// Renvoie false tant que l'autorisation Accessibility manque.
    func start() -> Bool {
        if tap != nil { return true }
        let types: [CGEventType] = [.flagsChanged, .mouseMoved, .scrollWheel]
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << CGEventMask($1.rawValue)) }

        guard let newTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, context in
                guard let context = context else { return Unmanaged.passUnretained(event) }
                let me = Unmanaged<KeyAndCursor>.fromOpaque(context).takeUnretainedValue()
                return me.handle(type, event) ? Unmanaged.passUnretained(event) : nil
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }

        tap = newTap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, newTap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: newTap, enable: true)
        return true
    }

    /// Renvoie true pour laisser passer l'événement, false pour l'avaler.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // On a pu rater le relâchement de la touche : on repart de zéro.
            update(held: false)
            if let tap = tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return true
        case .flagsChanged:
            update(held: event.flags.rawValue & KeyAndCursor.keyMask != 0)
            return true
        case .mouseMoved:
            guard frozenAt != nil else { return true }
            holdCursor()
            return false
        case .scrollWheel:
            return frozenAt == nil
        default:
            return true
        }
    }

    private func update(held newValue: Bool) {
        guard newValue != held else { return }
        held = newValue
        onKeyChange?(newValue)
    }

    func freezeCursor() {
        guard frozenAt == nil else { return }
        frozenAt = CGEvent(source: nil)?.location
    }

    /// Remet le pointeur à sa place. On le replace au lieu de le « détacher »
    /// du trackpad : si l'app plante, il ne peut donc pas rester bloqué.
    func holdCursor() {
        if let point = frozenAt { CGWarpMouseCursorPosition(point) }
    }

    func releaseCursor() {
        guard frozenAt != nil else { return }
        frozenAt = nil
        // Annule le court délai que macOS impose après un déplacement forcé.
        CGAssociateMouseAndMouseCursorPosition(1)
    }
}
