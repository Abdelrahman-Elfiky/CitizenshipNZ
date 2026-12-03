import SwiftUI
import WidgetKit

/// The widget extension's only entry point. It registers the CitizenshipNZ widget and nothing else, so Xcode's sample
/// widget, control and live activity are never offered to people even if their files are still in the target.
@main
struct CitizenshipWidgetBundle: WidgetBundle {
    var body: some Widget {
        CitizenshipWidget()
    }
}
