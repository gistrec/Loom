import Foundation
import LoomCore
import LoomSIMD

struct PanelLayer3D {
    private static let samplesX = SIMD4<Double>(-0.125, 0.375, -0.375, 0.125)
    private static let samplesY = SIMD4<Double>(-0.375, -0.125, 0.125, 0.375)

    let picture: PanelPicture3D
    let projection: PanelProjection3D
    let size: CGSize
    let behind: Bool

    static func draw(_ layers: [PanelLayer3D], background: SIMD4<UInt8>, into pixels: inout [UInt8], width: Int, height: Int, points: CGSize) {
        let scale = SIMD2(Double(width) / Double(points.width), Double(height) / Double(points.height))
        if layers.contains(where: \.behind) {
            for layer in layers.reversed() where layer.behind { layer.draw(into: &pixels, width: width, height: height, scale: scale) }
            fill(F4(background) / 255, behind: &pixels)
        }
        for layer in layers where !layer.behind { layer.draw(into: &pixels, width: width, height: height, scale: scale) }
    }

    private static func fill(_ color: F4, behind pixels: inout [UInt8]) {
        for at in stride(from: 0, to: pixels.count, by: 4) where pixels[at + 3] < 255 { mix(color, behind: true, into: &pixels, at) }
    }

    private static func mix(_ color: F4, behind: Bool, into pixels: inout [UInt8], _ at: Int) {
        let shown = F4(SIMD4(pixels[at], pixels[at + 1], pixels[at + 2], pixels[at + 3])) / 255
        let mixed = behind ? shown + color * (1 - shown.w) : color + shown * (1 - color.w)
        let bytes = SIMD4<UInt8>(pointwiseMin(mixed * 255 + 0.5, F4(repeating: 255)))
        (pixels[at], pixels[at + 1], pixels[at + 2], pixels[at + 3]) = (bytes.x, bytes.y, bytes.z, bytes.w)
    }

    private func draw(into pixels: inout [UInt8], width: Int, height: Int, scale: SIMD2<Double>) {
        let corners = [CGPoint.zero, CGPoint(x: size.width, y: 0), CGPoint(x: 0, y: size.height), CGPoint(x: size.width, y: size.height)].compactMap { projection.project($0)?.point }
        let xs = corners.map { min(max(Double($0.x) * scale.x, 0), Double(width)) }, ys = corners.map { min(max(Double($0.y) * scale.y, 0), Double(height)) }
        guard corners.count == 4, let left = xs.min(), let right = xs.max(), let top = ys.min(), let bottom = ys.max(), left < right, top < bottom,
              let edges = projection.edges(size, scale: scale) else { return }
        let reach = (pointwiseMax(edges.x, -edges.x) + pointwiseMax(edges.y, -edges.y)) * 0.375
        for y in Int(top)..<Int(bottom.rounded(.up)) {
            let row = edges.start + edges.y * (Double(y) + 0.5)
            for x in Int(left)..<Int(right.rounded(.up)) {
                let at = row + edges.x * (Double(x) + 0.5)
                guard all(at .> -reach) else { continue }
                var cover: Float = 1
                if any(at .< reach) {
                    cover = 0
                    for i in 0..<4 where all(at + edges.x * Self.samplesX[i] + edges.y * Self.samplesY[i] .>= 0) { cover += 0.25 }
                    if cover == 0 { continue }
                }
                let color = picture.sample(SIMD2(Float(at.x / (at.x + at.y)), Float(at.z / (at.z + at.w)))) * cover
                if color.w > 0 { Self.mix(color, behind: behind, into: &pixels, (y * width + x) * 4) }
            }
        }
    }
}
