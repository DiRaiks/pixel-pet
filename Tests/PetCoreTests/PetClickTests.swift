import Testing
import PetCore

@Suite struct PetClickTests {
    @Test(arguments: [PetState.alert, .question])
    func alertsLeadToTheWaitingSessionEvenWithAnUpdate(rest: PetState) {
        #expect(PetClick(rest: rest, hasParcel: true) == .waiting)
        #expect(PetClick(rest: rest, hasParcel: false) == .waiting)
    }

    @Test func onlyTheVisiblePropGetsTheClick() {
        #expect(PetClick(rest: .working, hasParcel: true) == .standard)
        #expect(PetClick(rest: .idle, hasParcel: true) == .standard)
        #expect(PetClick(rest: .newspaper, hasParcel: true) == .news)
        #expect(PetClick(rest: .breakHint, hasParcel: true) == .snoozeBreak)
        #expect(PetClick(rest: .meetingNow, hasParcel: true) == .dismissMeeting)
        #expect(PetClick(rest: .meetingSoon, hasParcel: true) == .dismissMeeting)
        #expect(PetClick(rest: .updateWait, hasParcel: true) == .update)
        #expect(PetClick(rest: .updateUnpack, hasParcel: true) == .update)
        #expect(PetClick(rest: .updateWait, hasParcel: false) == .standard)
    }
}
