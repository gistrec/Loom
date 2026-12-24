@testable import Loom3D
import LoomCore
import LoomSIMD
import XCTest

final class SceneRestTests: XCTestCase {
    private struct Dice {
        var state: UInt64
        mutating func roll(_ sides: Int) -> Int {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Int((state >> 33) % UInt64(sides))
        }
    }

    private struct Item {
        var id: Int
        var kind: Int
        var parent: Int
        var place: [Int]
        var turn: Int
        var size: Int
        var speed: Int
        var visible = true

        init(id: Int, _ dice: inout Dice) {
            self.id = id
            kind = dice.roll(9)
            parent = dice.roll(3)
            place = (0..<3).map { _ in dice.roll(9) - 4 }
            turn = dice.roll(3) * dice.roll(360)
            size = 1 + dice.roll(4)
            speed = dice.roll(3)
        }

        var value: Value {
            .record([
                "id": .int(id), "kind": .int(kind), "parent": .int(parent), "place": .list(place.map { .double(Double($0) / 3) }),
                "turn": .int(turn), "size": .double(Double(size) / 3), "speed": .int(speed), "visible": .bool(visible)
            ])
        }
    }

    private static let source = """
    state items = []
    state lift = 0
    state linked = false
    Scene3D(camera: .perspective(position: [0, 8, 12], target: [0, 0, 0])) {
        Terrain(size: [8, 8], height: .flat(0)).position([0, lift - 20, 0]).id("land")
        Mesh(.sphere).position([lift - 2, 0, 0]).id("hero")
        if linked { Mesh(.box).position([0, 1, 0]).attach(to: "hero").id("tail") }
        for g in range(3) key g {
            Group {
                for n in filter(items, n => n.parent == g) key n.id {
                    if n.kind == 0 { Mesh(.box).position(n.place).rotation([0, n.turn, 0]).size(n.size).visible(n.visible) }
                    if n.kind == 1 { Mesh(.box).position(n.place).rotation([n.turn, 0, 0]).scale(n.size).visible(n.visible).animation(0.1) }
                    if n.kind == 2 { Mesh(.sphere).position(n.place).size(n.size).move([n.speed, 0, 0], wrap: [-3, 3]).visible(n.visible) }
                    if n.kind == 3 { Mesh(.box).position(n.place).spin([0, n.speed * 90, 0]).visible(n.visible) }
                    if n.kind == 4 { Mesh(.box).position(n.place).sway(wind: false, push: ["hero"], radius: 1.5).visible(n.visible) }
                    if n.kind == 5 { Mesh(.box).position(n.place).size(n.size).body3d(.dynamic).visible(n.visible) }
                    if n.kind == 6 { Mesh(.box).position(n.place).rotation([0, n.turn, 0]).size(n.size).body3d(.static).visible(n.visible) }
                    if n.kind == 7 {
                        Group {
                            Mesh(.cylinder).position([0, n.size, 0])
                            Group { Mesh(.sphere).position([n.turn / 90, 0, 0]) }.scale(n.size)
                        }.position(n.place).visible(n.visible)
                    }
                    if n.kind == 8 { Model("rig.glb") { Mesh(.box).size(n.size).attach("head") }.play("walk").position(n.place).visible(n.visible) }
                }
            }.position([g * 3, g == 1 ? lift : 0, 0]).rotation([0, g * 30, 0]).visible(g != 2 || lift < 4)
        }
    }.frame(height: 300)
    """

    private func stage(_ rig: Model3DAsset) throws -> SceneStage {
        let stage = try SceneStage(Self.source)
        stage.scene.modelResolver = { _, _ in rig }
        stage.finishMeshing()
        stage.scene.time = 0
        return stage
    }

    private func show(_ items: [Item], lift: Int, linked: Bool, on stage: SceneStage) throws {
        stage.runtime.set("lift", .int(lift))
        stage.runtime.set("linked", .bool(linked))
        try stage.set("items", .list(items.map(\.value)))
        if stage.scene.refreshPendingModels() { try stage.sync() }
    }

    private func bits(_ node: Node3D) -> [UInt32] {
        [node.world, node.instance, node.localMatrix].flatMap { m in
            [m.columns.0, m.columns.1, m.columns.2, m.columns.3].flatMap { c in (0..<4).map { c[$0].bitPattern } }
        } + [node.lo, node.hi].flatMap { p in (0..<3).map { p[$0].bitPattern } } + [node.shown ? 1 : 0, node.hasBounds ? 1 : 0]
    }

