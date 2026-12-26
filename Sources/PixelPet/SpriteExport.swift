import AppKit
import ImageIO
import PetCore
import PetSprites
import UniformTypeIdentifiers

/// Debug aid (`--export-sprites <dir> [skin] [accessory]`): every state as a ×4 PNG strip of its frames,
/// for reviewing the art without running each animation.
enum SpriteExport {
    static func run(to directory: URL, look: Look) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let scale = 4, gap = 2
        for state in PetState.allCases {
            let frames = SpriteFactory.frames(for: state, agentCubes: false, look: look)
            let width = frames.count * (32 + gap) * scale, height = 32 * scale
            guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
            ctx.interpolationQuality = .none
            ctx.setFillColor(CGColor(red: 0.945, green: 0.937, blue: 0.91, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            for (i, frame) in frames.enumerated() {
                guard let image = frame.makeImage() else { continue }
                ctx.draw(image, in: CGRect(x: i * (32 + gap) * scale, y: 0, width: 32 * scale, height: 32 * scale))
            }
            guard let strip = ctx.makeImage(),
                  let out = CGImageDestinationCreateWithURL(directory.appendingPathComponent("\(state.rawValue).png") as CFURL,
                                                            UTType.png.identifier as CFString, 1, nil) else { continue }
            CGImageDestinationAddImage(out, strip, nil)
            CGImageDestinationFinalize(out)
        }
    }
}

/// `--export-readme <dir>`: the animated pictures in the README, drawn by the same code as the app so they
/// never drift from it. Animated PNG rather than GIF: the soft shadow needs real alpha, and GitHub plays APNG.
/// Each clip sits on a rounded light tile, so it reads the same on light and dark pages.
enum ReadmeExport {
    struct Clip {
        var state: PetState
        /// Seconds to play; nil plays the state once (one-shots) or one full loop.
        var seconds: Double?
        var cubes: [AgentCube] = []
        /// Codex agents, in the left column.
        var codex: [AgentCube] = []
        var look = Look.standard
        var drain = 0
        /// Home states hang from the top edge of the screen: draw the menu bar above them.
        var menuBar = false
        var props: WorkProps = []
    }

    /// Typing with nothing, with the mug, with mug and headband.
    static func propsLineup(scale: Int) -> [(CGImage, Double)] {
        let stages: [WorkProps] = [[], [.mug], [.mug, .headband]]
        let frames = stages.map { SpriteFactory.frames(for: .working, agentCubes: false, props: $0) }
        return PetState.working.durations.enumerated().compactMap { i, delay in
            tile(frames.map { ($0[i], nil) }, scale: scale).map { ($0, delay) }
        }
    }

    /// Typing with 1, 3, 5 and 7 agents at work, each with its column of blocks.
    static func strainLineup(scale: Int) -> [(CGImage, Double)] {
        let levels = (0...3).map { level in
            (SpriteFactory.frames(for: .working, agentCubes: false, props: [.mug, .strain(level)]),
             (0..<[1, 3, 5, 7][level]).map { _ in AgentCube(status: .working, subagents: 0) })
        }
        return PetState.working.durations.enumerated().compactMap { i, delay in
            tile(levels.map { ($0.0[i], AgentStack.canvas(for: $0.1, tick: i)) }, scale: scale).map { ($0, delay) }
        }
    }

