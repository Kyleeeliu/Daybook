import SwiftUI

struct PlacedEvent: Identifiable {
    let event: ScheduleEvent
    let column: Int
    let columns: Int

    var id: String { event.id }
}

enum TimelineLayout {
    static func place(_ events: [ScheduleEvent]) -> [PlacedEvent] {
        let sorted = events.sorted {
            if $0.start != $1.start { return $0.start < $1.start }
            return $0.displayEnd > $1.displayEnd
        }
        var result: [PlacedEvent] = []
        var cluster: [(event: ScheduleEvent, column: Int)] = []
        var columnEnds: [Date] = []
        var clusterEnd = Date.distantPast

        func flush() {
            let count = max(columnEnds.count, 1)
            result += cluster.map { PlacedEvent(event: $0.event, column: $0.column, columns: count) }
            cluster = []
            columnEnds = []
        }

        for event in sorted {
            if !cluster.isEmpty && event.start >= clusterEnd {
                flush()
                clusterEnd = .distantPast
            }
            if let free = columnEnds.firstIndex(where: { $0 <= event.start }) {
                columnEnds[free] = event.displayEnd
                cluster.append((event, free))
            } else {
                columnEnds.append(event.displayEnd)
                cluster.append((event, columnEnds.count - 1))
            }
            clusterEnd = max(clusterEnd, event.displayEnd)
        }
        flush()
        return result
    }
}

struct DayTimeline<Accessory: View>: View {
    let day: Date
    let events: [ScheduleEvent]
    let hourHeight: CGFloat
    let tint: (ScheduleEvent) -> Color
    @ViewBuilder var accessory: Accessory

    private var gutter: CGFloat { 58 }

    private var dayStart: Date { Calendar.current.startOfDay(for: day) }

