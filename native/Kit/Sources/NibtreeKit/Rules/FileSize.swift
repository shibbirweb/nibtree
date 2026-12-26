/// A file's size in words: "12.5 KB" (`formatSize` in `src/lib/views/files/filePosition.ts`).
public enum FileSize {
    public static func text(_ bytes: Int) -> String {
        if bytes < 1024 {
            return "\(bytes) B"
        }
        let kilobytes = Double(bytes) / 1024
        return kilobytes < 1024 ? "\(tenths(kilobytes)) KB" : "\(tenths(kilobytes / 1024)) MB"
    }

    private static func tenths(_ value: Double) -> String {
        let count = Int(SettingValues.rounded(value * 10))
        return "\(count / 10).\(count % 10)"
    }
}
