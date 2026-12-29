import Foundation

/// A template pack only these tests read, for what using a template does that the built-in packs
/// do not exercise: collection templates a tracker `requires`, with their items and registry
/// units, and params of every kind, a currency code, a choice, a time and a quantity given only a
/// dimension among them, and a tracker's own scaled unit. Written into each test's own temporary folder, beside its data folder.
enum DemoPack {
  static let files: [String: String] = [
    "demo/pack.md": """
    ---
    unicord: 1
    type: pack
    title: Demo
    summary: Templates for the tests.
    icon: grid
    order: 1
    ---

    """,
    "demo/glasses.md": #"""
    ---
    unicord: 1
    type: template
    name: glasses
    title: Glasses
    summary: Glasses of water against a daily goal.
    icon: contrast
    version: 1
    pack: demo
    of: tracker
    params:
      daily_goal: {kind: quantity, unit: mL, min: 1, default: 2000, label: Daily goal}
    tracker:
      title: Glasses
      icon: contrast
      value: {kind: quantity, dimension: volume, unit: mL}
      units: {glass: "250 mL"}
      goals:
        daily: [{from: "{{created}}", period: day, at_least: "{{daily_goal}}"}]
    examples:
      - "- 07:48 1 glass"
      - "- 12:30 500 mL"
    ---
    One line per drink, in glasses or millilitres.

    """#,
    "demo/books.md": #"""
    ---
    unicord: 1
    type: template
    name: books
    title: Books
    summary: Books read or to read.
    icon: list
    version: 1
    pack: demo
    of: collection
    collection:
      title: Books
      icon: list
      item_title: Book
      fields:
        author: {kind: text}
        format: {kind: choice, options: [print, ebook, audio]}
        length: {kind: quantity, dimension: [page, time]}
    items:
      - {name: example-book, title: Example book, author: A. Writer, format: print, length: "320 page"}
    registry:
      units:
        page: {dimension: count, label: page}
    ---
    One item per book, with its `length` in pages, or in hours for an audiobook.

    """#,
    "demo/reading.md": #"""
    ---
    unicord: 1
    type: template
    name: reading
    title: Reading
    summary: Pages read in each book.
    icon: file
    version: 1
    pack: demo
    of: tracker
    requires: [demo/books]
    tracker:
      title: Reading
      icon: file
      timing: session
      value: {kind: position, unit: page, run_by: book, of: book.length, backwards: new_run}
      fields:
        book: {kind: link, to: books, positional: true, required: true}
      partition_by: book
    examples:
      - "- 21:10..21:55 [[example-book]] 0..36"
      - "- 21:00..21:40 [[example-book]] 36..71"
    registry:
      units:
        page: {dimension: count, label: page}
    ---
    One session per sitting, with the book and the pages it went from and to.

    """#,
    "demo/vehicles.md": #"""
    ---
    unicord: 1
    type: template
    name: vehicles
    title: Vehicles
    summary: The vehicles you log fills and services for.
    icon: list
    version: 1
    pack: demo
    of: collection
    collection:
      title: Vehicles
      item_title: Vehicle
      icon: list
      fields:
        plate: {kind: text}
    items:
      - {name: first-vehicle, title: First vehicle}
    ---
    One item per vehicle.

    """#,
    "demo/fuel.md": #"""
    ---
    unicord: 1
    type: template
    name: fuel
    title: Fuel
    summary: Every fill-up with its odometer reading.
    icon: list
    version: 1
    pack: demo
    of: tracker
    requires: [demo/vehicles]
    params:
      currency: {kind: text, max_length: 3, label: Currency}
      odometer_unit: {kind: choice, options: [km, mi], default: km, label: Odometer counts in}
    tracker:
      title: Fuel
      icon: list
      value: {kind: quantity, dimension: volume, unit: L}
      fields:
        car: {kind: link, to: vehicles, positional: true, required: true}
        odometer: {kind: position, unit: "{{odometer_unit}}", run_by: car}
        price: {kind: quantity, dimension: currency, unit: "{{currency}}"}
      partition_by: car
    examples:
      - "- 18:20 [[first-vehicle]] 42.5 L odometer=48210 price=71.90"
      - "- 18:05 [[first-vehicle]] 38.2 L odometer=48790 price=64.20"
    ---
    One line per fill-up, naming the vehicle.

    """#,
    "demo/service.md": #"""
    ---
    unicord: 1
    type: template
    name: service
    title: Service
    summary: Each service, due after a set time or distance.
    icon: list
    version: 1
    pack: demo
    of: tracker
    requires: [demo/vehicles, demo/fuel]
    params:
      currency: {kind: text, max_length: 3, label: Currency}
      every_days: {kind: count, min: 1, default: 365, label: Days between services}
      every_distance: {kind: quantity, dimension: length, default: "10000 km", label: Distance between services}
      reminder: {kind: time, default: "09:00", label: Reminder at}
    tracker:
      title: Service
      icon: list
      fields:
        car: {kind: link, to: vehicles, positional: true, required: true}
        cost: {kind: quantity, dimension: currency, unit: "{{currency}}"}
      partition_by: car
      schedule:
        - {from: "{{created}}", after_last_days: "{{every_days}}", at: ["{{reminder}}"], or_usage: {path: "@fuel.odometer", every: "{{every_distance}}"}}
    examples:
      - "- 10:00 [[first-vehicle]] cost=89"
      - "- 09:30 [[first-vehicle]] cost=95 // at home"
    ---
    One line per service, naming the vehicle.

    """#,
  ]

  /// Writes the pack into `root/templates` and returns that folder.
  static func write(under root: URL) throws -> URL {
    let folder = root.appending(path: "templates")
    for (path, text) in files {
      let url = folder.appending(path: path)
      try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try Data(text.utf8).write(to: url)
    }
    return folder
  }
}
