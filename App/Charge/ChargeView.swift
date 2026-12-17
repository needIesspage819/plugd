import SwiftUI
import Charts

/// Full-screen charging show. Opens on plug-in (via Shortcuts) or from the Charge tab.
struct ChargingScreenView: View {
    @EnvironmentObject var app: AppState
    @ObservedObject var battery = BatteryMonitor.shared
    @Environment(\.dismiss) private var dismiss
    @State private var showChrome = true

    var body: some View {
        let t = app.theme.forcedDark
        ZStack {
            Color.black.ignoresSafeArea()
            if app.liveCharging {
                LiveSceneView(scene: app.theme.liveScene, theme: t, fps: 30).opacity(0.55).ignoresSafeArea()
                LinearGradient(colors: [.black.opacity(0.35), .clear, .black.opacity(0.5)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            } else {
                ThemeArt(theme: t).opacity(0.28).blur(radius: 40).ignoresSafeArea()
            }
            VStack(spacing: 0) {
                TimelineView(.periodic(from: .now, by: 1)) { tl in
                    VStack(spacing: 2) {
                        Text(tl.date.formatted(.dateTime.weekday(.wide).month().day()))
                            .font(.system(size: 17, weight: .semibold, design: t.fontDesign))
                            .foregroundStyle(.white.opacity(0.7))
                        Text(tl.date.formatted(app.showSeconds ? Date.FormatStyle.dateTime.hour().minute().second() : Date.FormatStyle.dateTime.hour().minute()))
                            .font(.system(size: 64, weight: .bold, design: t.fontDesign))
                            .foregroundStyle(.white)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    }
                }
                .padding(.top, 40)

                Spacer()
                ChargeAnimation(style: app.chargeStyle, theme: t, level: battery.level)
                    .frame(width: 250, height: (app.chargeStyle == .liquid || app.chargeStyle == .develop) ? 340 : 280)
                Spacer()

                VStack(spacing: 6) {
                    Text("\(Int((battery.level * 100).rounded()))%")
                        .font(.system(size: 54, weight: .heavy, design: t.fontDesign))
                        .foregroundStyle(t.accent)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(statusLine)
                        .font(.system(size: 17, weight: .medium, design: t.fontDesign))
                        .foregroundStyle(.white.opacity(0.8))
                    if battery.isCharging, !battery.isFull {
                        Label(ChargeMath.speed(rate: battery.rate).rawValue + " charger", systemImage: "bolt.fill")
                            .font(.footnote.weight(.semibold))
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(Capsule().fill(.white.opacity(0.1)))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
                .padding(.bottom, 40)
            }
            .animation(.smooth, value: battery.level)

            if showChrome {
                VStack {
                    HStack {
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.system(size: 14, weight: .bold))
                                .frame(width: 36, height: 36).background(Circle().fill(.white.opacity(0.12)))
                                .foregroundStyle(.white)
                        }
                        .accessibilityLabel("Close")
                    }
                    Spacer()
                }
                .padding(20)
                .transition(.opacity)
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onTapGesture { withAnimation { showChrome.toggle() } }
        .onAppear {
            if app.keepAwake { UIApplication.shared.isIdleTimerDisabled = true }
            Task { try? await Task.sleep(for: .seconds(3)); withAnimation { showChrome = false } }
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .preferredColorScheme(.dark)
    }

    private var statusLine: String {
        if battery.isFull { return "Fully charged" }
        if !battery.isCharging { return "Not plugged in" }
        guard let m = battery.minutesToFull else { return "Charging" }
        let at = Date().addingTimeInterval(m * 60).formatted(date: .omitted, time: .shortened)
        return "Full in \(ChargeMath.timeText(minutes: m)) · \(at)"
    }
}

/// Charge tab: style picker, live preview, history and automation.
struct ChargeView: View {
    @EnvironmentObject var app: AppState
    @ObservedObject var battery = BatteryMonitor.shared
    @State private var showGuide = false

    var body: some View {
        let t = app.theme
        NavigationStack {
            ZStack {
                ScreenBackground(theme: t)
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        ScreenTitle(theme: t, title: "Charging", subtitle: "Animation, Lock Screen timer and history.")
                        hero(t)
                        SectionHeader(theme: t, title: "Animation")
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12)], spacing: 12) {
                            ForEach(ChargeStyle.allCases) { s in styleTile(s, t) }
                        }
                        SectionHeader(theme: t, title: "Last 48 hours")
                        historyCard(t)
                        SectionHeader(theme: t, title: "Options")
                        VStack(spacing: 0) {
                            toggle(t, "Live Activity on Lock Screen", "lock.iphone", $app.liveActivity)
                            Divider().opacity(0.4)
                            toggle(t, "Keep screen on while showing", "sun.max", $app.keepAwake)
                            Divider().opacity(0.4)
                            toggle(t, "Notify when full", "bell.badge", $app.notifyFull)
                            Divider().opacity(0.4)
                            toggle(t, "Notify at 80%", "leaf", $app.notify80)
                            Divider().opacity(0.4)
                            toggle(t, "Show seconds", "clock", $app.showSeconds)
                            toggle(t, "Live background", "sparkles", $app.liveCharging)
                        }
                        .card(t, padding: 6)
                        Button { showGuide = true } label: {
                            HStack(spacing: 14) {
                                IconBadge(theme: t, symbol: "bolt.badge.automatic")
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Open on plug-in").font(.headline).foregroundStyle(t.ink)
                                    Text("2-minute Shortcuts setup").font(.subheadline).foregroundStyle(t.inkSoft)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(t.inkSoft)
                            }
                            .card(t)
                        }
                        .buttonStyle(PressStyle())
                        Spacer(minLength: 90)
                    }
                    .padding(.horizontal, 20).padding(.top, 8)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showGuide) { AutomationGuide(kind: .charging).environmentObject(app) }
        }
    }

    private func hero(_ t: PlugdTheme) -> some View {
        let dark = t.forcedDark
        return ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Color.black)
            ThemeArt(theme: dark).opacity(0.3).blur(radius: 30).clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            HStack(spacing: 18) {
                ChargeAnimation(style: app.chargeStyle, theme: dark, level: battery.level, compact: true)
                    .frame(width: 110, height: 140)
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(Int((battery.level * 100).rounded()))%")
                        .font(.system(size: 44, weight: .heavy, design: t.fontDesign)).foregroundStyle(.white).monospacedDigit()
                    Text(battery.isCharging ? (battery.minutesToFull.map { "Full in " + ChargeMath.timeText(minutes: $0) } ?? "Charging") : "On battery")
                        .font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.75))
                    Button {
                        Haptics.tap(); app.showCharging = true
                    } label: { Label("Show now", systemImage: "play.fill") }
                        .buttonStyle(PrimaryButtonStyle(theme: dark, wide: false))
                        .padding(.top, 4)
                }
                Spacer(minLength: 0)
            }
            .padding(18)
        }
        .frame(height: 180)
    }

    private func styleTile(_ s: ChargeStyle, _ t: PlugdTheme) -> some View {
        let on = app.chargeStyle == s
        return Button {
            Haptics.select(); withAnimation(.snappy) { app.chargeStyle = s }
        } label: {
            VStack(spacing: 8) {
                ChargeAnimation(style: s, theme: t.forcedDark, level: 0.64, compact: true)
                    .frame(height: 70)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.black))
                Text(s.label).font(.footnote.weight(.semibold)).foregroundStyle(on ? t.accent : t.ink)
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(on ? t.accent : .clear, lineWidth: 2))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(s.label + (on ? ", selected" : ""))
    }

    private func historyCard(_ t: PlugdTheme) -> some View {
        let pts = battery.history
        let charges = zip(pts, pts.dropFirst()).filter { !$0.0.charging && $0.1.charging }.count
        let low = pts.map(\.level).min() ?? battery.level
        return VStack(alignment: .leading, spacing: 12) {
            if pts.count < 2 {
                Text("Plugd starts drawing your battery here after a few hours of use.")
                    .font(.subheadline).foregroundStyle(t.inkSoft)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                Chart(pts) { p in
                    AreaMark(x: .value("Time", p.date), y: .value("Level", p.level * 100))
                        .foregroundStyle(LinearGradient(colors: [t.accent.opacity(0.45), t.accent.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Time", p.date), y: .value("Level", p.level * 100))
                        .foregroundStyle(t.accent)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .interpolationMethod(.monotone)
                }
                .chartYScale(domain: 0...100)
                .chartYAxis { AxisMarks(values: [0, 50, 100]) { v in AxisGridLine().foregroundStyle(t.ink.opacity(0.08)); AxisValueLabel { Text("\(v.as(Int.self) ?? 0)%").foregroundStyle(t.inkSoft) } } }
                .chartXAxis { AxisMarks(values: .stride(by: .hour, count: 6)) { _ in AxisValueLabel(format: .dateTime.hour()).foregroundStyle(t.inkSoft) } }
                .frame(height: 150)
            }
            HStack {
                stat(t, "\(charges)", "charges")
                stat(t, "\(Int(low * 100))%", "lowest")
                stat(t, ChargeMath.speed(rate: battery.rate).rawValue, "charger")
            }
        }
        .card(t)
    }

    private func stat(_ t: PlugdTheme, _ v: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(v).font(.system(.headline, design: t.fontDesign)).foregroundStyle(t.ink)
            Text(label).font(.caption).foregroundStyle(t.inkSoft)
        }
        .frame(maxWidth: .infinity)
    }

    private func toggle(_ t: PlugdTheme, _ title: String, _ symbol: String, _ on: Binding<Bool>) -> some View {
        Toggle(isOn: on) {
            Label { Text(title).foregroundStyle(t.ink) } icon: { Image(systemName: symbol).foregroundStyle(t.accent) }
        }
        .tint(t.accent)
        .padding(.horizontal, 12).padding(.vertical, 10)
    }
}

/// Step-by-step Shortcuts setup.
struct AutomationGuide: View {
    enum Kind { case charging, wallpaper, theme, shuffle }
    let kind: Kind
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss

    private var steps: [(String, String)] {
        switch kind {
        case .charging:
            return [("bolt.fill", "Open Shortcuts, tap Automation, then +."),
                    ("powerplug.fill", "Pick Charger, choose Is Connected, set Run Immediately."),
                    ("app.badge", "Add the action Plugd › Show Charging Screen."),
                    ("checkmark.seal.fill", "Done. Plug in to test it.")]
        case .wallpaper:
            return [("bolt.fill", "Open Shortcuts › Automation › +, pick Charger › Is Connected › Run Immediately."),
                    ("photo.fill", "Add Plugd › Get Wallpaper, set it to Charging."),
                    ("iphone", "Add Set Wallpaper, use the result, turn off Show Preview."),
                    ("arrow.uturn.left", "Make a second automation for Is Disconnected with Normal.")]
        case .theme:
            return [("calendar", "Open Shortcuts › Automation › +, pick Time of Day."),
                    ("paintpalette.fill", "Add Plugd › Set Theme and pick a theme."),
                    ("checkmark.seal.fill", "Your theme now changes by itself.")]
        case .shuffle:
            return [("sunrise.fill", "Open Shortcuts › Automation › +, pick Time of Day (say 7 AM), Run Immediately."),
                    ("shuffle", "Add Plugd › Shuffle Wallpaper. Pick My favorites or All themes, and a look: photo, scrapbook or floating object."),
                    ("iphone", "Add Set Wallpaper, use the result, turn off Show Preview."),
                    ("checkmark.seal.fill", "You wake up to a new real-photo wallpaper every day, never the same one twice in a row.")]
        }
    }

    var body: some View {
        let t = app.theme
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                        HStack(alignment: .top, spacing: 14) {
                            ZStack {
                                Circle().fill(t.accent.opacity(0.15)).frame(width: 40, height: 40)
                                Image(systemName: s.0).foregroundStyle(t.accent)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Step \(i + 1)").font(.caption.weight(.bold)).foregroundStyle(t.inkSoft)
                                Text(s.1).font(.body).foregroundStyle(t.ink)
                            }
                        }
                        .card(t, padding: 14)
                    }
                    Button {
                        if let url = URL(string: "shortcuts://") { UIApplication.shared.open(url) }
                    } label: { Label("Open Shortcuts", systemImage: "arrow.up.forward.app") }
                        .buttonStyle(PrimaryButtonStyle(theme: t))
                        .padding(.top, 6)
                }
                .padding(20)
            }
            .background(ScreenBackground(theme: t))
            .navigationTitle(kind == .charging ? "Open on plug-in" : kind == .wallpaper ? "Charging wallpaper" : kind == .shuffle ? "New wallpaper every day" : "Theme schedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.large])
    }
}