    /// `--export-work <dir>`: the moments at the keyboard, each between stretches of ordinary typing, and the
    /// props by how long work has gone on. For choosing which ones the pet gets.
    static func work(to directory: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let claude: [AgentCube] = [.init(status: .working, subagents: 0), .init(status: .working, subagents: 1)]
        let codex: [AgentCube] = [.init(status: .working, subagents: 0)]
        let typing = Clip(state: .working, seconds: 1.2, cubes: claude, codex: codex)
        for (name, state) in [("sip", PetState.workSip), ("stretch", .workStretch), ("think", .workThink),
                              ("rush", .workRush), ("glance-left", .glanceLeft), ("glance-right", .glanceRight)] {
            let moment = Clip(state: state, cubes: claude, codex: codex)
            write(render([typing, moment, typing], scale: 6), to: directory.appendingPathComponent("\(name).png"))
        }
        // A finished Codex agent: the block flashes green while the pet looks over.
        let flash = [AgentCube(status: .done, subagents: 0)]
        write(render([typing, Clip(state: .glanceLeft, cubes: claude, codex: flash), typing], scale: 6),
              to: directory.appendingPathComponent("glance-on-finish.png"))
        write(propsLineup(scale: 5), to: directory.appendingPathComponent("props.png"))
        // A key wants a touch: holds it up until touched, then a happy check mark.
        let touch = [Clip(state: .idle, seconds: 0.8), Clip(state: .touchKey, seconds: 3.6), Clip(state: .touchDone),
                     Clip(state: .idle, seconds: 0.8)]
        write(render(touch, scale: 6), to: directory.appendingPathComponent("touch.png"))
        let touchWorking = [Clip(state: .working, seconds: 0.8, cubes: claude, codex: codex),
                            Clip(state: .touchKey, seconds: 2.4, cubes: claude, codex: codex),
                            Clip(state: .touchDone, cubes: claude, codex: codex),
                            Clip(state: .working, seconds: 0.8, cubes: claude, codex: codex)]
        write(render(touchWorking, scale: 6), to: directory.appendingPathComponent("touch-while-working.png"))
        // Moments tied to agents, limits, the battery and the user's hand.
        let waiting: [AgentCube] = [.init(status: .waiting, subagents: 0), .init(status: .working, subagents: 0)]
        let rest = Clip(state: .idle, seconds: 0.6)
        // One session, before and while it runs subagents (its block's dot).
        let alone = [AgentCube(status: .working, subagents: 0)], helped = [AgentCube(status: .working, subagents: 1)]
        let moments: [(String, [Clip])] = [
            ("question", [Clip(state: .question, seconds: 3.2, cubes: waiting)]),
            ("refill", [Clip(state: .idle, seconds: 0.8, drain: 10), Clip(state: .refill), rest]),
            ("exhausted", [Clip(state: .exhausted, seconds: 3.2)]),
            ("spawn-recall", [rest, Clip(state: .spawn), Clip(state: .idle, seconds: 1.2), Clip(state: .recall), rest]),
            ("spawn-recall-desk", [Clip(state: .working, seconds: 1.0, cubes: alone), Clip(state: .spawnDesk, cubes: helped),
                                   Clip(state: .working, seconds: 1.6, cubes: helped), Clip(state: .recallDesk, cubes: alone),
                                   Clip(state: .working, seconds: 0.8, cubes: alone)]),
            ("compact", [Clip(state: .working, seconds: 0.6), Clip(state: .compact), Clip(state: .working, seconds: 0.6)]),
            ("tired", [Clip(state: .tired, seconds: 3.5)]),
            ("plug-in", [Clip(state: .tired, seconds: 1.0), Clip(state: .plugIn), rest]),
            ("thrown", [Clip(state: .dragged, seconds: 0.5), Clip(state: .thrown), Clip(state: .drop), rest]),
            ("thrown-wall", [Clip(state: .dragged, seconds: 0.5), Clip(state: .thrown), Clip(state: .splatRight), rest]),
            ("dizzy", [Clip(state: .dragged, seconds: 0.8), Clip(state: .dizzy), rest]),
            ("late-night", [Clip(state: .working, seconds: 2.4, cubes: claude, codex: codex, props: [.mug, .tea, .candle]),
                            Clip(state: .workSip, cubes: claude, codex: codex, props: [.mug, .tea, .candle])]),
        ]
        // Looks: every skin, then every accessory on lavender, then a few new pairings.
        write(lineup(Skin.all.map { Look(skin: $0) }, scale: 3), to: directory.appendingPathComponent("skins.png"))
        let accessories = Accessory.allCases.filter { $0 != .none }
        write(lineup(accessories.prefix(6).map { Look(skin: .lavender, accessory: $0) }, scale: 3),
              to: directory.appendingPathComponent("accessories-1.png"))
        write(lineup(accessories.dropFirst(6).map { Look(skin: .lavender, accessory: $0) }, scale: 3),
              to: directory.appendingPathComponent("accessories-2.png"))
        let pairs: [Look] = [Look(skin: .sky, accessory: .beanie), Look(skin: .sakura, accessory: .bow),
                             Look(skin: .vanilla, accessory: .crown), Look(skin: .night, accessory: .sunglasses),
                             Look(skin: .night, accessory: .propeller), Look(skin: .mono, accessory: .mustache)]
        write(lineup(pairs, scale: 3), to: directory.appendingPathComponent("pairs.png"))
        let meeting = [Clip(state: .idle, seconds: 0.6), Clip(state: .meetingSoon, seconds: 3.0),
                       Clip(state: .meetingNow, seconds: 1.8), Clip(state: .idle, seconds: 0.4)]
        write(render(meeting, scale: 6), to: directory.appendingPathComponent("meeting.png"))
        write(render([Clip(state: .meetingSoon, seconds: 3.0)], scale: 6), to: directory.appendingPathComponent("meeting-soon.png"))
        write(render([Clip(state: .meetingNow, seconds: 2.16)], scale: 6), to: directory.appendingPathComponent("meeting-now.png"))
        let meetingCap = meeting.map { var clip = $0; clip.look = Look(skin: .sky, accessory: .cap); return clip }
        write(render(meetingCap, scale: 6), to: directory.appendingPathComponent("meeting-cap.png"))
        let hookahBreak = [Clip(state: .idle, seconds: 0.8), Clip(state: .hookah), Clip(state: .idle, seconds: 0.8)]
        write(render(hookahBreak, scale: 6), to: directory.appendingPathComponent("hookah.png"))
        let cloudBreak = [Clip(state: .idle, seconds: 0.8), Clip(state: .hookahCloud), Clip(state: .idle, seconds: 0.8)]
        write(render(cloudBreak, scale: 6), to: directory.appendingPathComponent("hookah-cloud.png"))
        for (name, clips) in moments {
            write(render(clips, scale: 6), to: directory.appendingPathComponent("\(name).png"))
        }
    }

