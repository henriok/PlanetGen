import AppKit
import SwiftUI

/// Round planet picture from the bundled help images, or a neutral placeholder.
struct HelpPlanetImage: View {
    let id: String
    var size: CGFloat = 96

    var body: some View {
        Group {
            if let url = Bundle.main.url(forResource: "help-\(id)", withExtension: "jpg"),
               let image = NSImage(contentsOf: url) {
                Image(nsImage: image).resizable().interpolation(.high).aspectRatio(contentMode: .fill)
            } else {
                Circle().fill(.quaternary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .background(Color.black, in: RoundedRectangle(cornerRadius: 10))
        .accessibilityHidden(true)
    }
}

struct HelpHeading: View {
    let text: String
    var body: some View { Text(text).font(.system(size: 26, weight: .bold)) }
}

struct HelpParagraph: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 13)).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true).lineSpacing(2)
    }
}

/// Large code chip: "F" on a coloured badge.
struct HelpLetterBadge: View {
    let letter: Character
    var axis: String = ""
    var body: some View {
        Text(axis.isEmpty ? String(letter) : "\(axis):\(letter)")
            .font(.system(size: 13, weight: .bold, design: .monospaced))
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(Color.accentColor.opacity(0.18), in: RoundedRectangle(cornerRadius: 5))
    }
}

/// One FAB letter with picture, title and description.
struct HelpLetterCard: View {
    let doc: FABLetterDoc
    let axis: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            if let image = doc.image {
                HelpPlanetImage(id: image)
            } else {
                RoundedRectangle(cornerRadius: 10).fill(.quinary).frame(width: 96, height: 96)
                    .overlay(Image(systemName: "nosign").foregroundStyle(.tertiary))
            }
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    HelpLetterBadge(letter: doc.letter, axis: axis)
                    Text(doc.title).font(.system(size: 14, weight: .semibold))
                }
                Text(doc.text).font(.system(size: 12)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let image = doc.image, let ill = HelpIllustrations.named(image) {
                    Text("Pictured: \(ill.label)").font(.system(size: 10)).foregroundStyle(.tertiary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
    }
}

/// Two-column grid of letter cards.
struct HelpLetterGrid: View {
    let letters: [FABLetterDoc]
    let axis: String

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12, alignment: .top), GridItem(.flexible(), spacing: 12, alignment: .top)],
                  alignment: .leading, spacing: 12) {
            ForEach(letters) { HelpLetterCard(doc: $0, axis: axis) }
        }
    }
}
