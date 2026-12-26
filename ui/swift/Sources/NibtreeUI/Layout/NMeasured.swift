import SwiftUI

extension View {
    /// Tells the app how big this view is. SwiftUI's own `onGeometryChange` around a view hides from the stack it is in
    /// that it grows, and it then gets no height; this measures from behind it.
    public func nibtreeMeasured(_ action: @escaping (CGSize) -> Void) -> some View {
        background {
            Color.clear.onGeometryChange(for: CGSize.self) { $0.size } action: { action($0) }
        }
    }
}
