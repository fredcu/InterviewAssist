import Foundation

/// The app's own data folder: profile.md, history/, snapshots/.
enum AppFolder {
    nonisolated static var root: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("InterviewAssist")
    }
}
