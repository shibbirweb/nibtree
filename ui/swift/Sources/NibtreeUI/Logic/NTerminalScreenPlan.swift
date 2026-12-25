import CoreGraphics
import NibtreeTokens

/// Where the parts of a terminal's screen go: the flexbox rules of TerminalScreen.svelte. Content that does not fit
/// reaches past both ends alike, as `justify-content: center` lets it.
enum NTerminalScreenPlan {
    /// The failed state's parts, top to bottom.
    struct Column: Equatable {
        var icon: CGFloat = 0
        var message: CGFloat = 0
        var detail: CGFloat?
        var retry: CGFloat?
    }

    /// The starting state's parts, in a row.
    struct Row: Equatable {
        let spinner: CGPoint
        let message: CGPoint
    }

    /// The room of the terminal itself, inside the host's padding (none at the right).
    static func element(in size: CGSize) -> CGRect {
        CGRect(
            x: GMTerminalViewTokens.paddingLeft, y: GMTerminalViewTokens.paddingTop,
            width: max(0, size.width - GMTerminalViewTokens.paddingLeft),
            height: max(0, size.height - GMTerminalViewTokens.paddingTop - GMTerminalViewTokens.paddingBottom))
    }

    /// The widest line of the failed message in a screen `width` wide.
    static func messageRoom(width: CGFloat) -> CGFloat {
        max(0, width - 2 * GMSpace.s8)
    }

    /// The widest line of the failed detail, which stays readable on a wide screen.
    static func detailRoom(width: CGFloat) -> CGFloat {
        min(messageRoom(width: width), GMTerminalViewTokens.messageMaxWidth)
    }

    /// The widest line beside the spinner.
    static func startingRoom(width: CGFloat, spinner: CGFloat) -> CGFloat {
        max(0, width - spinner - GMSpace.s4)
    }

    /// The tops of the failed parts for their heights. A missing detail or button takes no gap; an empty message does,
    /// as its element is still there.
    static func failed(
        height: CGFloat, icon: CGFloat, message: CGFloat, detail: CGFloat?, retry: CGFloat?
    ) -> Column {
        let gap = GMSpace.s3
        let rest = [detail, retry].compactMap { $0 }
        let used = icon + gap + message + rest.reduce(0) { $0 + gap + $1 }
        var column = Column()
        column.icon = (height - used) / 2
        column.message = column.icon + icon + gap
        var next = column.message + message + gap
        if let detail {
            column.detail = next
            next += detail + gap
        }
        if retry != nil {
            column.retry = next
        }
        return column
    }

    /// The spinner and the message side by side, centered both ways. An empty message still takes its gap.
    static func starting(in size: CGSize, spinner: CGFloat, message: CGSize) -> Row {
        let left = (size.width - spinner - GMSpace.s4 - message.width) / 2
        return Row(
            spinner: CGPoint(x: left, y: (size.height - spinner) / 2),
            message: CGPoint(x: left + spinner + GMSpace.s4, y: (size.height - message.height) / 2))
    }
}