    func testSkippedNodesMatchAFullUpdateBitForBit() throws {
        let rig = try Model3DAsset(id: "rig.glb", payload: DemoRig3D.payload())
        var rested = 0, placed = 0
        for seed in 1...8 {
            var dice = Dice(state: UInt64(seed)), next = 14, lift = 0, linked = false, items: [Item] = []
            for id in 0..<next { items.append(Item(id: id, &dice)) }
            let live = try stage(rig), full = try stage(rig)
            for change in 0..<40 {
                let at = dice.roll(items.count)
                var reset = false
                switch dice.roll(11) {
                case 0:
                    items.append(Item(id: next, &dice))
                    next += 1
                case 1 where items.count > 6: items.remove(at: at)
                case 2: items[at].parent = dice.roll(3)
                case 3: items[at].visible.toggle()
                case 4: lift = dice.roll(6)
                case 5: linked.toggle()
                case 6: reset = true
                case 7: items[at].size = 1 + dice.roll(4)
                case 8: items[at].place[dice.roll(3)] = dice.roll(9) - 4
                case 9: items[at].speed = dice.roll(3)
                default: items.swapAt(at, dice.roll(items.count))
                }
                for (scene, stage) in [(live.scene, live), (full.scene, full)] {
                    if scene === full.scene { scene.nodes.forEach { $0.rest = .changed } }
                    try show(items, lift: lift, linked: linked, on: stage)
                    if reset { stage.physics?.reset(scene) }
                }
                for frame in 0..<5 {
                    full.scene.nodes.forEach { $0.rest = .changed }
                    live.step(1 / 30)
                    full.step(1 / 30)
                    XCTAssertEqual(live.scene.nodes.count, full.scene.nodes.count)
                    XCTAssertEqual(live.scene.moving, full.scene.moving)
                    XCTAssertEqual(live.scene.tweening, full.scene.tweening)
                    for (index, pair) in zip(live.scene.nodes, full.scene.nodes).enumerated() {
                        guard bits(pair.0) == bits(pair.1) else {
                            return XCTFail("seed \(seed), change \(change), frame \(frame), node \(index), \(pair.0.kind)")
                        }
                        if pair.0.rest == .still { rested += 1 } else { placed += 1 }
                    }
                }
            }
        }
        XCTAssertGreaterThan(rested, 1000)
        XCTAssertGreaterThan(placed, 1000)
    }

    func testOnlyMovedNodesAndTheirChildrenArePlacedAgain() throws {
        let stage = try SceneStage(nodes: """
            Mesh(.box).id("crate")
            Group { Group { Mesh(.box).id("wheel") }.id("axle") }.position([x, 0, 0]).id("cart")
            Group { Mesh(.box).id("sail") }.spin([0, 90, 0]).id("mill")
            """, states: "state x = 0")
        func moved() throws -> [String] {
            stage.step()
            return try ["crate", "cart", "axle", "wheel", "mill", "sail"].filter { try stage.node($0).rest != .still }
        }
        XCTAssertEqual(try moved().count, 6)
        XCTAssertEqual(try moved(), ["mill", "sail"])
        try stage.set("x", .int(3))
        XCTAssertEqual(try moved(), ["cart", "axle", "wheel", "mill", "sail"])
        XCTAssertEqual(try stage.node("wheel").worldPosition, F3(3, 0, 0))
        XCTAssertEqual(try moved(), ["mill", "sail"])
        let cart = try stage.node("cart"), wheel = try stage.node("wheel")
        XCTAssertTrue(cart.hasBounds)
        XCTAssertEqual(cart.lo, wheel.lo)
        XCTAssertEqual(cart.hi, wheel.hi)
    }

    func testAReturningChildFollowsAParentThatMovedWithoutIt() throws {
        let stage = try SceneStage(nodes: """
            Group { Mesh(.box).hidden(away).id("wheel") }.position([x, 0, 0]).id("cart")
            if !away { Light(.ambient) }
            """, states: "state x = 0\nstate away = false")
        stage.run(0.1)
        let cart = try stage.node("cart"), wheel = try stage.node("wheel")
        XCTAssertEqual(wheel.rest, .still)
        try stage.set("away", .bool(true))
        stage.run(0.1)
        XCTAssertNil(stage.scene.node("wheel"))
        try stage.set("x", .int(3))
        stage.run(0.1)
        XCTAssertEqual(cart.rest, .still)
        try stage.set("away", .bool(false))
        stage.run(0.1)
        XCTAssertTrue(try stage.node("wheel") === wheel)
        XCTAssertEqual(wheel.worldPosition, F3(3, 0, 0))
        XCTAssertEqual(cart.lo, wheel.lo)
    }

    func testVisibilityWrittenPastTheDocumentReachesNodesAtRest() throws {
        let stage = try SceneStage(nodes: "Mesh(.box).id(\"crate\")")
        stage.run(0.1)
        let crate = try stage.node("crate")
        XCTAssertEqual(crate.rest, .still)
        for visible in [false, true] {
            crate.visible = visible
            stage.scene.visibilityDirty = true
            stage.step()
            XCTAssertEqual(crate.hasBounds, visible)
        }
    }

    func testAChainOfAttachmentsStaysInPlace() throws {
        let stage = try SceneStage(nodes: """
            Mesh(.box).position([0, 1, 0]).attach(to: "tail").id("tip")
            Mesh(.box).position([0, 0, 1]).attach(to: "hero").id("tail")
            Mesh(.box).position([2, 0, 0]).id("hero")
            """)
        stage.step()
        let first = stage.scene.nodes.map(bits)
        for _ in 0..<3 {
            stage.step()
            XCTAssertEqual(stage.scene.nodes.map(bits), first)
        }
    }
}
