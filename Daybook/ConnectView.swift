import SwiftUI

struct ConnectView: View {
    @Environment(AppModel.self) private var model
    private enum Field { case host, token }

    @FocusState private var focus: Field?
    @State private var shakes = 0
    @State private var appeared = false

    private var settingsURL: URL? {
        CanvasHost.normalize(model.hostDraft).flatMap { URL(string: "https://\($0)/profile/settings") }
    }

    var body: some View {
        GeometryReader { geo in
            if geo.size.width > 760 {
                HStack(spacing: 0) {
                    HeroPanel(compact: false)
                        .frame(width: max(geo.size.width * 0.46, 400))
                    VStack {
                        Spacer(minLength: 24)
                        form
                        Spacer(minLength: 24)
                    }
                    .padding(.horizontal, 56)
                    .frame(maxWidth: .infinity)
                }
                .ignoresSafeArea()
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        HeroPanel(compact: true)
                            .frame(height: 360)
                        form
                            .padding(.horizontal, 24)
                            .padding(.top, 30)
                            .padding(.bottom, 40)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                DaybookColor.paper,
                                in: UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous)
                            )
                            .padding(.top, -30)
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .ignoresSafeArea(edges: .top)
            }
        }
        .background(DaybookColor.paper.ignoresSafeArea())
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 10) {
                Eyebrow(text: "Welcome", color: DaybookColor.clay)
                Text("Connect to Canvas")
                    .font(.system(size: 32, weight: .semibold, design: .serif))
                    .foregroundStyle(DaybookColor.ink)
                Text("Enter your school's Canvas address and a token you create there. The token stays on this \(DaybookCopy.deviceName) and is only sent to that school.")
                    .font(.system(size: 14.5))
                    .foregroundStyle(DaybookColor.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 12) {
                hostField
                tokenField
            }

            VStack(alignment: .leading, spacing: 12) {
                StepRow(number: 1, text: "Type your school's address above. Open Canvas settings, under the button, goes straight to the token page.")
                StepRow(number: 2, text: "Under Approved Integrations, choose + New Access Token. Name it Daybook and copy it. Canvas shows the token only once.")
                StepRow(number: 3, text: "Paste the token above and choose Connect.")
            }

            Text("If New Access Token is missing, your school has turned tokens off and Daybook cannot connect.")
                .font(.system(size: 13))
                .foregroundStyle(DaybookColor.muted)
                .fixedSize(horizontal: false, vertical: true)

            if let error = model.error {
                Banner(text: error)
                    .transition(.opacity.combined(with: .offset(y: -6)))
            }

            VStack(alignment: .leading, spacing: 14) {
                Button(action: connect) {
                    HStack(spacing: 10) {
                        if model.loading {
                            ProgressView()
                                .controlSize(.small)
                                .tint(DaybookColor.paper)
                            Text("Connecting")
                        } else {
                            Text("Connect")
                            Image(systemName: "arrow.right")
                                .font(.system(size: 13, weight: .bold))
                        }
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.loading)
                .keyboardShortcut(.defaultAction)

                if let settingsURL {
                    Link(destination: settingsURL) {
                        HStack(spacing: 5) {
                            Text("Open Canvas settings")
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DaybookColor.clay)
                    }
                }
            }

            Text(DaybookCopy.ownership)
                .font(.system(size: 12.5))
                .foregroundStyle(DaybookColor.faint)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 440, alignment: .leading)
        .modifier(Shake(animatableData: CGFloat(shakes)))
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 18)
        .animation(Motion.spring, value: model.error)
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.86).delay(0.12)) {
                appeared = true
            }
        }
    }

    private var hostField: some View {
        FieldBox(icon: "globe", active: focus == .host) {
            TextField("yourschool.instructure.com", text: Bindable(model).hostDraft)
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .focused($focus, equals: .host)
                #if os(iOS)
                .textInputAutocapitalization(.never)
                .keyboardType(.URL)
                #endif
                .autocorrectionDisabled()
                .onSubmit { focus = .token }
        }
    }

    private var tokenField: some View {
        FieldBox(icon: "key.fill", active: focus == .token) {
            SecureField("Canvas access token", text: Bindable(model).tokenDraft)
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .focused($focus, equals: .token)
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .autocorrectionDisabled()
                .onSubmit(connect)
        }
    }

    private func connect() {
        Task {
            await model.connect()
            if model.error != nil {
                withAnimation(.linear(duration: 0.4)) { shakes += 1 }
            }
        }
    }
}

