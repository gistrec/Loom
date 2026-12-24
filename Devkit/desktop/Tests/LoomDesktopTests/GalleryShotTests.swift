@testable import LoomDesktop
import LoomCompiler
import XCTest

final class GalleryShotTests: XCTestCase {
    override func setUp() { prepareDesktopText() }

    private func shoot(_ source: String, _ steps: [String] = []) throws {
        let screen = try Screen(document: LoomCompiler.compile(source), title: "", size: CGSize(width: 760, height: 560), state: [:])
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        XCTAssertTrue(try Desktop.run(screen, Options(["page.loom", "--size", "760x560", "--fixture", "--shot", file.path] + steps)))
    }

    func testAsciiFarm() throws {
        try shoot(Self.pAsciiFarm)
    }
    private static let pAsciiFarm = ####"""
title "ASCII farm"
// A Japanese farm diorama drawn by Metal, then turned into SF Mono glyphs every frame by Scene3D's .ascii mode
import g3d

state yaw = 38.0
state pitch = 31.0
state dist = 27.0
state dragYaw = 38.0
state dragPitch = 31.0
state night = 0.0
state goal = 0.0
state cycle = false
state ascii = true
state walk = 0.0
state clock = 0.0

func ease(a, b, t) = a + (b - a) * t
func rgb(r, g, b) = round(clamp(r, 0, 255)) * 65536 + round(clamp(g, 0, 255)) * 256 + round(clamp(b, 0, 255))
func tint(a, b, t) = rgb(ease(a[0], b[0], t), ease(a[1], b[1], t), ease(a[2], b[2], t))
func bump(v, lo, hi) = clamp((v - lo) / (hi - lo), 0, 1)
func pondDepth(x, z) = 1 - ((x + 5.2) * (x + 5.2)) / 13 - ((z - 3.2) * (z - 3.2)) / 7
func rim(x, z) = sqrt(x * x + z * z) ?? 0
func height(x, z) = 0.32 * sin(x * 0.33 + 0.7) * cos(z * 0.29) + 0.22 * sin(z * 0.51 + x * 0.17) + 3.4 * pow(bump(rim(x, z), 11, 16.5), 2) - 0.9 * clamp(pondDepth(x, z), 0, 1) - 0.25 * bump(3 - abs(x - 4.5) - abs(z + 4), 0, 3)
func ground() = map(range(73), j => map(range(73), i => height(i * 0.5 - 18, j * 0.5 - 18)))
func cam(y, p, d) = .perspective(fov: 34, position: [sin(y * 0.01745) * cos(p * 0.01745) * d, sin(p * 0.01745) * d + 0.5, cos(y * 0.01745) * cos(p * 0.01745) * d], target: [0, 0.6, 0])
func path(a) = [-5.2 + cos(a) * 4.6, 0.02, 3.2 + sin(a) * 3.4]

on tick(dt) {
    clock += dt
    walk += dt * 0.16
    if cycle { goal = (sin(clock * 0.12) + 1) / 2 }
    night = night + (goal - night) * min(1, dt * 1.6)
}

component Lantern(x, z, power) {
    Group {
        Mesh(.cylinder).size([0.62, 0.16, 0.62]).position([0, 0.08, 0]).color("#8b8478")
        Mesh(.cylinder).size([0.24, 0.62, 0.24]).position([0, 0.46, 0]).color("#9a9388")
        Mesh(.box).size([0.58, 0.1, 0.58]).position([0, 0.8, 0]).color("#8b8478")
        Mesh(.box).size([0.38, 0.34, 0.38]).position([0, 1.02, 0]).material(.unlit(tint([150, 110, 70], [255, 196, 110], 0.35 + power * 0.65))).ascii(.glow)
        Mesh(.box).size([0.82, 0.12, 0.82]).position([0, 1.25, 0]).rotation([0, 45, 0]).color("#7c766c")
        Mesh(.box).size([0.5, 0.12, 0.5]).position([0, 1.36, 0]).rotation([0, 45, 0]).color("#7c766c")
        Mesh(.sphere).size(0.16).position([0, 1.48, 0]).color("#7c766c")
        Light(.point, color: "#ff9d52", intensity: 0.3 + power * 2.2, range: 5.5).position([0, 1.05, 0])
    }.position([x, height(x, z), z])
}

component Maple(x, z, s, leaf, dark) {
    Group {
        Mesh(.cylinder).size([0.22 * s, 1.6 * s, 0.22 * s]).position([0, 0.8 * s, 0]).color("#4a3122")
        Mesh(.box).size([0.12 * s, 0.9 * s, 0.12 * s]).position([0.25 * s, 1.35 * s, 0]).rotation([0, 0, -35]).color("#4a3122")
        Mesh(.sphere).size([1.9 * s, 1.3 * s, 1.9 * s]).position([0, 2.0 * s, 0]).color(leaf).ascii(.grass)
        Mesh(.sphere).size([1.3 * s, 1.0 * s, 1.3 * s]).position([0.7 * s, 1.7 * s, 0.3 * s]).color(dark).ascii(.grass)
        Mesh(.sphere).size([1.2 * s, 0.9 * s, 1.2 * s]).position([-0.6 * s, 1.85 * s, -0.35 * s]).color(leaf).ascii(.grass)
        Mesh(.sphere).size([1.0 * s, 0.8 * s, 1.0 * s]).position([0.1 * s, 2.6 * s, 0.2 * s]).color(dark).ascii(.grass)
    }.position([x, height(x, z), z])
}

component Pine(x, z, s) {
    Group {
        Mesh(.cylinder).size([0.26 * s, 2.2 * s, 0.26 * s]).position([0, 1.1 * s, 0]).rotation([0, 0, 4]).color("#3e2a1e")
        Mesh(.cylinder).size([2.2 * s, 0.34 * s, 1.6 * s]).position([0.2 * s, 1.5 * s, 0]).color("#1d4f48").ascii(.grass)
        Mesh(.cylinder).size([1.7 * s, 0.32 * s, 1.3 * s]).position([-0.25 * s, 2.0 * s, 0.1 * s]).color("#23594f").ascii(.grass)
        Mesh(.cylinder).size([1.2 * s, 0.3 * s, 1.0 * s]).position([0.1 * s, 2.45 * s, -0.1 * s]).color("#296456").ascii(.grass)
        Mesh(.cylinder).size([0.7 * s, 0.26 * s, 0.6 * s]).position([0, 2.8 * s, 0]).color("#2e6e5c").ascii(.grass)
    }.position([x, height(x, z), z])
}

component House(lit) {
    Group {
        Mesh(.box).size([6.4, 0.5, 4.6]).position([0, 0.25, 0]).color("#6b5a48")
        Mesh(.box).size([6.8, 0.12, 5.0]).position([0, 0.56, 0]).color("#8a6a48")
        Mesh(.box).size([5.6, 2.0, 3.8]).position([0, 1.6, 0]).color("#e6d8bc")
        for i in range(5) key i {
            Mesh(.box).size([0.16, 2.1, 0.16]).position([-2.8 + i * 1.4, 1.6, 1.92]).color("#3a2a20")
            Mesh(.box).size([0.16, 2.1, 0.16]).position([-2.8 + i * 1.4, 1.6, -1.92]).color("#3a2a20")
        }
        Mesh(.box).size([5.7, 0.14, 0.14]).position([0, 2.55, 1.92]).color("#3a2a20")
        Mesh(.box).size([5.7, 0.14, 0.14]).position([0, 0.72, 1.92]).color("#3a2a20")
        for i in range(4) key i {
            Mesh(.box).size([1.1, 1.5, 0.06]).position([-2.1 + i * 1.4, 1.55, 1.93]).material(.unlit(tint([214, 190, 150], [255, 205, 120], lit))).ascii(lit > 0.3 ? .glow : .standard)
        }
        Mesh(.box).size([0.06, 1.3, 1.0]).position([2.83, 1.6, 0]).material(.unlit(tint([200, 176, 140], [255, 190, 105], lit))).ascii(lit > 0.3 ? .glow : .standard)
        Mesh(.box).size([7.6, 0.5, 3.4]).position([0, 3.35, 1.25]).rotation([38, 0, 0]).color("#c79e62")
        Mesh(.box).size([7.6, 0.5, 3.4]).position([0, 3.35, -1.25]).rotation([-38, 0, 0]).color("#b08a56")
        Mesh(.box).size([7.0, 2.2, 0.6]).position([0, 3.0, 0]).color("#9c7a4c")
        Mesh(.box).size([7.9, 0.34, 0.5]).position([0, 4.42, 0]).color("#5a4632")
        Mesh(.box).size([1.2, 1.0, 0.4]).position([-3.4, 3.7, 0]).rotation([0, 0, 0]).color("#4a3a2a")
        Mesh(.box).size([1.2, 1.0, 0.4]).position([3.4, 3.7, 0]).color("#4a3a2a")
        Mesh(.box).size([7.9, 0.12, 0.18]).position([0, 2.08, 2.55]).color("#7d5f3e")
        Light(.point, color: "#ffbf73", intensity: 0.2 + lit * 2.2, range: 6.5).position([0, 1.6, 3.0])
    }.position([4.6, 0.1, -4.2]).rotation([0, -8, 0])
}

component Torii(x, z, r) {
    Group {
        Mesh(.cylinder).size([0.32, 3.4, 0.32]).position([-1.3, 1.7, 0]).color("#c8432e")
        Mesh(.cylinder).size([0.32, 3.4, 0.32]).position([1.3, 1.7, 0]).color("#c8432e")
        Mesh(.box).size([3.4, 0.22, 0.26]).position([0, 2.75, 0]).color("#c8432e")
        Mesh(.box).size([1.9, 0.32, 0.36]).position([-1.0, 3.45, 0]).rotation([0, 0, 4]).color("#c8432e")
        Mesh(.box).size([1.9, 0.32, 0.36]).position([1.0, 3.45, 0]).rotation([0, 0, -4]).color("#c8432e")
        Mesh(.box).size([2.1, 0.16, 0.42]).position([-1.05, 3.66, 0]).rotation([0, 0, 6]).color("#24181a")
        Mesh(.box).size([2.1, 0.16, 0.42]).position([1.05, 3.66, 0]).rotation([0, 0, -6]).color("#24181a")
        Mesh(.box).size([0.2, 0.7, 0.18]).position([0, 3.05, 0]).color("#24181a")
        Mesh(.cylinder).size([0.48, 0.3, 0.48]).position([-1.3, 0.15, 0]).color("#2a2220")
        Mesh(.cylinder).size([0.48, 0.3, 0.48]).position([1.3, 0.15, 0]).color("#2a2220")
    }.position([x, height(x, z), z]).rotation([0, r, 0])
}

component Farmer(a) {
    Group {
        Mesh(.cylinder).size([0.44, 0.7, 0.36]).position([0, 1.0, 0]).color("#2e3d6b")
        Mesh(.cylinder).size([0.5, 0.18, 0.4]).position([0, 0.72, 0]).color("#24305a")
        Mesh(.box).size([0.14, 0.62, 0.14]).position([-0.12, 0.34, 0]).rotation([sin(a * 40) * 32, 0, 0]).color("#1d2238")
        Mesh(.box).size([0.14, 0.62, 0.14]).position([0.12, 0.34, 0]).rotation([0 - sin(a * 40) * 32, 0, 0]).color("#1d2238")
        Mesh(.box).size([0.11, 0.52, 0.11]).position([-0.3, 1.02, 0]).rotation([0 - sin(a * 40) * 28, 0, 8]).color("#2e3d6b")
        Mesh(.box).size([0.11, 0.52, 0.11]).position([0.3, 1.02, 0]).rotation([sin(a * 40) * 28, 0, -8]).color("#2e3d6b")
        Mesh(.sphere).size(0.3).position([0, 1.5, 0]).color("#e2b58f")
        Mesh(.cylinder).size([1.0, 0.07, 1.0]).position([0, 1.66, 0]).color("#d9b56c")
        Mesh(.cylinder).size([0.5, 0.2, 0.5]).position([0, 1.75, 0]).color("#cfa85c")
        Mesh(.box).size([0.08, 0.9, 0.08]).position([0.26, 1.2, -0.25]).rotation([30, 0, 0]).color("#6b4a2a")
    }.position([0, sin(a * 80) * 0.03, 0])
}

VStack(spacing: 10, alignment: .leading) {
    HStack(spacing: 12) {
        VStack(spacing: 2, alignment: .leading) {
            Text("ASCII farm").font(.title)
            Text("Every frame is a lit 3D scene drawn by Metal, then re-drawn as SF Mono glyphs: luminance picks the fill, edges pick | / - \\, water shimmers, grass bends in the wind, lanterns glow. Drag to orbit, scroll to zoom.").font(.caption).color(.secondary)
        }
        Spacer()
        Segments(titles: ["Golden hour", "Dusk", "Night"], selected: goal < 0.25 ? 0 : (goal < 0.75 ? 1 : 2), compact: true).frame(width: 250, height: 28).onChange { cycle = false; goal = newValue * 0.5 }.id("farm.time")
        HStack(spacing: 6) { Text("Cycle").font(.caption); Toggle(isOn: $cycle).id("farm.cycle") }
        HStack(spacing: 6) { Text("ASCII").font(.caption); Toggle(isOn: $ascii).id("farm.ascii") }
    }
    Scene3D(camera: cam(yaw, pitch, dist), background: tint([86, 64, 112], [8, 10, 26], night), fog: [34, 90], fogColor: tint([196, 150, 156], [14, 18, 40], night)) {
        Light(.ambient, color: tint([150, 130, 215], [90, 110, 190], night), intensity: ease(0.42, 0.36, night))
        Light(.directional, color: tint([255, 188, 104], [160, 182, 255], night), intensity: ease(1.55, 0.62, night), direction: [ease(-0.85, 0.35, night), ease(-0.42, -0.8, night), ease(-0.3, -0.45, night)])
        Terrain(size: [72, 72], cell: 0.5, height: .grid(ground()), style: .smooth,
                colors: [[-0.9, "#245f5a"], [-0.2, "#3f8466"], [0.25, "#62a26a"], [0.8, "#86b06e"], [2.2, "#73a07c"], [3.6, "#a8a08a"]], steep: "#6e6a5e").ascii(.grass)
        Mesh(.cylinder).size([7.6, 0.06, 5.6]).position([-5.2, -0.12, 3.2]).material(.pbr(tint([28, 96, 108], [12, 40, 62], night), roughness: 0.12, metalness: 0.15)).ascii(.water)
        for i in range(9) key i {
            Mesh(.cylinder).size([0.7 + random(i * 3, 3) * 0.12, 0.12, 0.6]).position([ease(-1.2, 3.6, i / 8) + sin(i * 1.3) * 0.25, height(ease(-1.2, 3.6, i / 8), ease(6.5, -1.4, i / 8)) + 0.04, ease(6.5, -1.4, i / 8)]).color("#a19ca6")
        }
        for r in range(4) key r {
            Mesh(.box).size([4.6, 0.14, 0.42]).position([-9.2, height(-9.2, -6.5 + r * 0.9) + 0.05, -6.5 + r * 0.9]).color("#5c3f2a")
            for c in range(9) key c {
                Mesh(.box).size([0.18, 0.42 + random(r * 17 + c, 4) * 0.06, 0.18]).position([-11.2 + c * 0.5, height(-9.2, -6.5 + r * 0.9) + 0.32, -6.5 + r * 0.9]).color(c % 3 == 0 ? "#86b35a" : "#6e9c4a").ascii(.grass)
            }
        }
        Mesh(.box).size([3.6, 0.08, 2.6]).position([-9.0, height(-9, -1.6) + 0.02, -1.6]).color("#3c6d7e").ascii(.water)
        House(lit: bump(night, 0.15, 0.7))
        Torii(x: 3.2, z: 7.6, r: -18)
        Lantern(x: 0.8, z: 2.6, power: bump(night, 0.2, 0.8))
        Lantern(x: -1.6, z: -1.2, power: bump(night, 0.25, 0.85))
        Lantern(x: 8.4, z: -0.6, power: bump(night, 0.3, 0.9))
        Maple(x: -10.5, z: 3.5, s: 1.25, leaf: "#c0283f", dark: "#8a1a32")
        Maple(x: 9.6, z: 3.8, s: 1.0, leaf: "#d8503a", dark: "#a32a35")
        Maple(x: -1.2, z: -8.8, s: 1.1, leaf: "#eaa6bc", dark: "#c27a98")
        Pine(x: 10.8, z: -9.5, s: 1.3)
        Pine(x: -6.5, z: -10.5, s: 1.15)
        Pine(x: 13.2, z: 1.0, s: 1.0)
        Group { Farmer(a: walk) }.position(path(walk)).rotation([0, 0 - walk * 57.3 + 180, 0])
        Mesh(.sphere).size(ease(1.6, 1.2, night)).position([ease(-34, 30, night), ease(4, 12, night), ease(-20, -26, night)]).material(.unlit(tint([255, 170, 90], [220, 230, 255], night))).ascii(.glow).castShadow(false)
    }.ascii(ascii, cell: [6, 10], hueShift: 0.45, stars: night * 0.06, fog: [30, 66], fogColor: tint([150, 112, 150], [10, 14, 34], night), background: tint([70, 52, 104], [6, 8, 22], night), horizon: tint([240, 188, 156], [34, 36, 74], night), glow: 0.7, vignette: 0.4, shade: 0.1)
    .frame(height: 560).cornerRadius(14).clip().id("farm.scene")
    .onDrag { if ended { dragYaw = yaw; dragPitch = pitch } else { yaw = dragYaw - dx * 0.35; pitch = clamp(dragPitch + dy * 0.25, 8, 80) } }
    .onScroll { dist = clamp(dist + dy * 0.05, 9, 44) }
}.padding(16)
"""####

    func testAudio3d() throws {
        try shoot(Self.pAudio3d)
    }
    private static let pAudio3d = ####"""
title "Audio: positional sound in 3D"
// .sound on a 3D node is a source in an AVAudioEnvironmentNode; the camera is the listener
import audio

state yaw = 0.0
state hrtf = false
state reach = 30.0
state beeps = 0
state orbiting = true

on key(code) {
    if code == "left" { yaw -= 15 }
    if code == "right" { yaw += 15 }
    if code == "space" { audio.playAt("builtin:explosion", [0, 0.5, 0], 0.9) }
}

on start { every(0.8) { beeps += 1 } }

VStack(spacing: 10, alignment: .leading) {
    VStack(spacing: 2, alignment: .leading) {
        Text("Positional sound in 3D").font(.title)
        Text("Click the scene first · ← → move the camera around (the listener) · Space explodes at the centre. The red engine orbits; the blue beacon ticks from its corner").font(.caption).color(.secondary)
    }
    Wrap(8) {
        Segments(titles: ["Panning", "HRTF"], selected: hrtf ? 1 : 0, compact: true).frame(width: 180, height: 28).onChange { hrtf = newValue == 1 }.id("pos3d.mode")
        Button(orbiting ? "Stop orbit" : "Orbit") { orbiting = !orbiting }.id("pos3d.orbit")
        Text("Range \(round(reach))").frame(width: 80)
        Slider(value: $reach, min: 5, max: 60).frame(width: 160).id("pos3d.range")
    }
    Scene3D(camera: .perspective(fov: 50, position: [sin(yaw * 0.01745) * 12, 6, cos(yaw * 0.01745) * 12], target: [0, 0, 0]), background: "#10141c") {
        Light(.ambient, intensity: 0.45)
        Light(.directional, intensity: 0.9, direction: [-0.4, -1, -0.5])
        Mesh(.plane).size([24, 1, 24]).color("#2a3142")
        Mesh(.cylinder).size([0.6, 1, 0.6]).position([0, 0.5, 0]).color("#9aa3b5")
        Group {
            Mesh(.box).size([1.2, 0.6, 0.8]).position([5, 0.4, 0]).color("#e5484d").sound("builtin:engine", loop: true, volume: 0.8, pitch: 1.1).id("engine")
        }.spin(orbiting ? [0, 40, 0] : [0, 0, 0])
        Mesh(.sphere).size([0.7, 0.7, 0.7]).position([-6, 0.35, -6]).color("#4c8bf5").sound("builtin:blip", trigger: beeps, volume: 0.9).id("beacon")
    }.frame(width: 600, height: 380).cornerRadius(14).audio(range: reach, spatial: hrtf ? "hrtf" : "panning").id("pos3d.scene")
}.padding(20)
"""####

    func testG3dLighting() throws {
        try shoot(Self.pG3dLighting)
    }
    private static let pG3dLighting = ####"""
title "Loom3D: lighting and shadows"
// One directional sun casts the shadow map; up to four point lights; hemisphere ambient; linear fog. Every value is live state
import g3d

state azimuth = 40.0
state elevation = 55.0
state sun = 0.9
state ambient = 0.35
state shadows = true
state points = true
state orbiting = true
state fog = 26.0

func dir(a, e) = [0 - cos(e * 0.01745) * sin(a * 0.01745), 0 - sin(e * 0.01745), 0 - cos(e * 0.01745) * cos(a * 0.01745)]

component Knob(title, value) {
    HStack { Text(title).font(.caption); Spacer(); Text(value).font(.caption).color(.secondary).monospaced("digits") }.frame(width: 200)
}

VStack(spacing: 12, alignment: .leading) {
    VStack(spacing: 2, alignment: .leading) {
        Text("Lighting and shadows").font(.title)
        Text("Move the sun with azimuth and elevation and watch the shadows swing · toggle the orbiting coloured point lights · fog and ambient are live too").font(.caption).color(.secondary)
    }
    HStack(spacing: 16, alignment: .top) {
        VStack(spacing: 6, alignment: .leading) {
            Knob(title: "Sun azimuth", value: "\(round(azimuth))°")
            Slider(value: $azimuth, min: -180, max: 180).frame(width: 200).id("light.azimuth")
            Knob(title: "Sun elevation", value: "\(round(elevation))°")
            Slider(value: $elevation, min: 8, max: 89).frame(width: 200).id("light.elevation")
            Knob(title: "Sun intensity", value: fixed(sun, 2))
            Slider(value: $sun, min: 0, max: 1.6).frame(width: 200).id("light.sun")
            Knob(title: "Ambient", value: fixed(ambient, 2))
            Slider(value: $ambient, min: 0, max: 1).frame(width: 200).id("light.ambient")
            Knob(title: "Fog end", value: "\(round(fog))")
            Slider(value: $fog, min: 8, max: 60).frame(width: 200).id("light.fog")
            HStack { Text("Shadows"); Spacer(); Toggle(isOn: $shadows).id("light.shadows") }.frame(width: 200)
            HStack { Text("Point lights"); Spacer(); Toggle(isOn: $points).id("light.points") }.frame(width: 200)
            HStack { Text("Orbit them"); Spacer(); Toggle(isOn: $orbiting).id("light.orbit") }.frame(width: 200)
        }
        Scene3D(camera: .perspective(fov: 45, position: [0, 6, 10], target: [0, 0.8, 0]), background: "#0f1420", fog: [6, fog], fogColor: "#0f1420", shadows: shadows) {
            Light(.ambient, intensity: ambient)
            Light(.directional, color: "#fff2dc", intensity: sun, direction: dir(azimuth, elevation))
            if points {
                Group {
                    Light(.point, color: "#ff4d6d", intensity: 2.2, range: 5).position([2.6, 1.2, 0])
                    Light(.point, color: "#4dd2ff", intensity: 2.2, range: 5).position([-2.6, 1.2, 0])
                    Light(.point, color: "#9dff4d", intensity: 2.2, range: 5).position([0, 1.2, 2.6])
                    Mesh(.sphere).size(0.18).position([2.6, 1.2, 0]).material(.unlit("#ff4d6d")).castShadow(false)
                    Mesh(.sphere).size(0.18).position([-2.6, 1.2, 0]).material(.unlit("#4dd2ff")).castShadow(false)
                    Mesh(.sphere).size(0.18).position([0, 1.2, 2.6]).material(.unlit("#9dff4d")).castShadow(false)
                }.spin(orbiting ? [0, 50, 0] : [0, 0, 0])
            }
            Mesh(.plane).size([30, 1, 30]).material(.lambert("#c9ccd6"))
            Mesh(.box).size([1, 2.4, 1]).position([-1.6, 1.2, -1]).material(.lambert("#e8e8ee"))
            Mesh(.sphere).size(1.3).position([0.6, 0.65, 0.4]).material(.pbr("#f2f2f7", roughness: 0.4))
            Mesh(.cylinder).size([0.8, 1.6, 0.8]).position([1.9, 0.8, -1.4]).material(.lambert("#e8e8ee"))
            for i in range(6) key i {
                Mesh(.box).size([0.3, 0.9 + i * 0.25, 0.3]).position([-3 + i * 1.2, (0.9 + i * 0.25) / 2, 2.4]).material(.lambert("#d6d8e0"))
            }
        }.frame(width: 400, height: 400).cornerRadius(14).clip().id("light.scene")
    }
}.padding(20)
"""####

    func testG3dMaterials() throws {
        try shoot(Self.pG3dMaterials)
    }
    private static let pG3dMaterials = ####"""
title "Loom3D: materials"
// .material(.unlit | .lambert | .pbr(roughness:, metalness:)): a grid sweeps roughness left to right and metalness bottom to top
import g3d

state hue = 25.0
state spin = true
state picked = "Click a sphere"

on tap3d(id, x, y, z) { if id != "" { picked = id } }

VStack(spacing: 12, alignment: .leading) {
    VStack(spacing: 2, alignment: .leading) {
        Text("Materials").font(.title)
        Text("PBR spheres: roughness grows to the right, metalness to the top · the front row compares unlit, lambert and PBR · drag the hue · click a sphere to read its values").font(.caption).color(.secondary)
    }
    HStack(spacing: 12) {
        Text("Hue \(round(hue))°").font(.caption).monospaced("digits")
        Slider(value: $hue, min: 0, max: 360).frame(width: 220).id("mat.hue")
        Text("Spin lights")
        Toggle(isOn: $spin).id("mat.spin")
        Spacer()
        Text(picked).font(.headline).id("mat.picked")
    }
    Scene3D(camera: .perspective(fov: 38, position: [0, 3.2, 11], target: [0, 2.1, 0]), background: "#1a1d24") {
        Light(.ambient, intensity: 0.35)
        Light(.directional, intensity: 0.9, direction: [-0.4, -0.8, -0.6])
        Group {
            Light(.point, color: "#ffffff", intensity: 1.6, range: 9).position([4, 4, 3])
            Light(.point, color: "#7fb2ff", intensity: 1.2, range: 9).position([-4, 2, 3])
        }.spin(spin ? [0, 30, 0] : [0, 0, 0])
        Mesh(.plane).size([30, 1, 30]).color("#2a2e38")
        for r in range(5) key r {
            for m in range(4) key m {
                Mesh(.sphere).size(0.85).position([-3 + r * 1.5, 1.2 + m * 1.05, -1]).material(.pbr(hsl(hue, 70, 55), roughness: 0.05 + r * 0.22, metalness: m / 3)).id("roughness \(fixed(0.05 + r * 0.22, 2)) · metalness \(fixed(m / 3, 2))")
            }
        }
        Mesh(.sphere).size(0.8).position([-1.5, 0.4, 1.2]).material(.unlit(hsl(hue, 70, 55))).id("unlit")
        Mesh(.sphere).size(0.8).position([0, 0.4, 1.2]).material(.lambert(hsl(hue, 70, 55))).id("lambert")
        Mesh(.sphere).size(0.8).position([1.5, 0.4, 1.2]).material(.pbr(hsl(hue, 70, 55), roughness: 0.25, metalness: 0.9)).id("pbr metal")
    }.frame(height: 400).fillWidth().cornerRadius(14).clip().id("mat.scene")
}.padding(20)
"""####

    func testG3dJoints() throws {
        try shoot(Self.pG3dJoints)
    }
    private static let pG3dJoints = ####"""
title "Loom3D: joints and motors"
// .joint3d(kind:) in 3D: a motorised hinge turnstile, a slider lift, a chain of ball joints, a spring and a fixed pair
import g3d

state speed = 60.0
state lift = 0.8
state kicks = 0

on key(code, down) {
    if down && (code == "left" || code == "a") { speed = max(-240, speed - 30); g3d.motor("turnstile", speed) }
    if down && (code == "right" || code == "d") { speed = min(240, speed + 30); g3d.motor("turnstile", speed) }
    if down && (code == "up" || code == "w") { lift = 1.2; g3d.motor("lift", lift) }
    if down && (code == "down" || code == "s") { lift = -1.2; g3d.motor("lift", lift) }
    if down && code == "space" { kicks += 1; g3d.push("link5", 4, 0, -3) }
    if down && code == "r" { speed = 60.0; lift = 0.8; g3d.reset() }
}

on tap3d(id, x, y, z) { if id != "" { g3d.push(id, 0, 5, 0) } }

VStack(spacing: 12, alignment: .leading) {
    VStack(spacing: 2, alignment: .leading) {
        Text("Joints and motors in 3D").font(.title)
        Text("Click the scene first · ← → change the turnstile hinge motor · ↑ ↓ drive the slider lift · Space kicks the ball-joint chain · click a body to pop it up · R resets").font(.caption).color(.secondary)
    }
    Wrap(10) {
        Text("Hinge motor \(round(speed))°/s").font(.caption).monospaced("digits")
        Slider(value: $speed, min: -240, max: 240).frame(width: 180).onChange { g3d.motor("turnstile", newValue) }.id("j3d.speed")
        Button("Lift ↑") { g3d.motor("lift", 1.2) }.id("j3d.up")
        Button("Lift ↓") { g3d.motor("lift", -1.2) }.id("j3d.down")
        Button("Kick chain") { g3d.push("link5", 4, 0, -3) }.id("j3d.kick")
        Button("Reset") { speed = 60.0; lift = 0.8; g3d.reset() }.id("j3d.reset")
    }
    Scene3D(camera: .perspective(fov: 45, position: [0, 6, 11], target: [0, 1.5, 0]), background: "#e9eef6") {
        Light(.ambient, intensity: 0.5)
        Light(.directional, intensity: 0.85, direction: [-0.4, -1, -0.5])
        Mesh(.plane).size([30, 1, 30]).color("#cdd5e2").body3d(.static, friction: 0.8)
        Mesh(.cylinder).size([0.3, 1.2, 0.3]).position([-3, 0.6, 0]).color("#6b7280").body3d(.static).id("post")
        Group {
            Mesh(.box).size([3, 0.25, 0.25]).color("#e5484d")
            Mesh(.box).size([0.25, 0.25, 3]).color("#e5484d")
        }.position([-3, 1.35, 0]).body3d(.dynamic, density: 1).joint3d(to: "post", kind: .hinge, axis: [0, 1, 0], at: [0, 0, 0], anchor: [0, 0.75, 0], motor: 60, force: 3000).id("turnstile")
        for i in range(5) key i {
            Mesh(.sphere).size(0.45).position([-3.9 + (i % 3) * 0.9, 0.25, 1.5 + floor(i / 3) * 0.9 - 2.7]).material(.pbr(hsl(i * 60, 70, 55), roughness: 0.3)).body3d(.dynamic, density: 0.5, restitution: 0.4).id("ball\(i)")
        }
        Mesh(.box).size([0.2, 4, 0.2]).position([3.4, 2, -1]).color("#6b7280").body3d(.static).id("rail")
        Mesh(.box).size([1.2, 0.2, 1.2]).position([3.4, 0.8, -0.3]).color("#4c8bf5").body3d(.dynamic, density: 3).joint3d(to: "rail", kind: .slider, axis: [0, 1, 0], lower: -0.7, upper: 1.8, motor: 0.8, force: 2000).id("lift")
        Mesh(.box).size(0.5).position([3.4, 1.2, -0.3]).color("#34c759").body3d(.dynamic).id("rider")
        Mesh(.box).size([0.4, 0.2, 0.4]).position([0.6, 4.6, -1]).color("#6b7280").body3d(.static).id("hook")
        for i in range(6) key i {
            Mesh(.sphere).size(0.32).position([0.6, 4.2 - i * 0.42, -1]).material(.pbr("#c0c4cc", roughness: 0.3, metalness: 0.8)).body3d(.dynamic, density: 2).joint3d(to: i == 0 ? "hook" : "link\(i - 1)", kind: .ball, at: [0, 0.21, 0], anchor: i == 0 ? [0, -0.1, 0] : [0, -0.21, 0]).id("link\(i)")
        }
        Mesh(.box).size(0.6).position([0.6, 2.2, 1.4]).color("#ff9f43").body3d(.dynamic).joint3d(kind: .spring, anchor: [0.6, 3.4, 1.4], hertz: 3, damping: 0.05).id("spring")
        Mesh(.box).size([0.8, 0.4, 0.4]).position([-1, 0.2, 2.2]).color("#a259ff").body3d(.dynamic).id("fixedA")
        Mesh(.sphere).size(0.5).position([-0.4, 0.25, 2.2]).color("#a259ff").body3d(.dynamic).joint3d(to: "fixedA", kind: .fixed).id("fixedB")
    }.frame(height: 400).fillWidth().cornerRadius(14).clip().id("j3d.scene")
}.padding(20)
"""####

    func testG3dPicking() throws {
        try shoot(Self.pG3dPicking)
    }
    private static let pG3dPicking = ####"""
title "Loom3D: picking and hit tests"
// on tap3d(id, x, y, z) is a ray through the click; g3d.raycast hits .body3d shapes; g3d.hit checks tagged boxes every tick
import g3d

state picked = "Click anything"
state marks = []
state n = 0
state ray = nil
state overlap = ""
state sweepX = 0.0

on tap3d(id, x, y, z) {
    picked = id == "" ? "ground at \(fixed(x, 1)), \(fixed(z, 1))" : "\(id) at \(fixed(x, 1)), \(fixed(y, 1)), \(fixed(z, 1))"
    n += 1
    let all = marks + [["id": "m\(n)", "p": [x, y, z]]]
    marks = slice(all, max(0, count(all) - 12), count(all))
    ray = g3d.raycast(x, 6, z, x, -1, z)
}

on tick(dt) {
    let p = g3d.position("sweeper")
    if p != nil {
        sweepX = p[0]
        overlap = g3d.hit("sweeper", "crate", 0.05) ?? ""
    }
}

VStack(spacing: 12, alignment: .leading) {
    VStack(spacing: 2, alignment: .leading) {
        Text("Picking and hit tests in 3D").font(.title)
        Text("Click a shape or the ground: on tap3d names the node and the world point, a pin marks it · g3d.raycast drops a ray from above the click and reports the surface normal · the sweeping bar lights up crates it overlaps (g3d.hit)").font(.caption).color(.secondary)
    }
    HStack(spacing: 14) {
        Text(picked).font(.headline).id("p3d.picked")
        Text(ray == nil ? "ray: no body" : "ray hit \(ray.id == "" ? "?" : ray.id) normal \(fixed(ray.nx, 2)), \(fixed(ray.ny, 2)), \(fixed(ray.nz, 2))").font(.caption).color(.secondary).monospaced("digits")
        Spacer()
        Text(overlap == "" ? "bar: clear" : "bar overlaps \(overlap)").font(.caption).color(overlap == "" ? .secondary : .orange)
        Button("Clear pins") { marks = []; ray = nil }.id("p3d.clear")
    }
    Scene3D(camera: .perspective(fov: 45, position: [0, 7, 9], target: [0, 0.5, 0]), background: "#f4efe6") {
        Light(.ambient, intensity: 0.5)
        Light(.directional, intensity: 0.85, direction: [-0.5, -1, -0.3])
        Mesh(.plane).size([30, 1, 30]).color("#e2d6c2").body3d(.static).id("ground")
        Mesh(.box).size([1.4, 1.4, 1.4]).position([-2.5, 0.7, -1]).rotation([0, 30, 0]).color("#e5484d").body3d(.static).tag("crate").id("red crate")
        Mesh(.box).size([1, 2, 1]).position([0, 1, -1.8]).color(overlap == "blue tower" ? "#ffb020" : "#4c8bf5").body3d(.static).tag("crate").id("blue tower")
        Mesh(.sphere).size(1.4).position([2.4, 0.7, -0.6]).material(.pbr("#34c759", roughness: 0.3)).body3d(.static).id("green ball")
        Mesh(.cylinder).size([1, 0.8, 1]).position([1, 0.4, 1.6]).rotation([0, 0, 0]).color("#a259ff").body3d(.static).id("purple drum")
        Mesh(.box).size([1.2, 0.6, 1.2]).position([-1.4, 0.3, 1.8]).rotation([0, -20, 0]).color(overlap == "low crate" ? "#ffb020" : "#ff9f43").body3d(.static).tag("crate").id("low crate")
        Mesh(.box).size([0.2, 0.3, 6]).position([0, 0.15, 0]).color("#2b2f3a").move([1.4, 0, 0], wrap: [-4, 4]).castShadow(false).id("sweeper")
        for m in marks key m.id {
            Group {
                Mesh(.cylinder).size([0.05, 0.6, 0.05]).position([0, 0.3, 0]).color("#2b2f3a")
                Mesh(.sphere).size(0.18).position([0, 0.62, 0]).material(.unlit("#ff2d55"))
            }.position(m.p)
        }
    }.frame(height: 400).fillWidth().cornerRadius(14).clip().id("p3d.scene")
}.padding(20)
"""####

    func testG3dCamera() throws {
        try shoot(Self.pG3dCamera)
    }
    private static let pG3dCamera = ####"""
title "Loom3D: camera controls"
// Cameras are values: .perspective, .ortho and .follow. Orbit, zoom and fov come from state, so keys and sliders move them
import g3d

state mode = 0
state yaw = 35.0
state pitch = 30.0
state dist = 12.0
state fov = 45.0
state smooth = 0.25
state target = 0

func cam(m, y, p, d, f, s, t) = m == 0 ? .perspective(fov: f, position: [sin(y * 0.01745) * cos(p * 0.01745) * d, sin(p * 0.01745) * d, cos(y * 0.01745) * cos(p * 0.01745) * d], target: [0, 0.5, 0]) : (m == 1 ? .ortho(size: d * 0.8, position: [sin(y * 0.01745) * 20, sin(p * 0.01745) * 20 + 2, cos(y * 0.01745) * 20], target: [0, 0.5, 0]) : .follow(t == 0 ? "cart" : "drone", offset: [sin(y * 0.01745) * d * 0.5, 2 + p * 0.06, cos(y * 0.01745) * d * 0.5], smoothing: s, fov: f))

on key(code, down) {
    if down && (code == "left" || code == "a") { yaw -= 10 }
    if down && (code == "right" || code == "d") { yaw += 10 }
    if down && (code == "up" || code == "w") { pitch = min(85, pitch + 6) }
    if down && (code == "down" || code == "s") { pitch = max(5, pitch - 6) }
    if down && code == "space" { mode = (mode + 1) % 3 }
}

on tap3d(id, x, y, z) { if id == "cart" || id == "drone" { mode = 2; target = id == "cart" ? 0 : 1 } }

component Knob(title, value) {
    HStack { Text(title).font(.caption); Spacer(); Text(value).font(.caption).color(.secondary).monospaced("digits") }.frame(width: 240)
}

VStack(spacing: 12, alignment: .leading) {
    VStack(spacing: 2, alignment: .leading) {
        Text("Camera controls").font(.title)
        Text("Click the scene first · ← → orbit, ↑ ↓ tilt, Space cycles perspective / ortho / follow · click the cart or the drone to follow it · sliders set distance, fov and follow smoothing").font(.caption).color(.secondary)
    }
    HStack(spacing: 16, alignment: .top) {
        VStack(spacing: 6, alignment: .leading) {
            Segments(titles: ["Perspective", "Ortho", "Follow"], selected: mode, compact: true).frame(width: 240, height: 28).onChange { mode = newValue }.id("cam.mode")
            if mode == 2 {
                Segments(titles: ["Cart", "Drone"], selected: target, compact: true).frame(width: 240, height: 28).onChange { target = newValue }.id("cam.target")
            }
            Knob(title: "Orbit", value: "\(round(yaw))°")
            Slider(value: $yaw, min: -180, max: 180).frame(width: 240).id("cam.yaw")
            Knob(title: "Tilt", value: "\(round(pitch))°")
            Slider(value: $pitch, min: 5, max: 85).frame(width: 240).id("cam.pitch")
            Knob(title: mode == 1 ? "Ortho size" : "Distance", value: fixed(dist, 1))
            Slider(value: $dist, min: 4, max: 24).frame(width: 240).id("cam.dist")
            Knob(title: "Field of view", value: "\(round(fov))°")
            Slider(value: $fov, min: 20, max: 90).frame(width: 240).id("cam.fov")
            Knob(title: "Follow smoothing", value: "\(fixed(smooth, 2)) s")
            Slider(value: $smooth, min: 0, max: 1).frame(width: 240).id("cam.smooth")
        }
        Scene3D(camera: cam(mode, yaw, pitch, dist, fov, smooth, target), background: "#bfe3ff", fog: [24, 60]) {
            Light(.ambient, intensity: 0.5)
            Light(.directional, intensity: 0.85, direction: [-0.4, -1, -0.5])
            Mesh(.plane).size([60, 1, 60]).color("#9ccf7a")
            for i in range(16) key i {
                Mesh(.box).size([0.8, 1 + random(i * 5, 4), 0.8]).position([cos(i * 0.3927) * 7, (1 + random(i * 5, 4)) / 2, sin(i * 0.3927) * 7]).color(hsl(i * 22, 45, 60))
            }
            Mesh(.cylinder).size([12.6, 0.04, 12.6]).position([0, 0.02, 0]).color("#7a9c6a").castShadow(false)
            Group {
                Mesh(.box).size([1, 0.4, 0.6]).position([0, 0.35, 0]).color("#e5484d")
                Mesh(.box).size([0.5, 0.3, 0.5]).position([-0.1, 0.7, 0]).color("#ffd6d6")
            }.position([0, 0, 4.5]).move([2.4, 0, 0], wrap: [-6, 6]).id("cart")
            Group {
                Mesh(.box).size([0.6, 0.15, 0.6]).color("#2b2f3a")
                Mesh(.box).size([1.4, 0.04, 0.12]).position([0, 0.1, 0]).color("#4c8bf5").spin([0, 720, 0])
            }.position([0, 3, 0]).move([0, 0, 1.6], wrap: [-5, 5]).id("drone")
        }.frame(width: 380, height: 400).cornerRadius(14).clip().id("cam.scene")
    }
}.padding(20)
"""####

    func testG3dStress() throws {
        try shoot(Self.pG3dStress)
    }
    private static let pG3dStress = ####"""
title "Loom3D: stress"
// Rigid-body boxes or thousands of instanced spinning nodes; nodes that share a mesh and material are one instanced draw
import g3d
import time

state mode = 0
state target = 600
state wave = 0
state now = 0 from time.frame()
state frames = 0
state since = 0
state fps = 0

on change(name) {
    if name == "now" {
        frames += 1
        if now - since >= 500 { fps = round(frames * 1000 / max(1, now - since)); frames = 0; since = now }
    }
}

on key(code, down) { if down && code == "space" { wave += 1 } }

VStack(spacing: 12, alignment: .leading) {
    VStack(spacing: 2, alignment: .leading) {
        Text("Stress: many bodies and nodes").font(.title)
        Text("Physics drops boxes into a bowl (Space or Drop for another wave) · Nodes spins thousands of instanced meshes · the readout is display frames per second").font(.caption).color(.secondary)
    }
    HStack(spacing: 12) {
        Segments(titles: ["Physics", "Nodes"], selected: mode, compact: true).frame(width: 160, height: 28).onChange { mode = newValue }.id("s3d.mode")
        Text("\(mode == 0 ? target : target * 5) \(mode == 0 ? "bodies" : "nodes")").font(.headline).monospaced("digits").frame(width: 110)
        Slider(value: $target, min: 100, max: 2000, step: 100).frame(width: 130).id("s3d.count")
        Button("Drop") { wave += 1 }.id("s3d.drop")
        Spacer()
        Text("\(fps) fps").font(size: 20, weight: "bold").color(fps >= 110 ? .green : (fps >= 55 ? .orange : .red)).monospaced("digits").frame(width: 100).id("s3d.fps")
    }
    Scene3D(camera: .perspective(fov: 50, position: [0, 16, 20], target: [0, 1, 0]), background: "#10141c", fog: [24, 60], fogColor: "#10141c") {
        Light(.ambient, intensity: 0.45)
        Light(.directional, intensity: 0.85, direction: [-0.4, -1, -0.5])
        Mesh(.plane).size([60, 1, 60]).color("#2a3142").body3d(.static)
        if mode == 0 {
            Mesh(.box).size([16, 2, 0.5]).position([0, 1, -8]).color("#3a4356").body3d(.static)
            Mesh(.box).size([16, 2, 0.5]).position([0, 1, 8]).color("#3a4356").body3d(.static)
            Mesh(.box).size([0.5, 2, 16]).position([-8, 1, 0]).color("#3a4356").body3d(.static)
            Mesh(.box).size([0.5, 2, 16]).position([8, 1, 0]).color("#3a4356").body3d(.static)
            for i in range(target) key "\(wave)_\(i)" {
                let p = [(i % 20) * 0.75 - 7.1, 3 + floor(i / 400) * 0.8 + random(i * 3, 10) * 0.12, (floor(i / 20) % 20) * 0.75 - 7.1]
                if i % 3 == 0 {
                    Mesh(.sphere).size(0.6).position(p).color(hsl((i * 7 + wave * 50) % 360, 65, 58)).body3d(.dynamic, restitution: 0.1)
                } else {
                    Mesh(.box).size(0.6).position(p).color(hsl((i * 7 + wave * 50) % 360, 65, 58)).body3d(.dynamic, restitution: 0.1)
                }
            }
        } else {
            for i in range(target * 5) key i {
                Mesh(.box).size(0.3).position([(i % 70) * 0.5 - 17, 0.4 + floor(i / 4900) * 0.6, (floor(i / 70) % 70) * 0.5 - 17]).color(hsl((i * 3) % 360, 60, 60)).spin([0, 40 + i % 90, 30])
            }
        }
    }.frame(height: 400).fillWidth().cornerRadius(14).clip().id("s3d.scene")
}.padding(20)
"""####

    func testG3dGltf() throws {
        try shoot(Self.pG3dGltf)
    }
    private static let pG3dGltf = ####"""
title "Loom3D: glTF characters"
import g3d

state clip = "walk"
state run = 0.0
state wave = false
state speed = 1.0
state blend = 0.3
state yaw = 25.0
state lantern = true
state crowd = true
state info = "Tap Inspect after the model loads"

on key(code, down) {
    if down && code == "1" { clip = "idle" }
    if down && code == "2" { clip = "walk" }
    if down && code == "3" { clip = "dance" }
    if down && (code == "space" || code == "4") { clip = "jump" }
    if down && code == "w" { wave = !wave }
    if down && (code == "left" || code == "a") { yaw -= 20 }
    if down && (code == "right" || code == "d") { yaw += 20 }
}

on inspect() {
    let clips = g3d.clips("robot")
    let joints = g3d.joints("robot")
    let hand = g3d.jointPosition("robot", "rightHand")
    info = "\(count(joints)) joints · clips \(join(clips, ", ")) · right hand y \(hand == nil ? "—" : fixed(hand[1], 2))"
}

VStack(spacing: 12, alignment: .leading) {
    VStack(spacing: 2, alignment: .leading) {
        Text("glTF characters").font(.title)
        Text("robot.glb is parsed by LoomGLTF inside the sandboxed model service, then shares the USDZ payload, GPU skinning and instancing · run mix follows the walk phase, the wave layer only moves the chest subtree").font(.caption).color(.secondary)
    }
    HStack(spacing: 10) {
        Button("Idle") { clip = "idle" }.id("gltf.idle")
        Button("Walk") { clip = "walk" }.id("gltf.walk")
        Button("Dance (STEP)") { clip = "dance" }.id("gltf.dance")
        Button("Jump") { clip = "jump" }.id("gltf.jump")
        Button("Inspect") { emit("inspect") }.id("gltf.inspect")
        Spacer()
        Text(info).font(.caption).color(.secondary).monospaced("digits").lineLimit(1).id("gltf.info")
    }
    HStack(spacing: 16) {
        HStack(spacing: 6) {
            Text("Run mix \(fixed(run, 2))").font(.caption).monospaced("digits").frame(width: 82, alignment: .leading)
            Slider(value: $run, min: 0.0, max: 1.0, step: 0.05).frame(width: 110).id("gltf.run")
        }
        HStack(spacing: 6) {
            Text("Speed \(fixed(speed, 1))x").font(.caption).monospaced("digits").frame(width: 70, alignment: .leading)
            Slider(value: $speed, min: 0.2, max: 2.0, step: 0.1).frame(width: 100).id("gltf.speed")
        }
        HStack(spacing: 6) {
            Text("Fade \(fixed(blend, 2))s").font(.caption).monospaced("digits").frame(width: 70, alignment: .leading)
            Slider(value: $blend, min: 0.0, max: 0.6, step: 0.05).frame(width: 100).id("gltf.blend")
        }
        HStack(spacing: 6) { Text("Wave layer").font(.caption); Toggle(isOn: $wave).id("gltf.wave") }
        HStack(spacing: 6) { Text("Lantern").font(.caption); Toggle(isOn: $lantern).id("gltf.lantern") }
        HStack(spacing: 6) { Text("Crowd").font(.caption); Toggle(isOn: $crowd).id("gltf.crowd") }
    }
    Scene3D(
        camera: .perspective(fov: 40, position: [0, 1.9, 5.2], target: [0, 1.0, 0]),
        background: "#10151f",
        fog: [9, 26],
        fogColor: "#10151f"
    ) {
        Light(.ambient, color: "#c9d6ff", intensity: 0.45)
        Light(.directional, color: "#fff2df", intensity: 0.95, direction: [-0.5, -1, -0.6])
        Mesh(.plane).size([40, 1, 40]).material(.pbr("#222b3a", roughness: 0.85, metalness: 0.05))
        Mesh(.cylinder).size([2.2, 0.06, 2.2]).position([0, 0.03, 0]).material(.pbr("#33415a", roughness: 0.4, metalness: 0.5))
        Model("robot.glb") {
            if lantern {
                Group {
                    Mesh(.sphere).size(0.12).position([0, -0.12, 0.04]).material(.unlit("#ffd27a"))
                    Light(.point, color: "#ffcf73", intensity: 0.9, range: 2.5).position([0, -0.12, 0.1])
                }.attach("leftHand")
            }
        }
        .rotation([0, yaw, 0])
        .play(clip, loop: clip != "jump", blend: blend)
        .mix("run", weight: clip == "walk" ? run : 0)
        .mix("wave", weight: wave ? 1 : 0, joint: "chest")
        .speed(speed)
        .id("robot")
        if crowd {
            for i in range(6) key i {
                let side = i % 2 == 0 ? -1 : 1
                let row = floor(i / 2)
                Model("robot.glb")
                    .position([side * (2.0 + row * 1.1), 0, -1.6 - row * 1.8])
                    .rotation([0, -side * 30, 0])
                    .play(i % 3 == 0 ? "dance" : (i % 3 == 1 ? "idle" : "walk"), loop: true, time: i * 0.21)
                    .mix("wave", weight: i % 2, joint: "chest")
                    .speed(0.8 + (i % 4) * 0.12)
                    .id("crowd_\(i)")
            }
        }
    }.frame(height: 400).fillWidth().cornerRadius(14).clip().id("gltf.scene")
}.padding(20)
"""####

    func testG3dModels() throws {
        try shoot(Self.pG3dModels)
    }
    private static let pG3dModels = ####"""
title "Loom3D: animated models"
import g3d

state clip = "walk"
state looping = true
state speed = 1.0
state blend = 0.25
state crowd = 0
state sword = true
state badge = true
state steps = 0
state lastEvent = "—"
state yaw = 0.0

on key(code, down) {
    if down && code == "1" { clip = "idle"; looping = true }
    if down && code == "2" { clip = "walk"; looping = true }
    if down && code == "3" { clip = "run"; looping = true }
    if down && (code == "4" || code == "space") { clip = "jump"; looping = false }
    if down && (code == "left" || code == "a") { yaw -= 20 }
    if down && (code == "right" || code == "d") { yaw += 20 }
}

on animationEvent(name) {
    lastEvent = name
    if name == "footstep_left" || name == "footstep_right" { steps += 1 }
}

VStack(spacing: 12, alignment: .leading) {
    VStack(spacing: 2, alignment: .leading) {
        Text("Animated 3D models").font(.title)
        Text("GPU linear blend skinning from bounded XPC payloads · clip cross-fades, keyframe events, joint attachments and instanced crowds").font(.caption).color(.secondary)
    }
    HStack(spacing: 10) {
        Button("Idle") { clip = "idle"; looping = true }.id("m3d.idle")
        Button("Walk") { clip = "walk"; looping = true }.id("m3d.walk")
        Button("Run") { clip = "run"; looping = true }.id("m3d.run")
        Button("Jump") { clip = "jump"; looping = false }.id("m3d.jump")
        Segments(titles: ["Solo", "12", "50"], selected: crowd, compact: true).frame(width: 180, height: 28).onChange { crowd = newValue }.id("m3d.crowd")
        Spacer()
        Text("Event: \(lastEvent) · \(steps) steps").font(.caption).color(.secondary).monospaced("digits").id("m3d.event")
    }
    HStack(spacing: 16) {
        HStack(spacing: 6) {
            Text("Speed \(fixed(speed, 1))x").font(.caption).monospaced("digits").frame(width: 74, alignment: .leading)
            Slider(value: $speed, min: 0.2, max: 2.5, step: 0.1).frame(width: 120).id("m3d.speed")
        }
        HStack(spacing: 6) {
            Text("Blend \(fixed(blend, 2))s").font(.caption).monospaced("digits").frame(width: 78, alignment: .leading)
            Slider(value: $blend, min: 0.0, max: 0.6, step: 0.05).frame(width: 120).id("m3d.blend")
        }
        HStack(spacing: 6) { Text("Sword").font(.caption); Toggle(isOn: $sword).id("m3d.sword") }
        HStack(spacing: 6) { Text("Head badge").font(.caption); Toggle(isOn: $badge).id("m3d.badge") }
    }
    Scene3D(
        camera: crowd == 0
            ? .perspective(fov: 42, position: [0, 2.2, 4.6], target: [0, 1.0, 0])
            : (crowd == 1
                ? .perspective(fov: 46, position: [0, 5.2, 8.8], target: [0, 0.9, 0])
                : .perspective(fov: 48, position: [0, 10.5, 16.5], target: [0, 0.8, 0])),
        background: "#141925",
        fog: [18, 46],
        fogColor: "#141925"
    ) {
        Light(.ambient, color: "#cfd8ff", intensity: 0.52)
        Light(.directional, color: "#fff4e0", intensity: 0.92, direction: [-0.4, -1, -0.5])
        Mesh(.plane).size([44, 1, 44]).color("#273244")
        if crowd == 0 {
            Model("hero.usdz") {
                if sword {
                    Group {
                        Mesh(.box).size([0.07, 0.72, 0.04]).position([0, 0.36, 0.08]).material(.pbr("#d8e6ff", roughness: 0.25, metalness: 0.75))
                        Mesh(.box).size([0.24, 0.05, 0.08]).position([0, 0.04, 0.08]).material(.pbr("#f5b841", roughness: 0.3, metalness: 0.6))
                    }.rotation([65, 0, 0]).attach("rightHand")
                }
                if badge {
                    Panel3D(.texture, width: 1.4, depth: .front) {
                        HStack(spacing: 6) {
                            Text(clip).font(size: 13, weight: "bold").color("#ffffff")
                            Text("· \(steps)").font(size: 12).color("#9ecbff")
                        }.padding(h: 8, v: 3).background("#0f1522cc").cornerRadius(7)
                    }.position([0, 0.5, 0]).attach("head")
                }
            }
            .rotation([0, yaw, 0])
            .play(clip, loop: looping, blend: blend)
            .speed(speed)
            .id("hero")
        } else {
            let countN = crowd == 1 ? 12 : 50
            let cols = crowd == 1 ? 4 : 10
            let rows = crowd == 1 ? 3 : 5
            for i in range(countN) key i {
                let col = i % cols
                let row = floor(i / cols)
                let px = (col - (cols - 1) * 0.5) * 1.9
                let pz = (row - (rows - 1) * 0.5) * 2.1
                let c = i % 4 == 0 ? "run" : (i % 4 == 1 ? "walk" : (i % 4 == 2 ? "jump" : "idle"))
                Model("hero.usdz")
                    .position([px, 0, pz])
                    .rotation([0, yaw + (i % 5) * 12 - 24, 0])
                    .play(clip == "idle" ? c : clip, loop: true, blend: blend)
                    .speed(speed * (0.85 + (i % 5) * 0.08))
                    .id("char_\(i)")
            }
        }
    }.frame(height: 390).fillWidth().cornerRadius(14).clip().id("m3d.scene")
}.padding(20)
"""####

    func testG3dFlight() throws {
        try shoot(Self.pG3dFlight)
    }
    private static let pG3dFlight = ####"""
import g3d
import flight from "loom:flight"
import wind from "loom:wind"
import chase from "loom:chase"
import v from "loom:vec3"

state s = flight.start
state pitch = 0
state roll = 0
state flapping = false
state target = nil
state gusts = 1
state cam = chase.start([0, 12, 30])
state air = wind.withVolumes(wind.field([1, 0, -0.4], 2.5, 0.5, 0.8), [wind.volume([-34, 0, -6], [-22, 40, 6], [0, 5, 0], 3)])
state delivered = 0

let home = [18, 6.1, -26]

on key(code, down) {
    if code == "up" || code == "w" { pitch = down ? -0.7 : 0 }
    if code == "down" || code == "s" { pitch = down ? 0.7 : 0 }
    if code == "left" || code == "a" { roll = down ? -1 : 0 }
    if code == "right" || code == "d" { roll = down ? 1 : 0 }
    if code == "space" { flapping = down }
    if down { target = nil }
}

on fixedTick(dt) {
    let b = g3d.body("bird")
    let feel = flight.feeler(b, 1.2)
    let hit = g3d.shapeCast(0.4, b.position[0], b.position[1], b.position[2], feel[0], feel[1], feel[2], ["world"])
    let pilot = target == nil ? nil : flight.autopilot(flight.bird, s, b, target, hit, true)
    let input = pilot ?? flight.controls(pitch, roll, 0, 0, flapping)
    s = flight.step(flight.bird, s, b, g3d.contacts("bird"), input, v.scale(wind.at(air, b.position, g3d.fixedTime()), gusts), 9.81, dt)
    g3d.force("bird", s.force)
    g3d.setSpin("bird", s.spin)
    if s.impulse[1] != 0 { g3d.applyImpulse("bird", s.impulse) }
    if pilot != nil && (pilot.arrived || s.landed) {
        g3d.place("bird", target[0], target[1] + 0.2, target[2])
        s = flight.step(flight.bird, s, g3d.body("bird"), [["normal": [0, 1, 0]]], flight.still, [0, 0, 0], 9.81, dt)
        target = nil
        delivered += 1
    }
}

on tick(dt) {
    let b = g3d.body("bird")
    let next = chase.step(chase.defaults, cam, g3d.position("bird"), b.forward, b.velocity, s.bank, s.landed, dt)
    cam = chase.pull(next, g3d.raycast(next.look[0], next.look[1], next.look[2], next.eye[0], next.eye[1], next.eye[2], ["world"]))
    g3d.setCamera(cam.eye, cam.look, chase.up(cam), 60)
}

func flapAngle(s) = s.landed ? 70 : (s.flapping > 0 ? sin(s.phase * 6.283185) * 45 : 6)

component House(x, z, w = 4, d = 4, h = 3, wall = "#e8d9c0", roof = "#b5533c") {
    Mesh(.box).size([w, h, d]).position([x, h / 2, z]).color(wall).body3d(.static, layer: "world")
    Mesh(.box).size([w * 0.74, w * 0.74, d + 0.4]).position([x, h, z]).rotation([0, 0, 45]).color(roof).body3d(.static, layer: "world")
}

component Tree(x, z, s = 1) {
    Mesh(.cylinder).size([0.3 * s, 1.6 * s, 0.3 * s]).position([x, 0.8 * s, z]).color("#7a5a3a").body3d(.static, layer: "world")
    Mesh(.sphere).size(1.8 * s).position([x, 2.2 * s, z]).color("#4f8f4a").body3d(.static, layer: "world")
}

VStack(spacing: 10, alignment: .leading) {
    Text("Flight").font(.title)
    Text("Click the scene: arrows or WASD pitch and bank, Space flaps. \(s.state), \(fixed(s.airspeed, 1)) m/s, AoA \(fixed(s.aoa * 57.3, 0))°, deliveries \(delivered)").font(.caption).color(.secondary).monospaced("digits")
    HStack(spacing: 8) {
        Button("Deliver the letter") { target = home }
        Button("Take off") { target = nil; s = flight.flap(s); flapping = false }
        Button(gusts > 0 ? "Calm" : "Wind") { gusts = gusts > 0 ? 0 : 1 }
        Button("Reset") { target = nil; s = flight.start; g3d.reset() }
    }
    Scene3D(background: "#9cc8e8", fog: [40, 140], tickHz: 60, layers: ["world", "flyer"]) {
        Light(.ambient, intensity: 0.55)
        Light(.directional, direction: [-0.4, -1, -0.5], intensity: 0.9)
        Mesh(.plane).size([300, 1, 300]).color("#8cbf6a").body3d(.static, layer: "world")
        Mesh(.box).size([300, 0.1, 6]).position([0, 0.05, -8]).color("#c9b48a").receiveShadow(true)
        for i in range(10) key i {
            House(x: -30 + i * 7, z: -16 - (i % 3) * 3, h: 2.5 + i % 3, roof: i % 2 == 0 ? "#b5533c" : "#5b6f9a")
            House(x: -27 + i * 7, z: 2 + (i % 2) * 3, h: 2.5 + (i + 1) % 3, wall: "#f1e6d2")
            Tree(x: -33 + i * 7.5, z: -30 + (i % 4) * 2, s: 1 + (i % 3) * 0.3)
        }
        House(x: 18, z: -26, w: 5, d: 5, h: 3.4, wall: "#fff3c4", roof: "#d9832b")
        Mesh(.box).size([0.5, 0.4, 0.5]).position([18, 6.0, -24.6]).color("#e5484d")
        Mesh(.cylinder).size([1.2, 30, 1.2]).position([-28, 15, 0]).color("#ffffff").castShadow(false)
        Mesh(.box).size([0.35, 0.3, 0.7]).position([-10, 14, 24]).color("#8a8f99").body3d(.custom, mass: 0.4, layer: "flyer", collidesWith: ["world"], velocity: [0, 0, -8], linearDamping: 0, angularDamping: 0).id("bird")
        Mesh(.box).size([0.18, 0.18, 0.25]).position([0, 0.12, -0.42]).color("#6b7079").attach(to: "bird")
        for side in [-1, 1] key side {
            Group {
                Mesh(.box).size([0.7, 0.04, 0.34]).position([side * 0.35, 0, 0]).color("#a3a8b3")
            }.position([side * 0.15, 0.05, 0.02]).rotation([0, 0, side * flapAngle(s)]).attach(to: "bird")
        }
        Mesh(.box).size([0.3, 0.03, 0.3]).position([0, 0.04, 0.45]).color("#6b7079").attach(to: "bird")
    }.frame(height: 460)
}.padding(16)
"""####

    func testGamecoreLayers() throws {
        try shoot(Self.pGamecoreLayers)
    }
    private static let pGamecoreLayers = ####"""
title "Collision layers"
import p2d
import g3d
state sensed = 0
state sensed3d = 0
state rayHit = ""

on sensor(zone, other) { if zone == "coins" { sensed += 1 } }
on sensor3d(zone, other) { if zone == "gate" { sensed3d += 1 } }

VStack(spacing: 12, alignment: .leading) {
    Text("Collision layers").font(.title)
    Text("Orange players collide with the ground and each other, blue ghosts collide only with the ground and fall through players, and the green zone only senses players. The same layer names work in Scene3D.").font(.caption).color(.secondary)
    HStack(spacing: 8) {
        Button("Drop again") { p2d.reset() }.id("layers.reset")
        Button("Ray: ghosts only") { let h = p2d.raycast(200, 0, 200, 300, ["ghost"]); rayHit = h == nil ? "nothing" : h.id }.id("layers.ray")
        Spacer()
        Text("zone sensed \(sensed) players · ray hit \(rayHit)").font(.caption).color(.secondary)
    }
    Physics(gravity: [0, 900], layers: ["player", "ghost", "ground", "zone"]) {
        Rect().fill(.secondary, opacity: 0.5).frame(width: 400, height: 14).offset(x: 0, y: 236).body(.static, layer: "ground")
        Rect().fill(.green, opacity: 0.25).frame(width: 400, height: 60).offset(x: 0, y: 176).body(.sensor, layer: "zone", collidesWith: ["player"]).id("coins")
        for i in range(6) key i {
            Rect().fill(.orange).frame(width: 34, height: 34).cornerRadius(8).offset(x: 150 + (i % 2) * 20, y: 10 + i * 40).body(.dynamic, layer: "player", collidesWith: ["player", "ground", "zone"], drag: true).id("p\(i)")
        }
        for i in range(6) key i {
            Circle().fill(.blue, opacity: 0.8).frame(width: 30, height: 30).offset(x: 185 + (i % 2) * 14, y: -30 + i * 40).body(.dynamic, shape: .circle, layer: "ghost", collidesWith: ["ground"], drag: true).id("g\(i)")
        }
    }.frame(height: 250).fillWidth().background(.card).cornerRadius(12).clip().id("layers.physics")
    Text("3D: the gate senses only the orange crates; blue crates ignore orange ones").font(.headline)
    Scene3D(camera: .perspective(fov: 45, position: [0, 7, 11]), layers: ["player", "ghost", "ground", "zone"], background: "#18202c") {
        Light(.ambient, intensity: 0.5)
        Light(.directional, direction: [-0.4, -1, -0.3], intensity: 0.9)
        Mesh(.box).size([12, 0.5, 6]).position([0, -0.25, 0]).color("#3d5a73").body3d(.static, layer: "ground")
        Mesh(.box).size([12, 1.5, 6]).position([0, 0.75, 0]).color("#4cd964").body3d(.sensor, layer: "zone", collidesWith: ["player"]).visible(false).id("gate")
        for i in range(5) key i {
            Mesh(.box).size(0.8).position([-2 + i, 2 + i * 0.6, 0]).color("#ff9f43").body3d(.dynamic, layer: "player", collidesWith: ["player", "ground", "zone"]).id("c\(i)")
            Mesh(.box).size(0.7).position([-1.8 + i, 4 + i * 0.6, 0.2]).color("#54a0ff").body3d(.dynamic, layer: "ghost", collidesWith: ["ground", "ghost"]).id("d\(i)")
        }
    }.frame(height: 260).cornerRadius(12)
    Text("gate sensed \(sensed3d) crates").font(.caption).color(.secondary)
}.padding(16)
"""####

    func testGamecoreCamera() throws {
        try shoot(Self.pGamecoreCamera)
    }
    private static let pGamecoreCamera = ####"""
title "3D navmesh"
import g3d
state route = []
state arrived = 0
state info = "Click a platform"

on tap3d(id, x, y, z) {
    let from = g3d.position("hero")
    let found = g3d.navPath(from[0], from[1] - 0.9, from[2], x, y, z)
    route = found ?? []
    info = found == nil ? "not reachable" : "\(count(route)) corners"
    if found != nil { g3d.navigate("hero", x, y, z, 4) }
}
on arrive3d(id) { arrived += 1 }

VStack(spacing: 12, alignment: .leading) {
    Text("3D navmesh").font(.title)
    Text("Platforms marked .navmesh() join into a walkable mesh where their edges meet and steps stay under 0.35 units. Clicking routes the character with a funnel-smoothed path and g3d.navigate walks it there; the far island is not connected.").font(.caption).color(.secondary)
    Text("\(info) · arrived \(arrived) times").font(.caption).color(.secondary)
    Scene3D(camera: .follow("hero", offset: [0, 9, 9], smoothing: 0.25), background: "#18202c") {
        Light(.ambient, intensity: 0.5)
        Light(.directional, direction: [-0.4, -1, -0.3], intensity: 0.9)
        Mesh(.box).size([6, 0.4, 6]).position([0, -0.2, 0]).color("#3d5a73").body3d(.static).navmesh()
        Mesh(.box).size([2, 0.4, 6]).position([4, -0.2, 0]).color("#4b6a85").body3d(.static).navmesh()
        Mesh(.box).size([6, 0.4, 6]).position([8, -0.2, 0]).color("#3d5a73").body3d(.static).navmesh()
        Mesh(.box).size([6, 0.4, 2]).position([8, -0.2, -4]).color("#4b6a85").body3d(.static).navmesh()
        Mesh(.box).size([6, 0.6, 6]).position([8, 0, -8]).color("#5c7fa0").body3d(.static).navmesh()
        Mesh(.box).size([4, 0.4, 4]).position([-6, -0.2, -8]).color("#6b5a73").body3d(.static).navmesh()
        Mesh(.box).size([1, 1.5, 1]).position([8, 0.75, 1]).color("#7d8fb3").body3d(.static)
        for p, i in route key i {
            Mesh(.sphere).size(0.25).position([p[0], p[1] + 0.15, p[2]]).color("#ff9f43")
        }
        Mesh(.box).size([0.6, 1.8, 0.6]).position([-1, 1.2, 1]).color("#ffcc66").body3d(.character).id("hero")
    }.frame(height: 360).cornerRadius(12)
}.padding(16)
"""####

    func testGameTilt() throws {
        try shoot(Self.pGameTilt)
    }
    private static let pGameTilt = ####"""
title "Grotto Tilt"
// g3d.gravity tilts the world · follow camera · sensor pits and goal · PBR metal ball
import g3d

state walls = [["x": 0, "z": -5.1, "w": 10.4, "d": 0.2], ["x": 0, "z": 5.1, "w": 10.4, "d": 0.2], ["x": -5.1, "z": 0, "w": 0.2, "d": 10.4], ["x": 5.1, "z": 0, "w": 0.2, "d": 10.4], ["x": -2, "z": -3, "w": 6, "d": 0.2], ["x": 2, "z": -1, "w": 6, "d": 0.2], ["x": -2, "z": 1, "w": 6, "d": 0.2], ["x": 2, "z": 3, "w": 6, "d": 0.2]]
state pits = [["id": "pit0", "x": 0.4, "z": -2.45], ["id": "pit1", "x": -0.6, "z": 0.45], ["id": "pit2", "x": 1.6, "z": 2.45]]
state dx = 0
state dz = 0
state tx = 0.0
state tz = 0.0
state time = 0.0
state best = 0.0
state falls = 0
state done = false

on key(code, down) {
    if code == "left" || code == "a" { dx = down ? -1 : (dx < 0 ? 0 : dx) }
    if code == "right" || code == "d" { dx = down ? 1 : (dx > 0 ? 0 : dx) }
    if code == "up" || code == "w" { dz = down ? -1 : (dz < 0 ? 0 : dz) }
    if code == "down" || code == "s" { dz = down ? 1 : (dz > 0 ? 0 : dz) }
    if down && code == "r" { time = 0.0; falls = 0; done = false; dx = 0; dz = 0; g3d.reset() }
}

on tap3d(id, x, y, z) {
    let b = g3d.position("ball")
    if b != nil {
        let ex = x - b[0]
        let ez = z - b[2]
        let l = max(0.01, sqrt(ex * ex + ez * ez))
        dx = ex / l
        dz = ez / l
    }
}

on tick(dt) {
    if !done { time += dt }
    tx = tx + (dx * 14 - tx) * min(1, dt * 6)
    tz = tz + (dz * 14 - tz) * min(1, dt * 6)
    g3d.gravity(sin(tx * 0.01745) * 16, -9.8, sin(tz * 0.01745) * 16)
}

on sensor3d(s, o) {
    if o == "ball" && s == "goal" && !done { done = true; best = best == 0 ? round(time * 10) / 10 : min(best, round(time * 10) / 10) }
    if o == "ball" && substring(s, 0, 3) == "pit" { falls += 1; g3d.place("ball", -4, 0.5, -4) }
}

VStack(spacing: 10, alignment: .leading) {
    HStack(spacing: 12) {
        VStack(spacing: 2, alignment: .leading) {
            Text("Grotto Tilt").font(.title)
            Text("Click the game first · arrows or WASD tilt the grotto (gravity follows) · click a spot to tilt towards it · R restarts").font(.caption).color(.secondary)
        }
        Spacer()
        VStack(spacing: 2, alignment: .trailing) {
            Text(done ? "Home in \(fixed(time, 1)) s" : "\(fixed(time, 1)) s").font(size: 22, weight: "bold").monospaced("digits").id("tilt.time")
            Text("\(falls) falls\(best > 0 ? " · best \(best) s" : "") · tilt \(round(tx)), \(round(tz))").font(.caption).color(.secondary).monospaced("digits")
        }
        Button("Restart") { time = 0.0; falls = 0; done = false; dx = 0; dz = 0; g3d.reset() }.id("tilt.restart")
    }
    Scene3D(camera: .follow("ball", offset: [0, 9.5, 5.5], smoothing: 0.35, fov: 50), background: "#141a24", fog: [14, 30]) {
        Light(.ambient, intensity: 0.45)
        Light(.directional, intensity: 0.9, direction: [-0.35, -1, -0.45])
        Light(.point, color: "#7cf3c4", intensity: 1.4, range: 4).position([4, 1.2, 4])
        Mesh(.box).size([10.4, 0.4, 10.4]).position([0, -0.2, 0]).material(.pbr("#3b4558", roughness: 0.8)).body3d(.static, friction: 0.6).id("floor")
        for w, i in walls key i {
            Mesh(.box).size([w.w, 0.6, w.d]).position([w.x, 0.3, w.z]).material(.pbr("#8c6f56", roughness: 0.6)).body3d(.static, friction: 0.3)
        }
        for p in pits key p.id {
            Mesh(.cylinder).size([0.8, 0.02, 0.8]).position([p.x, 0.01, p.z]).material(.unlit("#05070b")).castShadow(false)
            Mesh(.box).size([0.5, 0.3, 0.5]).position([p.x, 0.15, p.z]).visible(false).body3d(.static, sensor: true).id(p.id)
        }
        Mesh(.cylinder).size([1.1, 0.04, 1.1]).position([4, 0.02, 4]).material(.unlit("#7cf3c4")).castShadow(false)
        Mesh(.box).size([0.8, 0.4, 0.8]).position([4, 0.2, 4]).visible(false).body3d(.static, sensor: true).id("goal")
        Mesh(.sphere).size(0.6).position([-4, 0.4, -4]).material(.pbr("#e8edf5", roughness: 0.15, metalness: 0.8)).body3d(.dynamic, density: 2, friction: 0.5, restitution: 0.2, linearDamping: 0.15).id("ball")
    }.frame(width: 600, height: 400).cornerRadius(14).clip().id("tilt.scene")
}.padding(16)
"""####

    func testGameStack() throws {
        try shoot(Self.pGameStack)
    }
    private static let pGameStack = ####"""
title "Slab Stacker"
// Bodies spawn by appending rows · on collide3d with the ground ends the round · follow camera on an animated marker
import g3d

state slabs = []
state n = 0
state top = 0.5
state sx = 0.0
state sz = 0.0
state over = false
state best = 0
state fallen = ""

on key(code, down) {
    if down && (code == "space" || code == "down" || code == "return") && !over {
        n += 1
        slabs.append(["id": "s\(n)", "x": sx, "y": top + 0.3, "z": sz, "hue": (n * 37) % 360])
        top += 0.5
    }
    if down && code == "r" { slabs = []; n = 0; top = 0.5; over = false; fallen = ""; g3d.reset() }
}

on tap3d(id, x, y, z) {
    if !over {
        n += 1
        slabs.append(["id": "s\(n)", "x": sx, "y": top + 0.3, "z": sz, "hue": (n * 37) % 360])
        top += 0.5
    }
}

on tick(dt) {
    if !over {
        let t = g3d.time()
        let swing = 1.7 * sin(t * (1.4 + n * 0.07))
        sx = n % 2 == 0 ? swing : 0
        sz = n % 2 == 0 ? 0 : swing
    }
}

on collide3d(a, b, speed) {
    let slab = a == "ground" ? b : (b == "ground" ? a : "")
    if substring(slab, 0, 1) == "s" && !over { over = true; fallen = slab; best = max(best, n - 1) }
}

VStack(spacing: 10, alignment: .leading) {
    HStack(spacing: 12) {
        VStack(spacing: 2, alignment: .leading) {
            Text("Slab Stacker").font(.title)
            Text("Click the game first · Space, ↓ or a click drops the sliding slab · the tower is real physics: overhangs tip · R restarts").font(.caption).color(.secondary)
        }
        Spacer()
        VStack(spacing: 2, alignment: .trailing) {
            Text("\(over ? n - 1 : n)").font(size: 22, weight: "bold").monospaced("digits").id("stack.score")
            Text(over ? "a slab hit the ground · best \(best)" : "best \(best)").font(.caption).color(.secondary)
        }
        Button("Drop") { if !over { n += 1; slabs.append(["id": "s\(n)", "x": sx, "y": top + 0.3, "z": sz, "hue": (n * 37) % 360]); top += 0.5 } }.id("stack.drop")
        Button("Restart") { slabs = []; n = 0; top = 0.5; over = false; fallen = ""; g3d.reset() }.id("stack.restart")
    }
    Scene3D(camera: .follow("eye", offset: [6.5, 4.5, 8.5], smoothing: 0.45, fov: 42), background: "#f3ead9", fog: [16, 40]) {
        Light(.ambient, intensity: 0.55)
        Light(.directional, intensity: 0.85, direction: [-0.5, -1, -0.3])
        Mesh(.plane).size([40, 1, 40]).color("#d9c8a6").body3d(.static, friction: 0.9).id("ground")
        Mesh(.box).size([2.4, 0.5, 2.4]).position([0, 0.25, 0]).material(.pbr("#6b5b4a", roughness: 0.7)).body3d(.static, friction: 0.9).id("base")
        for s in slabs key s.id {
            Mesh(.box).size([2.2, 0.5, 2.2]).position([s.x, s.y, s.z]).material(.pbr(hsl(s.hue, 55, 58), roughness: 0.5)).body3d(.dynamic, density: 1, friction: 0.9, restitution: 0.05).id(s.id)
        }
        if !over {
            Mesh(.box).size([2.2, 0.5, 2.2]).position([sx, top + 0.3, sz]).material(.pbr(hsl(((n + 1) * 37) % 360, 55, 58), roughness: 0.5)).castShadow(true)
        }
        Mesh(.box).size(0.1).position([0, top - 0.5, 0]).visible(false).animation(0.4).id("eye")
    }.frame(width: 600, height: 400).cornerRadius(14).clip().id("stack.scene")
}.padding(16)
"""####

    func testGameGlide() throws {
        try shoot(Self.pGameGlide)
    }
    private static let pGameGlide = ####"""
title "Canyon Glide"
// on tick flies the glider · .follow camera · streamed gates and g3d.hit spires · distance fog
import g3d

func gate(i) = ["id": "g\(i)", "i": i, "z": 0 - 24 - i * 16, "x": random(i * 7 + 3, 7) - 3, "y": 1.4 + random(i * 5 + 1, 3) * 0.8, "rx": random(i * 13 + 2, 2) == 0 ? -1 : 1]

state gates = map(range(7), i => gate(i))
state px = 0.0
state py = 2.0
state pz = 0.0
state vx = 0.0
state vy = 0.0
state sx = 0
state sy = 0
state speed = 9.0
state score = 0
state best = 0
state over = false

on key(code, down) {
    if code == "left" || code == "a" { sx = down ? -1 : (sx < 0 ? 0 : sx) }
    if code == "right" || code == "d" { sx = down ? 1 : (sx > 0 ? 0 : sx) }
    if code == "up" || code == "w" { sy = down ? 1 : (sy > 0 ? 0 : sy) }
    if code == "down" || code == "s" { sy = down ? -1 : (sy < 0 ? 0 : sy) }
    if down && (code == "r" || (code == "space" && over)) { gates = map(range(7), i => gate(i)); px = 0.0; py = 2.0; pz = 0.0; vx = 0.0; vy = 0.0; sx = 0; sy = 0; speed = 9.0; score = 0; over = false }
}

on tap3d(id, x, y, z) {
    sx = x < px - 0.5 ? -1 : (x > px + 0.5 ? 1 : 0)
}

on tick(dt) {
    if !over {
        vx = vx + (sx * 6 - vx) * min(1, dt * 5)
        vy = vy + (sy * 4 - vy) * min(1, dt * 5)
        px = min(4.2, max(-4.2, px + vx * dt))
        py = min(5, max(0.6, py + vy * dt))
        pz = pz - speed * dt
        let g = gates[0]
        if pz < g.z {
            if abs(px - g.x) < 1.1 && abs(py - g.y) < 1.1 { score += 1; speed = min(22, speed + 0.6) }
            gates.remove(at: 0)
            gates.append(gate(g.i + 7))
        }
        if g3d.hit("glider", "rock", 0.15) != nil { over = true; best = max(best, score) }
    }
}

VStack(spacing: 10, alignment: .leading) {
    HStack(spacing: 12) {
        VStack(spacing: 2, alignment: .leading) {
            Text("Canyon Glide").font(.title)
            Text("Click the game first · arrows or WASD steer through the lit gates, dodge the spires · click left or right of the glider to bank · R restarts").font(.caption).color(.secondary)
        }
        Spacer()
        VStack(spacing: 2, alignment: .trailing) {
            Text("\(score)").font(size: 22, weight: "bold").monospaced("digits").id("glide.score")
            Text(over ? "crashed · Space or R · best \(best)" : "\(round(speed)) u/s · best \(best)").font(.caption).color(.secondary)
        }
        Button("Restart") { gates = map(range(7), i => gate(i)); px = 0.0; py = 2.0; pz = 0.0; vx = 0.0; vy = 0.0; sx = 0; sy = 0; speed = 9.0; score = 0; over = false }.id("glide.restart")
    }
    Scene3D(camera: .follow("glider", offset: [0, 1.6, 5.5], smoothing: 0.12, fov: 60), background: "#f2b880", fog: [20, 70], fogColor: "#f2b880") {
        Light(.ambient, color: "#ffe2c4", intensity: 0.55)
        Light(.directional, color: "#fff1dc", intensity: 0.9, direction: [0.4, -1, -0.6])
        Mesh(.plane).size([60, 1, 140]).position([0, 0, floor(pz / 20) * 20 - 50]).color("#c9774a")
        Mesh(.box).size([4, 9, 140]).position([-7.5, 4.5, floor(pz / 20) * 20 - 50]).color("#a8573a")
        Mesh(.box).size([4, 9, 140]).position([7.5, 4.5, floor(pz / 20) * 20 - 50]).color("#b4613f")
        for g in gates key g.id {
            Group {
                Mesh(.box).size([2.8, 0.25, 0.25]).position([0, 1.2, 0]).material(.pbr("#ffd36e", roughness: 0.3, metalness: 0.6))
                Mesh(.box).size([2.8, 0.25, 0.25]).position([0, -1.2, 0]).material(.pbr("#ffd36e", roughness: 0.3, metalness: 0.6))
                Mesh(.box).size([0.25, 2.6, 0.25]).position([-1.3, 0, 0]).material(.pbr("#ffd36e", roughness: 0.3, metalness: 0.6))
                Mesh(.box).size([0.25, 2.6, 0.25]).position([1.3, 0, 0]).material(.pbr("#ffd36e", roughness: 0.3, metalness: 0.6))
            }.position([g.x, g.y, g.z])
            Mesh(.cylinder).size([0.9, 7, 0.9]).position([g.x + g.rx * 3, 3.5, g.z + 8]).color("#7d3f2a").tag("rock")
        }
        Group {
            Mesh(.box).size([0.35, 0.25, 1.1]).material(.pbr("#2f6fdb", roughness: 0.35, metalness: 0.4))
            Mesh(.box).size([1.6, 0.06, 0.45]).position([0, 0, 0.1]).color("#f4f6fb")
            Mesh(.box).size([0.06, 0.35, 0.3]).position([0, 0.2, 0.42]).color("#f4f6fb")
        }.position([px, py, pz]).rotation([vy * 6, 0, 0 - vx * 7]).id("glider")
    }.frame(width: 600, height: 400).cornerRadius(14).clip().id("glide.scene")
}.padding(16)
"""####

    func testNative3dViewer() throws {
        try shoot(Self.pNative3dViewer)
    }
    private static let pNative3dViewer = ####"""
title "Native + 3D: object viewer"
// The scene reads every value from state, so native controls change the camera, material and lights with no glue code
import g3d

voxels lantern(palette: ["k": "#3b2f2f", "y": "#ffcf5a", "o": "#ff9f43", "r": "#c4452c"], size: [5, 7, 5], data: """
..... ..... ..k.. ..... .....
..... .kkk. .kkk. .kkk. .....
.kkk. kyyyk kyoyk kyyyk .kkk.
.kyk. yyoyy yorry yyoyy .kyk.
.kkk. kyyyk kyoyk kyyyk .kkk.
..... .kkk. .kkk. .kkk. .....
..... ..... ..k.. ..... .....
""", scale: 0.3)

state shape = 0
state hue = 210.0
state rough = 0.35
state metal = 0.5
state orbit = 30.0
state height = 2.5
state zoom = 6.0
state spin = true
state shadows = true
state warm = true
state name = "Specimen"
state picked = ""

on tap3d(id, x, y, z) { picked = id == "" ? "floor at \(fixed(x, 1)), \(fixed(z, 1))" : id }

component Field(title, value) {
    HStack { Text(title).font(.caption); Spacer(); Text(value).font(.caption).color(.secondary).monospaced("digits") }.frame(width: 250)
}

VStack(spacing: 12, alignment: .leading) {
    VStack(spacing: 2, alignment: .leading) {
        Text("3D object viewer with a native form").font(.title)
        Text("Pick a shape, tune the PBR material, orbit and zoom the camera with sliders, flip lights and shadows · click the object to pick it").font(.caption).color(.secondary)
    }
    HStack(spacing: 16, alignment: .top) {
        VStack(spacing: 6, alignment: .leading) {
            Segments(titles: ["Box", "Sphere", "Can", "Voxel"], selected: shape, compact: true).frame(width: 250, height: 28).onChange { shape = newValue }.id("viewer.shape")
            TextField("Name", text: $name).frame(width: 250).id("viewer.name")
            Field(title: "Hue", value: "\(round(hue))°")
            Slider(value: $hue, min: 0, max: 360).frame(width: 250).id("viewer.hue")
            Field(title: "Roughness", value: fixed(rough, 2))
            Slider(value: $rough).frame(width: 250).id("viewer.rough")
            Field(title: "Metalness", value: fixed(metal, 2))
            Slider(value: $metal).frame(width: 250).id("viewer.metal")
            Field(title: "Orbit", value: "\(round(orbit))°")
            Slider(value: $orbit, min: -180, max: 180).frame(width: 250).id("viewer.orbit")
            Field(title: "Distance", value: fixed(zoom, 1))
            Slider(value: $zoom, min: 3, max: 12).frame(width: 250).id("viewer.zoom")
            HStack { Text("Turntable"); Spacer(); Toggle(isOn: $spin).id("viewer.spin") }.frame(width: 250)
            HStack { Text("Shadows"); Spacer(); Toggle(isOn: $shadows).id("viewer.shadows") }.frame(width: 250)
            HStack { Text("Warm key light"); Spacer(); Toggle(isOn: $warm).id("viewer.warm") }.frame(width: 250)
            Text(picked == "" ? " " : "Picked: \(picked)").font(.caption).color(.secondary)
        }
        ZStack(alignment: .bottomLeading) {
            Scene3D(camera: .perspective(fov: 40, position: [sin(orbit * 0.01745) * zoom, height, cos(orbit * 0.01745) * zoom], target: [0, 0.9, 0]), background: "#20242e", shadows: shadows) {
                Light(.ambient, intensity: 0.4)
                Light(.directional, color: warm ? "#ffe4c2" : "#d6e6ff", intensity: 1, direction: [-0.5, -1, -0.35])
                Light(.point, color: hsl((hue + 180) % 360, 80, 60), intensity: 1.2, range: 5).position([2, 2.5, 1.5])
                Mesh(.cylinder).size([5, 0.12, 5]).position([0, -0.06, 0]).material(.pbr("#3a4150", roughness: 0.9))
                Group {
                    if shape == 0 { Mesh(.box).size(1.4).position([0, 0.7, 0]).material(.pbr(hsl(hue, 65, 55), roughness: rough, metalness: metal)) }
                    if shape == 1 { Mesh(.sphere).size(1.6).position([0, 0.8, 0]).material(.pbr(hsl(hue, 65, 55), roughness: rough, metalness: metal)) }
                    if shape == 2 { Mesh(.cylinder).size([1.2, 1.8, 1.2]).position([0, 0.9, 0]).material(.pbr(hsl(hue, 65, 55), roughness: rough, metalness: metal)) }
                    if shape == 3 { Voxels("lantern") }
                }.spin(spin ? [0, 35, 0] : [0, 0, 0]).id(name == "" ? "object" : name)
            }.frame(width: 400, height: 430).cornerRadius(14).clip().id("viewer.scene")
            Text(name).font(.headline).color("#ffffff").padding(h: 12, v: 6).backdrop(blur: 16, saturation: 1.6).cornerRadius(10).padding(12)
        }
    }
}.padding(20)
"""####

    func testNative3dGlass() throws {
        try shoot(Self.pNative3dGlass)
    }
    private static let pNative3dGlass = ####"""
title "Native + 3D: glass over a live scene"
// Core Animation views sit over the Metal layer, so glass() and backdrop() blur the live 3D frames underneath
import g3d

state speed = 1.0
state blur = 24.0
state hud = true
state night = false
state laps = 0

func ring(i) = [cos(i * 0.5236) * 3.2, 0.6 + (i % 3) * 0.5, sin(i * 0.5236) * 3.2]

VStack(spacing: 12, alignment: .leading) {
    VStack(spacing: 2, alignment: .leading) {
        Text("Glass and blur over live 3D").font(.title)
        Text("The scene keeps moving under glass cards, a backdrop-blurred HUD and native controls · drag the sliders, flip the switches").font(.caption).color(.secondary)
    }
    ZStack(alignment: .topLeading) {
        Scene3D(camera: .perspective(fov: 50, position: [0, 4.2, 8], target: [0, 1, 0]), background: night ? "#0a0d16" : "#8fb8e8", fog: [10, 26], fogColor: night ? "#0a0d16" : "#8fb8e8") {
            Light(.ambient, intensity: night ? 0.25 : 0.55)
            Light(.directional, intensity: night ? 0.3 : 0.9, direction: [-0.4, -1, -0.5])
            Light(.point, color: "#ff6bd6", intensity: night ? 2 : 0.6, range: 6).position([0, 2, 0])
            Mesh(.plane).size([40, 1, 40]).color(night ? "#1b2233" : "#cfe3c8")
            for i in range(6) key i {
                Mesh(.box).size(0.7).position(ring(i * 2)).material(.pbr(hsl(i * 60, 70, 58), roughness: 0.3, metalness: 0.3)).spin([0, 60 * speed, 40 * speed])
                Mesh(.sphere).size(0.7).position(ring(i * 2 + 1)).material(.pbr(hsl(i * 60 + 30, 70, 58), roughness: 0.3, metalness: 0.3))
            }
            Group {
                Mesh(.cylinder).size([0.5, 3, 0.5]).position([0, 1.5, 0]).material(.pbr("#e8edf5", roughness: 0.2, metalness: 0.9))
                Mesh(.box).size([4.5, 0.12, 0.3]).position([0, 2.6, 0]).material(.pbr("#ffd36e", roughness: 0.3, metalness: 0.6))
            }.spin([0, 45 * speed, 0])
        }.frame(height: 440).fillWidth()
        VStack(spacing: 10, alignment: .leading) {
            HStack(spacing: 10) {
                VStack(spacing: 2, alignment: .leading) {
                    Text("Liquid glass").font(.headline)
                    Text("glass(radius:) over Metal").font(.caption).color(.secondary)
                }.padding(h: 14, v: 10).glass(radius: 16, interactive: true).id("glass.card")
                HStack(spacing: 8) {
                    Text("Night")
                    Toggle(isOn: $night).id("glass.night")
                }.padding(h: 12, v: 8).glass(radius: 16)
            }
            if hud {
                VStack(spacing: 8, alignment: .leading) {
                    Text("Backdrop HUD").font(.headline).color("#ffffff")
                    Text("Spin speed \(fixed(speed, 1))×").font(.caption).color("#ffffff")
                    Slider(value: $speed, min: 0, max: 4).frame(width: 200).id("glass.speed")
                    Text("Blur radius \(round(blur))").font(.caption).color("#ffffff")
                    Slider(value: $blur, min: 0, max: 60).frame(width: 200).id("glass.blur")
                }.padding(14).backdrop(blur: blur, saturation: 1.8).background("#000000", opacity: 0.18).cornerRadius(16).transition(.fade).id("glass.hud")
            }
        }.padding(14)
        HStack(spacing: 8) {
            Text("HUD")
            Toggle(isOn: $hud).id("glass.hudToggle")
        }.padding(h: 12, v: 8).glass(radius: 16).offset(x: 14, y: 380)
    }.cornerRadius(14).clip().fillWidth().id("glass.stage")
}.padding(20)
"""####

    func testNative3dPanels() throws {
        try shoot(Self.pNative3dPanels)
    }
    private static let pNative3dPanels = ####"""
title "Native + 3D: text and emoji on panels"
// Panel3D(.layers) keeps real text layers (sharp, selectable, tappable); Panel3D(.texture) draws them into a lit, depth-tested quad
import g3d

state message = "Hello from 3D 👋"
state emoji = ["🪐", "🌋", "🧊", "🍄", "🛰️", "🐙"]
state taps = 0
state turn = true
state textured = true

VStack(spacing: 12, alignment: .leading) {
    VStack(spacing: 2, alignment: .leading) {
        Text("Native text and emoji on 3D panels").font(.title)
        Text("Type in the native field: the text updates on both panels · tap an emoji on the front panel · the right panel is a texture, lit and shadowed like a mesh").font(.caption).color(.secondary)
    }
    HStack(spacing: 10) {
        TextField("Message", text: $message).frame(width: 260).id("panels.field")
        Text("Turn")
        Toggle(isOn: $turn).id("panels.turn")
        Text("Texture panel")
        Toggle(isOn: $textured).id("panels.textured")
        Spacer()
        Text("\(taps) emoji taps").font(.caption).color(.secondary).monospaced("digits")
    }
    Scene3D(camera: .perspective(fov: 48, position: [0, 2.4, 7], target: [0, 1.6, 0]), background: "#151a26") {
        Light(.ambient, intensity: 0.5)
        Light(.directional, intensity: 0.9, direction: [-0.3, -1, -0.6])
        Mesh(.plane).size([30, 1, 30]).color("#283044")
        Mesh(.sphere).size(0.8).position([0, 0.4, 1.2]).material(.pbr("#ff9f43", roughness: 0.3)).move([0.8, 0, 0], wrap: [-3, 3])
        Panel3D(width: 3.2) {
            VStack(spacing: 10) {
                Text(message).font(size: 20, weight: .bold)
                HStack(spacing: 6) {
                    for e, i in emoji key i {
                        Text(e).font(size: 26).padding(4).background("#ffffff14").cornerRadius(8).onTap { taps += 1 }.id("emoji\(i)")
                    }
                }
                Text("Real layers: crisp at any angle").font(.caption).color(.secondary)
            }.padding(16).frame(width: 300).background(.card).cornerRadius(18)
        }.position([-1.6, 1.9, 0]).rotation([0, turn ? 18 : 0, 0]).animation(0.4).id("panel.layers")
        if textured {
            Panel3D(.texture, width: 2.6) {
                VStack(spacing: 8) {
                    Text("🧭").font(size: 44)
                    Text(message).font(size: 18, weight: .semibold).color("#ffffff")
                    Text("Texture mode: lit and depth-tested").font(.caption).color("#ffffffaa")
                }.padding(14).frame(width: 240).background("#3a5bd9").cornerRadius(18)
            }.position([1.9, 1.7, -0.4]).spin(turn ? [0, 25, 0] : [0, 0, 0]).id("panel.texture")
        }
    }.frame(height: 400).fillWidth().cornerRadius(14).clip().id("panels.scene")
}.padding(20)
"""####

    func testLoom3d() throws {
        try shoot(Self.pLoom3d)
    }
    private static let pLoom3d = ####"""
title "Loom3D"
import g3d

voxels sprout(palette: ["g": "#4caf50", "d": "#2e7d32", "b": "#8d6e63", "o": "#ff9f43"], size: [3, 4, 3], data: """
... .b. ...
... .b. ...
.g. gdg .g.
... .o. ...
""", scale: 0.35)

state spin = true
state picked = "Click a shape"
state dark = false
state sounds = true
state volume = 0.6
state saved = 0
state name = ""

on tap3d(id, x, y, z) { picked = id == "" ? "Ground at \(round(x)), \(round(z))" : "Picked \(id)" }

component Demo(title, note) {
    VStack(spacing: 6, alignment: .leading) {
        Text(title).font(.headline)
        Text(note).font(.caption).color(.secondary)
        VStack(spacing: 10, alignment: .leading) { content }.padding(14).background(.card).cornerRadius(14).fillWidth()
    }
}

ScrollView {
    VStack(spacing: 22, alignment: .leading) {
        VStack(spacing: 4, alignment: .leading) {
            Text("Loom3D").font(.largeTitle)
            Text("Metal 3D scenes: meshes, voxels, lights, shadows, motion, picking, and real views in 3D").color(.secondary)
        }

        Demo(title: "A 3D scene", note: "Scene3D(camera:) with lights, shadows, PBR materials, a voxel model, spin and move; click a shape") {
            HStack(spacing: 10) {
                Text(picked).font(.caption).color(.secondary)
                Spacer()
                Text("Spin")
                Toggle(isOn: $spin).id("g3d.spin")
            }
            Scene3D(camera: .perspective(fov: 45, position: [0, 4, 9], target: [0, 0.8, 0]), background: "#1d2433", fog: [12, 30]) {
                Light(.ambient, intensity: 0.6)
                Light(.directional, intensity: 0.9, direction: [-0.5, -1, -0.4])
                Light(.point, color: "#ff9f43", intensity: 1.2, range: 6).position([2, 2, 1])
                Terrain(size: [40, 40], cell: 0.5, height: .noise(seed: 11, amplitude: 0.8, scale: 3, octaves: 3),
                        colors: [[0, "#304756"], [0.5, "#486b67"], [0.8, "#849475"]])
                    .position([0, -0.48, 0]).id("terrain")
                Mesh(.box).size(1.2).position([-2.2, 0.6, 0]).material(.pbr("#e5484d", roughness: 0.4)).spin(spin ? [0, 40, 0] : [0, 0, 0]).id("box")
                Mesh(.sphere).size(1.3).position([0, 0.65, -0.5]).material(.pbr("#4c8bf5", roughness: 0.2, metalness: 0.6)).id("sphere")
                Mesh(.cylinder).size([0.9, 1.6, 0.9]).position([2.2, 0.8, 0]).material(.lambert("#34c759")).spin(spin ? [30, 0, 0] : [0, 0, 0]).id("cylinder")
                Voxels("sprout").position([0, 0, 2]).spin(spin ? [0, -60, 0] : [0, 0, 0]).id("sprout")
                Mesh(.box).size([0.5, 0.3, 0.8]).position([0, 0.15, 3.5]).color("#ffd166").move([2, 0, 0], wrap: [-5, 5]).id("cart")
            }.frame(height: 300).fillWidth().cornerRadius(12).clip().id("scene3d")
        }
    }.padding(20)
}.background(.surface)
"""####

    func testLoom3dNative() throws {
        try shoot(Self.pLoom3dNative)
    }
    private static let pLoom3dNative = ####"""
title "Loom3D with native views"
import g3d

voxels sprout(palette: ["g": "#4caf50", "d": "#2e7d32", "b": "#8d6e63", "o": "#ff9f43"], size: [3, 4, 3], data: """
... .b. ...
... .b. ...
.g. gdg .g.
... .o. ...
""", scale: 0.35)

state spin = true
state picked = "Click a shape"
state dark = false
state sounds = true
state volume = 0.6
state saved = 0
state name = ""

on tap3d(id, x, y, z) { picked = id == "" ? "Ground at \(round(x)), \(round(z))" : "Picked \(id)" }

component Demo(title, note) {
    VStack(spacing: 6, alignment: .leading) {
        Text(title).font(.headline)
        Text(note).font(.caption).color(.secondary)
        VStack(spacing: 10, alignment: .leading) { content }.padding(14).background(.card).cornerRadius(14).fillWidth()
    }
}

ScrollView {
    VStack(spacing: 22, alignment: .leading) {
        VStack(spacing: 4, alignment: .leading) {
            Text("Loom3D with native views").font(.largeTitle)
            Text("Real controls in a 3D scene and a native field over it (one Scene3D per view, so this is its own page)").color(.secondary)
        }

        Demo(title: "3D with native views", note: "Panel3D(.layers) puts real controls in the scene (taps, focus, VoiceOver work); a native text field floats over the Metal layer") {
            ZStack(alignment: .topLeading) {
                Scene3D(camera: .perspective(fov: 50, position: [0, 2.6, 6.2], target: [0, 1.9, 0]), background: dark ? "#0f131c" : "#2a3550") {
                    Light(.ambient, intensity: 0.7)
                    Light(.directional, intensity: 0.85, direction: [-0.45, -1, -0.55])
                    Mesh(.plane).size([30, 1, 30]).color("#34405a")
                    Mesh(.sphere).size(0.9).position([2.6, 0.45, -0.6]).material(.pbr("#ff9f43", roughness: 0.35))
                    Mesh(.box).size(0.7).position([-2.7, 0.35, -1.2]).color("#e5484d").spin([0, 30, 0])
                    Panel3D(width: 3.4) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Settings in 3D").font(size: 17, weight: .bold)
                            HStack { Text("Sounds"); Spacer(); Toggle(isOn: $sounds).id("panel.sounds") }
                            HStack { Text("Dark scene"); Spacer(); Toggle(isOn: $dark).id("panel.dark") }
                            Slider(value: $volume).id("panel.volume")
                            Button(saved == 0 ? "Save" : "Saved \(saved)×") { saved += 1 }.padding(h: 14, v: 7).background("#4c8bf5").foreground("#ffffff").cornerRadius(10).id("panel.save")
                        }.padding(16).frame(width: 260).background("#ffffff").cornerRadius(16)
                    }.position([-0.4, 2.2, 0]).rotation([0, 16, 0]).id("panel")
                }.frame(height: 320).fillWidth()
                VStack(spacing: 6, alignment: .leading) {
                    TextField("Native field over the scene", text: $name).frame(width: 220).id("g3d.field")
                    if name != "" { Text("Typed: \(name)").font(.caption).color("#ffffff") }
                }.padding(12)
            }.cornerRadius(12).clip().id("scene3d.native")
        }
    }.padding(20)
}.background(.surface)
"""####

    func testPhysicsCharacter3d() throws {
        try shoot(Self.pPhysicsCharacter3d)
    }
    private static let pPhysicsCharacter3d = ####"""
