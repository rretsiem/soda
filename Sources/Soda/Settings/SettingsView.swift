import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            Tab("Appearance", systemImage: "paintpalette") {
                AppearancePane()
            }
            Tab("General", systemImage: "gearshape") {
                GeneralPane()
            }
        }
        .frame(width: 440)
    }
}
