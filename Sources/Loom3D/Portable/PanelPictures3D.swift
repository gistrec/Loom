import Foundation
import LoomCore
import LoomSIMD

public struct PanelView3D {
    public let element: Element
    public let scale: CGFloat
}

public struct PanelHit3D {
    public let element: Element
    public let point: CGPoint
}

final class PanelPictures3D {
    private var pictures: [ObjectIdentifier: PanelPicture3D] = [:]

    var bytes: Int { pictures.values.reduce(0) { $0 + $1.texels.count * 4 } }

    func release() { pictures = [:] }

    func show(_ picture: PanelPicture3D?, for element: Element) -> Bool {
        let id = ObjectIdentifier(element), changes = picture != nil || pictures[id] != nil
        pictures[id] = picture
        return changes
    }

    func picture(of element: Element) -> PanelPicture3D? { pictures[ObjectIdentifier(element)] }

    func keep(_ elements: [Element]) {
        guard !pictures.isEmpty else { return }
        let live = Set(elements.map(ObjectIdentifier.init))
        if pictures.keys.contains(where: { !live.contains($0) }) { pictures = pictures.filter { live.contains($0.key) } }
    }

    func quads(_ scene: Scene3DModel) -> [PanelQuad3D] {
        guard !pictures.isEmpty else { return [] }
        return PanelTexture3D.shown(in: scene).compactMap { node in
            guard let element = node.element, let picture = pictures[ObjectIdentifier(element)] else { return nil }
            return PanelQuad3D(node: node, world: PanelTexture3D.world(node, size: element.frame.size), bevel: PanelTexture3D.bevel(node, width: element.frame.width), picture: picture)
        }
    }
}

extension SceneDriver3D {
    public func panelViews(backing: CGFloat) -> [PanelView3D] {
        guard let panels else { return [] }
        guard !scene.panels.isEmpty else {
            panels.keep([])
            return []
        }
        updateWorld()
        let views = [PanelTexture3D.shown(in: scene), scene.panels.filter { $0.panelMode == 0 && $0.shown }].flatMap { nodes in
            let shown = nodes.compactMap(\.element)
            var budget = PanelBudget3D(scene.trust, backing: backing, sizes: shown.map(\.frame.size))
            let drawn = shown.filter { $0.frame.width >= 1 && $0.frame.height >= 1 && budget.take($0.frame.size) != nil }
            return drawn.map { PanelView3D(element: $0, scale: budget.scale) }
        }
        panels.keep(views.map(\.element))
        return views
    }

    public func show(_ picture: PanelPicture3D?, for element: Element) {
        if panels?.show(picture, for: element) == true { needsDraw = true }
    }

    private func projection(of node: Node3D, _ element: Element) -> PanelProjection3D {
        PanelProjection3D(PanelPlacement.panelMatrix(size: viewport, panelWidth: node.panelWidth, frame: element.frame, viewProj: view.viewProj, world: node.world), frame: element.frame)
    }

    private func placement(of node: Node3D, _ element: Element, behindMeshes: Bool = true) -> PanelPlacement {
        PanelPlacement(size: viewport, panelWidth: node.panelWidth, frame: element.frame, viewProj: view.viewProj, world: node.world, centre: node.worldPosition, eye: view.eye,
                       shown: node.shown, panelDepth: node.panelDepth, panelMode: node.panelMode) { behindMeshes && scene.panelOccluded($0, distance: $1, eye: view.eye) }
    }

    private func layerPanels() -> [(Element, PanelPlacement)] {
        var layers: [(Element, PanelPlacement)] = []
        for node in scene.panels where node.panelMode == 0 && node.shown {
            guard let element = node.element else { continue }
            let placement = placement(of: node, element)
            if placement.visible { layers.append((element, placement)) }
        }
        PanelPlacement.sortByDepth(&layers)
        return layers
    }

    func panelLayers() -> [PanelLayer3D] {
        guard let panels, scene.panels.contains(where: { $0.panelMode == 0 }) else { return [] }
        return layerPanels().compactMap { element, placement in
            panels.picture(of: element).map {
                PanelLayer3D(picture: $0, projection: PanelProjection3D(placement.matrix, frame: element.frame), size: element.frame.size, behind: placement.behind)
            }
        }
    }

    public func panelProjection(of element: Element) -> PanelProjection3D? {
        guard panels != nil, let node = scene.panelNodes[ObjectIdentifier(element)], node.element === element,
              node.panelMode == 1 || placement(of: node, element, behindMeshes: false).visible else { return nil }
        return projection(of: node, element)
    }

    public func panelHits(at point: CGPoint) -> [PanelHit3D] {
        guard panels != nil, !scene.panels.isEmpty else { return [] }
        var hits: [(hit: PanelHit3D, depth: Double)] = []
        for node in PanelTexture3D.shown(in: scene) {
            guard let element = node.element else { continue }
            let projection = projection(of: node, element)
            guard let local = projection.unproject(point), CGRect(origin: .zero, size: element.frame.size).contains(local) else { continue }
            if placement(of: node, element).hittable { hits.append((PanelHit3D(element: element, point: local), projection.depth(at: local))) }
        }
        let layers = layerPanels().reversed().compactMap { element, placement -> PanelHit3D? in
            guard placement.hittable, let local = PanelProjection3D(placement.matrix, frame: element.frame).unproject(point),
                  CGRect(origin: .zero, size: element.frame.size).contains(local) else { return nil }
            return PanelHit3D(element: element, point: local)
        }
        return layers + hits.sorted { $0.depth < $1.depth }.map(\.hit)
    }

    public func letsPointerThrough(_ element: Element) -> Bool { scene.panelNodes[ObjectIdentifier(element)]?.hoverable == false }
}
