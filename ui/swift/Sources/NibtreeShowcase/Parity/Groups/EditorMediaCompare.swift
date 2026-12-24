import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A MediaCompare scenario's props, read in `EditorNode`'s init.
    struct MediaCompareProps: Sendable {
        let sides: [NCompareSide]
        let zoom: Double?

        static func sides(_ values: [PropValue]?) -> [NCompareSide] {
            (values ?? []).map { value in
                let side = value.record ?? [:]
                return NCompareSide(
                    side["label"]?.text ?? "", kind: side["kind"]?.text.flatMap(NCompareSide.Kind.init) ?? .none,
                    src: source(side["src"]), info: side["info"]?.text ?? "", message: side["message"]?.text ?? "")
            }
        }

        /// A list of pieces, as an image is too long for one line of JSON.
        private static func source(_ value: PropValue?) -> String {
            if case .list(let pieces) = value {
                return pieces.compactMap(\.text).joined()
            }
            return value?.text ?? ""
        }

        @MainActor @ViewBuilder
        var view: some View {
            if sides.count == 2 {
                NMediaCompare(sides: (sides[0], sides[1]), zoom: Binding.constant(zoom))
            }
        }
    }
}
