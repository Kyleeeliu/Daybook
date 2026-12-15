import SwiftUI

struct PressableStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(Motion.quick, value: configuration.isPressed)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var expand = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(DaybookColor.paper)
            .padding(.vertical, 14)
            .padding(.horizontal, 22)
            .frame(maxWidth: expand ? .infinity : nil)
            .background(DaybookColor.ink, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(
                color: .black.opacity(configuration.isPressed ? 0.06 : 0.16),
                radius: configuration.isPressed ? 3 : 12,
                y: configuration.isPressed ? 1 : 6
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(Motion.quick, value: configuration.isPressed)
    }
}

struct CardBackground: ViewModifier {
    var radius: CGFloat
    var lifted: Bool

    func body(content: Content) -> some View {
        content
            .background(DaybookColor.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(DaybookColor.line, lineWidth: 1)
            )
            .shadow(color: .black.opacity(lifted ? 0.08 : 0.04), radius: lifted ? 12 : 5, y: lifted ? 6 : 2)
    }
}

extension View {
    func card(radius: CGFloat = 16, lifted: Bool = false) -> some View {
        modifier(CardBackground(radius: radius, lifted: lifted))
    }

    func reveal(_ index: Int) -> some View {
        modifier(Reveal(index: index))
    }

    func shimmer() -> some View {
        modifier(Shimmer())
    }
}

struct Reveal: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(reduceMotion || shown ? 1 : 0)
            .offset(y: reduceMotion || shown ? 0 : 8)
            .onAppear {
                guard !shown else { return }
                if reduceMotion {
                    shown = true
                    return
                }
                withAnimation(.easeOut(duration: 0.2).delay(Double(min(index, 6)) * 0.03)) {
                    shown = true
                }
            }
    }
}

struct Shimmer: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { geo in
                    LinearGradient(
                        colors: [.clear, .white.opacity(0.38), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width * 0.5)
                    .offset(x: phase * geo.size.width * 1.5)
                }
                .mask(content)
                .allowsHitTesting(false)
            }
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                    phase = 1.2
                }
            }
    }
}

struct SkeletonBlocks: View {
    var count = 4
    var height: CGFloat = 84

    var body: some View {
        VStack(spacing: 12) {
            ForEach(0..<count, id: \.self) { index in
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(DaybookColor.line.opacity(0.55))
                    .frame(height: height)
                    .opacity(1 - Double(index) * 0.14)
            }
        }
        .shimmer()
    }
}

struct ScreenHeader<Accessory: View>: View {
    let eyebrow: String
    var eyebrowColor: Color = DaybookColor.muted
    let title: String
    var titleSize: CGFloat = 36
    let subtitle: String
    @ViewBuilder var accessory: () -> Accessory

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(eyebrow)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(eyebrowColor)
                Text(title)
                    .font(.system(size: titleSize, weight: .semibold, design: .serif))
                    .foregroundStyle(DaybookColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(.system(size: 15))
                    .foregroundStyle(DaybookColor.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
                accessory()
            }
            Spacer(minLength: 12)
            #if os(iOS)
            AccountMenu()
            #endif
        }
    }
}

extension ScreenHeader where Accessory == EmptyView {
    init(
        eyebrow: String,
        eyebrowColor: Color = DaybookColor.muted,
        title: String,
        titleSize: CGFloat = 36,
        subtitle: String
    ) {
        self.eyebrow = eyebrow
        self.eyebrowColor = eyebrowColor
        self.title = title
        self.titleSize = titleSize
        self.subtitle = subtitle
        self.accessory = { EmptyView() }
    }
}

struct Eyebrow: View {
    let text: String
    var color: Color = DaybookColor.muted

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .tracking(1.3)
            .foregroundStyle(color)
    }
}

struct Tag: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.13), in: Capsule())
    }
}

struct Meta: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
            Text(text)
                .font(.system(size: 13))
        }
        .foregroundStyle(DaybookColor.muted)
    }
}

struct PillOption<Value: Hashable>: Identifiable {
    let value: Value
    let label: String
    var id: Value { value }
}

