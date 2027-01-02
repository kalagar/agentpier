import SwiftUI

// Graphics from foobar's Brand Book 2.0.

/// The four-pointed "foostar" glyph.
struct FooStar: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let dx = rect.width * 0.08, dy = rect.height * 0.08
        var path = Path()
        path.move(to: CGPoint(x: c.x, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: c.y), control: CGPoint(x: c.x + dx, y: c.y - dy))
        path.addQuadCurve(to: CGPoint(x: c.x, y: rect.maxY), control: CGPoint(x: c.x + dx, y: c.y + dy))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: c.y), control: CGPoint(x: c.x - dx, y: c.y + dy))
        path.addQuadCurve(to: CGPoint(x: c.x, y: rect.minY), control: CGPoint(x: c.x - dx, y: c.y - dy))
        return path
    }
}

/// The brand's star pattern, fading out from the middle.
struct FooPattern: View {
    var body: some View {
        Canvas { context, size in
            let star = FooStar().path(in: CGRect(x: 0, y: 0, width: 9, height: 9))
            for x in stride(from: 12.0, to: size.width, by: 30) {
                for y in stride(from: 12.0, to: size.height, by: 30) {
                    context.fill(star.offsetBy(dx: x, dy: y), with: .color(Theme.neonPink))
                }
            }
        }
        // Faint in the middle, where the text is.
        .mask(EllipticalGradient(colors: [.black.opacity(0.04), .black.opacity(0.35)]))
        .accessibilityHidden(true)
    }
}

/// The "foobot" of the brand's iconography, drawn on the book's own measures.
struct FooBot: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 360, y: size.width / 360)
            context.translateBy(x: -1015, y: -272)
            func wing(_ from: CGPoint, _ to: CGPoint) -> Path {
                var path = Path()
                path.move(to: from)
                path.addQuadCurve(to: to, control: CGPoint(x: from.x + 10, y: to.y))
                path.addQuadCurve(to: from, control: CGPoint(x: to.x - 10, y: from.y))
                return path
            }
            func half(_ center: CGPoint, _ radius: CGFloat, _ from: Double, _ to: Double, clockwise: Bool) -> Path {
                var path = Path()
                path.addArc(center: center, radius: radius, startAngle: .degrees(from), endAngle: .degrees(to), clockwise: clockwise)
                path.closeSubpath()
                return path
            }
            func circle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
            }
            context.fill(wing(CGPoint(x: 1185, y: 392), CGPoint(x: 1337, y: 273)), with: .color(Theme.neonBlue.opacity(0.7)))
            context.fill(half(CGPoint(x: 1139, y: 411), 105, 164, -18, clockwise: true), with: .color(Theme.neonPink))
            context.fill(wing(CGPoint(x: 1220, y: 418), CGPoint(x: 1374, y: 282)), with: .color(Theme.neonBlue))
            context.fill(circle(1067, 392, 39), with: .color(Theme.Palette.eye))
            context.fill(circle(1050, 401, 17), with: .color(.black))
            context.fill(half(CGPoint(x: 1073, y: 355), 59, 190, 370, clockwise: false), with: .color(Theme.neonBlue))
        }
        .aspectRatio(360 / 245, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
