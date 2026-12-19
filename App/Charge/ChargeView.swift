import SwiftUI
import Charts
import AppIntents

/// Full-screen charging show. Opens on plug-in (via Shortcuts) or from the Charge tab.
struct ChargingScreenView: View {
    @EnvironmentObject var app: AppState
    @ObservedObject var battery = BatteryMonitor.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showChrome = true

    // An unobtrusive nightstand view must not hide its only explicit exit from assistive input.
    private var keepsCloseVisible: Bool { voiceOver || switchControl || typeSize.isAccessibilitySize }
    private var full: Bool { battery.isCharging && (battery.isFull || battery.level >= 0.995) }

    var body: some View {
        let t = app.theme.forcedDark
        let style = app.chargeStyle
        ZStack {
            Color.black.ignoresSafeArea()
            if app.liveCharging && !battery.lowPower {
                LiveSceneView(scene: app.theme.liveScene, theme: t, fps: 30).opacity(0.55).ignoresSafeArea()
                LinearGradient(colors: [.black.opacity(0.35), .clear, .black.opacity(0.5)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            } else {
                ThemeArt(theme: t).opacity(0.28).blur(radius: 40).ignoresSafeArea()
            }
            // Nightstand screen: drift everything a few points each minute so nothing burns in.
            TimelineView(.everyMinute) { minute in
                let m = minute.date.timeIntervalSinceReferenceDate / 60
                let dx = CGFloat(sin(m * 0.7) * 6)
                let dy = CGFloat(cos(m * 0.5) * 8)
                content(t, style)
                    .offset(x: dx, y: dy)
            }
            .animation(.smooth, value: battery.level)
            .animation(.smooth(duration: 0.8), value: battery.isCharging)

            if showChrome || keepsCloseVisible {
                VStack {
                    HStack {
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.system(size: 14, weight: .bold))
                                .frame(width: 36, height: 36).background(Circle().fill(.white.opacity(0.12)))
                                .foregroundStyle(.white)
                                .hitTarget()
                        }
                        .accessibilityLabel("Close")
                        .accessibilityIdentifier("charging-close")
                    }
                    Spacer()
                }
                .padding(20)
                .transition(.opacity)
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onTapGesture {
            guard !keepsCloseVisible else { return }
            withAnimation { showChrome.toggle() }
        }
        .accessibilityAction(.escape) { dismiss() }
        .task(id: keepsCloseVisible) {
            showChrome = true
            guard !keepsCloseVisible else { return }
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            withAnimation { showChrome = false }
        }
        .onAppear {
            if app.keepAwake { UIApplication.shared.isIdleTimerDisabled = true }
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .onChange(of: battery.isCharging) { was, now in
            // Unplugged while showing: say so for a moment, then step aside.
            guard was, !now else { return }
            Task {
                try? await Task.sleep(for: .seconds(5))
                if !battery.isCharging { dismiss() }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func content(_ t: PlugdTheme, _ style: ChargeStyle) -> some View {
        let pct = ChargeMath.displayPercent(battery.level)
        return VStack(spacing: 0) {
            TimelineView(.periodic(from: .now, by: 1)) { tl in
                VStack(spacing: 2) {
                    Text(tl.date.formatted(.dateTime.weekday(.wide).month().day()))
                        .font(.system(size: 17, weight: .semibold, design: t.fontDesign))
                        .foregroundStyle(.white.opacity(0.7))
                    Text(tl.date.formatted(app.showSeconds ? Date.FormatStyle.dateTime.hour().minute().second() : Date.FormatStyle.dateTime.hour().minute()))
                        .font(.system(size: 56, weight: .bold, design: t.fontDesign))
                        .foregroundStyle(.white.opacity(0.92))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
            }
            .padding(.top, 36)

            Spacer(minLength: 8)
            chargeGraphic(t, style: style, percent: pct)
            Spacer(minLength: 8)

            VStack(spacing: 8) {
                // Big Digits already is the number; everyone else gets a huge, crisp one here.
                if style != .digits {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("\(pct)")
                            .font(.system(size: 108, weight: .heavy, design: t.fontDesign))
                            .contentTransition(.numericText(value: battery.level))
                        Text("%")
                            .font(.system(size: 44, weight: .bold, design: t.fontDesign))
                            .opacity(0.85)
                    }
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(LinearGradient(colors: [.white, battery.isCharging ? t.accent : Color.white.opacity(0.7)],
                                                    startPoint: .top, endPoint: .bottom))
                    .shadow(color: t.accent.opacity(battery.isCharging ? 0.55 : 0), radius: 18)
                    .accessibilityLabel("\(pct) percent")
                }
                status(t)
                    .font(.system(size: 18, weight: .semibold, design: t.fontDesign))
                    .foregroundStyle(.white.opacity(0.85))
                if battery.isCharging, !full {
                    let speed = ChargeMath.speed(rate: battery.rate)
                    Label(speed == .learning ? "Learning this charger" : speed.rawValue + " charger", systemImage: "bolt.fill")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Capsule().fill(.white.opacity(0.1)))
                        .foregroundStyle(.white.opacity(0.85))
                }
            }
            .padding(.bottom, 36)
        }
    }

    @ViewBuilder private func chargeGraphic(_ t: PlugdTheme, style: ChargeStyle, percent: Int) -> some View {
        let graphic = ChargeAnimation(style: style, theme: t, level: battery.level, lowPower: battery.lowPower,
                                      liftDarkDigitStops: style == .digits)
            .frame(maxWidth: style == .aurora ? CGFloat.infinity : 250)
            .frame(height: (style == .liquid || style == .develop) ? 300 : 260)
            .saturation(battery.isCharging ? 1 : 0.3)
            .opacity(battery.isCharging ? 1 : 0.7)

        if style == .digits {
            // Paper White's flat, pale sky makes a solid scrim core look like a dark circle.
            let paper = t.usesSoftPaperDigitBackdrop
            let radius: CGFloat = paper ? 180 : 165
            ZStack { graphic }
                .background {
                    RadialGradient(colors: [.black.opacity(paper ? 0.46 : 0.70), .clear], center: .center,
                                   startRadius: paper ? 0 : 95, endRadius: radius)
                        .frame(width: radius * 2, height: radius * 2)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Battery level")
                .accessibilityValue("\(percent) percent")
        } else {
            graphic
        }
    }

    @ViewBuilder private func status(_ t: PlugdTheme) -> some View {
        if full {
            Label("Fully charged", systemImage: "checkmark.seal.fill")
                .foregroundStyle(t.accent)
        } else if !battery.isCharging {
            Label("Unplugged", systemImage: "powerplug")
        } else {
            let s = battery.state
            // Ticks down every second on its own; the estimate itself moves when the % does.
            HStack(spacing: 6) {
                Text("Full in")
                Text(timerInterval: s.countdown, countsDown: true)
                    .monospacedDigit()
                    .fixedSize()
                Text("· \(s.fullAt, style: .time)")
            }
        }
    }
}

/// Charge tab: full-bleed live preview, style picker, history and options.
struct ChargeView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var battery = BatteryMonitor.shared
    @State private var showGuide = false

    var body: some View {
        let t = app.theme
        NavigationStack {
            GeometryReader { geo in
                ZStack(alignment: .top) {
                    ScreenBackground(theme: t)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 34) {
                            hero(t, top: geo.safeAreaInsets.top)
                            VStack(alignment: .leading, spacing: 34) {
                                VStack(alignment: .leading, spacing: 14) {
                                    SectionHeader(theme: t, title: "Animation")
                                    styleRow(t)
                                }
                                VStack(alignment: .leading, spacing: 14) {
                                    SectionHeader(theme: t, title: "Last 48 hours")
                                    historyCard(t)
                                }
                                VStack(alignment: .leading, spacing: 14) {
                                    SectionHeader(theme: t, title: "Lock Screen")
                                    SettingsCard(theme: t) {
                                        SettingToggle(theme: t, title: "Live Activity timer", symbol: "lock.iphone", isOn: $app.liveActivity)
                                        SettingDivider(theme: t)
                                        liveActivityIconPicker(t)
                                        SettingDivider(theme: t)
                                        SettingToggle(theme: t, title: "Notify when full", symbol: "bell.badge.fill", isOn: $app.notifyFull)
                                        SettingDivider(theme: t)
                                        SettingToggle(theme: t, title: "Notify at 80%", symbol: "leaf.fill", isOn: $app.notify80)
                                    }
                                }
                                VStack(alignment: .leading, spacing: 14) {
                                    SectionHeader(theme: t, title: "Charging screen")
                                    SettingsCard(theme: t) {
                                        SettingToggle(theme: t, title: "Live background", symbol: "sparkles", isOn: $app.liveCharging)
                                        SettingDivider(theme: t)
                                        SettingToggle(theme: t, title: "Keep screen on", symbol: "sun.max.fill", isOn: $app.keepAwake)
                                        SettingDivider(theme: t)
                                        SettingToggle(theme: t, title: "Show seconds", symbol: "clock.fill", isOn: $app.showSeconds)
                                    }
                                }
                                plugInCard(t)
                            }
                            .padding(.horizontal, 20)
                            Spacer(minLength: 100)
                        }
                    }
                    .scrollIndicators(.hidden)
                    .ignoresSafeArea(edges: .top)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showGuide) { AutomationGuide(kind: .charging).environmentObject(app) }
        }
    }

    private func liveActivityIconPicker(_ theme: PlugdTheme) -> some View {
        let selection = Binding(
            get: { app.chargeActivityIcon },
            set: { icon in
                guard icon != app.chargeActivityIcon else { return }
                app.chargeActivityIcon = icon
                Haptics.select()
                LiveActivityManager.updateIcon(icon)
            }
        )
        return SettingRow(theme: theme, title: "Live Activity icon", symbol: "sparkle") {
            HStack(spacing: 5) {
                ChargeIslandIcon(theme: theme.forcedDark, icon: app.chargeActivityIcon)
                    .frame(width: 22, height: 22)
                    .padding(5)
                    .background(.black.opacity(0.85), in: Circle())
                    .accessibilityHidden(true)
                Picker("Live Activity icon", selection: selection) {
                    ForEach(ChargeActivityIcon.allCases) { icon in
                        Text(icon.title).tag(icon)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .accessibilityIdentifier("charging-live-activity-icon")
                .accessibilityHint("Changes the artwork inside Plugd’s charging card on the Lock Screen.")
            }
        }
    }

    private var statusLine: String {
        if battery.isCharging {
            if battery.isFull || battery.level >= 0.995 { return "Fully charged" }
            return battery.minutesToFull.map { "Full in " + ChargeMath.timeText(minutes: $0) } ?? "Charging"
        }
        return "On battery"
    }

    // MARK: Hero

    /// The theme's art edge to edge with the chosen animation live on it, like the onboarding pages.
    private func hero(_ t: PlugdTheme, top: CGFloat) -> some View {
        let dark = t.forcedDark
        let pct = ChargeMath.displayPercent(battery.level)
        return ZStack(alignment: .bottomLeading) {
            ZStack { ThemeArt(theme: t).id(t.id).transition(.opacity) }
                .animation(.smooth(duration: 0.6), value: t.id)
                // Same parallax and pull-down stretch as the Home hero.
                .visualEffect { content, proxy in
                    let y = proxy.frame(in: .scrollView).minY
                    return content
                        .offset(y: y < 0 ? -y * 0.35 : -y)
                        .scaleEffect(y > 0 ? 1 + y / 300 : 1, anchor: .top)
                }
            LinearGradient(stops: [.init(color: .black.opacity(0.45), location: 0),
                                   .init(color: .clear, location: 0.22),
                                   .init(color: .clear, location: 0.42),
                                   .init(color: .black.opacity(0.6), location: 0.86),
                                   .init(color: t.c0, location: 1)],
                           startPoint: .top, endPoint: .bottom)

            ChargeAnimation(style: app.chargeStyle, theme: dark, level: battery.level, lowPower: battery.lowPower)
                .frame(width: 170, height: 230)
                .saturation(battery.isCharging ? 1 : 0.5)
                .shadow(color: .black.opacity(0.45), radius: 24, y: 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.top, top + 80)
                .padding(.trailing, 20)
                .animation(.smooth, value: app.chargeStyle)

            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 2) {
                    Kicker(text: statusLine)
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("\(pct)")
                            .font(.system(size: 96, weight: .heavy, design: t.fontDesign))
                            .contentTransition(.numericText(value: battery.level))
                        Text("%")
                            .font(.system(size: 40, weight: .bold, design: t.fontDesign))
                            .opacity(0.85)
                    }
                    .monospacedDigit()
                    .lineLimit(1)
                    .foregroundStyle(.white)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(pct) percent")
                }
                .shadow(color: .black.opacity(0.35), radius: 12)
                .animation(.smooth, value: battery.level)
                Button { Haptics.tap(.medium); app.showCharging = true } label: {
                    Label("Show charging screen", systemImage: "play.fill")
                }
                .buttonStyle(PrimaryButtonStyle(theme: dark))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)

            HStack {
                Text("Charge")
                    .font(.system(size: 34, weight: .bold, design: t.fontDesign))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.4), radius: 8)
                Spacer()
                Button { Haptics.tap(); showGuide = true } label: { GlassIcon(symbol: "bolt.badge.automatic") }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Open on plug-in setup")
            }
            .padding(.horizontal, 20)
            .padding(.top, top + 6)
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .frame(height: top + 500)
        // Clip the sides and bottom only, so the stretch can reach above the top.
        .mask(Rectangle().padding(.top, -800))
    }

    // MARK: Styles

    private func styleRow(_ t: PlugdTheme) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            // Lazy: only the visible tiles run their animation.
            LazyHStack(spacing: 12) {
                ForEach(ChargeStyle.allCases) { s in styleTile(s, t) }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollClipDisabled()
    }

    private func styleTile(_ s: ChargeStyle, _ t: PlugdTheme) -> some View {
        let on = app.chargeStyle == s
        let dark = t.forcedDark
        return Button {
            Haptics.select(); withAnimation(Animation.select(reduceMotion)) { app.chargeStyle = s }
        } label: {
            ZStack(alignment: .bottomLeading) {
                Color.black
                ChargeAnimation(style: s, theme: dark, level: 0.64, compact: true)
                    .padding(.horizontal, 14)
                    .padding(.top, 18)
                    .padding(.bottom, 56)
                LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .center, endPoint: .bottom)
                Text(s.label)
                    .font(.system(size: 17, weight: .bold, design: t.fontDesign))
                    .foregroundStyle(.white)
                    .lineLimit(2).minimumScaleFactor(0.8)
                    .padding(14)
            }
            .frame(width: 140, height: 210)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(on ? t.accent : Color.white.opacity(0.1), lineWidth: on ? 3 : 1))
            .overlay(alignment: .topTrailing) {
                if on {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(t.onAccent)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(t.accent))
                        .padding(10)
                        .transition(.scale(scale: 0.5).combined(with: .opacity))
                }
            }
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(s.label)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: History

    private func historyCard(_ t: PlugdTheme) -> some View {
        let pts = battery.history
        let charges = zip(pts, pts.dropFirst()).filter { !$0.0.charging && $0.1.charging }.count
        let low = pts.map(\.level).min() ?? battery.level
        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                stat(t, "Charges", "\(charges)")
                stat(t, "Lowest", "\(ChargeMath.displayPercent(low))%")
                stat(t, "Charger", ChargeMath.speed(rate: battery.rate).rawValue)
            }
            if pts.count < 2 {
                Text("Plugd starts drawing your battery here after a few hours of use.")
                    .font(.system(size: 16, weight: .medium, design: t.fontDesign))
                    .foregroundStyle(t.ink.opacity(0.8))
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
                .frame(height: 160)
            }
        }
        .card(t, padding: 20, radius: 28)
    }

    /// Caps label above a big value.
    private func stat(_ t: PlugdTheme, _ label: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Kicker(text: label, color: t.inkSoft)
            Text(v)
                .font(.system(size: 26, weight: .bold, design: t.fontDesign))
                .foregroundStyle(t.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Plug-in

    private func plugInCard(_ t: PlugdTheme) -> some View {
        Button { Haptics.tap(); showGuide = true } label: {
            ZStack(alignment: .bottomLeading) {
                ThemeArt(theme: t, variant: 1)
                LinearGradient(colors: [.black.opacity(0.1), .black.opacity(0.8)], startPoint: .top, endPoint: .bottom)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Kicker(text: "Optional automation")
                        Text("Open on plug-in")
                            .font(.system(size: 28, weight: .bold, design: t.fontDesign))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    GlassIcon(symbol: "arrow.right")
                }
                .padding(20)
            }
            .frame(height: 170)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        }
        .buttonStyle(PressStyle())
    }
}

