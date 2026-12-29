import Foundation

/// A sentence a person reads, from the package's String Catalog.
func tr(_ key: String.LocalizationValue) -> String {
  String(localized: key, bundle: .module)
}
