import SwiftUI

/// 全站统一下拉刷新状态（与首页同一套）：阻尼 0.5、上限 72pt、阈值 pullDistance ≥ 44 或手指位移 ≥ 100pt。
/// 各页面共享同一份手势、阈值、文案、动画与内容让位逻辑，不再各页自建。
@MainActor
@Observable
final class PullRefreshState {
    static let minimumDistance: CGFloat = 24
    static let triggerDistance: CGFloat = 44
    static let triggerTranslation: CGFloat = 100
    static let maxDampedDistance: CGFloat = 72
    static let refreshingInset: CGFloat = 30

    var pullDistance: CGFloat = 0
    var isPullRefreshing = false
    var pullEligible = false
    var pullRejected = false
    var isScrolledAtTop = true
    /// 刷新代次：切走页面（reset）或发起新一轮刷新时递增，使在途旧刷新任务失效，避免旧任务回来清掉新状态
    var refreshGeneration: Int = 0

    var readyToRelease: Bool { pullDistance >= Self.triggerDistance }
    var hintVisible: Bool { isPullRefreshing || pullDistance > 8 }
    /// 提示行高：刷新中 30pt，下拉时 min(pullDistance * 0.5, 30)
    var hintRowHeight: CGFloat { isPullRefreshing ? Self.refreshingInset : min(pullDistance * 0.5, Self.refreshingInset) }
    /// 首页口径的内容额外顶留白：刷新中 30pt，下拉时 pullDistance * 0.5
    var contentInset: CGFloat { isPullRefreshing ? Self.refreshingInset : pullDistance * 0.5 }
    /// 系统导航栏/弹层用 safeAreaInset 占位 hintRowHeight 后，内容还需补足的额外留白，
    /// 使总让位等于 contentInset（首页同款位移）。
    var safeAreaExtraInset: CGFloat { max(0, contentInset - hintRowHeight) }

    func reset() {
        refreshGeneration &+= 1
        pullDistance = 0
        isPullRefreshing = false
        pullEligible = false
        pullRejected = false
        // 保留 isScrolledAtTop 当前值：切回保留滚动位置的页面时若 onScrollGeometryChange 尚未回调，
        // 不能把非顶部误判为顶部而允许下拉刷新
    }
}

/// 提示行位置模式：
/// - `headerOverlay`：自定义悬浮顶栏页（首页/动态/稍后再看），页面在顶栏 overlay VStack 中把 `PullRefreshHint` 放在顶栏下方；
/// - `safeAreaTop`：系统导航栏页或 sheet 弹层，由 modifier 用 `safeAreaInset(edge: .top)` 把提示钉在导航栏下方独立占位。
enum PullRefreshPlacement {
    case headerOverlay
    case safeAreaTop
}

/// 共享下拉提示行：与首页完全一致（箭头旋转 / 内联小菊花 / 文案 / caption2 + secondary / 高度裁剪 / fade 动画）
struct PullRefreshHint: View {
    let state: PullRefreshState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 6) {
            if state.isPullRefreshing {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: "arrow.down")
                    .font(.caption.weight(.semibold))
                    .rotationEffect(.degrees(state.readyToRelease ? 180 : 0))
            }
            Text(state.isPullRefreshing ? "正在刷新…" : (state.readyToRelease ? "松开刷新" : "下拉刷新"))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("pull-refresh-hint-text")
        }
        .frame(height: state.hintRowHeight)
        .clipped()
        .animation(reduceMotion ? nil : MotionToken.fade, value: state.isPullRefreshing)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pull-refresh-hint")
        .allowsHitTesting(false)
    }
}

private struct PullRefreshPlacementModifier: ViewModifier {
    let state: PullRefreshState
    let placement: PullRefreshPlacement

    @ViewBuilder
    func body(content: Content) -> some View {
        switch placement {
        case .headerOverlay:
            content
        case .safeAreaTop:
            content.safeAreaInset(edge: .top, spacing: 0) {
                if state.hintVisible {
                    // 4pt 顶内边距：保证提示行（含小行高时被裁剪的文字）严格落在导航栏/弹层标题栏下方
                    PullRefreshHint(state: state)
                        .padding(.top, 4)
                }
            }
        }
    }
}

private struct PullRefreshModifier: ViewModifier {
    let state: PullRefreshState
    let placement: PullRefreshPlacement
    let onScrollOffset: ((CGFloat) -> Void)?
    let onRefresh: @MainActor () async -> Void

    func body(content: Content) -> some View {
        content
            // 与首页完全一致的下拉刷新手势：纵向主导、顶部手势锁存、阻尼 0.5、上限 72pt、阈值 44/100
            .simultaneousGesture(
                DragGesture(minimumDistance: PullRefreshState.minimumDistance)
                    .onChanged { value in
                        guard value.translation.height > 0,
                              value.translation.height > abs(value.translation.width) * 1.5 else { return }
                        if !state.pullEligible, !state.pullRejected {
                            if state.isScrolledAtTop { state.pullEligible = true } else { state.pullRejected = true }
                        }
                        guard state.pullEligible else { return }
                        state.pullDistance = min(value.translation.height * 0.5, PullRefreshState.maxDampedDistance)
                    }
                    .onEnded { value in
                        let shouldRefresh = state.pullEligible
                            && value.translation.height > 0
                            && value.translation.height > abs(value.translation.width) * 1.5
                            && (state.pullDistance >= PullRefreshState.triggerDistance || value.translation.height >= PullRefreshState.triggerTranslation)
                        state.pullDistance = 0
                        state.pullEligible = false
                        state.pullRejected = false
                        guard shouldRefresh, !state.isPullRefreshing else { return }
                        state.refreshGeneration &+= 1
                        let generation = state.refreshGeneration
                        state.isPullRefreshing = true
                        Task { @MainActor in
                            await onRefresh()
                            // 仅在代次未变时复位：切走页面或新一轮刷新后旧任务不得改动新状态
                            if state.refreshGeneration == generation {
                                state.isPullRefreshing = false
                            }
                        }
                    }
            )
            .onScrollGeometryChange(for: CGFloat.self) { geo in
                geo.contentOffset.y + geo.contentInsets.top
            } action: { _, offset in
                state.isScrolledAtTop = offset <= 2
                onScrollOffset?(offset)
            }
            .modifier(PullRefreshPlacementModifier(state: state, placement: placement))
            .onDisappear { state.reset() }
    }
}

extension View {
    /// 全站统一下拉刷新入口。页面原有刷新闭包语义通过 `onRefresh` 传入，手势/阈值/文案/动画由共享实现统一负责。
    func pullToRefresh(
        state: PullRefreshState,
        placement: PullRefreshPlacement = .safeAreaTop,
        onScrollOffset: ((CGFloat) -> Void)? = nil,
        onRefresh: @escaping @MainActor () async -> Void
    ) -> some View {
        modifier(PullRefreshModifier(state: state, placement: placement, onScrollOffset: onScrollOffset, onRefresh: onRefresh))
    }
}
