/// The visible cue owns the click. An update waiting off screen stays available from the menu.
public enum PetClick: Sendable {
    case waiting, dismissMeeting, snoozeBreak, update, news, standard

    public init(visible: PetState, hasParcel: Bool) {
        switch visible {
        case .alert, .question, .wave, .questionWave, .homeAlert, .homeQuestion: self = .waiting
        case .meetingSoon, .meetingNow, .homeMeeting: self = .dismissMeeting
        case .breakHint, .breakDesk: self = .snoozeBreak
        case .updateArrive, .updateWait, .updateUnpack: self = hasParcel ? .update : .standard
        case .newspaperOpen, .newspaper: self = .news
        default: self = .standard
        }
    }
}
