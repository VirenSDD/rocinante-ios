//
//  SessionView.swift
//  rocinante
//
//  Active rehearsal screen redesigned as a chat conversation. Each role
//  gets a distinct bubble color, the user's lines land on the right,
//  everyone else on the left. Auto-scrolls to the current line and
//  shows live transcription inside the current user bubble.
//

import SwiftUI

struct SessionView: View {

    let viewModel: RehearsalViewModel

    /// Groups of jumped lines the user has expanded, keyed by the first
    /// line's id.
    @State private var expandedJumps: Set<String> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL

    /// Width of the conversation column, measured from the scroll view (T9).
    @State private var conversationWidth: CGFloat = 0
    /// Longest comfortable line of bubble text (~65 characters of `.callout`),
    /// scaled with Dynamic Type.
    @ScaledMetric(relativeTo: .callout) private var readingMeasure: CGFloat = 500

    /// Horizontal padding around the conversation column.
    /// Horizontal padding around the conversation column, inside the curtains.
    private static let conversationPadding: CGFloat = 16
    private static let finishedBannerID = "finished-banner"

    /// Stable palette of tints for non-user roles. Roles are assigned
    /// deterministically by their id hash so the same role keeps its
    /// color across scrolls, re-renders and app launches.
    private static let rolePalette: [Color] = [
        .purple, .orange, .indigo, .teal, .pink, .mint, .brown
    ]