struct PillPicker<Value: Hashable>: View {
    let options: [PillOption<Value>]
    @Binding var selection: Value
    var compact = false
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let selected = option.value == selection
                Button {
                    withAnimation(Motion.settle) {
                        selection = option.value
                    }
                } label: {
                    Text(option.label)
                        .font(.system(size: compact ? 11.5 : 13, weight: selected ? .semibold : .medium))
                        .foregroundStyle(selected ? DaybookColor.paper : DaybookColor.muted)
                        .padding(.horizontal, compact ? 10 : 14)
                        .padding(.vertical, compact ? 6 : 8)
                        .background {
                            if selected {
                                Capsule()
                                    .fill(DaybookColor.ink)
                                    .matchedGeometryEffect(id: "pill", in: namespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(PressableStyle(scale: 0.95))
            }
        }
        .padding(3)
        .background(DaybookColor.card, in: Capsule())
        .overlay(Capsule().strokeBorder(DaybookColor.line))
        .fixedSize()
    }
}

struct CircleIconButton: View {
    let systemName: String
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(DaybookColor.ink)
                .frame(width: 38, height: 38)
                .background(hovering ? DaybookColor.raised : DaybookColor.card, in: Circle())
                .overlay(Circle().strokeBorder(DaybookColor.line))
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle(scale: 0.9))
        .opacity(enabled ? 1 : 0.35)
        .onHover { inside in withAnimation(Motion.hover) { hovering = inside } }
    }
}

struct CapsuleButton: View {
    let title: String
    let action: () -> Void
    var highlighted = false
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(highlighted ? DaybookColor.clay : DaybookColor.ink)
                .padding(.horizontal, 14)
                .frame(height: 38)
                .background(hovering ? DaybookColor.raised : DaybookColor.card, in: Capsule())
                .overlay(Capsule().strokeBorder(highlighted ? DaybookColor.clay.opacity(0.4) : DaybookColor.line))
                .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle(scale: 0.94))
        .onHover { inside in withAnimation(Motion.hover) { hovering = inside } }
    }
}

struct Banner: View {
    let text: String
    var tone: Color = DaybookColor.clay
    var icon = "exclamationmark.triangle.fill"

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tone)
                .padding(.top, 1)
            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(DaybookColor.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(tone.opacity(0.09), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(tone.opacity(0.22))
        )
    }
}

struct EmptyState<Actions: View>: View {
    let icon: String
    let title: String
    let message: String
    @ViewBuilder var actions: Actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var float = false

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(DaybookColor.card)
                    .frame(width: 84, height: 84)
                    .overlay(Circle().strokeBorder(DaybookColor.line))
                    .shadow(color: .black.opacity(0.05), radius: 12, y: 6)
                Image(systemName: icon)
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(DaybookColor.muted)
            }
            .offset(y: float ? -4 : 2)
            Text(title)
                .font(.system(size: 22, weight: .semibold, design: .serif))
                .foregroundStyle(DaybookColor.ink)
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(DaybookColor.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
            actions
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 56)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                float = true
            }
        }
    }
}

extension EmptyState where Actions == EmptyView {
    init(icon: String, title: String, message: String) {
        self.init(icon: icon, title: title, message: message) { EmptyView() }
    }
}

struct LogoMark: View {
    var size: CGFloat = 30

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [Color(hex: 0xD96545), Color(hex: 0xC69A4B)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: size, height: size)
            .overlay(
                Text("D")
                    .font(.system(size: size * 0.56, weight: .bold, design: .serif))
                    .foregroundStyle(.white)
                    .offset(y: -size * 0.02)
            )
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                    .strokeBorder(.white.opacity(0.25), lineWidth: 1)
            )
            .shadow(color: Color(hex: 0xD96545).opacity(0.28), radius: size * 0.22, y: size * 0.1)
    }
}

struct Avatar: View {
    let name: String?
    var size: CGFloat = 32

    var body: some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [Color(hex: 0x82977E), Color(hex: 0x7189A6)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: size, height: size)
            .overlay(
                Text(Format.initials(name))
                    .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            )
    }
}

struct GradeRing: View {
    let value: Double?
    var size: CGFloat
    var lineWidth: CGFloat
    var tint: Color
    @State private var shown: Double = 0

