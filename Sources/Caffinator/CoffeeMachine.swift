import SwiftUI

/// Filter coffee machine illustration: water tank, filter basket, glass carafe
/// on a hot plate. Coffee level follows the cups; drips fall while brewing.
struct CoffeeMachine: View {
    /// Carafe level from the brew session, 0 to 1.
    let fill: Double
    let brewing: Bool

    var body: some View {
        TimelineView(.animation(paused: !brewing)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                draw(into: &context, size: size, time: time)
            }
        }
        .aspectRatio(200 / 168, contentMode: .fit)
    }

    private func draw(into ctx: inout GraphicsContext, size: CGSize, time: Double) {
        // Design space is 200 x 168.
        let s = min(size.width / 200, size.height / 168)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
        func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
            CGRect(x: x * s, y: y * s, width: w * s, height: h * s)
        }
        func vertical(_ colors: [Color], _ rect: CGRect) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors: colors),
                            startPoint: CGPoint(x: rect.midX, y: rect.minY),
                            endPoint: CGPoint(x: rect.midX, y: rect.maxY))
        }
        func horizontal(_ colors: [Color], _ rect: CGRect) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors: colors),
                            startPoint: CGPoint(x: rect.minX, y: rect.midY),
                            endPoint: CGPoint(x: rect.maxX, y: rect.midY))
        }

        let steel = [Color(white: 0.97), Color(white: 0.80)]
        let steelEdge = Color.white.opacity(0.9)
        let glassEdge = Color.white.opacity(0.55)
        let coffee = [Color(red: 0.50, green: 0.29, blue: 0.14), Color(red: 0.18, green: 0.09, blue: 0.04)]

        // Soft shadow under the machine
        ctx.fill(Path(ellipseIn: r(26, 158, 150, 10)), with: .color(.black.opacity(0.25)))

        // Back column
        let columnRect = r(128, 42, 38, 112)
        let column = Path(roundedRect: columnRect, cornerRadius: 12 * s, style: .continuous)
        ctx.fill(column, with: horizontal(steel.reversed(), columnRect))

        // Power light
        let light = Path(ellipseIn: r(143, 124, 8, 8))
        if brewing {
            ctx.fill(Path(ellipseIn: r(139, 120, 16, 16)), with: .color(Brand.caramel.opacity(0.35)))
            ctx.fill(light, with: .color(Brand.caramel))
        } else {
            ctx.fill(light, with: .color(Color(white: 0.6)))
        }

        // Water tank (glass) with water inside
        let tankRect = r(34, 6, 132, 34)
        let tank = Path(roundedRect: tankRect, cornerRadius: 11 * s, style: .continuous)
        ctx.fill(tank, with: .color(.white.opacity(0.12)))
        let waterRect = r(34, 20, 132, 20)
        ctx.drawLayer { layer in
            layer.clip(to: tank)
            layer.fill(Path(waterRect), with: vertical(
                [Color(red: 0.55, green: 0.80, blue: 0.98).opacity(0.85),
                 Color(red: 0.30, green: 0.58, blue: 0.90).opacity(0.85)], waterRect))
        }
        ctx.stroke(tank, with: .color(glassEdge), lineWidth: 1.5 * s)
        // Tank lid band
        ctx.fill(Path(roundedRect: r(34, 4, 132, 8), cornerRadius: 4 * s), with: vertical(steel, r(34, 4, 132, 8)))

        // Filter basket
        var basket = Path()
        basket.move(to: p(48, 42))
        basket.addLine(to: p(122, 42))
        basket.addQuadCurve(to: p(100, 68), control: p(118, 62))
        basket.addLine(to: p(70, 68))
        basket.addQuadCurve(to: p(48, 42), control: p(52, 62))
        basket.closeSubpath()
        ctx.fill(basket, with: vertical(steel, r(48, 42, 74, 26)))
        ctx.stroke(basket, with: .color(steelEdge), lineWidth: 1 * s)
        // Spout
        ctx.fill(Path(roundedRect: r(80, 66, 10, 6), cornerRadius: 2 * s), with: .color(Color(white: 0.7)))

        // Glass carafe
        var carafe = Path()
        carafe.move(to: p(64, 92))
        carafe.addLine(to: p(106, 92))
        carafe.addQuadCurve(to: p(120, 112), control: p(120, 96))
        carafe.addLine(to: p(120, 140))
        carafe.addQuadCurve(to: p(110, 150), control: p(120, 150))
        carafe.addLine(to: p(60, 150))
        carafe.addQuadCurve(to: p(50, 140), control: p(50, 150))
        carafe.addLine(to: p(50, 112))
        carafe.addQuadCurve(to: p(64, 92), control: p(50, 96))
        carafe.closeSubpath()
        ctx.fill(carafe, with: .color(.white.opacity(0.10)))

        // Coffee inside the carafe
        let fraction = CGFloat(fill)
        if fraction > 0 {
            let height = 52 * fraction
            let coffeeRect = r(48, 150 - height, 74, height)
            ctx.drawLayer { layer in
                layer.clip(to: carafe)
                layer.fill(Path(coffeeRect), with: vertical(coffee, coffeeRect))
                // Crema line on top
                layer.fill(Path(r(48, 150 - height, 74, 2.5)), with: .color(Brand.crema.opacity(0.7)))
            }
        }
        ctx.stroke(carafe, with: .color(glassEdge), lineWidth: 1.5 * s)

        // Glass highlight
        var shine = Path()
        shine.move(to: p(57, 114))
        shine.addLine(to: p(57, 138))
        ctx.stroke(shine, with: .color(.white.opacity(0.45)),
                   style: StrokeStyle(lineWidth: 3 * s, lineCap: .round))

        // Handle
        let handle = Path(roundedRect: r(34, 106, 18, 32), cornerRadius: 8 * s, style: .continuous)
        ctx.stroke(handle, with: .color(Color(white: 0.85)), lineWidth: 4 * s)

        // Lid
        let lidRect = r(60, 86, 50, 8)
        ctx.fill(Path(roundedRect: lidRect, cornerRadius: 4 * s), with: vertical(steel, lidRect))

        // Base with hot plate
        let baseRect = r(28, 150, 144, 10)
        ctx.fill(Path(roundedRect: baseRect, cornerRadius: 5 * s, style: .continuous),
                 with: vertical(steel, baseRect))
        if brewing {
            ctx.fill(Path(roundedRect: r(54, 149, 62, 2.5), cornerRadius: 1.2 * s),
                     with: .color(Brand.caramel.opacity(0.9)))
        }

        // Drips
        if brewing {
            let period = 0.9
            for offset in [0.0, 0.5] {
                let progress = ((time / period + offset).truncatingRemainder(dividingBy: 1))
                let y = 72 + CGFloat(progress) * 8
                let drop = r(82.5, y, 5, 6.5)
                ctx.fill(Path(ellipseIn: drop), with: .color(coffee[0].opacity(1 - progress * 0.5)))
            }
        }
    }
}