    static let background = CGColor(red: 0.945, green: 0.937, blue: 0.91, alpha: 1)
    static let stackBeat = 0.1
    static let minDelay = 0.02

    static func run(to directory: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let work: [AgentCube] = [.init(status: .working, subagents: 1), .init(status: .working, subagents: 0),
                                 .init(status: .idle, subagents: 0)]
        let rest = Clip(state: .idle, seconds: 0.8)
        let codex: [AgentCube] = [.init(status: .working, subagents: 0), .init(status: .idle, subagents: 0)]
        let clips: [(String, [Clip])] = [
            ("idle", [Clip(state: .idle)]),
            ("working", [Clip(state: .working, seconds: PetState.working.totalDuration + 0.05, cubes: work)]),
            ("claude-and-codex", [Clip(state: .working, seconds: 3, cubes: work, codex: codex)]),
            ("alert", [Clip(state: .alert, seconds: 0.71 + PetState.alertWait.totalDuration, cubes: [.init(status: .waiting, subagents: 0)] + work.prefix(1))]),
            ("error", [Clip(state: .error, seconds: nil, cubes: [.init(status: .failed, subagents: 0)]), rest]),
            ("low-limit", [Clip(state: .lowLimit, seconds: 3.2, drain: 7)]),
            ("sleep", [Clip(state: .sleep)]),
            ("wake", [Clip(state: .sleep, seconds: 1.8), Clip(state: .wake), rest]),
            ("celebrate", [Clip(state: .celebrate), rest]),
            ("flip", [Clip(state: .flip), rest]),
            ("hop", [Clip(state: .hop), rest]),
            ("dragged", [Clip(state: .dragged, seconds: 2), Clip(state: .drop), rest]),
            ("yawn", [Clip(state: .yawn), rest]),
            ("tumble", [Clip(state: .tumble), rest]),
            ("shy", [Clip(state: .shy), rest]),
            ("angry", [Clip(state: .angry), rest]),
            ("talk", [Clip(state: .talk, seconds: 1.6)]),
            ("home", [Clip(state: .burrowed, seconds: 1.2, menuBar: true), Clip(state: .homeWork, seconds: 2.5, menuBar: true),
                      Clip(state: .homeQuestion, seconds: 2, menuBar: true), Clip(state: .homeWork, seconds: 1, menuBar: true),
                      Clip(state: .homeDone, menuBar: true), Clip(state: .homeSleep, seconds: 1.5, menuBar: true)]),
            ("desk-gestures", [Clip(state: .working, seconds: 1.0, cubes: work), Clip(state: .purrDesk, cubes: work),
                               Clip(state: .working, seconds: 1.0, cubes: work), Clip(state: .hopDesk, cubes: work)]),
            ("touch", [Clip(state: .idle, seconds: 0.6), Clip(state: .touchKey, seconds: 2.4), Clip(state: .touchDone),
                       Clip(state: .idle, seconds: 0.6)]),
            ("question", [Clip(state: .question, seconds: PetState.question.totalDuration + PetState.questionWait.totalDuration)]),
            ("meeting", [Clip(state: .meetingSoon, seconds: 2.0), Clip(state: .meetingNow, seconds: 4.72)]),
            ("break-desk", [Clip(state: .breakDesk, seconds: PetState.breakHint.totalDuration,
                                  cubes: [.init(status: .working, subagents: 0)])]),
            ("break", [Clip(state: .idle, seconds: 0.6), Clip(state: .yawn), Clip(state: .breakHint, seconds: 2.6)]),
            ("newspaper", [Clip(state: .idle, seconds: 0.6), Clip(state: .newspaperOpen),
                           Clip(state: .newspaper, seconds: PetState.newspaper.totalDuration)]),
            ("swallow", [Clip(state: .catchOpen, seconds: 1.3), Clip(state: .swallow), Clip(state: .idle, seconds: 0.6)]),
            ("shake-head", [Clip(state: .idle, seconds: 0.6), Clip(state: .shakeHead), Clip(state: .idle, seconds: 0.6)]),
            ("listen", [Clip(state: .idle, seconds: 0.6), Clip(state: .listenIn), Clip(state: .listenQuiet, seconds: 1.3),
                        Clip(state: .listening, seconds: 2.2), Clip(state: .listenOut), Clip(state: .idle, seconds: 0.6)]),
            ("hookah", [Clip(state: .idle, seconds: 0.6), Clip(state: .hookah), Clip(state: .idle, seconds: 0.6)]),
            ("refill", [Clip(state: .idle, seconds: 0.6, drain: 10), Clip(state: .refill), Clip(state: .idle, seconds: 0.6)]),
            ("exhausted", [Clip(state: .exhausted, seconds: 3.2)]),
            ("spawn", [Clip(state: .working, seconds: 0.6, cubes: [.init(status: .working, subagents: 0)]),
                       Clip(state: .spawnDesk, cubes: [.init(status: .working, subagents: 1)]),
                       Clip(state: .working, seconds: 0.8, cubes: [.init(status: .working, subagents: 1)]),
                       Clip(state: .recallDesk, cubes: [.init(status: .working, subagents: 0)]),
                       Clip(state: .working, seconds: 0.6, cubes: [.init(status: .working, subagents: 0)])]),
            ("compact", [Clip(state: .working, seconds: 0.6), Clip(state: .compact), Clip(state: .working, seconds: 0.6)]),
            ("tired", [Clip(state: .tired, seconds: 2.0), Clip(state: .plugIn), Clip(state: .idle, seconds: 0.6)]),
            ("thrown", [Clip(state: .dragged, seconds: 0.4), Clip(state: .thrown), Clip(state: .splatRight), Clip(state: .idle, seconds: 0.6)]),
            ("dizzy", [Clip(state: .dragged, seconds: 0.6), Clip(state: .dizzy), Clip(state: .idle, seconds: 0.4)]),
            ("late-night", [Clip(state: .working, seconds: 2.0, props: [.mug, .tea, .candle]), Clip(state: .workSip, props: [.mug, .tea, .candle])]),
            ("late-night-candle", (0...3).map { stage in
                Clip(state: .working, seconds: 1.2, props: [.mug, .tea, .candle(melted: stage)])
            }),
            ("fir-night", [Clip(state: .working, seconds: 2, cubes: work, codex: codex, props: [.fir, .tea, .candle])]),
            ("pumpkin-night", [Clip(state: .working, seconds: 2, cubes: work, codex: codex, props: [.pumpkin, .mug, .tea, .candle])]),
            ("work-read-line", [Clip(state: .working, seconds: 0.9), Clip(state: .workReadLine),
                                Clip(state: .working, seconds: 0.6)]),
            ("work-sip", [Clip(state: .working, seconds: 0.9, props: [.mug]), Clip(state: .workSip, props: [.mug]),
                          Clip(state: .working, seconds: 0.6, props: [.mug])]),
            ("work-exhale", [Clip(state: .working, seconds: 0.9, props: [.mug, .headband]),
                             Clip(state: .workExhale, props: [.mug, .headband]),
                             Clip(state: .working, seconds: 0.6, props: [.mug, .headband])]),
            ("work-stretch", [Clip(state: .working, seconds: 0.9), Clip(state: .workStretch), Clip(state: .working, seconds: 0.6)]),
            ("work-think", [Clip(state: .working, seconds: 0.9), Clip(state: .workThink), Clip(state: .working, seconds: 0.6)]),
            ("work-rush", [Clip(state: .working, seconds: 0.9), Clip(state: .workRush), Clip(state: .working, seconds: 0.6)]),
            ("work-glance", [Clip(state: .working, seconds: 0.9, cubes: work, codex: [.init(status: .working, subagents: 0)]),
                             Clip(state: .glanceLeft, cubes: work, codex: [.init(status: .done, subagents: 0)]),
                             Clip(state: .working, seconds: 0.6, cubes: work, codex: [.init(status: .idle, subagents: 0)])]),
        ]
        for (name, list) in clips {
            write(render(list, scale: 4), to: directory.appendingPathComponent("\(name).png"))
        }
        // Showreel for the top of the README: a working day in ten seconds.
        let reel: [Clip] = [
            Clip(state: .idle, seconds: 1.6), Clip(state: .hop),
            Clip(state: .working, seconds: 2.4, cubes: work),
            Clip(state: .alert, seconds: 1.8, cubes: [.init(status: .waiting, subagents: 0)] + work.prefix(2)),
            Clip(state: .working, seconds: 1.2, cubes: work),
            Clip(state: .flip, cubes: [.init(status: .done, subagents: 0)]),
            Clip(state: .idle, seconds: 1.2),
        ]
        write(render(reel, scale: 6), to: directory.appendingPathComponent("showreel.png"))
        // Every look, idling side by side.
        write(lineup(Skin.all.map { Look(skin: $0) }, scale: 3), to: directory.appendingPathComponent("looks.png"))
        // LM: idle, typing, a hop.
        let lm = Look(figure: .lidman)
        write(render([Clip(state: .idle, seconds: 1.2, look: lm), Clip(state: .working, seconds: 1.6, look: lm),
                      Clip(state: .hop, look: lm), Clip(state: .idle, seconds: 0.6, look: lm)], scale: 6),
              to: directory.appendingPathComponent("lm.png"))
        // The paperclip: idle, typing, a hop; and its colors.
        let clip = Look(figure: .clip)
        write(render([Clip(state: .idle, seconds: 1.2, look: clip), Clip(state: .working, seconds: 1.6, look: clip),
                      Clip(state: .hop, look: clip), Clip(state: .idle, seconds: 0.6, look: clip)], scale: 6),
              to: directory.appendingPathComponent("clip.png"))
        write(lineup(Skin.all.map { Look(skin: $0, figure: .clip) }, scale: 3),
              to: directory.appendingPathComponent("clip-looks.png"))
        // Waving after a long wait, the push rocket, petting, a sneeze.
        let still = Clip(state: .idle, seconds: 0.7)
        write(render([Clip(state: .alert, seconds: 1.0), Clip(state: .wave), Clip(state: .alert, seconds: 1.0)], scale: 6),
              to: directory.appendingPathComponent("wave.png"))
        for state in [PetState.launch, .purr, .sneeze] {
            write(render([still, Clip(state: state), still], scale: 6), to: directory.appendingPathComponent("\(state.rawValue).png"))
        }
        // The tool bubble over the keyboard, and the holiday props.
        for (name, tool) in [("run", WorkProps.toolRun), ("search", .toolSearch), ("read", .toolRead), ("edit", .toolEdit)] {
            write(render([Clip(state: .working, seconds: 3.2, props: tool)], scale: 6),
                  to: directory.appendingPathComponent("tool-\(name).png"))
        }
        for (name, prop) in [("pumpkin", WorkProps.pumpkin), ("fir", .fir)] {
            var scene = [Clip(state: .idle, seconds: 3.0, props: prop)]
            if prop == .fir { scene.append(Clip(state: .hop, props: prop)) }
            write(render(scene, scale: 6),
                  to: directory.appendingPathComponent("\(name).png"))
        }
        // Reactions to the Mac.
        var worn = Look.standard
        worn.extras = [.headphones]
        var party = Look.standard
        party.extras = [.partyHat]
        let macClips: [(String, [Clip])] = [
            ("mac-headphones", [still, Clip(state: .headphonesOn, look: worn), Clip(state: .working, seconds: 1.6, look: worn)]),
            ("mac-music", [Clip(state: .music, seconds: 2.6, look: worn)]),
            ("mac-on-air", [Clip(state: .onAir, seconds: 3.0)]),
            ("mac-overheated", [Clip(state: .overheated, seconds: 2.9)]),
            ("mac-offline", [Clip(state: .offline, seconds: 2.1)]),
            ("mac-low-power", [Clip(state: .lowPower, seconds: 3.4)]),
            ("mac-battery-full", [still, Clip(state: .batteryFull), still]),
            ("mac-screenshot", [still, Clip(state: .screenshot), still]),
            ("mac-dark-mode", [still, Clip(state: .darkMode), still]),
            ("mac-light-mode", [still, Clip(state: .lightMode), still]),
            ("mac-party-hat", [Clip(state: .idle, seconds: 1.5, look: party), Clip(state: .hop, look: party)]),
        ]
        for (name, clips) in macClips {
            write(render(clips, scale: 6), to: directory.appendingPathComponent("\(name).png"))
        }
        // What the user does while no agent works.
        let activityClips: [(String, [Clip])] = [
            ("activity-space", [still, Clip(state: .dizzy), still]),
            ("activity-typing", [Clip(state: .typingAlong, seconds: 3.4)]),
            ("activity-game", [Clip(state: .gamepad, seconds: 2.6)]),
            ("activity-video", [Clip(state: .popcorn, seconds: 2.4)]),
            ("activity-code", [Clip(state: .coding, seconds: 2.0)]),
            ("activity-app-open", [still, Clip(state: .appLaunched), still]),
            ("activity-app-quit", [still, Clip(state: .appQuit), still]),
            ("activity-usb-in", [still, Clip(state: .usbIn), still]),
            ("activity-usb-out", [still, Clip(state: .usbOut), still]),
            ("activity-display", [still, Clip(state: .newDisplay), still]),
            ("activity-layout", [still, Clip(state: .layoutSwitch), still]),
        ]
        for (name, clips) in activityClips {
            write(render(clips, scale: 6), to: directory.appendingPathComponent("\(name).png"))
        }
        // LM's idle fidgets, in place of the cube's roll.
        for state in [PetState.drip, .melt] {
            let clips = [Clip(state: .idle, seconds: 0.8, look: lm), Clip(state: state, look: lm),
                         Clip(state: .idle, seconds: 0.8, look: lm)]
            write(render(clips, scale: 6), to: directory.appendingPathComponent("lm-\(state.rawValue).png"))
        }
        let wearable = Accessory.allCases.filter { $0 != .none }
        write(lineup(wearable.prefix(6).map { Look(skin: .lavender, accessory: $0) }, scale: 3),
              to: directory.appendingPathComponent("accessories-1.png"))
        write(lineup(wearable.dropFirst(6).map { Look(skin: .lavender, accessory: $0) }, scale: 3),
              to: directory.appendingPathComponent("accessories-2.png"))
        write(propsLineup(scale: 3), to: directory.appendingPathComponent("work-props.png"))
        write(strainLineup(scale: 3), to: directory.appendingPathComponent("work-strain.png"))
    }

