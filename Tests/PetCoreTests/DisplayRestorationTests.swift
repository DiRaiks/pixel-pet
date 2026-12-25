import Foundation
import Testing
@testable import PetCore

@Suite struct DisplayRestorationTests {
    private let size = PetSize(width: 128, height: 128)
    private let saved = PetPoint(x: 2160, y: 300)

    private func screen(_ id: String, x: Double, y: Double = 0, width: Double = 1280, dock: Double = 0) -> PetScreen {
        PetScreen(frame: PetRect(x: x, y: y, width: width, height: 900),
                  visible: PetRect(x: x, y: y + dock, width: width, height: 876 - dock), displayID: id)
    }

    @Test func followsTheDisplayEvenWhenTheOldPointIsStillOnScreen() throws {
        let original = [screen("A", x: 0), screen("B", x: 1280, width: 1920)]
        let swapped = [screen("B", x: 0, width: 1920), screen("A", x: 1920)]
        let position = try #require(DeskPosition(origin: saved, size: size, screens: original))
        #expect(Placement.resolve(saved: saved, desk: position, size: size, screens: swapped) == PetPoint(x: 880, y: 300))
        let moved = [original[0], screen("B", x: -1920, y: -400, width: 1920)]
        #expect(Placement.resolve(saved: saved, desk: position, size: size, screens: moved) == PetPoint(x: -1040, y: -100))
    }

    @Test func temporaryFallbackDoesNotAdoptAnotherDisplay() throws {
        let screens = [screen("A", x: 0), screen("B", x: 1280)]
        let position = try #require(DeskPosition(origin: saved, size: size, screens: screens))
        let temporary = [screens[0], screen("C", x: 1280)]
        #expect(Placement.resolve(saved: saved, desk: position, size: size, screens: temporary)
                == Placement.resolve(saved: nil, size: size, screens: temporary))
        #expect(Placement.resolve(saved: saved, desk: position, size: size, screens: []) == PetPoint(x: 24, y: 24))
        #expect(Placement.resolve(saved: saved, desk: position, size: size, screens: screens) == saved)
        let manual = PetPoint(x: 75, y: 90)
        let replacement = try #require(DeskPosition(origin: manual, size: size, screens: temporary))
        #expect(Placement.resolve(saved: manual, desk: replacement, size: size, screens: screens) == manual)
    }

    @Test func clampsTemporarilyWhenResolutionOrDockChanges() throws {
        let original = [screen("B", x: 1280)]
        let position = try #require(DeskPosition(origin: saved, size: size, screens: original))
        let smaller = [screen("B", x: -800, width: 800, dock: 350)]
        #expect(Placement.resolve(saved: saved, desk: position, size: size, screens: smaller) == PetPoint(x: -128, y: 350))
        #expect(Placement.resolve(saved: saved, desk: position, size: size, screens: original) == saved)
    }

    @Test func oldConfigOnlyMigratesWhenTheSavedPointCanBeLocated() throws {
        let data = Data(#"{"origin":{"x":2160,"y":300},"scale":6}"#.utf8)
        var config = try JSONDecoder().decode(PetConfig.self, from: data)
        #expect(config.deskPosition == nil)
        #expect(DeskPosition(origin: saved, size: size, screens: [screen("A", x: 0)]) == nil)
        let screens = [screen("B", x: 1280)]
        #expect(Placement.resolve(saved: config.origin, desk: config.deskPosition, size: size, screens: screens) == saved)
        let desk = try #require(DeskPosition(origin: saved, size: size, screens: screens))
        config.deskPosition = desk
        let encoded = try JSONEncoder().encode(config)
        #expect(try JSONDecoder().decode(PetConfig.self, from: encoded) == config)
    }

    @Test func openCardsShrinkWithTheScreenAndExpandAgain() {
        let large = CardPlacement.HeightLimits(available: 1032)
        #expect(large.translation == 480)
        #expect(large.history == 420)
        let small = PetRect(x: 0, y: 76, width: 1280, height: 612)
        let limits = CardPlacement.HeightLimits(available: small.height)
        #expect(limits.status == 596)
        #expect(limits.history == 372)
        #expect(limits.translation == 352)
        let old = PetRect(x: -884, y: -163, width: 396, height: 650)
        let pet = PetRect(x: 1128, y: 100, width: 128, height: 128)
        let content = PetSize(width: old.width, height: old.height - large.translation + limits.translation)
        let frame = CardPlacement.frame(for: content, near: pet, in: small, current: old)
        #expect(frame.height == 522)
        #expect(frame.y >= small.y && frame.maxY <= small.maxY)
        #expect(frame.x >= small.x && frame.maxX <= pet.x)
        #expect(CardPlacement.HeightLimits(available: 496).translation == 236)
        #expect(CardPlacement.HeightLimits(available: 1032) == large)
    }
}
