import CoreGraphics
import Foundation

struct BrandMark: Codable, Equatable, Sendable {
    enum Spot: String, Codable, CaseIterable, Sendable { case bottomRight, bottomLeft, topRight, topLeft, center }

    var enabled = false
    var text = ""
    var spot: Spot = .bottomRight
    var opacity = 0.8
    var size = 1.0

    static let key = "brandMark.v1"
    var active: Bool { enabled && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    static func load(_ defaults: UserDefaults = .standard) -> BrandMark {
        guard let data = defaults.data(forKey: key), let mark = try? JSONDecoder().decode(BrandMark.self, from: data) else { return BrandMark() }
        return mark
    }

    func save(_ defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
    }

    func origin(canvas: CGRect, badge: CGSize, inset: CGFloat) -> CGPoint {
        switch spot {
        case .bottomRight: CGPoint(x: canvas.maxX - badge.width - inset, y: canvas.minY + inset)
        case .bottomLeft: CGPoint(x: canvas.minX + inset, y: canvas.minY + inset)
        case .topRight: CGPoint(x: canvas.maxX - badge.width - inset, y: canvas.maxY - badge.height - inset)
        case .topLeft: CGPoint(x: canvas.minX + inset, y: canvas.maxY - badge.height - inset)
        case .center: CGPoint(x: canvas.midX - badge.width / 2, y: canvas.midY - badge.height / 2)
        }
    }
}
