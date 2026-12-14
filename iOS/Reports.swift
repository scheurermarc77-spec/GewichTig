import SwiftUI
import UniformTypeIdentifiers

struct ExportFile: FileDocument {
  static var readableContentTypes: [UTType] { [.json, .pdf] }
  var bytes: Data
  init(_ data: Data) { bytes = data }
  init(configuration: ReadConfiguration) throws {
    bytes = configuration.file.regularFileContents ?? Data()
  }
  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: bytes)
  }
}
@MainActor func report(_ items: [Reading]) -> Data {
  let rect = CGRect(x: 0, y: 0, width: 595, height: 842)
  return UIGraphicsPDFRenderer(bounds: rect).pdfData { ctx in
    func draw(_ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat = 13) {
      (s as NSString).draw(
        at: CGPoint(x: x, y: y),
        withAttributes: [
          .font: UIFont.systemFont(ofSize: size, weight: .medium),
          .foregroundColor: UIColor(red: 0.14, green: 0.11, blue: 0.25, alpha: 1),
        ])
    }
    let list = Array(items.reversed())
    for start in stride(from: 0, to: list.count, by: 25) {
      ctx.beginPage()
      draw("GewichTig    /    Gewichtsverlauf", 42, 38, 22)
      draw("Seite " + String(start / 25 + 1), 490, 44)
      draw(Day.label(items.first!.id) + " – " + Day.label(items.last!.id), 42, 84)
      let values = items.map(\.kg)
      let lo = values.min()!
      let span = max(0.1, values.max()! - lo)
      let t = items.first!.date
      let duration = max(1, items.last!.date.timeIntervalSince(t))
      let path = UIBezierPath()
      UIColor.systemIndigo.set()
      for r in items {
        let pt = CGPoint(
          x: 46 + 496 * r.date.timeIntervalSince(t) / duration, y: 216 - 100 * (r.kg - lo) / span)
        if path.isEmpty { path.move(to: pt) } else { path.addLine(to: pt) }
        UIBezierPath(ovalIn: CGRect(x: pt.x - 2, y: pt.y - 2, width: 4, height: 4)).fill()
      }
      path.lineWidth = 2
      path.stroke()
      draw("Datum", 42, 244)
      draw("Gewicht in kg", 420, 244)
      for (i, r) in list.dropFirst(start).prefix(25).enumerated() {
        let y = CGFloat(274 + i * 21)
        draw(Day.label(r.id), 42, y)
        draw(number(r.kg), 420, y)
      }
    }
  }
}