    private var target: Double {
        min(max((value ?? 0) / 100, 0), 1)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.14), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: shown)
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
        .onAppear {
            withAnimation(.spring(response: 1.1, dampingFraction: 0.86).delay(0.12)) {
                shown = target
            }
        }
        .onChange(of: value) { _, _ in
            withAnimation(.spring(response: 0.6, dampingFraction: 0.86)) {
                shown = target
            }
        }
        .onChange(of: value) { _, _ in
            withAnimation(Motion.spring) { shown = target }
        }
    }
}

struct AnimatedBar: View {
    let fraction: Double
    let tint: Color
    var delay: Double = 0
    @State private var shown: Double = 0

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(tint.opacity(0.14))
                Capsule()
                    .fill(tint)
                    .frame(width: max(geo.size.width * shown, 6))
            }
        }
        .frame(height: 6)
        .onAppear {
            withAnimation(.spring(response: 0.9, dampingFraction: 0.85).delay(delay)) {
                shown = fraction
            }
        }
        .onChange(of: fraction) { _, value in
            withAnimation(Motion.spring) { shown = value }
        }
    }
}

struct PulseDot: View {
    var color: Color
    var size: CGFloat = 9
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        ZStack {
            if !reduceMotion {
                Circle()
                    .fill(color.opacity(0.35))
                    .frame(width: size, height: size)
                    .scaleEffect(pulse ? 2.2 : 1)
                    .opacity(pulse ? 0 : 1)
            }
            Circle()
                .fill(color)
                .frame(width: size, height: size)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) {
                pulse = true
            }
        }
    }
}

struct DrawnCheck: View {
    var done: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var trim: CGFloat = 0

    var body: some View {
        ZStack {
            Circle()
                .stroke(done ? DaybookColor.moss : DaybookColor.muted, lineWidth: 1.5)
            CheckStroke()
                .trim(from: 0, to: done ? trim : 0)
                .stroke(DaybookColor.moss, style: StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 22, height: 22)
        .onAppear { trim = done ? 1 : 0 }
        .onChange(of: done) { _, isDone in
            if reduceMotion || !isDone {
                trim = isDone ? 1 : 0
            } else {
                trim = 0
                withAnimation(.easeOut(duration: 0.2)) { trim = 1 }
            }
        }
    }
}

private struct CheckStroke: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.width * 0.28, y: rect.height * 0.52))
        path.addLine(to: CGPoint(x: rect.width * 0.44, y: rect.height * 0.68))
        path.addLine(to: CGPoint(x: rect.width * 0.74, y: rect.height * 0.36))
        return path
    }
}

struct Shake: GeometryEffect {
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 9 * sin(animatableData * .pi * 4), y: 0))
    }
}

struct OwnershipNotice: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Eyebrow(text: "Daybook")
                    Text("Kyle Liu's software")
                        .font(.system(size: 28, weight: .semibold, design: .serif))
                        .foregroundStyle(DaybookColor.ink)
                }
                Spacer(minLength: 12)
                CircleIconButton(systemName: "xmark") { dismiss() }
                    .accessibilityLabel("Close")
            }
            Text(DaybookCopy.ownership)
                .font(.system(size: 15))
                .foregroundStyle(DaybookColor.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(DaybookCopy.copyright)
                .font(.system(size: 13))
                .foregroundStyle(DaybookColor.muted)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DaybookColor.paper)
        .presentationBackground(DaybookColor.paper)
        #if os(iOS)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        #else
        .frame(width: 420)
        #endif
    }
}

struct AccountMenu: View {
    @Environment(AppModel.self) private var model
    @State private var showOwnership = false

    var body: some View {
        Menu {
            if let name = model.userName {
                Text(name)
            }
            Button {
                Task { await model.refresh() }
            } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
            Button("About Daybook") { showOwnership = true }
            Button(role: .destructive) {
                model.signOut()
            } label: {
                Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
            }
        } label: {
            Avatar(name: model.userName, size: 38)
                .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
        }
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .sheet(isPresented: $showOwnership) {
            OwnershipNotice()
        }
    }
}
