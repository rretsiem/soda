import SodaCore
import SwiftUI

struct GeneralPane: View {
    @AppStorage(AppSettings.restoreLastFile) private var restoreLastFile: Bool = AppSettings.defaultRestoreLastFile
    @AppStorage(AppSettings.checkboxWriteBack) private var checkboxWriteBack: Bool = AppSettings.defaultCheckboxWriteBack
    @AppStorage(AppSettings.autoFollow) private var autoFollow: Bool = AppSettings.defaultAutoFollow

    var body: some View {
        Form {
            Section {
                Picker("On launch", selection: $restoreLastFile) {
                    Text("Start empty").tag(false)
                    Text("Reopen last file").tag(true)
                }
                Toggle("Clicking a checkbox updates the file", isOn: $checkboxWriteBack)
                Toggle("Auto-follow by default", isOn: $autoFollow)
            }
        }
        .formStyle(.grouped)
    }
}
