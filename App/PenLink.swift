import CoreBluetooth
import Foundation

/// Połączenie BLE z długopisem. UUID-y to standardowy "Nordic UART Service",
/// który mają gotowe przykłady dla ESP32 i aplikacje testowe typu nRF Connect.
final class PenLink: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    static let service = CBUUID(string: "6E400001-B5A3-F393-E0A9-E50E24DCCA9E")
    static let toPen = CBUUID(string: "6E400002-B5A3-F393-E0A9-E50E24DCCA9E")   // aplikacja pisze
    static let fromPen = CBUUID(string: "6E400003-B5A3-F393-E0A9-E50E24DCCA9E") // długopis powiadamia

    @Published var status = "Bluetooth niedostępny"
    var onImage: ((Data) -> Void)?

    private var central: CBCentralManager!
    private var pen: CBPeripheral?
    private var toPenChar: CBCharacteristic?
    private var assembler = FrameAssembler()

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    /// Odsyła tekst do długopisu jako jedną ramkę, pociętą na kawałki mieszczące się w pakiecie BLE.
    func send(_ text: String) {
        guard let pen, let toPenChar else { return }
        let data = FrameAssembler.frame(Data(text.utf8))
        let size = pen.maximumWriteValueLength(for: .withResponse)
        for start in stride(from: 0, to: data.count, by: size) {
            pen.writeValue(data.subdata(in: start ..< min(start + size, data.count)), for: toPenChar, type: .withResponse)
        }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            status = "Szukam długopisu…"
            central.scanForPeripherals(withServices: [Self.service])
        case .unauthorized: status = "Brak zgody na Bluetooth (Ustawienia)"
        case .poweredOff: status = "Bluetooth wyłączony"
        default: status = "Bluetooth niedostępny"
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        pen = peripheral
        central.stopScan()
        status = "Łączę…"
        central.connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        status = "Połączono: \(peripheral.name ?? "długopis")"
        peripheral.delegate = self
        peripheral.discoverServices([Self.service])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        reconnect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        reconnect(peripheral)
    }

    private func reconnect(_ peripheral: CBPeripheral) {
        toPenChar = nil
        assembler.reset()
        status = "Rozłączono, czekam na długopis…"
        central.connect(peripheral) // bez limitu czasu: iOS połączy, gdy długopis wróci w zasięg
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for service in peripheral.services ?? [] {
            peripheral.discoverCharacteristics([Self.toPen, Self.fromPen], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid == Self.fromPen { peripheral.setNotifyValue(true, for: characteristic) }
            if characteristic.uuid == Self.toPen { toPenChar = characteristic }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == Self.fromPen, let chunk = characteristic.value else { return }
        for frame in assembler.append(chunk) { onImage?(frame) }
    }
}
