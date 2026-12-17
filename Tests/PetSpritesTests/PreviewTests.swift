import Foundation
import PetCore
import PetSprites
import Testing

struct PreviewTests {
    @Test func compactModeKeepsOnlyActionsAndKeyboardLayoutAtTwoTimesScale() {
        let cues: WorkProps = [.toolEdit, .layout(from: "en", to: "ru")]
        let all: WorkProps = [cues, .mug, .headband, .tea, .candle(melted: 2), .holiday, .strain(3)]
        #expect(all.forDisplay(scale: 2, simplifySmall: true) == cues)
        #expect(all.forDisplay(scale: 2, simplifySmall: false) == [cues, .strain(3)])
        let light: WorkProps = [.mug, .lamp, .strain(1)]
        #expect(light.forDisplay(scale: 2, simplifySmall: false) == light)
        #expect(all.forDisplay(scale: 3, simplifySmall: false) == all)
        for size in 3...6 { #expect(all.forDisplay(scale: size, simplifySmall: true) == all) }
    }

    @Test func previewPosesUseTheSameFramesAsTheDesktop() {
        let date = Date()
        for figure in Figure.allCases {
            let look = Look.resolve(skin: "mint", accessory: "scarf", figure: figure.rawValue, on: date)
            #expect(look.accessory == (figure == .cube ? .scarf : .none))
            #expect(look.skin == (figure == .lidman ? .lidman : .mint))
            for state in [PetState.idle, .working, .sleep, .hop] {
                let desktop = SpriteFactory.frames(for: state, agentCubes: false, look: look)
                #expect(desktop.count == state.frameCount)
                for index in desktop.indices {
                    let preview = SpriteFactory.frame(for: state, index: index, agentCubes: false, look: look)
                    #expect(preview == desktop[index])
                    #expect(preview.opaquePixelCount > 0)
                }
            }
        }
    }
}
