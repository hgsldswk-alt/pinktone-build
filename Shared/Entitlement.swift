import Foundation

struct Entitlement: Codable, Equatable {
    static let legacyTrialDays = 30
    private static let day: TimeInterval = 86_400
    var firstOpen: Date
    var proStartedAt: Date?
    var purchasedPro = false
    var lastSeen: Date?
    var trialDays = 0
    var firstPaywallShown = false

    init(firstOpen: Date, proStartedAt: Date? = nil, purchasedPro: Bool = false,
         lastSeen: Date? = nil, trialDays: Int = 0) {
        self.firstOpen = firstOpen
        self.proStartedAt = proStartedAt
        self.purchasedPro = purchasedPro
        self.lastSeen = lastSeen
        self.trialDays = trialDays
    }

    private enum CodingKeys: String, CodingKey {
        case firstOpen, proStartedAt, purchasedPro, lastSeen, trialDays, firstPaywallShown
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        firstOpen = try values.decode(Date.self, forKey: .firstOpen)
        proStartedAt = try values.decodeIfPresent(Date.self, forKey: .proStartedAt)
        purchasedPro = try values.decodeIfPresent(Bool.self, forKey: .purchasedPro) ?? false
        lastSeen = try values.decodeIfPresent(Date.self, forKey: .lastSeen)
        trialDays = try values.decodeIfPresent(Int.self, forKey: .trialDays) ?? Self.legacyTrialDays
        firstPaywallShown = try values.decodeIfPresent(Bool.self, forKey: .firstPaywallShown) ?? true
    }

    var trialStart: Date { proStartedAt ?? firstOpen }
    var trialEnd: Date { trialStart.addingTimeInterval(Double(trialDays) * Self.day) }

    func effective(_ now: Date) -> Date { max(now, lastSeen ?? now) }

    mutating func observe(_ now: Date) {
        lastSeen = effective(now)
    }

    func hasPro(at now: Date, free: Bool = Launch.freePeriod) -> Bool {
        let current = effective(now)
        return free || purchasedPro || (trialDays > 0 && current >= trialStart && current < trialEnd)
    }

    func remainingDays(at now: Date) -> Int {
        let interval = trialEnd.timeIntervalSince(max(effective(now), trialStart))
        return max(0, Int(ceil(interval / Self.day)))
    }

    mutating func restoreLegacyTrial(originalPurchaseDate: Date) {
        if trialDays == 0 { trialDays = Self.legacyTrialDays }
        proStartedAt = min(trialStart, originalPurchaseDate)
        firstPaywallShown = true
    }
}