    var body: some View {
        // The curtain size comes from the width in the same layout pass, so
        // the screen is never laid out twice (a second pass after a scroll
        // left the end card under the buttons).
        GeometryReader { proxy in
            let stage = StageMetrics(width: proxy.size.width)
            conversation
                .safeAreaInset(edge: .bottom) {
                    actionBar
                        .padding(.horizontal, 12)
                        .padding(.bottom, 12)
                        .padding(.top, 8)
                        .background(Theme.stageBackground)
                }
                // The stage opening (T2): content never sits under the curtains.
                .padding(.horizontal, stage.curtainWidth)
                .padding(.top, stage.valanceHeight)
                .background { CurtainBackdrop(metrics: stage) }
        }
        // The stage is always dark, whatever the system appearance; the
        // catalog keeps the light "lobby" look (decided in T1).
        .environment(\.colorScheme, .dark)
        .toolbarBackground(Theme.stageBackground, for: .navigationBar)
        .toolbarBackgroundVisibility(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .navigationTitle(viewModel.script?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .navigationSubtitle(viewModel.script?.userRole.map { "Interpretas a \($0.name)" } ?? "")
        .onChange(of: viewModel.phase) { _, phase in announce(phase) }
        .sensoryFeedback(trigger: viewModel.phase) { oldPhase, newPhase in
            switch (oldPhase, newPhase) {
            case (_, .mismatch):
                return .error
            case (.validating, .appSpeaking),
                 (.validating, .listening),
                 (.validating, .finished):
                return .success
            default:
                return nil
            }
        }
    }

    // MARK: - Announcements

    /// Tells VoiceOver users about results they would otherwise have to look
    /// for. Only for phases where both the voice and the mic are off: an
    /// announcement while listening would be picked up as the user's line.
    private func announce(_ phase: RehearsalViewModel.RehearsalPhase) {
        let message: String
        switch phase {
        case let .mismatch(_, transcript):
            message = "No te he entendido. Escuché: \(transcript)"
        case .finished:
            message = "Ensayo completado"
        case let .failed(failure):
            message = "\(failure.title). \(failure.message)"
        default:
            return
        }
        AccessibilityNotification.Announcement(message).post()
    }

    // MARK: - Conversation

    @ViewBuilder private var conversation: some View {
        if case let .failed(failure) = viewModel.phase {
            ScrollView {
                FailureCard(failure: failure)
                    .padding(20)
            }
        } else if let script = viewModel.script {
            ScrollViewReader { proxy in
                ScrollView {
                    // Not lazy: a scene has at most a few hundred lines, and a
                    // lazy stack guesses the height of rows it hasn't built.
                    // Building them later (VoiceOver, the accessibility audit)
                    // corrects the guess and shifts everything on screen.
                    VStack(alignment: .leading, spacing: 12) {
                        phaseHeader
                        ForEach(timeline(in: script)) { item in
                            switch item {
                            case let .line(line):
                                bubble(for: line, in: script)
                            case let .jumped(lines):
                                jumpedGroup(lines, in: script)
                            }
                        }
                        if viewModel.phase == .finished {
                            finishedBanner
                                .padding(.top, 8)
                                .id(Self.finishedBannerID)
                                // Scroll once the card is laid out; scrolling
                                // on the phase change could land before it.
                                .onAppear {
                                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.35)) {
                                        proxy.scrollTo(Self.finishedBannerID, anchor: .bottom)
                                    }
                                }
                        }
                    }
                    .padding(.horizontal, Self.conversationPadding)
                    .padding(.vertical, 20)
                }
                // The newest line is always last: when the button bar or a
                // bubble changes height, keep the bottom in view instead of
                // leaving it under the buttons.
                .defaultScrollAnchor(.bottom, for: .sizeChanges)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                    conversationWidth = width
                }
                .onChange(of: viewModel.currentLine?.id) { _, newId in
                    guard let newId else { return }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.35)) {
                        proxy.scrollTo(newId, anchor: .center)
                    }
                }
                .onChange(of: viewModel.phase) { _, phase in
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.35)) {
                        switch phase {
                        case .listening, .mismatch:
                            // The actor's own line: keep its bottom (live
                            // transcript, "Escuché…") above the buttons, which
                            // centring would hide at large text sizes.
                            if let id = viewModel.currentLine?.id {
                                proxy.scrollTo(id, anchor: .bottom)
                            }
                        default:
                            break
                        }
                    }
                }
                .onChange(of: viewModel.jumpedLineIDs.isEmpty) { _, isEmpty in
                    // A restart clears the jumps; forget which ones were open.
                    if isEmpty { expandedJumps = [] }
                }
                .onAppear {
                    if let id = viewModel.currentLine?.id {
                        proxy.scrollTo(id, anchor: .center)
                    }
                }
            }
        }
    }

    private func bubble(for line: ScriptLine, in script: Script) -> some View {
        DialogueBubble(
            line: line,
            role: script.role(of: line),
            isUser: script.isUserLine(line),
            isCurrent: line.id == viewModel.currentLine?.id,
            tint: tint(for: line.roleId, in: script),
            liveTranscription: (line.id == viewModel.currentLine?.id
                                && (viewModel.phase == .listening
                                    || viewModel.phase == .validating))
                               ? viewModel.liveTranscription
                               : nil,
            mismatchInfo: (line.id == viewModel.currentLine?.id
                           ? mismatchDetails
                           : nil),
            maxTextWidth: BubbleWidth.maxTextWidth(
                contentWidth: conversationWidth - 2 * Self.conversationPadding,
                readingMeasure: readingMeasure
            )
        )
        .id(line.id)
    }

    // MARK: - Jumped lines (T23)

    private enum TimelineItem: Identifiable {
        case line(ScriptLine)
        /// Consecutive lines passed over with "Ir a mi siguiente intervención".
        case jumped([ScriptLine])

        var id: String {
            switch self {
            case let .line(line): return line.id
            case let .jumped(lines): return "jumped-\(lines.first?.id ?? "")"
            }
        }
    }

    /// Visible lines, with each run of jumped lines folded into one item.
    private func timeline(in script: Script) -> [TimelineItem] {
        var items: [TimelineItem] = []
        var run: [ScriptLine] = []
        for line in visibleLines(in: script) {
            if viewModel.jumpedLineIDs.contains(line.id) {
                run.append(line)
            } else {
                if !run.isEmpty { items.append(.jumped(run)); run = [] }
                items.append(.line(line))
            }
        }
        if !run.isEmpty { items.append(.jumped(run)) }
        return items
    }

    /// "12 líneas omitidas" — tap to show or hide them, so context isn't lost.
    @ViewBuilder
    private func jumpedGroup(_ lines: [ScriptLine], in script: Script) -> some View {
        let key = lines.first?.id ?? ""
        let isExpanded = expandedJumps.contains(key)
        let title = lines.count == 1 ? "1 línea omitida" : "\(lines.count) líneas omitidas"

        Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                if isExpanded { expandedJumps.remove(key) } else { expandedJumps.insert(key) }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.right")
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .accessibilityHidden(true)
                Text(title)
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(Theme.secondaryText)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(minHeight: 44)
            .background(Theme.stageSurface, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(title)
        .accessibilityValue(isExpanded ? "Desplegadas" : "Plegadas")
        .accessibilityHint(isExpanded ? "Oculta estas líneas" : "Muestra las líneas que has saltado")

        if isExpanded {
            ForEach(lines) { line in
                bubble(for: line, in: script)
                    .opacity(0.7)
            }
        }
    }

    /// Everything from the first line up to (and including) the current one.
    /// Upcoming lines are hidden so the actor focuses on progression.
    private func visibleLines(in script: Script) -> [ScriptLine] {
        guard let currentLine = viewModel.currentLine,
              let currentIndex = script.orderedLines.firstIndex(of: currentLine) else {
            return viewModel.phase == .finished ? script.orderedLines : []
        }
        return Array(script.orderedLines.prefix(currentIndex + 1))
    }

    // MARK: - Phase header (badge above the conversation)

    private var phaseHeader: some View {
        HStack(spacing: 8) {
            Image(systemName: phaseIcon)
                .symbolRenderingMode(.hierarchical)
                .symbolEffect(.pulse, options: .repeating, isActive: viewModel.phase == .listening && !reduceMotion)
                .foregroundStyle(phaseColor)
                .accessibilityHidden(true)
            Text(phaseLabel)
                .font(.footnote.weight(.medium))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(phaseColor.opacity(0.15), in: Capsule())
        .frame(maxWidth: .infinity, alignment: .center)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(phaseLabel)
        .accessibilityAddTraits(.updatesFrequently)
    }

    // MARK: - Finished banner

    private var finishedBanner: some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.seal.fill")
                .font(.largeTitle)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            Text("Ensayo completado")
                .font(.headline)
            Text("Buen trabajo. Vuelve al catálogo o repite este guion.")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // MARK: - Action bar

    @ViewBuilder private var actionBar: some View {
        switch viewModel.phase {
        case .idle, .ready, .loading, .validating:
            EmptyView()

        case .appSpeaking:
            if let jump = viewModel.nextUserLineJump {
                ButtonPairLayout {
                    jumpButton(jump)
                    skipButton
                }
            } else {
                skipButton
            }

        case .finished:
            ButtonPairLayout {
                Button {
                    if let scriptId = viewModel.script?.id,
                       let roleId = viewModel.script?.userRoleId {
                        viewModel.startRehearsal(scriptId: scriptId, as: roleId)
                    }
                } label: {
                    actionLabel("Repetir", icon: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)

                Button {
                    viewModel.returnToCatalog()
                } label: {
                    actionLabel("Volver al catálogo", icon: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accentFill)
                .buttonBorderShape(.capsule)
            }

        case let .failed(failure):
            failureActions(failure)

        case .mismatch:
            ButtonPairLayout {
                Button {
                    viewModel.processNextLine()
                } label: {
                    actionLabel("Reintentar", icon: "arrow.clockwise")
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accentFill)
                .buttonBorderShape(.capsule)

                skipButton
            }

        case .listening:
            ButtonPairLayout {
                Button {
                    viewModel.validateUserSpeech(transcription: viewModel.liveTranscription)
                } label: {
                    actionLabel("He terminado", icon: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accentFill)
                .buttonBorderShape(.capsule)
                .disabled(viewModel.liveTranscription.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityHint("Confirma que has terminado de decir tu línea")

                skipButton
            }
        }
    }

    /// What can fix the failure comes first (R11).
    @ViewBuilder
    private func failureActions(_ failure: RehearsalFailure) -> some View {
        let canRetry = viewModel.currentLine != nil
        switch failure.recovery {
        case .openSettings:
            ButtonPairLayout {
                openSettingsButton
                if canRetry { retryButton(prominent: false) }
            }
        case .retry where canRetry:
            ButtonPairLayout {
                retryButton(prominent: true)
                backToCatalogButton(prominent: false)
            }
        case .retry, .none:
            backToCatalogButton(prominent: true)
        }
    }

    private var openSettingsButton: some View {
        Button {
            if let url = URL(string: UIApplication.openSettingsURLString) {
                openURL(url)
            }
        } label: {
            actionLabel("Abrir Ajustes", icon: "gear")
        }
        .buttonStyle(.borderedProminent)
        .tint(Theme.accentFill)
        .buttonBorderShape(.capsule)
        .accessibilityHint("Abre los ajustes de Rocinante para dar el permiso")
    }

    @ViewBuilder
    private func retryButton(prominent: Bool) -> some View {
        let button = Button {
            viewModel.retryAfterFailure()
        } label: {
            actionLabel("Reintentar", icon: "arrow.clockwise")
        }
        .buttonBorderShape(.capsule)
        .accessibilityHint("Vuelve a intentar esta línea")
        if prominent { button.buttonStyle(.borderedProminent).tint(Theme.accentFill) } else { button.buttonStyle(.bordered) }
    }

    @ViewBuilder
    private func backToCatalogButton(prominent: Bool) -> some View {
        let button = Button {
            viewModel.returnToCatalog()
        } label: {
            actionLabel("Volver al catálogo", icon: "chevron.backward")
        }
        .buttonBorderShape(.capsule)
        if prominent { button.buttonStyle(.borderedProminent).tint(Theme.accentFill) } else { button.buttonStyle(.bordered) }
    }

    private var skipButton: some View {
        Button {
            viewModel.skipCurrentLine()
        } label: {
            actionLabel("Saltar", icon: "forward.end.fill")
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .accessibilityHint("Salta esta línea y pasa a la siguiente")
    }

    @ViewBuilder
    private func jumpButton(_ jump: Script.JumpTarget) -> some View {
        Button {
            viewModel.jumpToNextUserLine()
        } label: {
            switch jump {
            case .cue:
                actionLabel("Ir a mi siguiente intervención", icon: "forward.fill")
            case .end:
                actionLabel("Terminar ensayo", icon: "flag.checkered")
            }
        }
        .buttonStyle(.borderedProminent)
        .tint(Theme.accentFill)
        .buttonBorderShape(.capsule)
        .accessibilityHint({
            switch jump {
            case .cue: return "Salta hasta la réplica anterior a tu siguiente línea"
            case .end: return "No te quedan líneas: termina el ensayo"
            }
        }())
    }

    private func actionLabel(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
    }

    // MARK: - Phase mapping

    private var phaseIcon: String {
        switch viewModel.phase {
        case .idle, .ready:    return "theatermasks"
        case .loading:         return "hourglass"
        case .appSpeaking:     return "speaker.wave.2.fill"
        case .listening:       return "mic.fill"
        case .validating:      return "ellipsis"
        case .mismatch:        return "exclamationmark.triangle.fill"
        case .finished:        return "checkmark.seal.fill"
        case .failed:          return "xmark.octagon.fill"
        }
    }

    private var phaseLabel: String {
        switch viewModel.phase {
        case .idle:            return "Listo"
        case .loading:         return "Cargando guion…"
        case .ready:           return "Preparado"
        case .appSpeaking:     return "Hablando…"
        case .listening:       return "Te escucho"
        case .validating:      return "Comprobando…"
        case .mismatch:        return "No te he entendido"
        case .finished:        return "Ensayo completado"
        case .failed:          return "Error"
        }
    }

    private var phaseColor: Color {
        switch viewModel.phase {
        case .listening:         return .green
        case .appSpeaking:       return .blue
        case .validating:        return .orange
        case .mismatch, .failed: return .red
        case .finished:          return .green
        default:                 return .secondary
        }
    }

    private var mismatchDetails: (similarity: Double, transcript: String)? {
        if case let .mismatch(similarity, transcript) = viewModel.phase {
            return (similarity, transcript)
        }
        return nil
    }

    // MARK: - Tint assignment

    private func tint(for roleId: String, in script: Script) -> Color {
        if roleId == script.userRoleId {
            return Theme.accentFill
        }
        // Deterministic hash of the roleId onto the palette. Same input →
        // same color across launches (unlike Swift's default `hashValue`
        // which is randomized per launch; use a stable sum instead).
        let stableHash = roleId.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }
        let index = abs(stableHash) % Self.rolePalette.count
        return Self.rolePalette[index]
    }
}

// MARK: - Chat bubble

private struct DialogueBubble: View {

    let line: ScriptLine
    let role: Role?
    let isUser: Bool
    let isCurrent: Bool
    let tint: Color
    let liveTranscription: String?
    let mismatchInfo: (similarity: Double, transcript: String)?
    /// Widest the text may get; see `BubbleWidth` (T9).
    let maxTextWidth: CGFloat

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            if isUser { Spacer(minLength: BubbleWidth.oppositeSideGap - 4) }

            VStack(alignment: alignment, spacing: 6) {
                if let role {
                    // The colour lives in the dot: as text, most of the
                    // palette is too faint to read.
                    HStack(spacing: 4) {
                        Circle()
                            .fill(tint)
                            .frame(width: 8, height: 8)
                        Text(role.name)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Theme.secondaryText)
                            .textCase(.uppercase)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 6)
                }

                bubbleContent
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(bubbleBackground)
                    .overlay(bubbleBorder)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                if let mismatchInfo, isUser {
                    mismatchFooter(similarity: mismatchInfo.similarity, transcript: mismatchInfo.transcript)
                }
            }

            if !isUser { Spacer(minLength: BubbleWidth.oppositeSideGap - 4) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(a11yLabel)
    }

    private var alignment: HorizontalAlignment { isUser ? .trailing : .leading }

    @ViewBuilder private var bubbleContent: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(line.text)
                .scriptText(.callout)
                .foregroundStyle(bubbleTextColor)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)

            if let live = liveTranscription {
                Divider().padding(.vertical, 2)
                let isEmpty = live.trimmingCharacters(in: .whitespaces).isEmpty
                Text(isEmpty ? "Empieza a hablar…" : live)
                    .font(.footnote)
                    .italic()
                    .foregroundStyle(isEmpty
                                     ? bubbleTextColor.opacity(0.85)
                                     : bubbleTextColor)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
        .frame(maxWidth: maxTextWidth, alignment: .leading)
    }

    private var bubbleBackground: some View {
        Group {
            if isUser {
                tint
            } else if isCurrent {
                tint.opacity(0.18)
            } else {
                Theme.stageSurface
            }
        }
    }

    private var bubbleBorder: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(isCurrent ? tint.opacity(0.5) : .clear, lineWidth: isCurrent ? 1.5 : 0)
    }

    private var bubbleTextColor: Color {
        isUser ? .white : .primary
    }

    private func mismatchFooter(similarity: Double, transcript: String) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text("Escuché: «\(transcript)»")
            Text("Similitud: \(String(format: "%.0f%%", similarity * 100))")
        }
        .font(.caption2)
        .foregroundStyle(Theme.secondaryText)
        .padding(.horizontal, 6)
    }

    private var a11yLabel: String {
        let speaker = role?.name ?? "Personaje"
        let ownership = isUser ? "Tú" : speaker
        var pieces = ["\(ownership) dice: \(line.text)"]
        if let live = liveTranscription, !live.trimmingCharacters(in: .whitespaces).isEmpty {
            pieces.append("Transcripción: \(live)")
        }
        if let mismatchInfo {
            pieces.append("Escuché \(mismatchInfo.transcript), similitud \(Int(mismatchInfo.similarity * 100)) por ciento.")
        }
        return pieces.joined(separator: ". ")
    }
}
