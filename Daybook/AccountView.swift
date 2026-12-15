import SwiftUI

struct AccountView: View {
    @Environment(AppModel.self) private var model
    private enum Field { case name, email, password, host, token }

    @FocusState private var focus: Field?
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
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

    @ViewBuilder
    private var form: some View {
        switch model.gate {
        case .restoring:
            restoring
        case .create:
            accountForm(signingIn: false)
        case .signIn:
            accountForm(signingIn: true)
        case .confirmEmail:
            confirmForm
        case .canvas:
            canvasForm
        case .calendar:
            calendarForm
        case .app:
            EmptyView()
        }
    }

    private var restoring: some View {
        VStack(alignment: .leading, spacing: 16) {
            ProgressView()
                .controlSize(.small)
            Text("Checking your account")
                .font(.system(size: 22, weight: .semibold, design: .serif))
                .foregroundStyle(DaybookColor.ink)
        }
        .frame(maxWidth: 440, alignment: .leading)
    }

    private func accountForm(signingIn: Bool) -> some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 10) {
                if !signingIn {
                    StepDots(step: 1)
                }
                Eyebrow(text: signingIn ? "Welcome back" : "Step 1 of 3", color: DaybookColor.clay)
                Text(signingIn ? "Sign in" : "Create your account")
                    .font(.system(size: 32, weight: .semibold, design: .serif))
                    .foregroundStyle(DaybookColor.ink)
                Text(signingIn
                     ? "Use the email and password for your Daybook account."
                     : "You'll add your Canvas token next, then allow calendar access on this \(DaybookCopy.deviceName).")
                    .font(.system(size: 14.5))
                    .foregroundStyle(DaybookColor.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            googleButton

            HStack(spacing: 12) {
                Rectangle().fill(DaybookColor.line).frame(height: 1)
                Text("or")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DaybookColor.faint)
                Rectangle().fill(DaybookColor.line).frame(height: 1)
            }

            VStack(spacing: 12) {
                if !signingIn {
                    field(icon: "person", active: focus == .name) {
                        TextField("Your name", text: $name)
                            .textFieldStyle(.plain)
                            .font(.system(size: 15))
                            .focused($focus, equals: .name)
                            .textContentType(.name)
                            #if os(iOS)
                            .textInputAutocapitalization(.words)
                            #endif
                            .onSubmit { focus = .email }
                    }
                }
                field(icon: "envelope", active: focus == .email) {
                    TextField("Email", text: $email)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15))
                        .focused($focus, equals: .email)
                        .textContentType(.username)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        #endif
                        .autocorrectionDisabled()
                        .onSubmit { focus = .password }
                }
                field(icon: "lock", active: focus == .password) {
                    SecureField("Password", text: $password)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15))
                        .focused($focus, equals: .password)
                        .textContentType(signingIn ? .password : .newPassword)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .onSubmit { submitAccount(signingIn: signingIn) }
                }
            }

            if !signingIn {
                Text("Use at least 8 characters. This password is only for Daybook.")
                    .font(.system(size: 13))
                    .foregroundStyle(DaybookColor.muted)
            }

            if let error = model.error {
                Banner(text: error)
                    .transition(.opacity.combined(with: .offset(y: -6)))
            }

            Button(action: { submitAccount(signingIn: signingIn) }) {
                HStack(spacing: 10) {
                    if model.loading {
                        ProgressView()
                            .controlSize(.small)
                            .tint(DaybookColor.paper)
                        Text(signingIn ? "Signing in" : "Creating account")
                    } else {
                        Text(signingIn ? "Sign in" : "Create account")
                        Image(systemName: "arrow.right")
                            .font(.system(size: 13, weight: .bold))
                    }
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(model.loading || model.googleLoading)
            .keyboardShortcut(.defaultAction)

            Button(action: {
                password = ""
                model.error = nil
                if signingIn { model.showCreate() } else { model.showSignIn() }
            }) {
                Text(signingIn ? "New here? Create an account" : "Already have an account? Sign in")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(DaybookColor.clay)
            }
            .buttonStyle(.plain)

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
            withAnimation(.easeOut(duration: 0.2).delay(0.05)) { appeared = true }
        }
        .onChange(of: model.error) { _, newValue in
            if newValue != nil {
                withAnimation(.linear(duration: 0.4)) { shakes += 1 }
            }
        }
    }

    private var confirmForm: some View {
        stepFrame(step: 1, eyebrow: "Check your email", title: "Confirm your account") {
            Text("We sent a link to \(model.accountEmail ?? email). Open it, then come back here. You can ignore the page the link opens.")
                .font(.system(size: 14.5))
                .foregroundStyle(DaybookColor.muted)
                .fixedSize(horizontal: false, vertical: true)

            if let error = model.error {
                Banner(text: error)
            }

            Button(action: confirm) {
                HStack(spacing: 10) {
                    if model.loading {
                        ProgressView()
                            .controlSize(.small)
                            .tint(DaybookColor.paper)
                        Text("Checking")
                    } else {
                        Text("I've confirmed it")
                        Image(systemName: "arrow.right")
                            .font(.system(size: 13, weight: .bold))
                    }
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(model.loading)
            .keyboardShortcut(.defaultAction)

            Button(action: model.showCreate) {
                Text("Use a different email")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(DaybookColor.clay)
            }
            .buttonStyle(.plain)
        }
    }

    private var canvasForm: some View {
        stepFrame(step: 2, eyebrow: "Step 2 of 3", title: "Add your Canvas token") {
            Text("Enter your school's address and a token you create there. Daybook saves it to your account and only sends it to that school.")
                .font(.system(size: 14.5))
                .foregroundStyle(DaybookColor.muted)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 12) {
                field(icon: "globe", active: focus == .host) {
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
                field(icon: "key.fill", active: focus == .token) {
                    SecureField("Canvas access token", text: Bindable(model).tokenDraft)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15))
                        .focused($focus, equals: .token)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled()
                        .onSubmit(saveCanvas)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                StepRow(number: 1, text: "Type your school's address above. Open Canvas settings, under the button, goes straight to the token page.")
                StepRow(number: 2, text: "Under Approved Integrations, choose + New Access Token. Name it Daybook and copy it. Canvas shows the token only once.")
                StepRow(number: 3, text: "Paste the token above and choose Save and continue.")
            }

            Text("If New Access Token is missing, your school has turned tokens off and Daybook cannot connect.")
                .font(.system(size: 13))
                .foregroundStyle(DaybookColor.muted)
                .fixedSize(horizontal: false, vertical: true)

            if let error = model.error {
                Banner(text: error)
            }

            Button(action: saveCanvas) {
                HStack(spacing: 10) {
                    if model.loading {
                        ProgressView()
                            .controlSize(.small)
                            .tint(DaybookColor.paper)
                        Text("Checking Canvas")
                    } else {
                        Text("Save and continue")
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

            Button(action: model.signOut) {
                Text("Sign out")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(DaybookColor.muted)
            }
            .buttonStyle(.plain)
        }
    }

    private var calendarForm: some View {
        stepFrame(step: 3, eyebrow: "Step 3 of 3", title: "Allow your calendar") {
            Text("Daybook reads the calendars on this \(DaybookCopy.deviceName) so each class sits next to your homework. Events stay on this device and are not uploaded.")
                .font(.system(size: 14.5))
                .foregroundStyle(DaybookColor.muted)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 12) {
                StepRow(number: 1, text: "Choose Allow calendar access. macOS or iOS will ask once.")
                StepRow(number: 2, text: "Daybook uses the same calendars as Apple's Calendar app, including a school or Google account you've already added.")
                StepRow(number: 3, text: "You can skip this and turn it on later from the Schedule page.")
            }

            if let error = model.error {
                Banner(text: error)
            }

            Button {
                Task { await model.allowCalendarDuringSetup() }
            } label: {
                HStack(spacing: 10) {
                    Text("Allow calendar access")
                    Image(systemName: "calendar")
                        .font(.system(size: 13, weight: .bold))
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(model.loading)

            Button(action: model.continueWithoutCalendar) {
                Text(model.calendarAccess == .denied ? "Continue without calendar" : "Not now")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(DaybookColor.clay)
            }
            .buttonStyle(.plain)
        }
    }

    private func stepFrame<Content: View>(
        step: Int,
        eyebrow: String,
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 10) {
                StepDots(step: step)
                Eyebrow(text: eyebrow, color: DaybookColor.clay)
                Text(title)
                    .font(.system(size: 32, weight: .semibold, design: .serif))
                    .foregroundStyle(DaybookColor.ink)
            }
            content()
        }
        .frame(maxWidth: 440, alignment: .leading)
        .modifier(Shake(animatableData: CGFloat(shakes)))
        .animation(Motion.spring, value: model.error)
        .onChange(of: model.error) { _, newValue in
            if newValue != nil {
                withAnimation(.linear(duration: 0.4)) { shakes += 1 }
            }
        }
    }

    private func field<Content: View>(icon: String, active: Bool, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(active ? DaybookColor.clay : DaybookColor.faint)
                .frame(width: 16)
            content()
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

    private var googleButton: some View {
        Button {
            Task { await model.signInWithGoogle() }
        } label: {
            HStack(spacing: 10) {
                if model.googleLoading {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Text("G")
                        .font(.system(size: 15, weight: .bold, design: .serif))
                        .frame(width: 22, height: 22)
                        .background(DaybookColor.paper, in: Circle())
                }
                Text(model.googleLoading ? "Opening Google" : "Continue with Google")
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(DaybookColor.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(DaybookColor.raised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(DaybookColor.line)
            )
        }
        .buttonStyle(.plain)
        .disabled(model.loading || model.googleLoading)
    }

    private func submitAccount(signingIn: Bool) {
        Task {
            if signingIn {
                await model.signIn(email: email, password: password, name: nil)
            } else {
                await model.createAccount(name: name, email: email, password: password)
            }
        }
    }

    private func confirm() {
        Task {
            await model.signIn(email: model.accountEmail ?? email, password: password, name: name)
        }
    }

    private func saveCanvas() {
        Task { await model.submitCanvas() }
    }
}

private struct StepDots: View {
    let step: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...3, id: \.self) { index in
                Capsule()
                    .fill(index <= step ? DaybookColor.clay : DaybookColor.line)
                    .frame(width: index == step ? 22 : 8, height: 4)
            }
        }
        .accessibilityLabel("Step \(step) of 3")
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: compact ? .bottomLeading : .leading)
            .background {
                ZStack {
                    Color(hex: 0x25251F)
                    blobs
                    LinearGradient(
                        colors: [.clear, Color(hex: 0x25251F).opacity(0.55)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .clipped()
            }
            .clipped()
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) {
                    drift = true
                }
            }
    }

    private var blobs: some View {
        ZStack {
            Circle()
                .fill(Color(hex: 0xD96545))
                .frame(width: 440, height: 440)
                .blur(radius: 110)
                .offset(x: drift ? -150 : -40, y: drift ? -190 : -70)
            Circle()
                .fill(Color(hex: 0xC69A4B))
                .frame(width: 320, height: 320)
                .blur(radius: 120)
                .offset(x: drift ? 170 : 70, y: drift ? 10 : 150)
            Circle()
                .fill(Color(hex: 0x82977E))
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
