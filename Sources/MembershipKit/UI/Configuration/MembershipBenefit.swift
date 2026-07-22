import Foundation

/// 宿主提供的一条会员权益文案。
public struct MembershipBenefit: Identifiable, Equatable, Sendable {
    public let id: String
    public let text: String

    public init(id: String, text: String) {
        self.id = id
        self.text = text
    }
}