    /// Sample the player's actual frame boundaries, including the quieter loop after a call rings.
    /// The agent stack adds its own 10 Hz beat when blocks are shown.
    static func timeline(_ clip: Clip, from startPlayer: PetPlayer) -> [(tick: Int, delay: Double)] {
        var clock = startPlayer
        let length = clip.seconds ?? clip.state.totalDuration
        var cuts: Set<Double> = [length]
        var t = 0.0
        while t < length {
            let delay = clock.timeToNextFrame
            guard delay.isFinite else { break }
            clock.advance(by: delay)
            t += delay
            if t < length { cuts.insert((t * 1000).rounded() / 1000) }
        }
        if !clip.cubes.isEmpty || !clip.codex.isEmpty {
            var b = stackBeat
            while b < length { cuts.insert((b * 1000).rounded() / 1000); b += stackBeat }
        }
        var out: [(Int, Double)] = []
        var start = 0.0
        for end in cuts.sorted() {
            // Browsers stretch delays of 10 ms or less to 100 ms, so a sliver where a frame end and a beat
            // nearly meet stays with the previous frame instead.
            if end - start < minDelay, let last = out.popLast() {
                out.append((last.0, last.1 + end - start))
            } else {
                out.append((Int(start / stackBeat + 0.001), end - start))
            }
            start = end
        }
        return out
    }

