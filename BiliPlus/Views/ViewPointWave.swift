import SwiftUI

/// 高能进度条波峰：把每个看点片段 [from, to] 画成一个平滑波峰，基线在进度条轨道上；
/// 高能区用半透明粉色填充，轮廓用细线勾勒；无看点时不绘制。
struct ViewPointWave: View {
    let points: [ViewPoint]
    let duration: Double
    /// 波峰高度占视图高度的比例（其余留给基线下方）
    var peakFraction: CGFloat = 0.92

    /// B 站粉 #FB7299
    private let pink = Color(red: 0.984, green: 0.447, blue: 0.600)

    var body: some View {
        let shape = ViewPointWaveShape(points: points, duration: duration, peakFraction: peakFraction)
        ZStack {
            shape
                .fill(pink.opacity(0.28))
            shape
                .stroke(pink.opacity(0.9), style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 波峰路径：每段看点从基线平滑升到中点峰值再降回基线；相邻片段之间自动回落到基线形成波谷。
struct ViewPointWaveShape: Shape {
    let points: [ViewPoint]
    let duration: Double
    var peakFraction: CGFloat = 0.92

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let total = max(duration, 1)
        let baseline = rect.maxY
        let peak = rect.height * peakFraction
        path.move(to: CGPoint(x: rect.minX, y: baseline))
        let sorted = points.sorted { $0.from < $1.from }
        for vp in sorted {
            let startRatio = min(max(vp.from / total, 0), 1)
            let endRatio = min(max(vp.to / total, 0), 1)
            guard endRatio > startRatio else { continue }
            let x0 = rect.minX + rect.width * CGFloat(startRatio)
            let x1 = rect.minX + rect.width * CGFloat(endRatio)
            let width = x1 - x0
            let mid = (x0 + x1) / 2
            path.addLine(to: CGPoint(x: x0, y: baseline))
            // 左侧上升：控制点靠近波峰两侧，得到圆润的峰顶与平滑的坡面
            path.addCurve(
                to: CGPoint(x: mid, y: baseline - peak),
                control1: CGPoint(x: x0 + width * 0.28, y: baseline - peak * 0.15),
                control2: CGPoint(x: x0 + width * 0.36, y: baseline - peak)
            )
            // 右侧下降
            path.addCurve(
                to: CGPoint(x: x1, y: baseline),
                control1: CGPoint(x: x1 - width * 0.36, y: baseline - peak),
                control2: CGPoint(x: x1 - width * 0.28, y: baseline - peak * 0.15)
            )
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: baseline))
        path.closeSubpath()
        return path
    }
}
