import Foundation
import IOKit
import IOKit.hid

/// Canal de controle USB (usage page 0xFF13, feature reports de 64 bytes, report ID 0).
public final class USBTransport: Transport {
    // O manager precisa viver enquanto o dispositivo estiver em uso.
    private let manager: IOHIDManager
    private let device: IOHIDDevice

    public init() throws {
        (manager, device) = try USBChannel.control.open()
    }

    /// Só consulta o sistema; não abre o teclado nem envia nada.
    public static func isConnected() -> Bool {
        !USBChannel.control.devices(in: USBChannel.control.makeManager()).isEmpty
    }

    deinit {
        IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    public func send(_ packet: [UInt8]) throws {
        precondition(packet.count == Packet.size)
        try checkUSB(IOHIDDeviceSetReport(device, kIOHIDReportTypeFeature, 0, packet, packet.count), String(localized: "enviar"))
    }

    public func receive() throws -> [UInt8] {
        var buffer = [UInt8](repeating: 0, count: Packet.size)
        var length = buffer.count
        try checkUSB(IOHIDDeviceGetReport(device, kIOHIDReportTypeFeature, 0, &buffer, &length), String(localized: "ler"))
        return Array(buffer.prefix(length))
    }
}

/// Canal de dados da tela (usage page 0xFF68). As confirmações chegam pelo run loop
/// da thread atual, então crie e use o objeto na mesma thread.
public final class USBDisplayTransport: DisplayTransport {
    private static let acknowledgementTimeout: TimeInterval = 2

    private let manager: IOHIDManager
    private let device: IOHIDDevice
    private let runLoop: CFRunLoop
    private let input = UnsafeMutablePointer<UInt8>.allocate(capacity: Packet.size)
    private var isAcknowledged = false

    public init() throws {
        (manager, device) = try USBChannel.display.open()
        runLoop = CFRunLoopGetCurrent()
        IOHIDDeviceRegisterInputReportCallback(device, input, Packet.size, { context, _, _, _, _, _, _ in
            Unmanaged<USBDisplayTransport>.fromOpaque(context!).takeUnretainedValue().isAcknowledged = true
        }, Unmanaged.passUnretained(self).toOpaque())
        IOHIDDeviceScheduleWithRunLoop(device, runLoop, CFRunLoopMode.defaultMode.rawValue)
    }

    deinit {
        IOHIDDeviceRegisterInputReportCallback(device, input, Packet.size, nil, nil)
        IOHIDDeviceUnscheduleFromRunLoop(device, runLoop, CFRunLoopMode.defaultMode.rawValue)
        IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
        input.deallocate()
    }

    public func write(_ block: [UInt8]) throws {
        precondition(block.count == ScreenAnimation.blockSize)
        isAcknowledged = false
        try checkUSB(IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, 0, block, block.count), String(localized: "enviar à tela"))
        let deadline = Date.now.addingTimeInterval(Self.acknowledgementTimeout)
        while !isAcknowledged {
            guard Date.now < deadline else { throw KeyboardError.noAcknowledgement }
            if CFRunLoopRunInMode(.defaultMode, 0.1, true) == .finished { Thread.sleep(forTimeInterval: 0.01) }
        }
    }
}

/// Uma das interfaces HID do AK820 Pro ANSI.
private struct USBChannel {
    static let control = USBChannel(usagePage: 0xFF13, usage: 0x01,
                                    sizeKey: kIOHIDMaxFeatureReportSizeKey, size: Packet.size)
    static let display = USBChannel(usagePage: 0xFF68, usage: 0x61,
                                    sizeKey: kIOHIDMaxOutputReportSizeKey, size: ScreenAnimation.blockSize)

    let usagePage: Int
    let usage: Int
    let sizeKey: String
    let size: Int

    /// O manager devolvido precisa viver enquanto o dispositivo estiver em uso.
    func open() throws -> (IOHIDManager, IOHIDDevice) {
        let manager = makeManager()
        let found = devices(in: manager)
        guard let device = found.first else { throw KeyboardError.notFound }
        guard found.count == 1 else { throw KeyboardError.multipleFound }
        try checkUSB(IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone)), String(localized: "abrir"))
        return (manager, device)
    }

    func makeManager() -> IOHIDManager {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatching(manager, [
            kIOHIDVendorIDKey: 0x0C45,
            kIOHIDProductIDKey: 0x800A,
            kIOHIDPrimaryUsagePageKey: usagePage,
            kIOHIDPrimaryUsageKey: usage,
        ] as CFDictionary)
        return manager
    }

    func devices(in manager: IOHIDManager) -> Set<IOHIDDevice> {
        (IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> ?? []).filter {
            // A SONiX reusa o mesmo ID em outros teclados; o nome e o tamanho do report desempatam.
            IOHIDDeviceGetProperty($0, kIOHIDProductKey as CFString) as? String == "AK820"
                && IOHIDDeviceGetProperty($0, sizeKey as CFString) as? Int == size
        }
    }
}

private func checkUSB(_ result: IOReturn, _ operation: String) throws {
    guard result == kIOReturnSuccess else { throw KeyboardError.io(operation: operation, code: result) }
}
