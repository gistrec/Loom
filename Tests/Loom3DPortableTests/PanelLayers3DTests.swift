@testable import Loom3D
import LoomCompiler
@testable import LoomCore
import LoomSIMD
import XCTest

final class PanelLayers3DTests: XCTestCase {
    private let side = 100
    private var driver = SceneDriver3D(trust: .app)
    private var shown: LoomRuntime?

    private func panel(_ mode: String, _ look: String = "", _ arguments: String = "") -> String {
        "Panel3D(\(mode), width: 2\(arguments)) { Rect() }.frame(width: 100, height: 100)\(look)"
    }

    private func draw(_ nodes: String, background: String = "#000000", camera: String = ".ortho(size: 4, position: [0, 0, 10], target: [0, 0, 0])", _ texels: [SIMD4<UInt8>] = [SIMD4(255, 0, 0, 255)], width: Int = 1) throws {
        driver = SceneDriver3D(trust: .app)
        let runtime = LoomRuntime(document: try LoomCompiler.compile("Scene3D(camera: \(camera), background: \"\(background)\") { \(nodes) }.frame(width: 100, height: 100)"), trust: .app)
        shown = runtime
        _ = runtime.flush()
        let scene = try XCTUnwrap(runtime.root.kind == .scene3D ? runtime.root : runtime.root.children.first { $0.kind == .scene3D })
        scene.frame = CGRect(x: 0, y: 0, width: side, height: side)
        scene.forEachDescendant { if $0.style.panel3d != .null { $0.frame = CGRect(x: 0, y: 0, width: 100, height: 100) } }
        driver.holdsPanels = true
        driver.sync(scene)
        let height = texels.count / width
        for view in driver.panelViews(backing: 1) {
            driver.show(PanelPicture3D(width: width, height: height, extent: CGSize(width: width, height: height), texels: texels), for: view.element)
        }
        XCTAssertTrue(driver.draw(width: side, height: side))
    }

    private func pixel(_ x: Int, _ y: Int) -> [Int] { driver.pixels[(y * side + x) * 4..<(y * side + x) * 4 + 4].map(Int.init) }

    private let colors = [SIMD4<UInt8>(255, 0, 0, 255), SIMD4(0, 255, 0, 255), SIMD4(0, 0, 255, 255), SIMD4(128, 0, 0, 128)]

    func testAPanelIsDrawnAtItsWidthTheRightWayUpWithoutLightFogAndTint() throws {
        try draw("Light(.ambient, intensity: 0); " + panel(".layers", ".material(.unlit(\"#0000ff\"))"), background: "#ffffff", colors, width: 2)
        XCTAssertEqual([pixel(28, 28), pixel(71, 28), pixel(28, 71), pixel(71, 71)], [[255, 0, 0, 255], [0, 255, 0, 255], [0, 0, 255, 255], [255, 127, 127, 255]])
        XCTAssertEqual([pixel(24, 50), pixel(75, 50), pixel(50, 24), pixel(50, 75)], Array(repeating: [255, 255, 255, 255], count: 4))
    }

    func testATurnedPanelCoversThePixelsOfATexturePanel() throws {
        let look = ".position([0.3, 0.2, 0]).rotation([20, 50, 10])", camera = ".perspective(fov: 50, position: [1, 1, 4], target: [0, 0, 0])"
        try draw(panel(".texture", look + ".material(.unlit)"), camera: camera, Array(colors.prefix(2)), width: 2)
        let texture = driver.pixels
        try draw(panel(".layers", look), camera: camera, Array(colors.prefix(2)), width: 2)
        let inside = stride(from: 0, to: texture.count, by: 4).filter { Int(texture[$0]) + Int(texture[$0 + 1]) >= 254 }
        XCTAssertGreaterThan(inside.count, 800)
        for at in inside { for c in 0..<2 { XCTAssertEqual(Int(driver.pixels[at + c]), Int(texture[at + c]), accuracy: 6) } }
        func ink(_ pixels: [UInt8]) -> Int { stride(from: 0, to: pixels.count, by: 4).reduce(0) { $0 + Int(pixels[$1]) + Int(pixels[$1 + 1]) } }
        XCTAssertEqual(Double(ink(driver.pixels)) / Double(ink(texture)), 1, accuracy: 0.01)
        XCTAssertGreaterThan(stride(from: 0, to: texture.count, by: 4).count { (1..<200).contains(Int(driver.pixels[$0]) + Int(driver.pixels[$0 + 1])) }, 20)
    }

