import Foundation

/// Lit les doigts via MultitouchSupport, un framework privé d'Apple.
/// Il n'existe pas d'API publique pour ça en arrière-plan : c'est la partie
/// la plus susceptible de casser avec une mise à jour de macOS.
final class Trackpad {
    static let shared = Trackpad()

    /// Appelé sur le thread principal à chaque image du trackpad.
    var onFrame: (([Touch]) -> Void)?

    private typealias Device = UnsafeMutableRawPointer
    private typealias FrameCallback = @convention(c) (
        UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32
    ) -> Int32
    private typealias CreateList = @convention(c) () -> Unmanaged<CFArray>?
    private typealias SetCallback = @convention(c) (Device, FrameCallback) -> Void
    private typealias Start = @convention(c) (Device, Int32) -> Int32
    private typealias Stop = @convention(c) (Device) -> Int32
    private typealias SurfaceSize = @convention(c) (
        Device, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>
    ) -> Int32

    private let library = dlopen(
        "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)
    private var deviceList: CFArray?
    private var devices: [Device] = []

    /// Taille et champs de la structure C « MTTouch ».
    private enum Layout {
        static let stride = 96
        static let id = 16
        static let state = 20
        static let x = 32
        static let y = 36
    }

    private static let callback: FrameCallback = { _, raw, count, _, _ in
        var touches: [Touch] = []
        if let raw = raw, count > 0 {
            for index in 0..<Int(count) {
                let base = raw + index * Layout.stride
                let state = base.load(fromByteOffset: Layout.state, as: Int32.self)
                // 3 = le doigt se pose, 4 = le doigt est posé.
                guard state == 3 || state == 4 else { continue }
                touches.append(Touch(
                    id: base.load(fromByteOffset: Layout.id, as: Int32.self),
                    x: base.load(fromByteOffset: Layout.x, as: Float.self),
                    y: base.load(fromByteOffset: Layout.y, as: Float.self)))
            }
        }
        let snapshot = touches
        DispatchQueue.main.async { Trackpad.shared.onFrame?(snapshot) }
        return 0
    }

    private func symbol<T>(_ name: String, as type: T.Type) -> T? {
        guard let library = library, let pointer = dlsym(library, name) else { return nil }
        return unsafeBitCast(pointer, to: type)
    }

    /// Renvoie le nombre de trackpads trouvés.
    @discardableResult
    func start() -> Int {
        stop()
        guard let createList = symbol("MTDeviceCreateList", as: CreateList.self),
              let register = symbol("MTRegisterContactFrameCallback", as: SetCallback.self),
              let startDevice = symbol("MTDeviceStart", as: Start.self),
              let list = createList()?.takeRetainedValue() else { return 0 }

        let surfaceSize = symbol("MTDeviceGetSensorSurfaceDimensions", as: SurfaceSize.self)
        deviceList = list

        for index in 0..<CFArrayGetCount(list) {
            guard let pointer = CFArrayGetValueAtIndex(list, index) else { continue }
            let device = UnsafeMutableRawPointer(mutating: pointer)

            // Une Magic Mouse est plus haute que large : on l'ignore.
            var width: Int32 = 0
            var height: Int32 = 0
            if let surfaceSize = surfaceSize {
                _ = surfaceSize(device, &width, &height)
                if height > width { continue }
            }

            register(device, Trackpad.callback)
            _ = startDevice(device, 0)
            devices.append(device)
        }
        return devices.count
    }

    func stop() {
        let unregister = symbol("MTUnregisterContactFrameCallback", as: SetCallback.self)
        let stopDevice = symbol("MTDeviceStop", as: Stop.self)
        for device in devices {
            unregister?(device, Trackpad.callback)
            _ = stopDevice?(device)
        }
        devices.removeAll()
        deviceList = nil
    }
}
