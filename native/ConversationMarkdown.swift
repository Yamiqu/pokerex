import Foundation

/// A leaf of the system Markdown parser. Its identity and container metadata survive inline
/// style changes. A continuation paragraph in a list item occupies the same marker column.
struct ConversationBlock: Identifiable {
  enum Content {
    case paragraph(AttributedString)
    case heading(Int, AttributedString)
    case code(language: String?, body: String)
    case divider
  }

  let id: Int
  let content: Content
  let quoteDepth: Int
  let listDepth: Int
  let marker: String?

  // A single line without ASCII punctuation, indentation or controls cannot contain
  // Markdown markup. Lay out these common messages immediately in a lazy timeline.
  static func isPlainLine(_ source: String) -> Bool {
    guard let first = source.first, !first.isWhitespace else { return false }
    return source.unicodeScalars.allSatisfy { scalar in
      if scalar.isASCII {
        switch scalar.value {
        case 32, 48...57, 65...90, 97...122: return true
        default: return false
        }
      }
      return !CharacterSet.newlines.contains(scalar)
    }
  }

  // With Swift 5 language mode this nonisolated async entry runs on the generic executor.
  nonisolated static func parse(_ source: String) async -> [Self] {
    guard !source.isEmpty, !Task.isCancelled else { return [] }
    // The parser terminates every code body with LF. Supply one line ending at EOF
    // so removing that terminator below also preserves a streamed, still-open final line.
    let terminated = source + (source.last == "\r" ? "\r" : "\n")
    guard let document = try? AttributedString(markdown: terminated) else {
      return [
        Self(
          id: 0, content: .paragraph(AttributedString(source)), quoteDepth: 0, listDepth: 0,
          marker: nil)
      ]
    }

    var result: [Self] = []
    var markedItems: Set<Int> = []
    for (intent, range) in document.runs[\.presentationIntent] {
      guard !Task.isCancelled else { return [] }
      let components = intent?.components ?? []
      let fragment = document[range]
      let content: Content
      switch components.first?.kind {
      case .header(let level):
        content = .heading(level, AttributedString(fragment))
      case .codeBlock(let hint):
        let language = hint?.split(whereSeparator: \.isWhitespace).first.map(String.init)
        var body = String(fragment.characters)
        if body.last == "\n" { body.removeLast() }
        content = .code(language: language, body: body)
      case .thematicBreak:
        content = .divider
      default:
        content = .paragraph(AttributedString(fragment))
      }

      var listDepth = 0
      var quoteDepth = 0
      var marker: String?
      var ordered = false
      for component in components.reversed() {
        switch component.kind {
        case .blockQuote: quoteDepth += 1
        case .orderedList: ordered = true
        case .unorderedList: ordered = false
        case .listItem(let ordinal):
          listDepth += 1
          marker =
            markedItems.insert(component.identity).inserted ? (ordered ? "\(ordinal)." : "•") : nil
        default: break
        }
      }
      result.append(
        Self(
          id: components.first?.identity ?? 0, content: content, quoteDepth: quoteDepth,
          listDepth: listDepth, marker: marker))
    }
    return result
  }

}
