public enum BrushError: Error, Equatable {
    case bluetoothOff
    case notAllowed
    case unsupported
    case notConnected
    case missing(CharacteristicID)
    case notWritable(CharacteristicID)
    case timedOut(String)
    /// The handle sent a record that is damaged or has a layout that this version does not know.
    case unreadable(session: Int)
    case interrupted
    case busy(String)
    case disconnected
}
