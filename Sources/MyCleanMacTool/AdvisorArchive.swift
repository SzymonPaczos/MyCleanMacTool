import Foundation

/// One automatic review, keyed by scan time. Manual chat stays out of the archive.
struct AdvisorAnalysis: Codable, Identifiable, Equatable, Sendable {
  let time: Double
  let scope: String
  let report: String
  let answer: String?
  let failure: String?

  var id: Double { time }
  var reply: AdvisorReply? { answer.map { AdvisorReply($0) } }

  // Match the SHA-256 form used by the local consent check, never a raw folder name.
  static func validScope(_ digest: String) -> Bool {
    guard let bytes = Data(base64Encoded: digest) else { return false }
    return bytes.count == 32 && bytes.base64EncodedString() == digest
  }
}
