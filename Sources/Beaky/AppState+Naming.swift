import Foundation
import BeakyCore

/// Giving a copy a name of your own, to find it by.
extension AppState {
    func openName(_ clip: Clip? = nil) {
        guard let c = clip ?? current else { return }
        guard c.kind != .secret else { return reply(.guarding, "Not that one. I forget secrets, so they get no name.") }
        selected = c.id
        screen = .name(c)
        say(.curious, c.name == nil ? "What do you call this one?" : "A better name?")
    }

    /// An empty name takes the old one away.
    func saveName(_ typed: String, for clip: Clip) {
        let wasPinned = history.clips.first { $0.id == clip.id }?.pinned == true
        let saved = history.setName(clip.id, typed)
        home()
        guard saved else { return reply(.curious, "That copy is gone, so I could not name it.") }
        selected = clip.id
        changed()
        if Clip.name(from: typed) == nil { reply(.perched, "No name any more. The copy stays.") }
        else { reply(.pebble, wasPinned ? "Named. Search for it any time." : "Named, and in the nest.") }
    }
}
