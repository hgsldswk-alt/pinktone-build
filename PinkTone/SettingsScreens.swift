import SwiftUI
import StoreKit

struct SettingsScreen: View {
    @ObservedObject var model: AppModel
    let open: (Screen) -> Void
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: L.t("settings.title")) {
                HeaderButton(icon: "xmark", title: L.t("nav.close"), id: "closeSettings", action: close)
            }
            PageScroll {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 12) {
                        SmallIcon(name: "sparkles", color: Theme.rose)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L.t(model.entitlement.purchasedPro ? "purchase.active" : "purchase.hero"))
                                .font(.headline)
                            Text(L.t("purchase.heroNote")).toneNote()
                        }
                        Spacer(minLength: 0)
                    }
                    if let status = model.legacyAccessStatus {
                        StatusPill(title: status, color: Theme.apricot)
                    }
                    if !model.entitlement.purchasedPro && !Launch.isFreePeriod {
                        ToneButton(title: L.t("purchase.details"), icon: "sparkles",
                                   id: "openPaywall", kind: .premium) { open(.paywall) }
                    }
                }
                .padding(16)
                .background(Theme.gradient, in: RoundedRectangle(cornerRadius: Theme.radius))
                Text(L.t("settings.collection")).font(.headline)
                VStack(spacing: 0) {
                    IconRow(title: L.t("saved.title"), subtitle: L.t("settings.savedNote"), symbol: "bookmark",
                            color: Theme.apricot, id: "settingsPresets") { open(.presets) }
                    Divider()
                    IconRow(title: L.t("code.title"), subtitle: L.t("settings.codeNote"),
                            symbol: "document.on.clipboard", color: Theme.sage, id: "settingsImport") { open(.code) }
                    Divider()
                    IconRow(title: L.t("brand.title"), subtitle: L.t("brand.settingsNote"),
                            symbol: "signature", color: Theme.apricot, id: "openBrand") { open(.brand) }
                    Divider()
                    IconRow(title: L.t("milestone.title"),
                            subtitle: model.draft.activity.totalSaved >= 100
                                ? L.t("milestone.reached") : L.f("milestone.progress", model.draft.activity.totalSaved),
                            symbol: "rosette", color: Theme.rose, id: "openMilestone") { open(.milestone) }
                }.toneCard()
                Text(L.t("settings.support")).font(.headline)
                VStack(spacing: 0) {
                    RestoreRow(model: model, purchases: model.purchases)
                    Divider()
                    IconRow(title: L.t("settings.help"), subtitle: L.t("settings.helpNote"), symbol: "checkmark.shield",
                            color: Theme.sage, id: "openHelp") { open(.help) }
                }.toneCard()
            }
        }
    }
}

