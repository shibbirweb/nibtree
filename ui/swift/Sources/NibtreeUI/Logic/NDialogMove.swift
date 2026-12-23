import CoreGraphics

/// Moving a dialog by its title (`logic/dialogMove.ts`): where it was when the drag began, and its new offset from its
/// centered place, kept so part of it (and its title) stays in the room and it can always be grabbed again.
struct NDialogMove: Equatable, Sendable {
    /// The offset when the drag began.
    let offset: CGSize
    /// The dialog's box then, from the room's top left.
    let box: CGRect

    /// The offset once the pointer went `distance`, in a room of this size.
    func moved(by distance: CGSize, room: CGSize, keepVisible: CGFloat) -> CGSize {
        let x = min(room.width - keepVisible - box.minX, max(keepVisible - box.maxX, distance.width))
        let y = min(room.height - keepVisible - box.minY, max(-box.minY, distance.height))
        return CGSize(width: offset.width + x, height: offset.height + y)
    }
}
