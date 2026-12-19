import SwiftUI

enum GlassShape {
    case capsule
    case rounded
    case circle
}

extension View {
    /// 全 App 统一的液态玻璃入口，跟随设置里的玻璃样式与主题色实时变化
    @ViewBuilder
    func appGlass(_ shape: GlassShape = .capsule) -> some View {
        switch shape {
        case .capsule:
            self.glassEffect(SettingsStore.shared.currentGlass(), in: Capsule())
        case .rounded:
            self.glassEffect(
                SettingsStore.shared.currentGlass(),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
        case .circle:
            self.glassEffect(SettingsStore.shared.currentGlass(), in: Circle())
        }
    }
}

struct GlassCard<Content: View>: View {
    let cornerRadius: CGFloat
    let content: Content

    init(cornerRadius: CGFloat = 18, @ViewBuilder content: () -> Content) {
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    var body: some View {
        content.glassEffect(
            SettingsStore.shared.currentGlass(),
            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        )
    }
}

struct SegmentedPills<T: Hashable & Identifiable>: View {
    let items: [T]
    let label: (T) -> String
    @Binding var selection: T

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(items) { item in
                    Button {
                        withAnimation(.snappy) { selection = item }
                    } label: {
                        Text(label(item))
                            .font(.subheadline.weight(selection == item ? .semibold : .regular))
                            .foregroundStyle(selection == item ? SettingsStore.shared.accent.color : .primary)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 9)
                    }
                    .buttonStyle(.plain)
                    .appGlass(.capsule)
                }
            }
            .padding(.horizontal, 4)
        }
        .scrollClipDisabled()
    }
}

struct CoverImage: View {
    let url: String
    var cornerRadius: CGFloat = 12

    var body: some View {
        Group {
            if let link = URL(string: url), !url.isEmpty {
                AsyncImage(url: link) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private var placeholder: some View {
        LinearGradient(
            colors: [SettingsStore.shared.accent.color.opacity(0.55), .purple.opacity(0.35)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        .overlay(Image(systemName: "play.rectangle.fill").font(.title).foregroundStyle(.white.opacity(0.7)))
    }
}

struct AsyncAvatar: View {
    let url: String
    let size: CGFloat
    var symbol: String = "person.crop.circle.fill"

    var body: some View {
        Group {
            if let link = URL(string: url), !url.isEmpty {
                AsyncImage(url: link) { phase in
                    switch phase {
                    case .success(let image): image.resizable().scaledToFill()
                    default: fallback
                    }
                }
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }

    private var fallback: some View {
        ZStack {
            SettingsStore.shared.accent.color.opacity(0.25)
            Image(systemName: symbol).foregroundStyle(SettingsStore.shared.accent.color)
        }
    }
}

struct SectionHeader: View {
    let title: String
    var body: some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 4)
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 38)).foregroundStyle(.secondary)
            Text(title).font(.headline)
            Text(message).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(40)
        .frame(maxWidth: .infinity)
    }
}

struct PillLabel: View {
    let text: String
    let symbol: String?

    init(_ text: String, symbol: String? = nil) {
        self.text = text
        self.symbol = symbol
    }

    var body: some View {
        HStack(spacing: 4) {
            if let symbol { Image(systemName: symbol) }
            Text(text)
        }
        .font(.caption2.weight(.medium))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.ultraThinMaterial, in: Capsule())
    }
}
