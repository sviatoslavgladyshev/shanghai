import ActivityKit
import SwiftUI
import UIKit
import WidgetKit

@main
struct ScanActivityWidgetBundle: WidgetBundle {
  var body: some Widget {
    ScanActivityWidget()
    // Static Home Screen "Scan Room" widget — unrelated to the Live
    // Activity above, but a widget extension bundle can host multiple
    // widgets of different kinds, so it lives here rather than in a
    // second extension target.
    ScanRoomWidget()
  }
}

// Quiet blue/lavender accent sampled from the Ateno mark gradient (#667EEA → #764BA2).
private let atenoAccent = Color(red: 0.55, green: 0.52, blue: 0.86)
private let atenoSurfaceTop = Color(red: 0.07, green: 0.08, blue: 0.15)
private let atenoSurfaceBottom = Color(red: 0.05, green: 0.05, blue: 0.10)
private let atenoMarkTop = Color(red: 0.40, green: 0.49, blue: 0.92)
private let atenoMarkBottom = Color(red: 0.46, green: 0.29, blue: 0.64)

struct ScanActivityWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: ScanActivityAttributes.self) { context in
      ScanActivityLockScreenView(context: context)
        .activityBackgroundTint(atenoSurfaceBottom.opacity(0.94))
        .activitySystemActionForegroundColor(.white)
        .widgetURL(activityURL(context: context))
    } dynamicIsland: { context in
      DynamicIsland {
        // Single region, single HStack — logo, title/name, and ring all share
        // one row, exactly like the Lock Screen header (`ActivityHeaderRow`).
        // The system always reserves a separate top band for `.leading`/
        // `.trailing` next to the sensor housing, so the only way to keep the
        // logo inline with the title (instead of stacked above it) is to not
        // use those regions at all here.
        DynamicIslandExpandedRegion(.center) {
          ActivityHeaderRow(
            state: context.state,
            iconSize: 28,
            titleSize: 22,
            titleWeight: .bold,
            nameSize: 15,
            nameWeight: .medium,
            showsRing: true,
            ringSize: 34,
            trailingFont: .subheadline,
            spacing: 12
          )
          .padding(.horizontal, 22)
          .padding(.vertical, 2)
          .frame(maxHeight: .infinity, alignment: .center)
        }

        DynamicIslandExpandedRegion(.bottom) {
          DynamicIslandStageBlock(state: context.state)
        }
      } compactLeading: {
        // Extra trailing padding keeps the icon/glyph pair clear of the
        // sensor housing, which otherwise crowds right up against it —
        // this nudges the system to reserve a touch more compact width.
        HStack(spacing: 4) {
          AtenoMarkGlyph(size: 20)
          StageGlyph(state: context.state, size: 12)
        }
        .padding(.trailing, 4)
      } compactTrailing: {
        // Mirrors the leading padding above so the ring doesn't butt
        // against the housing on its side either.
        ActivityTrailingIndicator(state: context.state, font: .caption2, showsRing: true, ringSize: 16, ringLineWidth: 2.5)
          .padding(.leading, 4)
      } minimal: {
        AtenoMarkGlyph(size: 20)
      }
      .keylineTint(atenoAccent.opacity(0.6))
      .widgetURL(activityURL(context: context))
    }
  }
}

struct ScanActivityLockScreenView: View {
  let context: ActivityViewContext<ScanActivityAttributes>

  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      ActivityHeaderRow(state: context.state, iconSize: 28, trailingFont: .headline, showsProgressIndicator: false)

      LockScreenStageBlock(state: context.state)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .background {
      LinearGradient(
        colors: [atenoSurfaceTop.opacity(0.96), atenoSurfaceBottom.opacity(0.92)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
      )
      .overlay(
        RadialGradient(
          colors: [atenoAccent.opacity(0.10), .clear],
          center: .topLeading,
          startRadius: 0,
          endRadius: 220
        )
      )
    }
  }
}

/// Drawn in SwiftUI instead of loaded from an asset catalog so WidgetKit can
/// render it reliably on every Live Activity surface, including Apple Watch.
struct AtenoMarkGlyph: View {
  let size: CGFloat

