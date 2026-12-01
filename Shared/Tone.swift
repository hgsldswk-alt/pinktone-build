import Foundation
import Darwin

enum Preset: String, Codable, CaseIterable, Identifiable, Sendable {
    case softpink, white, milktea, rosebeige, mistpink, cream
    case sakura, peach, caramel, coolpink, coral, film

    var id: String { rawValue }
    var name: String { L.t("preset.\(rawValue)") }
    var isFree: Bool { self == .softpink }
}

struct Recipe: Codable, Equatable, Hashable, Sendable {
    static let adjustRange = -50...50

    var preset: Preset = .softpink
    var strength = 60
    var version = 1
    var brightness = 0
    var warmth = 0
    var saturation = 0
    var pink = 0

    init(preset: Preset = .softpink, strength: Int = 60, brightness: Int = 0, warmth: Int = 0,
         saturation: Int = 0, pink: Int = 0) {
        self.preset = preset
        self.strength = strength
        self.brightness = brightness
        self.warmth = warmth
        self.saturation = saturation
        self.pink = pink
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        preset = try c.decodeIfPresent(Preset.self, forKey: .preset) ?? .softpink
        strength = try c.decodeIfPresent(Int.self, forKey: .strength) ?? 60
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        brightness = try c.decodeIfPresent(Int.self, forKey: .brightness) ?? 0
        warmth = try c.decodeIfPresent(Int.self, forKey: .warmth) ?? 0
        saturation = try c.decodeIfPresent(Int.self, forKey: .saturation) ?? 0
        pink = try c.decodeIfPresent(Int.self, forKey: .pink) ?? 0
    }

    var adjusted: Bool { brightness != 0 || warmth != 0 || saturation != 0 || pink != 0 }
    var adjustmentsValid: Bool { [brightness, warmth, saturation, pink].allSatisfy(Self.adjustRange.contains) }

    var code: String {
        adjusted ? "PT2:\(preset.rawValue):\(strength):\(brightness):\(warmth):\(saturation):\(pink)"
            : "PT1:\(preset.rawValue):\(strength)"
    }

    private static let codePattern = try! NSRegularExpression(
        pattern: #"(?<![\p{L}\p{N}])PT1:([a-z]+):([0-9]{1,3})(?![\p{L}\p{N}:])"#
    )
    private static let adjustedPattern = try! NSRegularExpression(
        pattern: #"(?<![\p{L}\p{N}])PT2:([a-z]+):([0-9]{1,3}):(-?[0-9]{1,2}):(-?[0-9]{1,2}):(-?[0-9]{1,2}):(-?[0-9]{1,2})(?![\p{L}\p{N}])"#
    )

    static func parse(_ input: String) -> Recipe? {
        let text = String(input.prefix(2_000))
        let utf16Text = text as NSString
        let range = NSRange(location: 0, length: utf16Text.length)
        if let match = adjustedPattern.firstMatch(in: text, range: range),
           let preset = Preset(rawValue: utf16Text.substring(with: match.range(at: 1))),
           let strength = Int(utf16Text.substring(with: match.range(at: 2))), (0...100).contains(strength) {
            let values = (3...6).compactMap { Int(utf16Text.substring(with: match.range(at: $0))) }
            let recipe = Recipe(preset: preset, strength: strength, brightness: values[0], warmth: values[1],
                                saturation: values[2], pink: values[3])
            return values.count == 4 && recipe.adjustmentsValid ? recipe : nil
        }
        guard let match = codePattern.firstMatch(in: text, range: range),
              let preset = Preset(rawValue: utf16Text.substring(with: match.range(at: 1))),
              let strength = Int(utf16Text.substring(with: match.range(at: 2))),
              (0...100).contains(strength) else { return nil }
        return Recipe(preset: preset, strength: strength)
    }
}

struct Access: Codable, Equatable, Sendable {
    static let freeBatchLimit = 3
    let pro: Bool
    var pickerLimit: Int { pro ? 0 : Self.freeBatchLimit }
    var watermark: Bool { !pro }
    var availablePresets: [Preset] { Preset.allCases.filter { allows($0) } }

    func allows(_ preset: Preset) -> Bool { pro || preset.isFree }
    func allows(count: Int) -> Bool { count > 0 && (pro || count <= pickerLimit) }
}

enum PremiumFeature: String, Codable, Hashable {
    case filters, noMark, savedPreset, compareCard
}

struct SavedPreset: Codable, Identifiable {
    var id = UUID()
    var name: String
    var recipe: Recipe
}

enum ToneError: String, Codable, LocalizedError, Sendable {
    case unavailable, unreadable, storage, noSpace, tooLarge, permission, write, store, noPurchase

    var errorDescription: String? { L.t("error.\(rawValue)") }

    static func map(_ error: Error, fallback: Self = .storage) -> Self {
        if let known = error as? Self { return known }
        let nsError = error as NSError
        if (nsError.domain == NSCocoaErrorDomain && nsError.code == NSFileWriteOutOfSpaceError)
            || (nsError.domain == NSPOSIXErrorDomain && nsError.code == Int(ENOSPC)) { return .noSpace }
        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError {
            return map(underlying, fallback: fallback)
        }
        return fallback
    }
}

