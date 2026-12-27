import Foundation
import BeakyCore

/// Telling you something while you are in another app.
extension AppState {
    var silenced: Silenced {
        get { Silenced(saved: silencedSaved) }
        set { silencedSaved = newValue.saved }
    }

    /// Beaky comes out with a speech bubble. In Quiet it is a small note beside the pointer, without Beaky.
    /// `act` is what the message's button does. `still` says whether it is worth reading later, when something else came first.
    func tell(_ m: Message, still: @escaping () -> Bool = { true }, act: (() -> Void)? = nil) {
        guard !silenced[m.news] else { return }
        guard quiet else { showBubble?(m, act); return }
        showNote?(Note(m, still: { [weak self] in self?.silenced[m.news] == false && still() }, act: act))
    }
}
