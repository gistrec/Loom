import Foundation

struct ElementPlace {
    let affine: Affine
    var project: ((CGPoint) -> CGPoint?)?

    func then(_ t: Affine) -> ElementPlace {
        ElementPlace(affine: affine.then(t), project: project.map { project in { p in project(p).map { t.apply($0) } } })
    }

    func apply(_ p: CGPoint) -> CGPoint { project?(p) ?? affine.apply(p) }

    func bounds(_ r: CGRect) -> CGRect {
        guard let project else { return affine.bounds(r) }
        let corners = [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.maxX, y: r.maxY)].compactMap(project)
        let xs = corners.map(\.x), ys = corners.map(\.y)
        guard corners.count == 4, let left = xs.min(), let right = xs.max(), let top = ys.min(), let bottom = ys.max() else { return .zero }
        return CGRect(x: left, y: top, width: right - left, height: bottom - top)
    }
}