struct PaywallScreen: View {
    @ObservedObject var model: AppModel
    @ObservedObject var purchases: Purchases
    let firstLaunch: Bool
    let close: () -> Void
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: L.t("purchase.details")) {
                HeaderButton(icon: "xmark", title: L.t(firstLaunch && !model.access.pro ? "purchase.keepFree" : "nav.close"),
                             id: "closePaywall", action: close)
            }
            PageScroll {
                hero
                if let status = model.legacyAccessStatus { StatusPill(title: status, color: Theme.apricot) }
                comparison
                VStack(alignment: .leading, spacing: 12) {
                    feature("purchase.batch", "purchase.batchNote", "square.stack", Theme.rose)
                    feature("purchase.filters", "purchase.filtersNote", "camera.filters", Theme.apricot)
                    feature("purchase.clean", "purchase.cleanNote", "photo", Theme.sage)
                    feature("purchase.presets", "purchase.presetsNote", "bookmark", Theme.apricot)
                    feature("purchase.cards", "purchase.cardsNote", "rectangle.split.2x1", Theme.rose)
                }
                .padding(14).toneCard()
            }
            BottomActions {
                VStack(spacing: 6) {
                    if model.entitlement.purchasedPro {
                        StatusPill(title: L.t("purchase.active"), color: Theme.sage, icon: "checkmark.seal")
                    } else {
                        ToneButton(title: purchases.product.map { L.f("purchase.buyPrice", $0.displayPrice) }
                                   ?? L.t("purchase.showPrice"), icon: "lock.open", id: "buyPro", kind: .premium) {
                            Task {
                                if purchases.product == nil { await purchases.loadProduct() }
                                else { await purchases.buy(accept: model.accept) }
                            }
                        }.disabled(purchases.busy || purchases.loading)
                        Text(L.t("purchase.lifetime")).font(.footnote.weight(.semibold))
                    }
                    Text(L.t("purchase.noSubscription")).toneNote().multilineTextAlignment(.center)
                    if let problem = purchases.problem { ErrorNote(text: problem) }
                    if let notice = purchases.notice { Text(notice).toneNote() }
                    if purchases.busy || purchases.loading { ProgressView() }
                    HStack(spacing: 8) {
                        Button(L.t("purchase.restore")) {
                            Task { await purchases.restore(accept: model.accept, restoreLegacy: model.restoreLegacy) }
                        }
                        .disabled(purchases.busy)
                        .accessibilityIdentifier("restorePurchase")
                        .padding(.vertical, 12)
                        if firstLaunch {
                            Spacer(minLength: 0)
                            Button(L.t(model.access.pro ? "purchase.continue" : "purchase.keepFree"), action: close)
                                .accessibilityIdentifier("continueFree")
                                .padding(.vertical, 12)
                        }
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.roseText)
                    .buttonStyle(.plain)
                    .frame(minHeight: 44)
                }
            }
        }
        .task { await purchases.loadProduct() }
    }

    private var hero: some View {
        let layout = textSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
        return layout {
            VStack(alignment: .leading, spacing: 6) {
                Text(L.t("purchase.hero")).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Text(L.t("purchase.heroNote")).toneNote()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            ZStack(alignment: .bottomTrailing) {
                RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.7))
                    .frame(width: 78, height: 94).rotationEffect(.degrees(12)).offset(x: 8)
                Image("portrait").resizable().scaledToFill()
                    .frame(width: 77, height: 94)
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                    .padding(3).background(.white, in: RoundedRectangle(cornerRadius: 13))
                    .rotationEffect(.degrees(-10))
                SmallIcon(name: "sparkles", color: Theme.apricot)
                    .background(.white, in: RoundedRectangle(cornerRadius: 12))
                    .offset(x: 12, y: 5)
            }
            .frame(width: 106, height: 110)
            .accessibilityHidden(true)
        }
        .padding(16)
        .background(Theme.gradient, in: RoundedRectangle(cornerRadius: Theme.radius))
        .overlay { RoundedRectangle(cornerRadius: Theme.radius).strokeBorder(Theme.cardBorder).opacity(0.45) }
    }

    private var comparison: some View {
        Grid(alignment: .leading, horizontalSpacing: 9, verticalSpacing: 9) {
            GridRow {
                Text(L.t("purchase.compare")).fontWeight(.semibold)
                Text(L.t("purchase.free")).fontWeight(.semibold)
                Text(L.t("purchase.premium")).fontWeight(.bold).foregroundStyle(Theme.roseText)
            }
            Divider()
            comparisonRow("purchase.compareBatch", "purchase.compareThree", "purchase.unlimited")
            comparisonRow("purchase.filters", "purchase.compareOne", "purchase.compareAll")
            comparisonRow("purchase.compareExport", "purchase.withMark", "purchase.clean")
        }
        .font(.caption)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14).toneCard()
    }

    private func comparisonRow(_ title: String, _ free: String, _ paid: String) -> some View {
        GridRow {
            Text(L.t(title)).foregroundStyle(Theme.muted)
            Text(L.t(free))
            Text(L.t(paid)).fontWeight(.semibold).foregroundStyle(Theme.roseText)
        }
    }

    private func feature(_ title: String, _ note: String, _ symbol: String, _ color: Color) -> some View {
        HStack(spacing: 10) {
            SmallIcon(name: symbol, color: color)
            VStack(alignment: .leading, spacing: 3) {
                Text(L.t(title)).font(.subheadline.weight(.semibold))
                Text(L.t(note)).toneNote()
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct RestoreRow: View {
    @ObservedObject var model: AppModel
    @ObservedObject var purchases: Purchases
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            IconRow(title: L.t("purchase.restore"), subtitle: L.t("purchase.restoreNote"),
                    symbol: "arrow.counterclockwise", color: Theme.apricot, id: "restorePurchase") {
                Task { await purchases.restore(accept: model.accept, restoreLegacy: model.restoreLegacy) }
            }.disabled(purchases.busy)
            if purchases.busy { ProgressView().padding(10) }
            if let notice = purchases.notice { Text(notice).toneNote().padding(12) }
            if let problem = purchases.problem { ErrorNote(text: problem).padding(10) }
        }
    }
}

struct HelpScreen: View {
    let close: () -> Void
    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: L.t("settings.help")) {
                HeaderButton(icon: "xmark", title: L.t("nav.close"), id: "closeHelp", action: close)
            }
            PageScroll {
                VStack(alignment: .leading, spacing: 12) {
                    Label(L.t("home.local"), systemImage: "checkmark.shield").font(.headline)
                    Text(L.t("help.privacy")).toneNote()
                    Label(L.t("save.title"), systemImage: "photo.badge.checkmark").font(.headline)
                    Text(L.t("help.save")).toneNote()
                    Text(L.t("edit.sdr")).toneNote()
                }.padding(15).toneCard()
            }
        }
    }
}