    private var dayEnd: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
    }

    private var hours: (start: Int, end: Int) {
        var start = 7
        var end = 22
        for event in events {
            let from = max(event.start, dayStart).timeIntervalSince(dayStart) / 3600
            let to = min(event.displayEnd, dayEnd).timeIntervalSince(dayStart) / 3600
            start = min(start, Int(from.rounded(.down)))
            end = max(end, Int(to.rounded(.up)))
        }
        return (max(0, start), min(24, max(end, start + 1)))
    }

    var body: some View {
        let range = hours
        let height = CGFloat(range.end - range.start) * hourHeight
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    accessory
                    if events.isEmpty {
                        FreeDayNote()
                    }
                    ZStack(alignment: .topLeading) {
                        hourGrid(range)
                        eventLayer(range)
                        nowLayer(range, height: height)
                    }
                    .frame(height: height)
                    .padding(.top, 10)
                    .padding(.bottom, 30)
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
            }
            .onAppear {
                let target = anchorHour(range)
                DispatchQueue.main.async {
                    withAnimation(.easeOut(duration: 0.45)) {
                        proxy.scrollTo("hour-\(target)", anchor: .top)
                    }
                }
            }
        }
    }

    private func y(_ date: Date, startHour: Int) -> CGFloat {
        CGFloat(date.timeIntervalSince(dayStart) / 3600 - Double(startHour)) * hourHeight
    }

    private func anchorHour(_ range: (start: Int, end: Int)) -> Int {
        let calendar = Calendar.current
        let preferred: Int
        if calendar.isDateInToday(day) {
            preferred = calendar.component(.hour, from: Date()) - 1
        } else if let first = events.min(by: { $0.start < $1.start }) {
            preferred = calendar.component(.hour, from: max(first.start, dayStart)) - 1
        } else {
            preferred = 8
        }
        return min(max(preferred, range.start), max(range.end - 1, range.start))
    }

    private func hourGrid(_ range: (start: Int, end: Int)) -> some View {
        VStack(spacing: 0) {
            ForEach(range.start..<range.end, id: \.self) { hour in
                HourRow(label: Format.hourLabel(hour), height: hourHeight, gutter: gutter)
                    .id("hour-\(hour)")
            }
            HourRow(label: Format.hourLabel(range.end), height: 0, gutter: gutter)
        }
    }

    private func eventLayer(_ range: (start: Int, end: Int)) -> some View {
        GeometryReader { geo in
            let area = geo.size.width - gutter - 8
            let placed = TimelineLayout.place(events)
            ForEach(Array(placed.enumerated()), id: \.element.id) { index, item in
                let event = item.event
                let top = y(max(event.start, dayStart), startHour: range.start)
                let bottom = y(min(event.displayEnd, dayEnd), startHour: range.start)
                let blockHeight = max(bottom - top, 24)
                let columnWidth = area / CGFloat(item.columns)
                EventBlock(event: event, tint: tint(event), height: blockHeight - 2)
                    .frame(width: max(columnWidth - 4, 20), height: blockHeight - 2)
                    .offset(x: gutter + 8 + columnWidth * CGFloat(item.column), y: top + 1)
                    .reveal(index)
            }
        }
    }

    private func nowLayer(_ range: (start: Int, end: Int), height: CGFloat) -> some View {
        TimelineView(.everyMinute) { context in
            if Calendar.current.isDate(context.date, inSameDayAs: day) {
                let position = y(context.date, startHour: range.start)
                if position >= 0 && position <= height {
                    NowIndicator(date: context.date, gutter: gutter)
                        .offset(y: position - 10)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

private struct HourRow: View {
    let label: String
    let height: CGFloat
    let gutter: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(DaybookColor.line)
                .frame(height: 1)
                .padding(.leading, gutter)
            if height > 0 {
                Rectangle()
                    .fill(DaybookColor.line.opacity(0.4))
                    .frame(height: 1)
                    .padding(.leading, gutter + 8)
                    .offset(y: height / 2)
            }
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(DaybookColor.faint)
                .frame(width: gutter - 12, alignment: .trailing)
                .offset(y: -7)
        }
        .frame(height: height, alignment: .top)
    }
}

private struct NowIndicator: View {
    let date: Date
    let gutter: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            Text(Format.time(date))
                .font(.system(size: 10, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(DaybookColor.now, in: Capsule())
                .frame(width: gutter + 2, alignment: .trailing)
            PulseDot(color: DaybookColor.now, size: 8)
                .padding(.leading, 2)
            Rectangle()
                .fill(DaybookColor.now)
                .frame(height: 1.5)
        }
        .frame(height: 20)
        .shadow(color: DaybookColor.now.opacity(0.25), radius: 4)
    }
}

private struct EventBlock: View {
    let event: ScheduleEvent
    let tint: Color
    let height: CGFloat
    @State private var hovering = false

    private var compact: Bool { height < 46 }
    private var past: Bool { event.displayEnd < Date() }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Rectangle()
                .fill(tint)
                .frame(width: 3.5)
            VStack(alignment: .leading, spacing: 2) {
                if compact {
                    HStack(spacing: 6) {
                        Text(event.displayTitle)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(DaybookColor.ink)
                            .lineLimit(1)
                        Text(Format.time(event.start))
                            .font(.system(size: 11, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(tint)
                            .lineLimit(1)
                    }
                } else {
                    Text(event.displayTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DaybookColor.ink)
                        .lineLimit(height > 80 ? 2 : 1)
                    Text(Format.timeRange(event.start, event.end))
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                        .lineLimit(1)
                    if height > 70, let detail = detailLine {
                        Text(detail)
                            .font(.system(size: 11))
                            .foregroundStyle(DaybookColor.muted)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, compact ? 4 : 7)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(tint.opacity(hovering ? 0.24 : 0.15))
        .background(DaybookColor.card)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(tint.opacity(hovering ? 0.5 : 0.25), lineWidth: 1)
        )
        .shadow(color: tint.opacity(hovering ? 0.25 : 0), radius: 10, y: 4)
        .opacity(past && !hovering ? 0.58 : 1)
        .scaleEffect(hovering ? 1.015 : 1)
        .onHover { inside in
            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) { hovering = inside }
        }
        .help("\(event.title)\n\(Format.timeRange(event.start, event.end))")
    }

    private var detailLine: String? {
        let parts = [event.displayDetail, event.location].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

private struct FreeDayNote: View {
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "sun.max.fill")
                .foregroundStyle(DaybookColor.gold)
            Text("Nothing scheduled. An open day.")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(DaybookColor.muted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background(DaybookColor.gold.opacity(0.10), in: Capsule())
    }
}