    static func render(_ clips: [Clip], scale: Int) -> [(CGImage, Double)] {
        var player = PetPlayer(base: .idle)
        return clips.flatMap { clip in
            // Resume the quiet loop after a wave, just as on the desktop.
            if player.settledCue == nil || player.base != clip.state { player.play(clip.state) }
            return timeline(clip, from: player).compactMap { step -> (CGImage, Double)? in
                defer { player.advance(by: step.delay) }
                let cue = player.settledCue
                let state = cue?.state ?? player.state
                var body = SpriteFactory.frame(for: state, index: cue?.frame ?? player.frame,
                                               agentCubes: false, look: clip.look, props: clip.props)
                if clip.drain > 0 { body = body.drained(rows: clip.drain, skin: clip.look.skin) }
                let stack = clip.cubes.isEmpty && clip.codex.isEmpty
                    ? nil : AgentStack.canvas(for: clip.cubes, left: clip.codex, tick: step.tick,
                                              candleOnRight: clip.props.candleOnRight(for: state))
                guard let image = tile([(body, stack)], scale: scale, menuBar: clip.menuBar) else { return nil }
                return (image, step.delay)
            }
        }
    }

    static func lineup(_ looks: [Look], scale: Int) -> [(CGImage, Double)] {
        let frames = looks.map { SpriteFactory.frames(for: .idle, agentCubes: false, look: $0) }
        return PetState.idle.durations.enumerated().compactMap { i, delay in
            tile(frames.map { ($0[i], nil) }, scale: scale).map { ($0, delay) }
        }
    }

