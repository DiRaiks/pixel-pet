import PetCore
import PetSprites
import SwiftUI

struct AppearanceSettings: View {
    @Bindable var model: SettingsModel
    @State private var pose = PetState.idle
    @Environment(\.colorScheme) private var scheme

    private var look: Look {
        Look.resolve(skin: model.selectedSkin, accessory: model.accessory, figure: model.figure, on: Date())
    }

    var body: some View {
        let night = scheme == .dark || pose == .sleep
        ZStack(alignment: .bottom) {
            if let landscape = night ? PreviewLandscape.night : PreviewLandscape.day {
                Image(decorative: landscape, scale: 1).interpolation(.none).resizable()
            }
            PreviewActor(look: look, scale: model.scale, pose: pose, pace: model.animationPace, running: model.isOpen)
                .padding(.bottom, CGFloat(60 - 6 * model.scale))
            Picker(L("Preview", "Предпросмотр"), selection: $pose) {
                Text(L("Rest", "Отдых")).tag(PetState.idle)
                Text(L("Work", "Работа")).tag(PetState.working)
                Text(L("Sleep", "Сон")).tag(PetState.sleep)
            }
            .labelsHidden().pickerStyle(.segmented).frame(width: 232)
            .padding(3).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10)).padding(.bottom, 12)
        }
        .frame(height: 240)
        .clipShape(RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(.primary.opacity(0.08)))
        SettingsGroup {
            SettingRow(L("Character", "Персонаж")) {
                Picker(L("Character", "Персонаж"), selection: $model.figure) {
                    ForEach(Choices.figures, id: \.name) { Text($0.title).tag($0.name) }
                }
                .pickerStyle(.segmented).frame(width: 246)
            }
            if model.figure == Figure.lidman.rawValue {
                SettingRow(L("Color and accessory", "Цвет и аксессуар")) {
                    Text(L("LM has a fixed look", "У LM свой образ")).foregroundStyle(.secondary)
                }
            } else {
                SettingRow(L("Color", "Цвет"), Choices.skins.first { $0.name == model.selectedSkin }?.title) {
                    HStack(spacing: 5) {
                        ForEach(Choices.skins, id: \.name) { choice in
                            Swatch(name: choice.name, title: choice.title, selected: model.selectedSkin == choice.name) {
                                model.selectedSkin = choice.name
                            }
                        }
                    }
                }
                if model.figure == Figure.cube.rawValue {
                    SettingRow(L("Accessory", "Аксессуар")) {
                        Picker(L("Accessory", "Аксессуар"), selection: $model.accessory) {
                            ForEach(Choices.accessories, id: \.name) { Text($0.title).tag($0.name) }
                        }
                    }
                } else {
                    SettingRow(L("Accessory", "Аксессуар")) {
                        Text(L("The paperclip wears none", "Скрепка без аксессуаров")).foregroundStyle(.secondary)
                    }
                }
            }
            SettingRow(L("Size", "Размер")) {
                Picker(L("Size", "Размер"), selection: $model.scale) {
                    ForEach(Array(PetConfig.scaleRange), id: \.self) { Text("×\($0)").tag($0) }
                }
                .pickerStyle(.segmented).frame(width: 246).monospacedDigit()
            }
        }
    }
}

private struct Swatch: View {
    let name: String
    let title: String
    let selected: Bool
    let choose: () -> Void
    @State private var hovered = false

