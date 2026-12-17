import Foundation
import Observation
import ServiceManagement

@Observable
@MainActor
final class LaunchAtLoginService {
    var isEnabled = false
    var helperText = L("DoMa Talk startet nicht automatisch.")
    var errorText: String?

    init() {
        refresh()
    }

    func refresh() {
        let status = SMAppService.mainApp.status

        switch status {
        case .enabled:
            isEnabled = true
            helperText = L("DoMa Talk startet beim Anmelden automatisch.")
        case .notFound:
            isEnabled = false
            helperText = L("DoMa Talk muss in /Applications liegen, damit der Anmeldestart verf\u{00FC}gbar ist.")
        case .requiresApproval:
            isEnabled = true
            helperText = L("Noch in den Systemeinstellungen freigeben.")
        case .notRegistered:
            isEnabled = false
            helperText = L("DoMa Talk startet nicht automatisch.")
        @unknown default:
            isEnabled = false
            helperText = L("Auf diesem Mac nicht verfügbar.")
        }
    }

    func setEnabled(_ enabled: Bool) {
        errorText = nil

        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refresh()
        } catch {
            refresh()
            errorText = enabled
                ? L("Anmeldestart konnte nicht aktiviert werden. Lege DoMa Talk in /Applications und versuche es erneut.")
                : L("Anmeldestart konnte nicht deaktiviert werden. Bitte versuche es erneut.")
        }
    }
}
