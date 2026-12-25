import SwiftUI
import ScheduleCore

struct GanttChartView: View {
    @Bindable var viewModel: ProjectViewModel
    let scrollSync: ScrollSyncState

    @State private var dragState: BarDragState?
    @State private var linkDrag: LinkDragState?
    @State private var hoveredTaskID: UUID?
    @State private var viewportHeight: CGFloat = 600

    private static let weekMonthDayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "MMM d"
        return df
    }()

    private static let monthYearFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "MMM yyyy"
        return df
    }()

    private struct LinkDragState {
        let sourceTaskID: UUID
        let startPoint: CGPoint
        var currentPoint: CGPoint
    }

    struct BarDragState: Equatable {
        let taskID: UUID
        let mode: Mode
        var dayDelta: Int = 0

        enum Mode: Equatable {
            case move
            case resizeDuration
        }
    }

    private var dayWidth: CGFloat { viewModel.dayWidth }
    private let rowHeight: CGFloat = TaskListView.rowHeight
    private let headerHeight: CGFloat = TaskListView.headerHeight

    static func timelineBounds(for document: ProjectDocument) -> (start: CalendarDay, totalDays: Int) {
        let tasks = document.tasks
        let minDay = (tasks.map(\.startDate).min() ?? document.projectStartDate).addingCalendarDays(-5)
        let maxDay = (tasks.map(\.endDate).max() ?? document.projectStartDate.addingCalendarDays(20)).addingCalendarDays(21)
        let total = max(35, minDay.calendarDays(until: maxDay) + 1)
        return (minDay, total)
    }

    private var timelineBounds: (start: CalendarDay, totalDays: Int) {
        Self.timelineBounds(for: viewModel.document)
    }

    var body: some View {
        let bounds = timelineBounds
        let totalWidth = CGFloat(bounds.totalDays) * dayWidth
        let rows = viewModel.visibleRows
        let totalHeight = max(viewportHeight - headerHeight - 1, CGFloat(rows.count) * rowHeight)

        VStack(spacing: 0) {
            ganttControlsBar
            Divider()
            ScrollView(.horizontal) {
                VStack(spacing: 0) {
                    TimelineHeaderCanvas(
                        start: bounds.start,
                        totalDays: bounds.totalDays,
                        dayWidth: dayWidth,
                        timeScale: viewModel.timeScale,
                        workingCalendar: viewModel.document.workingCalendar
                    )
                    .equatable()
                    .frame(width: totalWidth, height: headerHeight)
                    Divider()

                    ScrollView(.vertical) {
                        ZStack(alignment: .topLeading) {
                            GanttBodyCanvas(
                                rows: rows,
                                start: bounds.start,
                                totalDays: bounds.totalDays,
                                dayWidth: dayWidth,
                                rowHeight: rowHeight,
                                timeScale: viewModel.timeScale,
                                workingCalendar: viewModel.document.workingCalendar,
                                selectedTaskID: viewModel.selectedTaskID,
                                hoveredTaskID: hoveredTaskID,
                                showCriticalPath: viewModel.showCriticalPath,
                                baselineVersionID: viewModel.baselineVersionID,
                                baselineTasksByID: viewModel.baselineTasksByID,
                                dragState: dragState
                            )
                            .equatable()
                            .frame(width: totalWidth, height: totalHeight)

                            interactiveOverlay(rows: rows, timelineStart: bounds.start)
                                .frame(width: totalWidth, height: totalHeight)
                        }
                        .background(ScrollSyncAnchor(pane: .gantt, state: scrollSync))
                    }
                }
            }
            .onGeometryChange(for: CGFloat.self) { geo in
                geo.size.height
            } action: { _, newHeight in
                if abs(viewportHeight - newHeight) > 0.5 {
                    viewportHeight = newHeight
                }
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    // MARK: - Controls Bar

    private var ganttControlsBar: some View {
        HStack(spacing: 10) {
            Picker("Scale", selection: $viewModel.timeScale) {
                ForEach(GanttTimeScale.allCases) { scale in
                    Text(LocalizedStringKey(scale.rawValue)).tag(scale)
                }
            }
            .pickerStyle(.segmented)
            .controlSize(.small)
            .labelsHidden()
            .fixedSize()
            .onChange(of: viewModel.timeScale) { _, newScale in
                viewModel.dayWidth = newScale.defaultDayWidth
            }

            Button {
                viewModel.showCriticalPath.toggle()
            } label: {
                Label("Critical Path", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                    .font(.callout.weight(viewModel.showCriticalPath ? .medium : .regular))
                    .foregroundStyle(viewModel.showCriticalPath ? ScheduleTheme.accent : .secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
            .modifier(LiquidGlassPillModifier(isActive: viewModel.showCriticalPath))

            Menu {
                Button {
                    let count = viewModel.document.versions.count + 1
                    viewModel.saveSnapshot(name: "Baseline \(count)")
                    viewModel.baselineVersionID = viewModel.document.versions.last?.id
                } label: {
                    Label("Capture Baseline", systemImage: "camera")
                }

                if !viewModel.document.versions.isEmpty {
                    Divider()
                    Picker("Baseline", selection: $viewModel.baselineVersionID) {
                        Text("None").tag(Optional<UUID>.none)
                        Divider()
                        ForEach(viewModel.document.versions) { version in
                            Text(version.name).tag(Optional(version.id))
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
            } label: {
                let activeName = viewModel.document.versions.first(where: { $0.id == viewModel.baselineVersionID })?.name
                Label(activeName.map { "Baseline: \($0)" } ?? "Baseline", systemImage: "rectangle.stack")
                    .font(.callout.weight(activeName != nil ? .medium : .regular))
                    .foregroundStyle(activeName != nil ? ScheduleTheme.accent : .secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .modifier(LiquidGlassPillModifier(isActive: activeName != nil))
            }
            .menuStyle(.borderlessButton)
            .controlSize(.small)
            .help("Capture or compare against a saved baseline snapshot")

            Spacer()

            HStack(spacing: 2) {
                Button {
                    viewModel.dayWidth = max(3, viewModel.dayWidth * 0.8)
                } label: {
                    Image(systemName: "minus.magnifyingglass")
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
                .help("Zoom Out")

                Button {
                    viewModel.dayWidth = min(64, viewModel.dayWidth * 1.25)
                } label: {
                    Image(systemName: "plus.magnifyingglass")
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
                .help("Zoom In")
            }
            .modifier(LiquidGlassPillModifier(isActive: false))
        }
        .padding(.horizontal, 12)
        .frame(height: TaskListView.topBarHeight)
        .background(.bar)
    }

    // MARK: - Timeline Header

    static func drawTimelineHeader(
        context: inout GraphicsContext,
        size: CGSize,
        start: CalendarDay,
        totalDays: Int,
        dayWidth: CGFloat,
        timeScale: GanttTimeScale,
        workingCalendar: WorkingCalendar
    ) {
        let cal = Calendar.gregorianUTC
        let today = CalendarDay.today

        for offset in 0..<totalDays {
            let day = start.addingCalendarDays(offset)
            let x = CGFloat(offset) * dayWidth
            let date = day.toDate(calendar: cal)
            let weekday = day.weekday

            if !workingCalendar.isWorkingDay(day) {
                context.fill(
                    Path(CGRect(x: x, y: 0, width: dayWidth, height: size.height)),
                    with: .color(Color.secondary.opacity(0.06))
                )
            }

            if day == today {
                context.fill(
                    Path(CGRect(x: x, y: 0, width: dayWidth, height: size.height)),
                    with: .color(Color.red.opacity(0.12))
                )
            }

            let showLabel: Bool
            let labelText: String
            switch timeScale {
            case .days:
                showLabel = true
                labelText = day.day == 1 ? Self.weekMonthDayFormatter.string(from: date) : "\(day.day)"
            case .weeks:
                showLabel = (weekday == 2)
                labelText = Self.weekMonthDayFormatter.string(from: date)
            case .months:
                showLabel = (day.day == 1)
                labelText = Self.monthYearFormatter.string(from: date)
            case .quarters:
                showLabel = (day.day == 1 && (day.month == 1 || day.month == 4 || day.month == 7 || day.month == 10))
                let q = ((day.month - 1) / 3) + 1
                labelText = "Q\(q) \(day.year)"
            }

            if showLabel {
                var tick = Path()
                tick.move(to: CGPoint(x: x, y: 0))
                tick.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(tick, with: .color(Color.secondary.opacity(0.22)), lineWidth: 0.5)

                let text = Text(labelText)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(day == today ? .red : .secondary)
                context.draw(text, at: CGPoint(x: x + 4, y: size.height / 2), anchor: .leading)
            }
        }
    }

    // MARK: - Gantt Canvas (Grid, Today, Connectors, Bars)

    static func drawGanttBody(
        context: inout GraphicsContext,
        size: CGSize,
        rows: [VisibleTaskRow],
        start: CalendarDay,
        totalDays: Int,
        dayWidth: CGFloat,
        rowHeight: CGFloat,
        timeScale: GanttTimeScale,
        workingCalendar: WorkingCalendar,
        selectedTaskID: UUID?,
        hoveredTaskID: UUID? = nil,
        showCriticalPath: Bool,
        baselineTasksByID: [UUID: ScheduleTask] = [:],
        dragState: BarDragState? = nil
    ) {
        let today = CalendarDay.today

        for offset in 0..<totalDays {
            let day = start.addingCalendarDays(offset)
            let x = CGFloat(offset) * dayWidth
            if !workingCalendar.isWorkingDay(day) {
                context.fill(
                    Path(CGRect(x: x, y: 0, width: dayWidth, height: size.height)),
                    with: .color(Color.secondary.opacity(0.045))
                )
            }
            if timeScale == .days || day.weekday == 2 || day.day == 1 {
                var gridLine = Path()
                gridLine.move(to: CGPoint(x: x, y: 0))
                gridLine.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(gridLine, with: .color(Color.secondary.opacity(0.10)), lineWidth: 0.5)
            }
        }

        var rowIndexByID: [UUID: Int] = [:]
        for (idx, row) in rows.enumerated() {
            rowIndexByID[row.id] = idx
            let y = CGFloat(idx) * rowHeight
            if selectedTaskID == row.id {
                context.fill(
                    Path(CGRect(x: 0, y: y, width: size.width, height: rowHeight)),
                    with: .color(ScheduleTheme.accent.opacity(0.09))
                )
            } else if row.isGroup {
                context.fill(
                    Path(CGRect(x: 0, y: y, width: size.width, height: rowHeight)),
                    with: .color(Color.secondary.opacity(0.035))
                )
            }
            var hLine = Path()
            hLine.move(to: CGPoint(x: 0, y: y + rowHeight))
            hLine.addLine(to: CGPoint(x: size.width, y: y + rowHeight))
            context.stroke(hLine, with: .color(Color.secondary.opacity(0.12)), lineWidth: 0.5)
        }

        let todayOffset = start.calendarDays(until: today)
        if todayOffset >= 0 && todayOffset < totalDays {
            let todayX = (CGFloat(todayOffset) + 0.5) * dayWidth
            var todayLine = Path()
            todayLine.move(to: CGPoint(x: todayX, y: 0))
            todayLine.addLine(to: CGPoint(x: todayX, y: size.height))
            context.stroke(todayLine, with: .color(Color.red.opacity(0.7)), lineWidth: 1.2)
        }

        for (succIdx, row) in rows.enumerated() {
            let succ = row.task
            for dep in succ.dependencies {
                guard let predIdx = rowIndexByID[dep.predecessorID] else { continue }
                let pred = rows[predIdx].task

                let predRect = barRect(for: pred, rowIndex: predIdx, timelineStart: start, dayWidth: dayWidth, rowHeight: rowHeight, workingCalendar: workingCalendar, dragState: dragState)
                let succRect = barRect(for: succ, rowIndex: succIdx, timelineStart: start, dayWidth: dayWidth, rowHeight: rowHeight, workingCalendar: workingCalendar, dragState: dragState)

                let startPt: CGPoint
                switch dep.type {
                case .finishToStart, .finishToFinish:
                    startPt = CGPoint(x: predRect.maxX, y: predRect.midY)
                case .startToStart, .startToFinish:
                    startPt = CGPoint(x: predRect.minX, y: predRect.midY)
                }

                let endPt: CGPoint
                switch dep.type {
                case .finishToStart, .startToStart:
                    endPt = CGPoint(x: succRect.minX, y: succRect.midY)
                case .finishToFinish, .startToFinish:
                    endPt = CGPoint(x: succRect.maxX, y: succRect.midY)
                }

                let isCriticalLink = showCriticalPath && pred.isCritical && succ.isCritical
                let isFocusedLink = (selectedTaskID == pred.id || selectedTaskID == succ.id || hoveredTaskID == pred.id || hoveredTaskID == succ.id)
                let linkOpacity: Double = showCriticalPath
                    ? (isCriticalLink ? 0.9 : 0.16)
                    : (isFocusedLink ? 0.85 : 0.45)
                let linkColor: Color = (isCriticalLink || isFocusedLink)
                    ? ScheduleTheme.accent.opacity(linkOpacity)
                    : Color.secondary.opacity(linkOpacity)

                drawConnector(
                    context: &context,
                    from: startPt,
                    to: endPt,
                    color: linkColor,
                    lineWidth: (isCriticalLink || isFocusedLink) ? 1.4 : 1.0
                )
            }
        }

        for (idx, row) in rows.enumerated() {
            let task = row.task
            let rect = barRect(for: task, rowIndex: idx, timelineStart: start, dayWidth: dayWidth, rowHeight: rowHeight, workingCalendar: workingCalendar, dragState: dragState)
            let isCritical = showCriticalPath && task.isCritical
            let isDimmedByCritical = showCriticalPath && !task.isCritical && !row.isGroup
            let barOpacity: Double = isDimmedByCritical ? 0.28 : 1.0
            let isSelected = selectedTaskID == task.id

            // Inline baseline ghost bar / diamond from selected snapshot
            if let baseTask = baselineTasksByID[task.id] {
                let baseRect = barRect(for: baseTask, rowIndex: idx, timelineStart: start, dayWidth: dayWidth, rowHeight: rowHeight, workingCalendar: workingCalendar)
                if baseTask.isMilestone {
                    let bx = baseRect.midX
                    let by = CGFloat(idx + 1) * rowHeight - 5
                    let br: CGFloat = 3.5
                    var bd = Path()
                    bd.move(to: CGPoint(x: bx, y: by - br))
                    bd.addLine(to: CGPoint(x: bx + br, y: by))
                    bd.addLine(to: CGPoint(x: bx, y: by + br))
                    bd.addLine(to: CGPoint(x: bx - br, y: by))
                    bd.closeSubpath()
                    context.stroke(bd, with: .color(Color.secondary.opacity(0.65 * barOpacity)), lineWidth: 1.0)
                } else {
                    let ghost = CGRect(x: baseRect.minX, y: baseRect.maxY + 2, width: baseRect.width, height: 3)
                    context.fill(Path(roundedRect: ghost, cornerRadius: 1.5), with: .color(Color.secondary.opacity(0.4 * barOpacity)))

                    // Subtle slippage / ahead variance indicator on the ghost track
                    if task.endDate > baseTask.endDate, rect.maxX > baseRect.maxX {
                        let slipRect = CGRect(x: max(baseRect.maxX, rect.minX), y: baseRect.maxY + 2, width: rect.maxX - max(baseRect.maxX, rect.minX), height: 3)
                        context.fill(Path(roundedRect: slipRect, cornerRadius: 1.5), with: .color(Color.orange.opacity(0.85 * barOpacity)))
                    } else if task.endDate < baseTask.endDate, baseRect.maxX > rect.maxX {
                        let aheadRect = CGRect(x: rect.maxX, y: baseRect.maxY + 2, width: baseRect.maxX - rect.maxX, height: 3)
                        context.fill(Path(roundedRect: aheadRect, cornerRadius: 1.5), with: .color(Color.green.opacity(0.7 * barOpacity)))
                    }
                }
            }

            // Optional per-task deadline marker
            if let deadline = task.deadline {
                let dlOffset = start.calendarDays(until: deadline)
                if dlOffset >= 0 && dlOffset < totalDays {
                    let dlX = (CGFloat(dlOffset) + 1.0) * dayWidth
                    let rowTop = CGFloat(idx) * rowHeight + 3
                    let rowBottom = CGFloat(idx + 1) * rowHeight - 3
                    let missed = task.endDate > deadline
                    let dlColor: Color = missed ? .red : Color.orange.opacity(0.85)

                    var dlLine = Path()
                    dlLine.move(to: CGPoint(x: dlX, y: rowTop))
                    dlLine.addLine(to: CGPoint(x: dlX, y: rowBottom))
                    context.stroke(dlLine, with: .color(dlColor.opacity(0.75)), style: StrokeStyle(lineWidth: 1.2, dash: [2, 2]))

                    var flag = Path()
                    flag.move(to: CGPoint(x: dlX, y: rowTop))
                    flag.addLine(to: CGPoint(x: dlX - 5, y: rowTop + 3))
                    flag.addLine(to: CGPoint(x: dlX, y: rowTop + 6))
                    flag.closeSubpath()
                    context.fill(flag, with: .color(dlColor))
                }
            }

            if task.isMilestone {
                let center = CGPoint(x: rect.midX, y: rect.midY)
                var gateLine = Path()
                gateLine.move(to: CGPoint(x: center.x, y: CGFloat(idx) * rowHeight))
                gateLine.addLine(to: CGPoint(x: center.x, y: CGFloat(idx + 1) * rowHeight))
                context.stroke(
                    gateLine,
                    with: .color(ScheduleTheme.accent.opacity((isCritical ? 0.5 : 0.3) * barOpacity)),
                    style: StrokeStyle(lineWidth: 1, dash: [3, 3])
                )

                let r: CGFloat = 8.5
                var diamond = Path()
                diamond.move(to: CGPoint(x: center.x, y: center.y - r))
                diamond.addLine(to: CGPoint(x: center.x + r, y: center.y))
                diamond.addLine(to: CGPoint(x: center.x, y: center.y + r))
                diamond.addLine(to: CGPoint(x: center.x - r, y: center.y))
                diamond.closeSubpath()

                let fill = ScheduleTheme.accent.opacity(barOpacity)
                context.fill(diamond, with: .color(fill))
                context.stroke(diamond, with: .color((isSelected ? Color.primary : Color.white).opacity(0.85 * barOpacity)), lineWidth: isSelected ? 2.0 : 1.0)

                let label = Text(task.title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(ScheduleTheme.accent.opacity(barOpacity))
                context.draw(label, at: CGPoint(x: center.x + r + 8, y: center.y), anchor: .leading)
            } else if row.isGroup {
                let barRect = CGRect(x: rect.minX, y: rect.minY + 4, width: rect.width, height: 6)
                let path = Path(roundedRect: barRect, cornerRadius: 3)
                context.fill(path, with: .color(Color.primary.opacity(0.65)))

                let label = Text("\(task.identifier)  \(task.title)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.85))
                context.draw(label, at: CGPoint(x: rect.maxX + 8, y: rect.midY), anchor: .leading)
            } else {
                let barShape = Path(roundedRect: rect, cornerRadius: 5)
                let baseColor = ScheduleTheme.accent.opacity(0.88 * barOpacity)
                context.fill(barShape, with: .color(ScheduleTheme.accent.opacity(0.24 * barOpacity)))

                if task.percentComplete > 0 {
                    let fillWidth = rect.width * CGFloat(min(100, max(0, task.percentComplete)) / 100.0)
                    let progressRect = CGRect(x: rect.minX, y: rect.minY, width: fillWidth, height: rect.height)
                    context.drawLayer { layer in
                        layer.clip(to: barShape)
                        layer.fill(Path(progressRect), with: .color(baseColor))
                    }
                }

                context.stroke(
                    barShape,
                    with: .color(isSelected ? Color.primary : baseColor),
                    lineWidth: (isSelected || isCritical) ? 1.5 : 0.75
                )

                let label = Text("\(task.identifier)  \(task.title)")
                    .font(.caption2)
                    .foregroundStyle(Color.secondary.opacity(barOpacity))
                context.draw(label, at: CGPoint(x: rect.maxX + 8, y: rect.midY), anchor: .leading)
            }
        }
    }

    private func barRect(for task: ScheduleTask, rowIndex: Int, timelineStart: CalendarDay) -> CGRect {
        Self.barRect(
            for: task,
            rowIndex: rowIndex,
            timelineStart: timelineStart,
            dayWidth: dayWidth,
            rowHeight: rowHeight,
            workingCalendar: viewModel.document.workingCalendar,
            dragState: dragState
        )
    }

    static func barRect(
        for task: ScheduleTask,
        rowIndex: Int,
        timelineStart: CalendarDay,
        dayWidth: CGFloat,
        rowHeight: CGFloat,
        workingCalendar: WorkingCalendar,
        dragState: BarDragState? = nil
    ) -> CGRect {
        var effectiveStart = task.startDate
        var effectiveDuration = task.durationDays
        if let drag = dragState, drag.taskID == task.id {
            switch drag.mode {
            case .move:
                effectiveStart = task.startDate.addingCalendarDays(drag.dayDelta)
            case .resizeDuration:
                effectiveDuration = max(1, task.durationDays + drag.dayDelta)
            }
        }

        let startOffset = timelineStart.calendarDays(until: effectiveStart)
        let spanDays: Int
        if task.isMilestone {
            spanDays = 1
        } else if let drag = dragState, drag.taskID == task.id, drag.mode == .resizeDuration {
            let end = workingCalendar.endDate(startingOn: effectiveStart, durationDays: effectiveDuration)
            spanDays = max(1, effectiveStart.calendarDays(until: end) + 1)
        } else {
            let end = dragState?.taskID == task.id
                ? effectiveStart.addingCalendarDays(task.startDate.calendarDays(until: task.endDate))
                : task.endDate
            spanDays = max(1, effectiveStart.calendarDays(until: end) + 1)
        }

        let x = CGFloat(startOffset) * dayWidth
        let width = task.isMilestone ? dayWidth : max(dayWidth * 0.75, CGFloat(spanDays) * dayWidth)
        let y = CGFloat(rowIndex) * rowHeight + 8
        return CGRect(x: x, y: y, width: width, height: rowHeight - 16)
    }

    static func drawConnector(
        context: inout GraphicsContext,
        from start: CGPoint,
        to end: CGPoint,
        color: Color = Color.secondary.opacity(0.55),
        lineWidth: CGFloat = 1.1
    ) {
        let elbowX = start.x + 8
        var path = Path()
        path.move(to: start)
        if end.x >= elbowX + 6 {
            let midX = (start.x + end.x) / 2
            path.addLine(to: CGPoint(x: midX, y: start.y))
            path.addLine(to: CGPoint(x: midX, y: end.y))
            path.addLine(to: end)
        } else {
            let midY = (start.y + end.y) / 2
            path.addLine(to: CGPoint(x: elbowX, y: start.y))
            path.addLine(to: CGPoint(x: elbowX, y: midY))
            path.addLine(to: CGPoint(x: end.x - 10, y: midY))
            path.addLine(to: CGPoint(x: end.x - 10, y: end.y))
            path.addLine(to: end)
        }
        context.stroke(path, with: .color(color), lineWidth: lineWidth)

        // Small arrowhead
        var arrow = Path()
        arrow.move(to: end)
        arrow.addLine(to: CGPoint(x: end.x - 5, y: end.y - 3))
        arrow.addLine(to: CGPoint(x: end.x - 5, y: end.y + 3))
        arrow.closeSubpath()
        context.fill(arrow, with: .color(color))
    }

    // MARK: - Interactive Gesture Overlay

    private func interactiveOverlay(rows: [VisibleTaskRow], timelineStart: CalendarDay) -> some View {
        let activeHandleRow: (index: Int, row: VisibleTaskRow, rect: CGRect)? = {
            let targetID = linkDrag?.sourceTaskID ?? hoveredTaskID ?? viewModel.selectedTaskID
            guard let targetID,
                  let idx = rows.firstIndex(where: { $0.id == targetID }),
                  !rows[idx].isGroup else { return nil }
            let row = rows[idx]
            return (idx, row, barRect(for: row.task, rowIndex: idx, timelineStart: timelineStart))
        }()

        return ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    SpatialTapGesture()
                        .onEnded { value in
                            let idx = Int(floor(value.location.y / rowHeight))
                            if idx >= 0 && idx < rows.count {
                                viewModel.selectTask(rows[idx].id)
                            }
                        }
                )
                .gesture(
                    DragGesture(minimumDistance: 4)
                        .onChanged { value in
                            let rowIdx = Int(floor(value.startLocation.y / rowHeight))
                            guard rowIdx >= 0 && rowIdx < rows.count else { return }
                            let row = rows[rowIdx]
                            guard !row.isGroup else { return }

                            if let existing = dragState, existing.taskID == row.id {
                                let deltaDays = Int(round(value.translation.width / dayWidth))
                                dragState = BarDragState(taskID: row.id, mode: existing.mode, dayDelta: deltaDays)
                            } else {
                                let rect = barRect(for: row.task, rowIndex: rowIdx, timelineStart: timelineStart)
                                guard value.startLocation.x >= rect.minX - 6 && value.startLocation.x <= rect.maxX + 6 else { return }
                                let deltaDays = Int(round(value.translation.width / dayWidth))
                                let isResize = !row.task.isMilestone && value.startLocation.x > max(rect.minX + 12, rect.maxX - 10)
                                dragState = BarDragState(
                                    taskID: row.id,
                                    mode: isResize ? .resizeDuration : .move,
                                    dayDelta: deltaDays
                                )
                            }
                        }
                        .onEnded { value in
                            guard let currentDrag = dragState else { return }
                            dragState = nil
                            let deltaDays = Int(round(value.translation.width / dayWidth))
                            guard deltaDays != 0 else { return }

                            switch currentDrag.mode {
                            case .move:
                                viewModel.updateTask(currentDrag.taskID, actionName: "Reschedule Task") { task, cal in
                                    let shifted = cal.snapToWorkingDay(task.startDate.addingCalendarDays(deltaDays), forward: deltaDays >= 0)
                                    task.startDate = shifted
                                    task.endDate = task.isMilestone ? shifted : cal.endDate(startingOn: shifted, durationDays: task.durationDays)
                                    task.isManuallyScheduled = true
                                }
                            case .resizeDuration:
                                viewModel.updateTask(currentDrag.taskID, actionName: "Resize Duration") { task, cal in
                                    let newDur = max(1, task.durationDays + deltaDays)
                                    task.durationDays = newDur
                                    task.endDate = cal.endDate(startingOn: task.startDate, durationDays: newDur)
                                }
                            }
                        }
                )
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let location):
                        let idx = Int(floor(location.y / rowHeight))
                        let nextID = (idx >= 0 && idx < rows.count) ? rows[idx].id : nil
                        if hoveredTaskID != nextID {
                            hoveredTaskID = nextID
                        }
                    case .ended:
                        if hoveredTaskID != nil {
                            hoveredTaskID = nil
                        }
                    }
                }

            // Hover-only resize grip & direct bar-to-bar link port (kept on bar edge to avoid label overlap)
            if let active = activeHandleRow, dragState == nil {
                if !active.row.task.isMilestone && active.rect.width >= 20 {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.primary.opacity(0.45))
                        .frame(width: 2, height: 10)
                        .offset(x: active.rect.maxX - 5, y: active.rect.midY - 5)
                        .allowsHitTesting(false)
                }

                let handleX = active.rect.maxX
                let handleY = active.rect.midY
                Circle()
                    .fill(ScheduleTheme.accent)
                    .frame(width: 9, height: 9)
                    .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
                    .offset(x: handleX - 10, y: handleY - 10)
                    .help("Drag to another task to link")
                    .gesture(
                        DragGesture(minimumDistance: 2, coordinateSpace: .named("GanttOverlay"))
                            .onChanged { value in
                                linkDrag = LinkDragState(
                                    sourceTaskID: active.row.id,
                                    startPoint: CGPoint(x: active.rect.maxX, y: active.rect.midY),
                                    currentPoint: value.location
                                )
                            }
                            .onEnded { value in
                                let targetRowIndex = Int(floor(value.location.y / rowHeight))
                                if targetRowIndex >= 0 && targetRowIndex < rows.count {
                                    let targetRow = rows[targetRowIndex]
                                    if !targetRow.isGroup && targetRow.id != active.row.id {
                                        viewModel.addDependency(
                                            to: targetRow.id,
                                            predecessorID: active.row.id,
                                            type: .finishToStart,
                                            lagDays: 0
                                        )
                                    }
                                }
                                linkDrag = nil
                            }
                    )
            }

            // Floating drag HUD showing live date/duration delta while dragging
            if let drag = dragState,
               let idx = rows.firstIndex(where: { $0.id == drag.taskID }) {
                let task = rows[idx].task
                let rect = barRect(for: task, rowIndex: idx, timelineStart: timelineStart)
                let hudText = dragHUDLabel(for: task, drag: drag)
                Text(hudText)
                    .font(.caption2.monospacedDigit().weight(.medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .modifier(LiquidGlassPillModifier(isActive: false))
                    .offset(x: rect.minX, y: max(2, rect.minY - 26))
                    .allowsHitTesting(false)
            }

            // Live preview connector line while dragging from a link handle
            if let linkDrag {
                Path { path in
                    path.move(to: linkDrag.startPoint)
                    path.addLine(to: linkDrag.currentPoint)
                }
                .stroke(ScheduleTheme.accent, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                .allowsHitTesting(false)
            }
        }
        .coordinateSpace(name: "GanttOverlay")
    }

    private func dragHUDLabel(for task: ScheduleTask, drag: BarDragState) -> String {
        let cal = viewModel.document.workingCalendar
        let deltaSuffix = drag.dayDelta == 0 ? "" : " (\(drag.dayDelta > 0 ? "+" : "")\(drag.dayDelta)d)"
        switch drag.mode {
        case .move:
            let shifted = cal.snapToWorkingDay(task.startDate.addingCalendarDays(drag.dayDelta), forward: drag.dayDelta >= 0)
            let end = task.isMilestone ? shifted : cal.endDate(startingOn: shifted, durationDays: task.durationDays)
            let startStr = Self.weekMonthDayFormatter.string(from: shifted.toDate())
            if task.isMilestone {
                return "\(startStr)\(deltaSuffix)"
            }
            let endStr = Self.weekMonthDayFormatter.string(from: end.toDate())
            return "\(startStr) – \(endStr)\(deltaSuffix)"
        case .resizeDuration:
            let newDur = max(1, task.durationDays + drag.dayDelta)
            return "\(newDur)d\(deltaSuffix)"
        }
    }
}

private struct LiquidGlassPillModifier: ViewModifier {
    let isActive: Bool

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content
                .glassEffect(
                    isActive
                        ? .regular.tint(ScheduleTheme.accent.opacity(0.22)).interactive()
                        : .regular.interactive(),
                    in: .capsule
                )
        } else {
            content
                .background(
                    isActive ? AnyShapeStyle(ScheduleTheme.accent.opacity(0.14)) : AnyShapeStyle(.ultraThinMaterial),
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            isActive ? ScheduleTheme.accent.opacity(0.45) : Color.primary.opacity(0.10),
                            lineWidth: 0.75
                        )
                )
        }
    }
}

private struct TimelineHeaderCanvas: View, Equatable {
    let start: CalendarDay
    let totalDays: Int
    let dayWidth: CGFloat
    let timeScale: GanttTimeScale
    let workingCalendar: WorkingCalendar

    var body: some View {
        Canvas { context, size in
            GanttChartView.drawTimelineHeader(
                context: &context,
                size: size,
                start: start,
                totalDays: totalDays,
                dayWidth: dayWidth,
                timeScale: timeScale,
                workingCalendar: workingCalendar
            )
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }
}

private struct GanttBodyCanvas: View, Equatable {
    let rows: [VisibleTaskRow]
    let start: CalendarDay
    let totalDays: Int
    let dayWidth: CGFloat
    let rowHeight: CGFloat
    let timeScale: GanttTimeScale
    let workingCalendar: WorkingCalendar
    let selectedTaskID: UUID?
    let hoveredTaskID: UUID?
    let showCriticalPath: Bool
    let baselineVersionID: UUID?
    let baselineTasksByID: [UUID: ScheduleTask]
    let dragState: GanttChartView.BarDragState?

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.rows == rhs.rows &&
        lhs.start == rhs.start &&
        lhs.totalDays == rhs.totalDays &&
        lhs.dayWidth == rhs.dayWidth &&
        lhs.rowHeight == rhs.rowHeight &&
        lhs.timeScale == rhs.timeScale &&
        lhs.workingCalendar == rhs.workingCalendar &&
        lhs.selectedTaskID == rhs.selectedTaskID &&
        lhs.hoveredTaskID == rhs.hoveredTaskID &&
        lhs.showCriticalPath == rhs.showCriticalPath &&
        lhs.baselineVersionID == rhs.baselineVersionID &&
        lhs.dragState == rhs.dragState
    }

    var body: some View {
        Canvas { context, size in
            GanttChartView.drawGanttBody(
                context: &context,
                size: size,
                rows: rows,
                start: start,
                totalDays: totalDays,
                dayWidth: dayWidth,
                rowHeight: rowHeight,
                timeScale: timeScale,
                workingCalendar: workingCalendar,
                selectedTaskID: selectedTaskID,
                hoveredTaskID: hoveredTaskID,
                showCriticalPath: showCriticalPath,
                baselineTasksByID: baselineTasksByID,
                dragState: dragState
            )
        }
    }
}
