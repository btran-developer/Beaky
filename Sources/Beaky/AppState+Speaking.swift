import Foundation
import BeakyCore

/// Telling you something while you are in another app.
extension AppState {
    var silenced: Silenced {
        get { Silenced(saved: silencedSaved) }
        set { silencedSaved = newValue.saved }
    }

    /// Beaky comes out with a speech bubble. In Quiet it is a small note beside the pointer, without Beaky.
    /// `act` is what the message's button does.
    func tell(_ m: Message, act: (() -> Void)? = nil) {
        guard !silenced[m.news] else { return }
        guard quiet else { showBubble?(m, act); return }
        let words = "\(m.title) \(m.words)"
        if let button = m.button, let act { showNote?(words, button, act) } else { showToast?(words) }
    }
}