    /// Sprites side by side on one rounded tile.
    static func tile(_ sprites: [(PixelCanvas, PixelCanvas?)], scale: Int, menuBar: Bool = false) -> CGImage? {
        let pad = 4 * scale, cell = 32 * scale
        let width = sprites.count * cell + 2 * pad, height = cell + 2 * pad
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .none
        let radius = CGFloat(6 * scale)
        let shape = CGPath(roundedRect: CGRect(x: 0, y: 0, width: width, height: height),
                           cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.addPath(shape)
        ctx.setFillColor(background)
        ctx.fillPath()
        if menuBar {
            // CoreGraphics' origin is bottom-left: the band is the top `pad` rows, clipped to the tile.
            ctx.saveGState()
            ctx.addPath(shape)
            ctx.clip()
            let bar = Palette.menuBar
            ctx.setFillColor(CGColor(red: CGFloat(bar.r) / 255, green: CGFloat(bar.g) / 255, blue: CGFloat(bar.b) / 255, alpha: 1))
            ctx.fill(CGRect(x: 0, y: height - pad, width: width, height: pad))
            ctx.restoreGState()
        }
        for (k, (body, stack)) in sprites.enumerated() {
            let rect = CGRect(x: pad + k * cell, y: pad, width: cell, height: cell)
            for layer in [body, stack].compactMap({ $0 }) {
                if let image = layer.makeImage() { ctx.draw(image, in: rect) }
            }
        }
        return ctx.makeImage()
    }

    static func write(_ frames: [(CGImage, Double)], to url: URL) {
        guard let out = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, frames.count, nil)
        else { return }
        let loop = [kCGImagePropertyPNGDictionary: [kCGImagePropertyAPNGLoopCount: 0]] as CFDictionary
        CGImageDestinationSetProperties(out, loop)
        for (image, delay) in frames {
            let props = [kCGImagePropertyPNGDictionary: [kCGImagePropertyAPNGDelayTime: delay]] as CFDictionary
            CGImageDestinationAddImage(out, image, props)
        }
        if !CGImageDestinationFinalize(out) { NSLog("PixelPet: failed to write \(url.path)") }
    }
}