import g3d
state vx = 0
state vz = 0
state grounded = true

on key(code, down) {
    let s = down ? 3.5 : 0
    if code == "left" || code == "a" { vx = -s }
    if code == "right" || code == "d" { vx = s }
    if code == "up" || code == "w" { vz = -s }
    if code == "down" || code == "s" { vz = s }
    if code == "space" && down { g3d.jump("hero") }
    g3d.walk("hero", vx, vz)
}
on tick(dt) { grounded = g3d.grounded("hero") ?? false }

VStack(spacing: 10, alignment: .leading) {
    Text("3D character controller").font(.title)
    Text("Click the scene, walk with the arrows or WASD, jump with Space. \(grounded ? "On the ground" : "In the air")").font(.caption).color(.secondary)
    HStack(spacing: 8) {
        Button("Walk right") { g3d.walk("hero", 3, 0) }
        Button("Stop") { g3d.walk("hero", 0, 0) }
        Button("Jump") { g3d.jump("hero") }
        Button("Reset") { g3d.reset() }
    }
    Scene3D(camera: .follow("hero", offset: [0, 6, 9], smoothing: 0.2), background: "#182234") {
        Light(.ambient, intensity: 0.5)
        Light(.directional, direction: [-0.5, -1, -0.4], intensity: 0.9)
        Mesh(.plane).size([40, 1, 40]).color("#3d5a73").body3d(.static)
        for i in range(4) key i {
            Mesh(.box).size([2, 0.25 * (i + 1), 3]).position([3 + i * 2, 0.125 * (i + 1), 0]).color("#7d8fb3").body3d(.static)
        }
        Mesh(.box).size([6, 0.2, 3]).position([2, 0.6, -5]).rotation([0, 0, 18]).color("#92a1c2").body3d(.static)
        Mesh(.box).size([3, 0.2, 3]).position([-6, 0.1, 0]).color("#f5a568").body3d(.kinematic, velocity: [0, 0, 1.2]).move([0, 0, 1.2], wrap: [-6, 6])
        for i in range(5) key i {
            Mesh(.box).size(0.5).position([-2 + i * 0.6, 0.25, 3]).color("#76d9c9").body3d(.dynamic, material: .wood)
        }
        Mesh(.box).size([0.6, 1.8, 0.6]).position([0, 1.5, 0]).color("#ffcc66").body3d(.character, step: 0.3, slope: 40, jump: 5.5).id("hero")
    }.frame(height: 420)
}.padding(16)
"""####

    func testPhysicsVehicleRagdoll3d() throws {
        try shoot(Self.pPhysicsVehicleRagdoll3d)
    }
    private static let pPhysicsVehicleRagdoll3d = ####"""