/// Step-by-step Shortcuts setup.
struct AutomationGuide: View {
    enum Kind { case charging, wallpaper, theme, shuffle }
    let kind: Kind
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var showTriggerSteps = false
    @State private var showChargeNow = false

    private var steps: [(String, String)] {
        switch kind {
        case .charging:
            return [("bolt.fill", "In Shortcuts, create a Charger automation or edit the Is Connected trigger you already use."),
                    ("powerplug.fill", "Choose Is Connected. Allow automatic running if offered."),
                    ("app.badge", "Choose Plugd’s Charging Screen shortcut if offered. Otherwise add the Show Charging Screen action under Plugd. Save once."),
                    ("checkmark.seal.fill", "Test with your iPhone unlocked. This opens the full-screen animation; it does not replace the Lock Screen.")]
        case .wallpaper:
            return [("bolt.fill", "Open Shortcuts › Automation › +, pick Charger › Is Connected › Run Immediately."),
                    ("photo.fill", "Add Plugd › Plugged In. Pick a Charging theme if you want a different look."),
                    ("iphone", "Add Set Wallpaper, use the result, turn off Show Preview."),
                    ("arrow.uturn.left", "Make a second automation for Is Disconnected: Plugd › Unplugged, then Set Wallpaper. It puts your theme back.")]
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

    @ViewBuilder
    private func guideSteps(_ t: PlugdTheme) -> some View {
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
        if kind == .charging {
            ShortcutsLink()
                .accessibilityHint("Opens Plugd’s ready-made shortcuts in Shortcuts.")
        } else {
            Button {
                if let url = URL(string: "shortcuts://") { UIApplication.shared.open(url) }
            } label: { Label("Open Shortcuts", systemImage: "arrow.up.forward.app") }
                .buttonStyle(PrimaryButtonStyle(theme: t))
                .padding(.top, 6)
        }
    }

    var body: some View {
        let t = app.theme
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if kind == .charging {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("No shortcut needed")
                                .font(.headline).foregroundStyle(t.ink)
                            Text("Open Plugd while charging to start its timer on your Lock Screen and Dynamic Island, if supported. Leave Live Activity timer on in Charge and allow Live Activities in iOS.")
                                .foregroundStyle(t.inkSoft)
                            Button { showChargeNow = true } label: {
                                Label("Show charging screen now", systemImage: "play.fill")
                            }
                            .buttonStyle(PrimaryButtonStyle(theme: t))
                        }
                        .card(t, padding: 14)

                        DisclosureGroup("Open automatically when I plug in", isExpanded: $showTriggerSteps) {
                            VStack(alignment: .leading, spacing: 14) {
                                Text("Charging Screen is included with Plugd. Only the personal charger trigger is yours to set up; there’s no separate shortcut to build.")
                                    .foregroundStyle(t.inkSoft)
                                guideSteps(t)
                            }
                            .padding(.top, 8)
                        }
                        .card(t, padding: 14)
                    } else {
                        guideSteps(t)
                    }
                }
                .padding(20)
            }
            .background(ScreenBackground(theme: t))
            .navigationTitle(kind == .charging ? "Charging setup" : kind == .wallpaper ? "Charging wallpaper" : kind == .shuffle ? "New wallpaper every day" : "Theme schedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.large])
        .fullScreenCover(isPresented: $showChargeNow) { ChargingScreenView().environmentObject(app) }
    }
}

/// CI snapshot "live-activity": the Lock Screen card in each state, and every charge style.
struct ChargeLiveGallery: View {
    let theme: PlugdTheme
    var body: some View {
        let t = theme.forcedDark
        let now = Date()
        VStack(spacing: 12) {
            ChargeLockFace(theme: t, state: ChargeMath.state(level: 0.64, rate: 0.011, charging: true, now: now))
            ChargeLockFace(theme: t, state: ChargeMath.state(level: 1, rate: 0.011, charging: true, now: now))
            ChargeLockFace(theme: t, state: ChargeMath.state(level: 0.64, rate: nil, charging: false, now: now))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                ForEach(ChargeStyle.allCases) { s in
                    ChargeAnimation(style: s, theme: t, level: 0.64, compact: true)
                        .frame(height: 62)
                        .padding(4)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.black))
                }
            }
        }
        .padding(.horizontal, 14).padding(.top, 60)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(ThemeArt(theme: t).blur(radius: 20).ignoresSafeArea())
    }
}