    func testAPanelUnderTheSceneIsOverItsBackground() throws {
        let box = "; Mesh(.box).size([1, 1, 0.2]).position([0, 0, 1]).material(.unlit(\"#00ff00\"))"
        for (background, outside, thin) in [("#0000ff", [0, 0, 255, 255], [128, 0, 127, 255]), ("#00000000", [0, 0, 0, 0], [128, 0, 0, 128])] {
            try draw(panel(".layers", "", ", depth: .back") + box, background: background, [SIMD4(255, 0, 0, 255), SIMD4(128, 0, 0, 128)], width: 2)
            XCTAssertEqual([pixel(10, 50), pixel(28, 50), pixel(71, 50), pixel(50, 50)], [outside, [255, 0, 0, 255], thin, [0, 255, 0, 255]])
        }
    }

    func testPanelsOnTheSameSideAreInTheOrderOfTheirDistance() throws {
        for depth in [".front", ".back"] {
            func hits(_ near: String, _ far: String) throws -> [String] {
                try draw(near + "; " + far)
                return driver.panelHits(at: CGPoint(x: 55, y: 50)).map(\.element.style.id)
            }
            let near = panel(".layers", ".position([0.5, 0, 1]).id(\"near\")", ", depth: \(depth)"), far = panel(".layers", ".id(\"far\")", ", depth: \(depth)")
            for order in [(near, far), (far, near)] { XCTAssertEqual(try hits(order.0, order.1), depth == ".back" ? [] : ["near", "far"]) }
            XCTAssertEqual(driver.panelLayers().map { Double($0.projection.project(.zero)?.point.x ?? 0).rounded() }, [25, 38])
        }
    }

    func testLayersPanelsTakeNothingFromTheMemoryOfTexturePanels() throws {
        func scale(_ nodes: String) throws -> CGFloat {
            let runtime = LoomRuntime(document: try LoomCompiler.compile("Scene3D(camera: .ortho(size: 4)) { \(nodes) }.frame(width: 100, height: 100)"), trust: .untrusted)
            shown = runtime
            _ = runtime.flush()
            let scene = try XCTUnwrap(runtime.root.kind == .scene3D ? runtime.root : runtime.root.children.first)
            scene.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
            scene.forEachDescendant { if $0.style.panel3d != .null { $0.frame = CGRect(x: 0, y: 0, width: 1000, height: 1000) } }
            driver = SceneDriver3D(trust: .untrusted)
            driver.holdsPanels = true
            driver.sync(scene)
            return try XCTUnwrap(driver.panelViews(backing: 2).first { $0.element.style.id == "texture" }).scale
        }
        let texture = panel(".texture", ".id(\"texture\")")
        XCTAssertEqual(try scale(texture + "; " + panel(".layers")), try scale(texture))
    }

    func testAPanelThatIsHiddenOrBehindTheCameraHasNoPlace() throws {
        let near = ".perspective(fov: 50, position: [0, 0, 0.9], target: [0, 0, 0])"
        for (look, isShown) in [("", true), (".rotation([0, 70, 0])", false), (".visible(false)", false)] {
            try draw(panel(".layers", look), camera: near)
            let element = try XCTUnwrap(driver.scene.panels.first?.element)
            XCTAssertEqual(driver.panelProjection(of: element) != nil, isShown, look)
            XCTAssertEqual(driver.panelHits(at: CGPoint(x: 50, y: 50)).count, isShown ? 1 : 0, look)
            XCTAssertEqual(pixel(50, 50), isShown ? [255, 0, 0, 255] : [0, 0, 0, 255], look)
        }
    }
}