import g3d
state throttle = 0
state steer = 0
state brake = 0
state speed = 0

component Hinge(id, size, at, to, pin, lower, upper, color) {
    Mesh(.box).size(size).position(at).color(color).body3d(.dynamic, friction: 0.8)
        .joint3d(to: to, kind: .hinge, at: pin, axis: [1, 0, 0], lower: lower, upper: upper).id(id)
}

component Ball(id, size, at, to, pin, color) {
    Mesh(.box).size(size).position(at).color(color).body3d(.dynamic, friction: 0.8).joint3d(to: to, kind: .ball, at: pin).id(id)
}

component Ragdoll(id, x = 0, z = 0, y = 0, color = "#ffcc66") {
    Group {
        Mesh(.box).size([0.36, 0.2, 0.2]).position([x, y + 1.0, z]).color(color).body3d(.dynamic, friction: 0.8).id(id + ".pelvis")
        Hinge(id: id + ".torso", size: [0.4, 0.45, 0.22], at: [x, y + 1.33, z], to: id + ".pelvis", pin: [0, -0.22, 0], lower: -30, upper: 60, color: color)
        Hinge(id: id + ".head", size: [0.24, 0.26, 0.24], at: [x, y + 1.72, z], to: id + ".torso", pin: [0, -0.13, 0], lower: -40, upper: 40, color: color)
        for s in [-1, 1] key s {
            Ball(id: id + ".arm" + s, size: [0.12, 0.34, 0.12], at: [x + s * 0.29, y + 1.38, z], to: id + ".torso", pin: [0, 0.17, 0], color: color)
            Hinge(id: id + ".forearm" + s, size: [0.1, 0.3, 0.1], at: [x + s * 0.29, y + 1.06, z], to: id + ".arm" + s, pin: [0, 0.15, 0], lower: 0, upper: 140, color: color)
            Ball(id: id + ".thigh" + s, size: [0.15, 0.42, 0.15], at: [x + s * 0.1, y + 0.69, z], to: id + ".pelvis", pin: [0, 0.21, 0], color: color)
            Hinge(id: id + ".shin" + s, size: [0.13, 0.4, 0.13], at: [x + s * 0.1, y + 0.27, z], to: id + ".thigh" + s, pin: [0, 0.2, 0], lower: -140, upper: 0, color: color)
        }
    }
}

