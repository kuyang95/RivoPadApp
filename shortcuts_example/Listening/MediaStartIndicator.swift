import SwiftUI

enum MediaStartKind { case radio, podcast, film }

struct MediaStartIndicator: View {
    let kind: MediaStartKind
    @Environment(\.homeColorIndex) private var homeColorIndex
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pair = LocalDocumentColorTheme.all.indices.contains(homeColorIndex) ? LocalDocumentColorTheme.all[homeColorIndex] : nil
        let ink = pair.map { UIColor(hex: UInt32($0.foregroundHex)).cgColor }
        let paper = pair.map { UIColor(hex: UInt32($0.backgroundHex)).cgColor }
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: reduceMotion)) { timeline in
            Canvas { context, size in
                let t = reduceMotion ? 0.7 : timeline.date.timeIntervalSinceReferenceDate
                let scale = min(size.width / 88, size.height / (kind == .film ? 52 : 72))
                context.translateBy(x: size.width / 2 - 44 * scale, y: size.height / 2 - 36 * scale)
                context.scaleBy(x: scale, y: scale)
                context.withCGContext { cg in
                    let art = MediaArtwork(cg: cg, ivory: ink ?? UIColor(hex: 0xF4F5EF).cgColor,
                                           mint: ink ?? UIColor(hex: 0xCCE7D3).cgColor,
                                           forest: paper ?? UIColor(hex: 0x14271E).cgColor)
                    switch kind {
                    case .radio: art.radio(t)
                    case .podcast: art.podcast(t)
                    case .film: art.film(t)
                    }
                }
            }
        }
        .aspectRatio(kind == .film ? 88.0 / 52 : 88.0 / 72, contentMode: .fit)
        .frame(maxWidth: kind == .film ? 352 : 66, maxHeight: kind == .film ? 208 : 54)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private struct MediaArtwork {
    let cg: CGContext
    let ivory: CGColor
    let mint: CGColor
    let forest: CGColor

    func line(_ x: Double, _ y: Double, _ x2: Double, _ y2: Double, _ color: CGColor, _ width: Double) {
        cg.setStrokeColor(color); cg.setLineWidth(width); cg.setLineCap(.round)
        cg.move(to: CGPoint(x: x, y: y)); cg.addLine(to: CGPoint(x: x2, y: y2)); cg.strokePath()
    }

    func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ color: CGColor) {
        cg.setFillColor(color)
        cg.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil))
        cg.fillPath()
    }

    func radio(_ t: Double) {
        cg.translateBy(x: 44, y: 51)
        for r in [22.0, 30, 38] {
            cg.setStrokeColor(r == 38 ? ivory : mint)
            cg.setAlpha(r == 38 ? 1 : 0.45 + 0.22 * cos(t * 3 - r / 8))
            cg.setLineWidth(2)
            cg.addArc(center: .zero, radius: r, startAngle: -2.95, endAngle: -0.19, clockwise: false)
            cg.strokePath()
        }
        cg.setAlpha(1)
        for i in 0...20 {
            let angle = -2.95 + Double(i) * 2.76 / 20
            let r = i.isMultiple(of: 5) ? 31.0 : 35.0
            line(r*cos(angle), r*sin(angle), 38*cos(angle), 38*sin(angle), ivory, 1.4)
        }
        let angle = Double.pi * (1.5 + 0.28 * sin(t * 1.4))
        line(0, 0, 40*cos(angle), 40*sin(angle), mint, 3)
        rect(-4, -4, 8, 8, 4, ivory)
        line(-15, 7, 15, 7, ivory, 2)
    }

    func podcast(_ t: Double) {
        cg.translateBy(x: 44, y: 25)
        line(-20, 0, -20, 7, ivory, 3); line(20, 0, 20, 7, ivory, 3)
        cg.addArc(center: CGPoint(x: 0, y: 7), radius: 20, startAngle: 0, endAngle: .pi, clockwise: false)
        cg.strokePath()
        line(0, 27, 0, 37, ivory, 3); line(-12, 38, 12, 38, ivory, 4)
        cg.rotate(by: -0.14)
        rect(-16, -21, 32, 44, 14, ivory)
        rect(-14, -19, 28, 40, 12, forest)
        for i in 0..<5 {
            let w = i == 0 || i == 4 ? 12.0 : 18.0
            let y = Double(i - 2) * 5.5
            cg.setAlpha(0.32 + 0.68 * pow(max(0, cos(t * 3.8 + Double(i)*0.48)), 2))
            rect(-w/2, y, w, 2.7, 1.35, mint)
        }
    }

    func film(_ t: Double) {
        cg.translateBy(x: 44, y: 36); cg.rotate(by: -0.13)
        let bounds = CGRect(x: -39, y: -20, width: 78, height: 40)
        cg.addPath(CGPath(roundedRect: bounds, cornerWidth: 5, cornerHeight: 5, transform: nil)); cg.clip()
        cg.setFillColor(ivory); cg.fill(bounds)
        let cycle = (t * 0.9).truncatingRemainder(dividingBy: 2)
        let p = min(1, (cycle - floor(cycle)) / 0.48)
        let shift = (floor(cycle) + p*p*(3-2*p)) * 32
        for i in -1...4 {
            let x = Double(i)*32 - shift
            rect(x-14, -13, 28, 26, 1, forest)
            let peak = i.isMultiple(of: 2) ? 5.0 : -5.0
            rect(x-peak-3, -8, 6, 6, 3, mint)
            cg.move(to: CGPoint(x: x-14, y: 13)); cg.addLine(to: CGPoint(x: x+peak, y: -1))
            cg.addLine(to: CGPoint(x: x+14, y: 13)); cg.fillPath()
            for j in 0..<4 {
                let hole = x - 16 + Double(j)*8
                rect(hole, -18, 4, 3, 0.6, forest); rect(hole, 15, 4, 3, 0.6, forest)
            }
        }
    }
}
