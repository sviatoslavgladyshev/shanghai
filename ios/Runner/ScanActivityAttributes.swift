import ActivityKit
import Foundation

@available(iOS 16.2, *)
struct ScanActivityAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    var message: String
    var progress: Double
    var stage: String
    var designId: String?
    var designName: String?
    var progressReliable: Bool
  }

  var title: String
}