on key(code, down) {
    if code == "up" || code == "w" { throttle = down ? 1 : 0 }
    if code == "down" || code == "s" { throttle = down ? -0.6 : 0 }
    if code == "left" || code == "a" { steer = down ? -1 : 0 }
    if code == "right" || code == "d" { steer = down ? 1 : 0 }
    if code == "space" { brake = down ? 1 : 0 }
    g3d.drive("car", throttle, steer, brake)
}
on tick(dt) { speed = g3d.vehicle("car")?.speed ?? 0 }

VStack(spacing: 10, alignment: .leading) {
    Text("Vehicle & ragdolls").font(.title)
    Text("Click the scene: arrows or WASD drive, Space brakes. Speed \(fixed(speed, 1)) m/s").font(.caption).color(.secondary).monospaced("digits")
    HStack(spacing: 8) {
        Button("Drive") { g3d.drive("car", 1, 0) }
        Button("Turn") { g3d.drive("car", 0.7, 1) }
        Button("Brake") { g3d.drive("car", 0, 0, 1) }
        Button("Reset") { g3d.reset() }
    }
    Scene3D(camera: .follow("car", offset: [0, 7, 10], smoothing: 0.25), background: "#182234") {
        Light(.ambient, intensity: 0.5)
        Light(.directional, direction: [-0.5, -1, -0.4], intensity: 0.9)
        Mesh(.plane).size([120, 1, 120]).color("#3d5a73").body3d(.static, friction: 1)
        Mesh(.box).size([6, 0.4, 4]).position([0, 0.1, -14]).rotation([-8, 0, 0]).color("#92a1c2").body3d(.static)
        Mesh(.box).size([1.6, 0.5, 3]).position([0, 1, 0]).color("#e5484d").body3d(.vehicle, engine: 9, steer: 32, hertz: 4, damping: 0.5, travel: 0.3, grip: 1.3).id("car")
        for i in range(4) key i {
            Mesh(.cylinder).size([0.7, 0.3, 0.7]).rotation([0, 0, 90]).position([i % 2 == 0 ? -0.9 : 0.9, 0.75, i < 2 ? -1.1 : 1.1]).color("#222222").body3d(.wheel, vehicle: "car", drive: i >= 2)
        }
        Ragdoll(id: "bob", x: -3, z: -8, y: 0.5)
        Ragdoll(id: "ann", x: 3, z: -10, y: 2, color: "#76d9c9")
    }.frame(height: 440)
}.padding(16)
"""####

    func testPhysicsSoftCloth3d() throws {
        try shoot(Self.pPhysicsSoftCloth3d)
    }
    private static let pPhysicsSoftCloth3d = ####"""
