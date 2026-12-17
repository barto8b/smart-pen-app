import Foundation

/// Ramka w obie strony: 4 bajty długości (little-endian) + tyle bajtów treści
/// (JPEG od długopisu, tekst UTF-8 do długopisu).
struct FrameAssembler {
    static let maxFrame = 2_000_000
    private var buffer = Data()

    static func frame(_ payload: Data) -> Data {
        withUnsafeBytes(of: UInt32(payload.count).littleEndian) { Data($0) } + payload
    }

    /// Dokleja kawałek z Bluetooth i zwraca wszystkie ramki, które się już skompletowały.
    mutating func append(_ chunk: Data) -> [Data] {
        buffer.append(chunk)
        var frames: [Data] = []
        while buffer.count >= 4 {
            let len = buffer.prefix(4).enumerated().reduce(0) { $0 | Int($1.element) << (8 * $1.offset) }
            // shortcut: przy błędnej długości wyrzucamy bufor i czekamy na następną ramkę;
            // jeśli w praktyce będą gubione pakiety, dodać znacznik startu i sumę kontrolną.
            guard len > 0, len <= Self.maxFrame else { buffer = Data(); break }
            guard buffer.count >= 4 + len else { break }
            frames.append(Data(buffer.dropFirst(4).prefix(len)))
            buffer = Data(buffer.dropFirst(4 + len))
        }
        return frames
    }

    mutating func reset() { buffer = Data() }
}
