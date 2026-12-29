// Every target in the package holds at least one source file, so `make check` builds and tests
// each module from the start. The executable does nothing and exits successfully.
@main
enum Placeholder {
  static let module = "unicord-eval"

  static func main() {}
}