import g3d

VStack(spacing: 10, alignment: .leading) {
    Text("3D soft bodies & cloth").font(.title)
    Text("Pull the mesh, cloth or rope across the platform.").font(.caption).color(.secondary)
    Button("Reset") { g3d.reset() }
    Scene3D(camera: .ortho(size: 9, position: [6, 4, 12], target: [0, 1.9, 0]), background: "#182234", seed: 7, shadows: false) {
        Light(.ambient, color: "#c5dafd", intensity: 0.6)
        Light(.directional, direction: [-1, -2, -1], intensity: 1.1)
        Mesh(.box).size([9, 0.3, 6]).position([0, -0.15, 0]).color("#465672").body3d(.static)
        Mesh(.sphere).size([1.6, 1.5, 1.6]).position([-2, 2.2, 0.9]).color("#63cde6")
            .body3d(.soft, pressure: 1, compressibility: 0.8, minVolume: 0.52, stiffness: 0.65, particles: 24, drag: true).id("bubble")
        Mesh(.plane).size([2.1, 1.6, 0.1]).position([0.35, 2.85, -0.5]).color("#f2aa72")
            .body3d(.cloth, pinned: true, tear: 1.7, particles: 30, drag: true).id("cloth")
        Mesh(.box).size([1.8, 0.09, 0.09]).position([2.0, 3.2, 1.4]).color("#cda1f3")
            .body3d(.rope, pinned: true, particles: 14, drag: true).id("rope")
    }.frame(width: 400, height: 318).cornerRadius(12).clip()
}.padding(16)
"""####

    func testNative3dPanelsTextured() throws {
        try shoot(Self.pNative3dPanelsTextured)
    }
    private static let pNative3dPanelsTextured = ####"""