  var body: some View {
    // Matches the brand mark's SVG proportions (viewBox 0 0 200 200):
    // top bar w=100 @ 0.7 opacity, bottom bar w=124 @ full opacity — the
    // top bar is deliberately narrower and lighter, not a symmetric pair.
    let bottomBarWidth = size * 0.74
    let topBarWidth = bottomBarWidth * (100.0 / 124.0)
    let barHeight = size * 0.21

    VStack(spacing: size * 0.16) {
      Capsule()
        .fill(
          LinearGradient(
            colors: [atenoMarkTop, atenoMarkBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
          )
        )
        .opacity(0.7)
        .frame(width: topBarWidth, height: barHeight)
      Capsule()
        .fill(
          LinearGradient(
            colors: [atenoMarkTop, atenoMarkBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
          )
        )
        .frame(width: bottomBarWidth, height: barHeight)
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
  }
}

/// Logo + title/name + trailing indicator, all in one row. Shared verbatim by
/// the Lock Screen and the Dynamic Island expanded view so both stay visually
/// identical in structure — only the sizing parameters differ.
private struct ActivityHeaderRow: View {
  let state: ScanActivityAttributes.ContentState
  var iconSize: CGFloat = 28
  var titleSize: CGFloat = 17
  var titleWeight: Font.Weight = .semibold
  var nameSize: CGFloat = 12
  var nameWeight: Font.Weight = .medium
  var showsRing: Bool = false
  var ringSize: CGFloat = 26
  var trailingFont: Font = .headline
  var spacing: CGFloat = 10
  var showsTrailingIndicator: Bool = true
  var showsProgressIndicator: Bool = true

  var body: some View {
    HStack(alignment: .center, spacing: spacing) {
      AtenoMarkGlyph(size: iconSize)
        .fixedSize()

      VStack(alignment: .leading, spacing: 1) {
        Text(primaryTitle(state.stage))
          .font(.system(size: titleSize, weight: titleWeight))
          .foregroundStyle(.white)
          .lineLimit(1)
          .fixedSize(horizontal: true, vertical: false)
          .layoutPriority(2)
        if let designName = displayName(state.designName) {
          Text(designName)
            .font(.system(size: nameSize, weight: nameWeight))
            .foregroundStyle(.white.opacity(0.6))
            .lineLimit(1)
            .truncationMode(.tail)
            .layoutPriority(0)
        }
      }

      if showsTrailingIndicator {
        Spacer(minLength: 8)
        ActivityTrailingIndicator(
          state: state,
          font: trailingFont,
          showsRing: showsRing,
          ringSize: ringSize,
          showsProgressIndicator: showsProgressIndicator
        )
        .frame(minWidth: ringSize, alignment: .trailing)
      }
    }
  }
}

/// Reliable percentage on the trailing edge, or a small native indicator otherwise.
/// Never a large central spinner. `showsRing` swaps the percentage text for a
/// determinate progress ring (no inner label — too little space). `showsProgressIndicator`
/// additionally lets a caller suppress the in-progress visual entirely (ring/percentage/
/// spinner) while keeping the completed checkmark — used by the expanded Dynamic Island,
/// which shows progress via a separate linear bar instead.
private struct ActivityTrailingIndicator: View {
  let state: ScanActivityAttributes.ContentState
  let font: Font
  var showsRing: Bool = false
  var ringSize: CGFloat = 24
  var ringLineWidth: CGFloat = 4
  var showsProgressIndicator: Bool = true

  var body: some View {
    if state.stage == "failed" {
      EmptyView()
    } else if state.stage == "done" {
      Image(systemName: "checkmark.circle.fill")
        .font(font.weight(.semibold))
        .foregroundStyle(atenoAccent)
    } else if !showsProgressIndicator {
      EmptyView()
    } else if shouldShowProgress(state) {
      if showsRing {
        ActivityProgressRing(progress: overallProgress(state), size: ringSize, lineWidth: ringLineWidth)
      } else {
        Text(progressLabel(overallProgress(state)))
          .font(font.monospacedDigit().weight(.bold))
          .foregroundStyle(.white)
      }
    } else {
      ProgressView()
        .tint(.white.opacity(0.85))
        .controlSize(.small)
        .scaleEffect(0.7)
    }
  }
}

/// A small determinate progress ring. Shows a tiny visible accent segment even
/// near 0% so it never looks broken/empty; becomes a checkmark at 100% via the
/// "done" stage branch above, so this view never has to render a full circle.
private struct ActivityProgressRing: View {
  let progress: Double
  let size: CGFloat
  var lineWidth: CGFloat = 4

  var body: some View {
    let visual = max(clampedProgress(progress), 0.04)
    ZStack {
      Circle()
        .stroke(Color.white.opacity(0.18), lineWidth: lineWidth)
      Circle()
        .trim(from: 0, to: visual)
        .stroke(atenoAccent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
        .rotationEffect(.degrees(-90))
    }
    .frame(width: size, height: size)
  }
}

/// Single small status glyph used in compact mode — the only "stage cue" shown
/// there, deliberately with no accompanying sentence.
private struct StageGlyph: View {
  let state: ScanActivityAttributes.ContentState
  let size: CGFloat

  var body: some View {
    Image(systemName: glyphName)
      .font(.system(size: size, weight: .semibold))
      .foregroundStyle(glyphColor)
      .accessibilityLabel(glyphAccessibilityLabel)
  }

  private var glyphName: String {
    switch state.stage {
    case "done": return "checkmark.circle.fill"
    case "failed": return "exclamationmark.circle"
    default: return currentDesignStage(state).icon
    }
  }

  private var glyphColor: Color {
    switch state.stage {
    case "done": return atenoAccent
    case "failed": return .white.opacity(0.85)
    default: return .white.opacity(0.92)
    }
  }

  private var glyphAccessibilityLabel: String {
    switch state.stage {
    case "done": return "Design ready"
    case "failed": return "Needs another try"
    default: return currentDesignStage(state).label
    }
  }
}

/// The four real backend generation milestones, mapped to a small, consistent
/// glyph language. Order matters — it drives the stage-sequence indicator.
private enum DesignStage: Int, CaseIterable {
  case preparing
  case layout
  case styling
  case finishing

  var icon: String {
    switch self {
    case .preparing: return "house"
    case .layout: return "square.grid.2x2"
    case .styling: return "square.stack"
    case .finishing: return "checkmark.circle"
    }
  }

  var label: String {
    switch self {
    case .preparing: return "Preparing your room"
    case .layout: return "Creating your new layout"
    case .styling: return "Generating your new look"
    case .finishing: return "Finalizing your design"
    }
  }
}

private func currentDesignStage(_ state: ScanActivityAttributes.ContentState) -> DesignStage {
  let lower = state.message.lowercased()
  if state.stage == "generating3D" || lower.contains("final") {
    return .finishing
  }
  if lower.contains("layout") {
    return .layout
  }
  if lower.contains("generating") || lower.contains("design") || lower.contains("look") {
    return .styling
  }
  if lower.contains("preparing") {
    return .preparing
  }
  return .preparing
}

/// The expanded Dynamic Island deliberately shows no stage row and no linear
/// bar — the ring in `ActivityHeaderRow`'s trailing position is the only
/// progress signal. Only a genuine status message (failure) renders here.
private struct DynamicIslandStageBlock: View {
  let state: ScanActivityAttributes.ContentState

  var body: some View {
    switch state.stage {
    case "failed":
      Text("Your original room is saved")
        .font(.system(size: 16, weight: .medium))
        .foregroundStyle(.white.opacity(0.72))
        .lineLimit(1)
        .padding(.horizontal, 28)
        .padding(.top, 6)
    default:
      // Reserves breathing room below the header row so the card doesn't end
      // right where the text/ring do — the system adds no symmetric bottom
      // inset of its own the way it does above (next to the sensor housing).
      Color.clear.frame(height: 10)
    }
  }
}

/// The Lock Screen shows no stage row either — a linear bar is the only
/// progress signal, and the header's trailing position only ever shows a
/// completed checkmark (see `showsProgressIndicator: false` at the call site).
private struct LockScreenStageBlock: View {
  let state: ScanActivityAttributes.ContentState

  var body: some View {
    switch state.stage {
    case "failed":
      Text("Your original room is saved")
        .font(.caption.weight(.medium))
        .foregroundStyle(.white.opacity(0.72))
        .lineLimit(1)
    case "done":
      EmptyView()
    default:
      if showsProgressTrack(state) {
        ActivityProgressBar(progress: overallProgress(state))
      } else {
        EmptyView()
      }
    }
  }
}

private struct ActivityProgressBar: View {
  let progress: Double

  var body: some View {
    GeometryReader { proxy in
      ZStack(alignment: .leading) {
        Capsule()
          .fill(Color.white.opacity(0.13))
        Capsule()
          .fill(atenoAccent)
          .frame(width: proxy.size.width * max(clampedProgress(progress), 0.04))
      }
    }
    .frame(height: 8)
    .frame(maxWidth: .infinity)
  }
}

private func clampedProgress(_ progress: Double) -> Double {
  min(max(progress, 0), 1)
}

/// `state.stage` is already known to be neither "done" nor "failed" at this call
/// site (the trailing indicator that's done/failed are handled earlier).
private func shouldShowProgress(_ state: ScanActivityAttributes.ContentState) -> Bool {
  state.progressReliable
}

/// Whether to render the thin progress track at all. Hidden once a design fails,
/// and hidden whenever percentage isn't reliable — the stage sequence above is
/// the indeterminate progress cue in that case, not a bar or a spinner.
private func showsProgressTrack(_ state: ScanActivityAttributes.ContentState) -> Bool {
  state.stage != "failed" && state.progressReliable
}

private func progressLabel(_ progress: Double) -> String {
  "\(Int((clampedProgress(progress) * 100).rounded()))%"
}

/// The fraction the visible stage row already implies (each completed marker
/// is a full slice, the active marker is half-credited), independent of the
/// raw backend `progress` number.
/// The ring, the linear bar, and the percentage label all read from this —
/// never `state.progress` directly. Previously this also floored progress to
/// whatever `currentDesignStage`'s message-keyword heuristic implied, as a
/// belt-and-suspenders consistency check against the stage row. That heuristic
/// is fragile (e.g. "Creating your room design" contains "design" and was
/// misread as the *styling* stage, ~62%, before correcting itself downward on
/// the very next update) and caused a visible jump-then-reset. `progressReliable`
/// is now always accurate at the source, so the floor is unnecessary — just
/// trust the real number.
private func overallProgress(_ state: ScanActivityAttributes.ContentState) -> Double {
  if state.stage == "done" { return 1.0 }
  return clampedProgress(state.progress)
}

private func primaryTitle(_ stage: String) -> String {
  switch stage {
  case "done":
    return "Ready"
  case "failed":
    return "Needs retry"
  default:
    return "Designing"
  }
}

private func displayName(_ raw: String?) -> String? {
  guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
    return nil
  }
  return value.prefix(48).description
}

private func activityURL(context: ActivityViewContext<ScanActivityAttributes>) -> URL? {
  var components = URLComponents()
  components.scheme = "ateno"
  components.host = "design-generation"
  let action = context.state.stage == "done" ? "open_design" : "open_generation"
  var queryItems = [URLQueryItem(name: "action", value: action)]
  if let designId = context.state.designId, !designId.isEmpty {
    queryItems.append(URLQueryItem(name: "designId", value: designId))
  }
  components.queryItems = queryItems
  return components.url
}

// Deliberately no `#Preview` macro here: Xcode builds any target containing
// one in a Debug-only "preview" mode that links the real code into a
// `__preview.dylib` side artifact and ships a near-empty stub as the actual
// extension executable — fine inside Xcode's canvas (which loads the dylib
// dynamically), but that stub is what gets installed on a real run, which
// silently breaks the Live Activity outside of Xcode. Verify ring/bar/stage
// changes via a real Live Activity run instead of an Xcode Canvas preview.