    var body: some View {
        let c = Skin.named(name).fill
        let color = Color(red: Double(c.r) / 255, green: Double(c.g) / 255, blue: Double(c.b) / 255)
        Button(action: choose) {
            ZStack {
                if name == Look.daily {
                    Circle().fill(.primary.opacity(0.07))
                    Image(systemName: "shuffle").font(.system(size: 12, weight: .medium))
                } else {
                    Circle().fill(color)
                    Circle().strokeBorder(.primary.opacity(0.12))
                }
            }
            .frame(width: 23, height: 23).padding(4)
            .overlay {
                if selected { Circle().strokeBorder(.tint, lineWidth: 2) }
                else if hovered { Circle().strokeBorder(.secondary.opacity(0.5)) }
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(title).accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Isolate the frame clock from the surrounding controls. Only this sprite updates while it plays.
private struct PreviewActor: View {
    let look: Look
    let scale: Int
    let pose: PetState
    let pace: AnimationPace
    let running: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var player = PetPlayer(base: .idle)
    @State private var playID = 0
    @State private var playedID = 0

    private struct Playback: Equatable {
        let pose: PetState
        let pace: AnimationPace
        let animate: Bool
        let playID: Int
    }

    var body: some View {
        let playback = Playback(pose: pose, pace: pace, animate: running && !reduceMotion, playID: playID)
        let showing = player.base == pose && playback.animate
        let state = showing ? player.state : pose
        let frame = showing ? player.frame : 0
        Button {
            playID += 1
        } label: {
            if let image = SpriteFactory.frame(for: state, index: frame, agentCubes: false, look: look).previewImage(scale: scale) {
                Image(decorative: image, scale: 1).interpolation(.none)
            }
        }
        .buttonStyle(.plain).disabled(reduceMotion)
        .accessibilityLabel(L("Make the pet hop", "Питомец подпрыгнет"))
        .task(id: playback) {
            player = PetPlayer(base: playback.pose)
            guard playback.animate else { return }
            if playback.playID != playedID {
                playedID = playback.playID
                player.play(.hop)
            }
            while !Task.isCancelled {
                let elapsed = player.timeToNextFrame
                guard elapsed.isFinite else { return }
                let speed = playback.pace.rate(for: player.state, reduceMotion: false)
                do { try await Task.sleep(for: .seconds(elapsed / speed)) } catch { return }
                player.advance(by: elapsed)
            }
        }
    }
}

private extension PixelCanvas {
    /// Scale before SwiftUI composites the clipped scene. This also keeps screenshots crisp at 1×.
    func previewImage(scale: Int) -> CGImage? {
        guard let source = makeImage(),
              let context = CGContext(data: nil, width: width * scale, height: height * scale, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .none
        context.draw(source, in: CGRect(x: 0, y: 0, width: width * scale, height: height * scale))
        return context.makeImage()
    }
}

/// Static 3 pt pixels behind the preview only. The desktop sprite keeps its transparent background.
private enum PreviewLandscape {
    static let day = draw(night: false)
    static let night = draw(night: true)

    private static func draw(night: Bool) -> CGImage? {
        let width = 176, height = 80, ground = 60
        var image = PixelCanvas(width: width, height: height)
        let sky = night ? [RGBA(0x28245C), RGBA(0x524B94), RGBA(0x957FBA)]
                        : [RGBA(0xB6BEF6), RGBA(0xE5D6FF), RGBA(0xFFE4CB)]
        func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: RGBA) {
            for j in y..<(y + h) {
                for i in x..<(x + w) { image.set(i, j, color) }
            }
        }
        for y in 0..<ground {
            let start = y < 36 ? 0 : 1
            let t = y < 36 ? Double(y) / 36 : Double(y - 36) / 24
            let a = sky[start], b = sky[start + 1]
            func blend(_ x: UInt8, _ y: UInt8) -> UInt32 { UInt32((Double(x) * (1 - t) + Double(y) * t).rounded()) }
            rect(0, y, width, 1, RGBA(blend(a.r, b.r) << 16 | blend(a.g, b.g) << 8 | blend(a.b, b.b)))
        }
        func disc(_ x: Int, _ y: Int, _ r: Int, _ color: RGBA) {
            for j in -r...r {
                let dx = Int(Double(r * r - j * j).squareRoot().rounded())
                rect(x - dx, y + j, 2 * dx + 1, 1, color)
            }
        }
        if night {
            for i in 1...34 {
                let x = i * 73 % width, y = 2 + i * 31 % 38
                rect(x, y, 1, 1, RGBA(0xD6CEFF))
                if i.isMultiple(of: 9) {
                    rect(x - 1, y, 3, 1, RGBA(0xFFF4CD))
                    rect(x, y - 1, 1, 3, RGBA(0xFFF4CD))
                }
            }
            disc(138, 14, 7, RGBA(0xFFF1C8))
            disc(141, 12, 6, RGBA(0x3B3779))
        } else {
            disc(138, 15, 8, RGBA(0xFFE5AD))
            disc(138, 14, 7, RGBA(0xFFF4CD))
        }
        for (x, y) in [(28, 13), (147, 25), (9, 29), (63, 24)] {
            let shade = RGBA(night ? 0x7773B3 : 0xFFF7F2)
            rect(x - 10, y, 22, 1, shade)
            rect(x - 7, y - 1, 16, 1, shade)
            rect(x - 5, y - 3, 7, 2, shade)
            rect(x - 3, y - 4, 4, 1, shade)
            rect(x + 2, y - 2, 4, 1, shade)
            rect(x + 14, y, 4, 1, shade)
        }
        func hills(_ points: [(Int, Int)], _ color: RGBA) {
            for (a, b) in zip(points, points.dropFirst()) {
                for x in a.0..<b.0 {
                    let rise = a.1 + (b.1 - a.1) * (x - a.0) / (b.0 - a.0)
                    rect(x, ground - rise, 1, rise, color)
                }
            }
        }
        hills([(0, 16), (16, 13), (37, 22), (60, 10), (69, 13), (93, 6), (126, 18), (141, 12), (162, 21), (176, 17)],
              RGBA(night ? 0x5E5C9E : 0xB6ACD9))
        hills([(0, 13), (18, 17), (39, 9), (57, 8), (76, 3), (102, 5), (130, 12), (148, 8), (168, 15), (176, 14)],
              RGBA(night ? 0x4F508C : 0x9C96CC))
        let far = RGBA(night ? 0x3B427A : 0x8786B9), near = RGBA(night ? 0x2B315C : 0x615D9A)
        hills([(0, 10), (25, 8), (50, 3), (93, 1), (125, 4), (155, 9), (176, 12)], far)
        func pine(_ x: Int, _ y: Int, _ h: Int, _ color: RGBA) {
            rect(x, y - h, 1, h, color)
            for layer in 0...2 {
                let top = y - h + layer * h / 5
                for j in 1...(h * 2 / 5) {
                    let span = (j + layer) / 2
                    rect(x - span, top + j, 2 * span + 1, 1, color)
                }
            }
        }
        for i in 0...7 {
            pine(5 * i, ground - 3, 13 - i * 7 % 8, far)
            pine(width - 5 * i - 1, ground - 3, 11 - i * 5 % 7, far)
        }
        for (x, h) in [(3, 20), (13, 14), (26, 10), (37, 6), (141, 8), (158, 15), (170, 20), (176, 12)] {
            pine(x, ground, h, near)
        }
        let edge = RGBA(night ? 0x626BA8 : 0xC8C0EB)
        rect(0, ground - 1, width, 1, edge)
        rect(0, ground, width, height - ground, RGBA(night ? 0x485085 : 0xAAA7D7))
        for i in 1...88 { rect(i * 41 % width, ground + 1 + i * 11 % 19, 1 + i % 3, 1, edge) }
        for i in 0..<24 {
            let x = (i * 43 + 3) % width, y = ground + i % 6 + 1
            guard x < 47 || x > 129 else { continue }
            rect(x, y - 1, 1, 2, near)
            rect(x + 1, y, 2, 1, near)
            if !i.isMultiple(of: 3) { rect(x, y - 2, 1, 1, RGBA(i.isMultiple(of: 2) ? 0xFFE681 : 0xFFB2A1)) }
        }
        return image.previewImage(scale: 3)
    }
}