title "Native + 3D: text and emoji on panels"
// Panel3D(.layers) keeps real text layers (sharp, selectable, tappable); Panel3D(.texture) draws them into a lit, depth-tested quad
import g3d

state message = "Hello from 3D 👋"
state emoji = ["🪐", "🌋", "🧊", "🍄", "🛰️", "🐙"]
state taps = 0
state turn = true
state textured = true

VStack(spacing: 12, alignment: .leading) {
    VStack(spacing: 2, alignment: .leading) {
        Text("Native text and emoji on 3D panels").font(.title)
        Text("Type in the native field: the text updates on both panels · tap an emoji on the front panel · the right panel is a texture, lit and shadowed like a mesh").font(.caption).color(.secondary)
    }
    HStack(spacing: 10) {
        TextField("Message", text: $message).frame(width: 260).id("panels.field")
        Text("Turn")
        Toggle(isOn: $turn).id("panels.turn")
        Text("Texture panel")
        Toggle(isOn: $textured).id("panels.textured")
        Spacer()
        Text("\(taps) emoji taps").font(.caption).color(.secondary).monospaced("digits")
    }
    Scene3D(camera: .perspective(fov: 48, position: [0, 2.4, 7], target: [0, 1.6, 0]), background: "#151a26") {
        Light(.ambient, intensity: 0.5)
        Light(.directional, intensity: 0.9, direction: [-0.3, -1, -0.6])
        Mesh(.plane).size([30, 1, 30]).color("#283044")
        Mesh(.sphere).size(0.8).position([0, 0.4, 1.2]).material(.pbr("#ff9f43", roughness: 0.3)).move([0.8, 0, 0], wrap: [-3, 3])
        Panel3D(.texture, width: 3.2) {
            VStack(spacing: 10) {
                Text(message).font(size: 20, weight: .bold)
                HStack(spacing: 6) {
                    for e, i in emoji key i {
                        Text(e).font(size: 26).padding(4).background("#ffffff14").cornerRadius(8).onTap { taps += 1 }.id("emoji\(i)")
                    }
                }
                Text("Real layers: crisp at any angle").font(.caption).color(.secondary)
            }.padding(16).frame(width: 300).background(.card).cornerRadius(18)
        }.position([-1.6, 1.9, 0]).rotation([0, turn ? 18 : 0, 0]).animation(0.4).id("panel.layers")
        if textured {
            Panel3D(.texture, width: 2.6) {
                VStack(spacing: 8) {
                    Text("🧭").font(size: 44)
                    Text(message).font(size: 18, weight: .semibold).color("#ffffff")
                    Text("Texture mode: lit and depth-tested").font(.caption).color("#ffffffaa")
                }.padding(14).frame(width: 240).background("#3a5bd9").cornerRadius(18)
            }.position([1.9, 1.7, -0.4]).spin(turn ? [0, 25, 0] : [0, 0, 0]).id("panel.texture")
        }
    }.frame(height: 400).fillWidth().cornerRadius(14).clip().id("panels.scene")
}.padding(20)
"""####

    func testLoom3dNativeTextured() throws {
        try shoot(Self.pLoom3dNativeTextured)
    }
    private static let pLoom3dNativeTextured = ####"""
