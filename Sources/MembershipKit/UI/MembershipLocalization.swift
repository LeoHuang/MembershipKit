import Foundation

@inline(__always)
func membershipString(_ key: String) -> String {
    NSLocalizedString(key, bundle: .module, comment: "")
}
