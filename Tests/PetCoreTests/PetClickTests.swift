import Testing
import PetCore

@Suite struct PetClickTests {
    @Test(arguments: [PetState.alert, .question])
    func alertsLeadToTheWaitingSessionEvenWithAnUpdate(visible: PetState) {
        #expect(PetClick(visible: visible, hasParcel: true) == .waiting)
        #expect(PetClick(visible: visible, hasParcel: false) == .waiting)
    }

    @Test func theArrivalAndOpeningAnimationsBelongToTheirProps() {
        #expect(PetClick(visible: .updateArrive, hasParcel: true) == .update)
        #expect(PetClick(visible: .newspaperOpen, hasParcel: true) == .news)
        #expect(PetClick(visible: .hop, hasParcel: true) == .standard)
    }

    @Test func onlyTheVisiblePropGetsTheClick() {
        #expect(PetClick(visible: .working, hasParcel: true) == .standard)
        #expect(PetClick(visible: .idle, hasParcel: true) == .standard)
        #expect(PetClick(visible: .newspaper, hasParcel: true) == .news)
        #expect(PetClick(visible: .breakHint, hasParcel: true) == .snoozeBreak)
        #expect(PetClick(visible: .meetingNow, hasParcel: true) == .dismissMeeting)
        #expect(PetClick(visible: .meetingSoon, hasParcel: true) == .dismissMeeting)
        #expect(PetClick(visible: .updateWait, hasParcel: true) == .update)
        #expect(PetClick(visible: .updateUnpack, hasParcel: true) == .update)
        #expect(PetClick(visible: .updateWait, hasParcel: false) == .standard)
    }
}
