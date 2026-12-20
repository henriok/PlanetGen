import AppKit
import SwiftUI

/// Collapsible inspector section; its open/closed state persists between launches.
struct InspectorSection<Content: View>: View {
    let title: String
    let symbol: String
    @AppStorage private var expanded: Bool
    @ViewBuilder var content: () -> Content

    init(_ title: String, symbol: String, expandedByDefault: Bool = true, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.symbol = symbol
        self.content = content
        _expanded = AppStorage(wrappedValue: expandedByDefault, "inspector.section.\(title)")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy(duration: 0.18)) { expanded.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                        .foregroundStyle(.tertiary)
                        .frame(width: 10)
                    Image(systemName: symbol).font(.system(size: 11)).foregroundStyle(.secondary).frame(width: 16)
                    Text(title).font(.system(size: 11, weight: .semibold))
                    Spacer()
                }
                .contentShape(Rectangle())
                .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
            if expanded {
                VStack(alignment: .leading, spacing: 3) { content() }
                    .padding(.leading, 4)
                    .padding(.bottom, 8)
            }
            Divider()
        }
    }
}

/// One-line slider: label, slider and an editable value field.
struct CompactSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var format: String = "%.2f"
    var help: String?

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 11))
                .lineLimit(1)
                .frame(width: 92, alignment: .leading)
            Slider(value: $value, in: range)
                .controlSize(.mini)
            TextField("", value: Binding(
                get: { value },
                set: { value = min(max($0, range.lowerBound), range.upperBound) }),
                      format: .number.precision(.fractionLength(format == "%.0f" ? 0 : 2)))
                .font(.system(size: 10, design: .monospaced))
                .multilineTextAlignment(.trailing)
                .textFieldStyle(.plain)
                .frame(width: 44)
        }
        .help(help ?? title)
    }
}

extension CompactSlider {
    /// Float-backed convenience (most spec fields are Float).
    init(_ title: String, _ value: Binding<Float>, _ range: ClosedRange<Float>, format: String = "%.2f", help: String? = nil) {
        self.init(title: title,
                  value: Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Float($0) }),
                  range: Double(range.lowerBound)...Double(range.upperBound), format: format, help: help)
    }

    init(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>, format: String = "%.2f", help: String? = nil) {
        self.init(title: title, value: value, range: range, format: format, help: help)
    }
}

/// One-line colour well.
struct CompactColor: View {
    let title: String
    @Binding var value: SIMD3<Float>

    init(_ title: String, _ value: Binding<SIMD3<Float>>) {
        self.title = title
        _value = value
    }

    var body: some View {
        HStack {
            Text(title).font(.system(size: 11))
            Spacer()
            ColorPicker("", selection: Binding(
                get: { Color(red: Double(value.x), green: Double(value.y), blue: Double(value.z)) },
                set: { c in
                    let n = NSColor(c).usingColorSpace(.sRGB) ?? .gray
                    value = SIMD3(Float(n.redComponent), Float(n.greenComponent), Float(n.blueComponent))
                }), supportsOpacity: false)
                .labelsHidden()
                .controlSize(.small)
        }
    }
}

/// Small toggle row matching the slider rows.
struct CompactToggle: View {
    let title: String
    @Binding var isOn: Bool
    var help: String?

    init(_ title: String, _ isOn: Binding<Bool>, help: String? = nil) {
        self.title = title
        _isOn = isOn
        self.help = help
    }

    var body: some View {
        Toggle(isOn: $isOn) { Text(title).font(.system(size: 11)) }
            .toggleStyle(.switch)
            .controlSize(.mini)
            .help(help ?? title)
    }
}

/// Scrolling inspector column with the same padding as the planet editor.
struct InspectorScroll<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) { content() }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
        }
        .background(.background)
    }
}

/// Read-only label and value row.
struct InspectorValue: View {
    let title: String
    let value: String

    init(_ title: String, _ value: String) {
        self.title = title
        self.value = value
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title).font(.system(size: 11)).foregroundStyle(.secondary)
                .frame(width: 92, alignment: .leading)
            Text(value).font(.system(size: 11, design: .monospaced))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

/// Explanatory note under a section's controls.
struct InspectorNote: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.system(size: 10)).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 2)
    }
}