title "Loom3D with native views"
import g3d

voxels sprout(palette: ["g": "#4caf50", "d": "#2e7d32", "b": "#8d6e63", "o": "#ff9f43"], size: [3, 4, 3], data: """
... .b. ...
... .b. ...
.g. gdg .g.
... .o. ...
""", scale: 0.35)

state spin = true
state picked = "Click a shape"
state dark = false
state sounds = true
state volume = 0.6
state saved = 0
state name = ""

on tap3d(id, x, y, z) { picked = id == "" ? "Ground at \(round(x)), \(round(z))" : "Picked \(id)" }

component Demo(title, note) {
    VStack(spacing: 6, alignment: .leading) {
        Text(title).font(.headline)
        Text(note).font(.caption).color(.secondary)
        VStack(spacing: 10, alignment: .leading) { content }.padding(14).background(.card).cornerRadius(14).fillWidth()
    }
}

ScrollView {
    VStack(spacing: 22, alignment: .leading) {
        VStack(spacing: 4, alignment: .leading) {
            Text("Loom3D with native views").font(.largeTitle)
            Text("Real controls in a 3D scene and a native field over it (one Scene3D per view, so this is its own page)").color(.secondary)
        }

        Demo(title: "3D with native views", note: "Panel3D(.layers) puts real controls in the scene (taps, focus, VoiceOver work); a native text field floats over the Metal layer") {
            ZStack(alignment: .topLeading) {
                Scene3D(camera: .perspective(fov: 50, position: [0, 2.6, 6.2], target: [0, 1.9, 0]), background: dark ? "#0f131c" : "#2a3550") {
                    Light(.ambient, intensity: 0.7)
                    Light(.directional, intensity: 0.85, direction: [-0.45, -1, -0.55])
                    Mesh(.plane).size([30, 1, 30]).color("#34405a")
                    Mesh(.sphere).size(0.9).position([2.6, 0.45, -0.6]).material(.pbr("#ff9f43", roughness: 0.35))
                    Mesh(.box).size(0.7).position([-2.7, 0.35, -1.2]).color("#e5484d").spin([0, 30, 0])
                    Panel3D(.texture, width: 3.4) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Settings in 3D").font(size: 17, weight: .bold)
                            HStack { Text("Sounds"); Spacer(); Toggle(isOn: $sounds).id("panel.sounds") }
                            HStack { Text("Dark scene"); Spacer(); Toggle(isOn: $dark).id("panel.dark") }
                            Slider(value: $volume).id("panel.volume")
                            Button(saved == 0 ? "Save" : "Saved \(saved)×") { saved += 1 }.padding(h: 14, v: 7).background("#4c8bf5").foreground("#ffffff").cornerRadius(10).id("panel.save")
                        }.padding(16).frame(width: 260).background("#ffffff").cornerRadius(16)
                    }.position([-0.4, 2.2, 0]).rotation([0, 16, 0]).id("panel")
                }.frame(height: 320).fillWidth()
                VStack(spacing: 6, alignment: .leading) {
                    TextField("Native field over the scene", text: $name).frame(width: 220).id("g3d.field")
                    if name != "" { Text("Typed: \(name)").font(.caption).color("#ffffff") }
                }.padding(12)
            }.cornerRadius(12).clip().id("scene3d.native")
        }
    }.padding(20)
}.background(.surface)
"""####

    func testNativeRing() throws { try shoot(Self.pLoom3dNative, ["--key", "tab", "--key", "tab", "--key", "tab", "--key", "tab", "--key", "tab"]) }
    func testNativeTap() throws { try shoot(Self.pNative3dPanels, ["--tap", "emoji1"]) }
}