private struct FieldBox<Content: View>: View {
    let icon: String
    let active: Bool
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(active ? DaybookColor.clay : DaybookColor.faint)
                .frame(width: 16)
            content
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 15)
        .background(DaybookColor.raised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(active ? DaybookColor.clay.opacity(0.7) : DaybookColor.line, lineWidth: active ? 1.5 : 1)
        )
        .shadow(color: DaybookColor.clay.opacity(active ? 0.14 : 0), radius: 12, y: 4)
        .animation(Motion.hover, value: active)
    }
}

private struct StepRow: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                .foregroundStyle(DaybookColor.clay)
                .frame(width: 22, height: 22)
                .background(DaybookColor.clay.opacity(0.12), in: Circle())
            Text(text)
                .font(.system(size: 13.5))
                .foregroundStyle(DaybookColor.ink.opacity(0.85))
                .padding(.top, 2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct HeroPanel: View {
    let compact: Bool
    @State private var drift = false

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: compact ? .bottomLeading : .leading)
            .background {
                ZStack {
                    Color(hex: 0x17140F)
                    blobs
                    LinearGradient(
                        colors: [.clear, Color(hex: 0x17140F).opacity(0.55)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .clipped()
            }
            .clipped()
        .onAppear {
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) {
                drift = true
            }
        }
    }

    private var blobs: some View {
        ZStack {
            Circle()
                .fill(Color(hex: 0xC8573C))
                .frame(width: 440, height: 440)
                .blur(radius: 110)
                .offset(x: drift ? -150 : -40, y: drift ? -190 : -70)
            Circle()
                .fill(Color(hex: 0xD9A441))
                .frame(width: 320, height: 320)
                .blur(radius: 120)
                .offset(x: drift ? 170 : 70, y: drift ? 10 : 150)
            Circle()
                .fill(Color(hex: 0x3E7A5C))
                .frame(width: 380, height: 380)
                .blur(radius: 120)
                .offset(x: drift ? -20 : 130, y: drift ? 250 : 150)
        }
        .opacity(0.82)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: compact ? 14 : 22) {
            LogoMark(size: compact ? 42 : 54)
            Text("Daybook")
                .font(.system(size: compact ? 48 : 66, weight: .semibold, design: .serif))
                .foregroundStyle(.white)
            Text("Homework, grades, and your class schedule, together in one calm place.")
                .font(.system(size: compact ? 15 : 19))
                .foregroundStyle(.white.opacity(0.74))
                .frame(maxWidth: 420, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            if !compact {
                VStack(alignment: .leading, spacing: 16) {
                    FeatureRow(icon: "checklist", title: "Homework", text: "Everything due in the next two weeks")
                    FeatureRow(icon: "chart.bar.fill", title: "Grades", text: "Live scores from every class")
                    FeatureRow(icon: "book.closed.fill", title: "Lessons", text: "What each class is covering", beta: true)
                    FeatureRow(icon: "calendar", title: "Schedule", text: "Your calendars, hour by hour")
                }
                .padding(.top, 20)
            }
        }
        .padding(compact ? 28 : 60)
        .padding(.bottom, compact ? 48 : 0)
    }
}

private struct FeatureRow: View {
    let icon: String
    let title: String
    let text: String
    var beta = false

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(.white.opacity(0.14))
                )
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(.white)
                    if beta {
                        Text("BETA")
                            .font(.system(size: 9, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(.white.opacity(0.9))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.white.opacity(0.16), in: Capsule())
                    }
                }
                Text(text)
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
    }
}
