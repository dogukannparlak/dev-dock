import CryptoKit
import Foundation

public enum UpdateDigest {
    public static func verify(file: URL, size: Int, sha256: String) throws -> Bool {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var digest = SHA256()
        var count = 0
        while let chunk = try handle.read(upToCount: 1_048_576), !chunk.isEmpty {
            count += chunk.count
            if count > size { return false }
            digest.update(data: chunk)
        }
        let actual = digest.finalize().map { String(format: "%02x", $0) }.joined()
        return count == size && actual == sha256
    }
}
