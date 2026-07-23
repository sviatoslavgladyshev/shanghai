import SwiftUI
import WidgetKit

/// Static Home Screen entry point into the scan flow. Deliberately has no
/// dynamic state — see the module doc comment in `ScanActivityWidgetBundle`
/// for why this extension also hosts the (unrelated) Live Activity widget.
struct ScanRoomEntry: TimelineEntry {
  let date: Date
}

/// A single, never-refreshed entry — this widget shows no per-user data, so
/// there is nothing for WidgetKit to keep current.
struct ScanRoomProvider: TimelineProvider {
  func placeholder(in context: Context) -> ScanRoomEntry {
    ScanRoomEntry(date: Date())
  }

  func getSnapshot(in context: Context, completion: @escaping (ScanRoomEntry) -> Void) {
    completion(ScanRoomEntry(date: Date()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<ScanRoomEntry>) -> Void) {
    completion(Timeline(entries: [ScanRoomEntry(date: Date())], policy: .never))
  }
}

private let scanRoomURL = URL(string: "ateno://scan-room")!

/// Near-white / near-black card, matching the system's own widget surfaces
/// instead of a branded tint — purple is reserved for the small scan-button
/// accent only.
private func scanRoomBackground(for scheme: ColorScheme) -> Color {
  scheme == .dark ? Color(red: 0.04, green: 0.04, blue: 0.05) : Color(red: 0.99, green: 0.99, blue: 0.99)
}

/// The real Ateno logo mark — `Assets.xcassets/AtenoMark`, the same asset
/// used elsewhere in the app — rather than a hand-drawn approximation. The
/// asset catalog is already a member of this extension's target.
private struct ScanRoomMark: View {
  var size: CGFloat = 20

  var body: some View {
    Image("AtenoMark")
      .resizable()
      .aspectRatio(contentMode: .fit)
      .frame(width: size, height: size)
  }
}

/// Single brand accent — the midpoint of the Ateno mark gradient
/// (#667EEA → #764BA2), i.e. #6E64C6 — used only as a faint tint on the scan
/// button and the one text detail, never a dominant fill.
private let scanRoomAccent = Color(red: 0.43, green: 0.39, blue: 0.78)

/// The scan CTA shared by both widget sizes — a small, flat rounded-square
/// with a soft accent tint. Deliberately no gradient, stroke highlight, or
/// shadow: it should read as a native, subtle control, not a pasted-on
/// button.
private struct CameraActionButton: View {
  var size: CGFloat = 28

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: size * 0.32, style: .continuous)
        .fill(scanRoomAccent.opacity(0.14))
      Image(systemName: "camera.viewfinder")
        .font(.system(size: size * 0.44, weight: .semibold))
        .foregroundStyle(scanRoomAccent)
    }
    .frame(width: size, height: size)
  }
}

/// Small widget: logo pinned top-left, then a single flexible gap, then the
/// title/subtitle/button anchored together in the lower portion of the
/// card — deliberately placed rather than centered exactly between the two
/// fixed corners.
private struct ScanRoomSmallView: View {
  @Environment(\.colorScheme) private var colorScheme

  private var foreground: Color { colorScheme == .dark ? .white : Color(red: 0.1, green: 0.09, blue: 0.12) }
  private var secondaryForeground: Color { foreground.opacity(0.5) }

  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      ScanRoomMark(size: 20)
      Spacer(minLength: 0)
      Text("Scan room")
        .font(.system(size: 21, weight: .bold))
        .foregroundStyle(foreground)
        .minimumScaleFactor(0.85)
        .lineLimit(1)
      Text("Create a redesign")
        .font(.system(size: 12, weight: .regular))
        .foregroundStyle(secondaryForeground)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
      Spacer(minLength: 10)
      HStack {
        Spacer()
        CameraActionButton(size: 34)
      }
    }
    .padding(10)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

/// Medium widget: logo up top, then a label → title → one short subtitle on
/// the left and the scan button on the right, spread across the full card
/// width instead of huddled near the leading edge. No paragraph copy, no
/// extra detail line — the action should read instantly.
private struct ScanRoomMediumView: View {
  @Environment(\.colorScheme) private var colorScheme

  private var foreground: Color { colorScheme == .dark ? .white : Color(red: 0.1, green: 0.09, blue: 0.12) }
  private var secondaryForeground: Color { foreground.opacity(0.5) }

  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      ScanRoomMark(size: 20)
      Spacer(minLength: 0)

      HStack(alignment: .center, spacing: 18) {
        VStack(alignment: .leading, spacing: 4) {
          Text("Ready to redesign?")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(secondaryForeground)
          Text("Scan your room")
            .font(.system(size: 22, weight: .bold))
            .foregroundStyle(foreground)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
          Text("Create a new look.")
            .font(.system(size: 13, weight: .regular))
            .foregroundStyle(secondaryForeground)
            .lineLimit(1)
        }
        Spacer(minLength: 12)
        CameraActionButton(size: 42)
      }
    }
    .padding(12)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

private struct ScanRoomWidgetView: View {
  let entry: ScanRoomEntry
  @Environment(\.widgetFamily) private var family
  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    Group {
      switch family {
      case .systemMedium:
        ScanRoomMediumView()
      default:
        ScanRoomSmallView()
      }
    }
    .widgetURL(scanRoomURL)
    .modifier(ScanRoomBackground(scheme: colorScheme))
  }
}

/// Isolates the iOS 17 `containerBackground` requirement behind an
/// availability check — the extension's deployment target (16.2) must still
/// render correctly on iOS 16.
private struct ScanRoomBackground: ViewModifier {
  let scheme: ColorScheme

  func body(content: Content) -> some View {
    if #available(iOS 17.0, *) {
      content.containerBackground(for: .widget) {
        scanRoomBackground(for: scheme)
      }
    } else {
      content.background(scanRoomBackground(for: scheme))
    }
  }
}

struct ScanRoomWidget: Widget {
  let kind: String = "ScanRoomWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: ScanRoomProvider()) { entry in
      ScanRoomWidgetView(entry: entry)
    }
    .configurationDisplayName("Scan Room")
    .description("Jump straight into scanning a room to start a new design.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}
