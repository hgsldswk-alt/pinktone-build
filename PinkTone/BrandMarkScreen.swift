import SwiftUI

struct BrandMarkScreen: View {
    @ObservedObject var model: AppModel
    let close: () -> Void
    let upgrade: () -> Void
    @State private var mark = BrandMark.load()

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: L.t("brand.title")) {
                HeaderButton(icon: "xmark", title: L.t("nav.close"), id: "closeBrand", action: close)
            }
            PageScroll {
                VStack(alignment: .leading, spacing: 12) {
                    preview
                    if !model.access.pro {
                        ToneButton(title: L.t("purchase.details"), icon: "sparkles", id: "brandUpgrade", kind: .premium, action: upgrade)
                        Text(L.t("brand.proNote")).toneNote()
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(L.t("brand.enable"), isOn: $mark.enabled).accessibilityIdentifier("brandEnable")
                        TextField(L.t("brand.placeholder"), text: $mark.text)
                            .textFieldStyle(.roundedBorder).accessibilityIdentifier("brandText")
                        Picker(L.t("brand.spot"), selection: $mark.spot) {
                            ForEach(BrandMark.Spot.allCases, id: \.self) { Text(L.t("brand.spot." + $0.rawValue)).tag($0) }
                        }
                        VStack(alignment: .leading) {
                            Text(L.t("brand.opacity")).font(.subheadline)
                            Slider(value: $mark.opacity, in: 0.2...1)
                        }
                        VStack(alignment: .leading) {
                            Text(L.t("brand.size")).font(.subheadline)
                            Slider(value: $mark.size, in: 0.5...2.5)
                        }
                    }
                    .toneCard()
                    .disabled(!model.access.pro)
                    Text(L.t("brand.note")).toneNote()
                }
            }
        }
        .onChange(of: mark) { _, new in new.save() }
    }

    private var preview: some View {
        ZStack(alignment: alignment) {
            RoundedRectangle(cornerRadius: Theme.radius).fill(Theme.gradient).frame(height: 180)
            if mark.active {
                Text(mark.text).font(.system(size: 15 * mark.size, weight: .semibold))
                    .foregroundStyle(.white.opacity(mark.opacity)).shadow(radius: 1).padding(12).lineLimit(1)
            }
        }
        .accessibilityIdentifier("brandPreview")
    }

    private var alignment: Alignment {
        switch mark.spot {
        case .bottomRight: .bottomTrailing
        case .bottomLeft: .bottomLeading
        case .topRight: .topTrailing
        case .topLeft: .topLeading
        case .center: .center
        }
    }
}
