import SwiftUI
import Charts

/// Aba Relatórios: o que aconteceu no período (leads, orçamentos, fechados, perdidos, envios)
/// e o funil de agora. Tudo calculado no iPad a partir do histórico de eventos.
struct ReportsScreen: View {
    @EnvironmentObject private var store: DataStore
    @ObservedObject private var log = EventLog.shared
    @State private var period: Period = .week
    @State private var stagesVersion = 0

    enum Period: String, CaseIterable, Identifiable {
        case today, week, month30, thisMonth, lastMonth
        var id: String { rawValue }
        var title: String {
            switch self {
            case .today: return "Hoje"
            case .week: return "7 dias"
            case .month30: return "30 dias"
            case .thisMonth: return "Este mês"
            case .lastMonth: return "Mês passado"
            }
        }

        func range(now: Date = Date()) -> Range<Date> {
            let cal = Calendar.current
            let today = cal.startOfDay(for: now)
            let tomorrow = cal.date(byAdding: .day, value: 1, to: today)!
            switch self {
            case .today: return today..<tomorrow
            case .week: return cal.date(byAdding: .day, value: -6, to: today)!..<tomorrow
            case .month30: return cal.date(byAdding: .day, value: -29, to: today)!..<tomorrow
            case .thisMonth:
                let start = cal.date(from: cal.dateComponents([.year, .month], from: today))!
                return start..<tomorrow
            case .lastMonth:
                let thisStart = cal.date(from: cal.dateComponents([.year, .month], from: today))!
                return cal.date(byAdding: .month, value: -1, to: thisStart)!..<thisStart
            }
        }
    }

    var body: some View {
        let stats = Stats(events: log.events, range: period.range(), columns: store.data.columns, quotes: store.data.quotes ?? [:],
                          byHour: period == .today)
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: sz(16)) {
                    tiles(stats)
                    HStack(alignment: .top, spacing: sz(16)) {
                        leadsChart(stats)
                        ranking("Respostas mais usadas", rows: stats.topReplies, empty: "Nenhuma resposta enviada no período.")
                            .frame(width: sz(340))
                    }
                    HStack(alignment: .top, spacing: sz(16)) {
                        ranking("Entradas por coluna no período", rows: stats.entriesByColumn,
                                empty: "Ninguém mudou de coluna no período.")
                        ranking("Funil agora (conversas em cada coluna)", rows: funnelNow, empty: "Kanban vazio.")
                    }
                    if !stats.segments.isEmpty {
                        ranking("Contatos salvos por segmento", rows: stats.segments, empty: "")
                    }
                    Text("Os números do período contam a partir desta versão do app (o histórico começou agora). "
                         + "\"Funil agora\" usa o Kanban de hoje. Tudo fica só neste iPad.")
                        .font(.system(size: sz(12)))
                        .foregroundStyle(Theme.muted)
                }
                .padding(sz(16))
                .id(stagesVersion)
            }
        }
        .background(Theme.background)
    }

    // MARK: Cabeçalho

    private var header: some View {
        HStack(spacing: sz(12)) {
            Text("Relatórios").font(.system(size: sz(26), weight: .heavy)).foregroundStyle(Theme.text)
            Spacer()
            Picker("Período", selection: $period) {
                ForEach(Period.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .frame(width: sz(440))
            stagesMenu
        }
        .padding(.horizontal, sz(16))
        .padding(.vertical, sz(12))
        .background(Theme.panel)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: sz(1)) }
    }

    private var stagesMenu: some View {
        Menu {
            ForEach(FunnelStage.allCases) { stage in
                let current = stage.columnId(in: store.data.columns)
                Menu("\(stage.title): \(store.column(id: current ?? "")?.name ?? "nenhuma")") {
                    Button("Automático (pelo nome)") { stage.set(nil); stagesVersion += 1 }
                    Button("Nenhuma") { stage.set(""); stagesVersion += 1 }
                    Divider()
                    ForEach(store.data.columns) { column in
                        Button {
                            stage.set(column.id); stagesVersion += 1
                        } label: {
                            if column.id == current { Label(column.name, systemImage: "checkmark") } else { Text(column.name) }
                        }
                    }
                }
            }
        } label: {
            Label("Colunas do funil", systemImage: "line.3.horizontal.decrease.circle")
                .font(.system(size: sz(14), weight: .semibold))
        }
        .buttonStyle(.bordered)
    }

    // MARK: Números

    private func tiles(_ stats: Stats) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: sz(170)), spacing: sz(12))], spacing: sz(12)) {
            tile("Leads novos", value: stats.newLeads, symbol: "person.badge.plus")
            tile("Orçamentos enviados", value: stats.quotes, symbol: "doc.richtext")
            tile("Fechados", value: stats.closed, symbol: "checkmark.seal.fill")
            tile("Perdidos", value: stats.lost, symbol: "xmark.circle")
            tile("Taxa de fechamento", text: stats.closeRate, symbol: "percent",
                 hint: "fechados ÷ leads novos")
            tile("Valor orçado", text: Money.format(stats.quotedValue), symbol: "brazilianrealsign.circle",
                 hint: "soma dos orçamentos enviados")
            tile("Valor fechado", text: Money.format(stats.closedValue), symbol: "brazilianrealsign.circle.fill",
                 hint: "orçamentos de quem foi para Fechado")
            tile("Respostas enviadas", value: stats.replies, symbol: "bolt.fill")
            tile("Vídeos enviados", value: stats.videos, symbol: "play.rectangle.fill")
            tile("Contatos salvos", value: stats.contactsSaved, symbol: "person.crop.circle.badge.checkmark")
        }
    }

    private func tile(_ title: String, value: Int? = nil, text: String? = nil, symbol: String, hint: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: sz(6)) {
            HStack(spacing: sz(6)) {
                Image(systemName: symbol).font(.system(size: sz(13), weight: .semibold)).foregroundStyle(Theme.red)
                Text(title).font(.system(size: sz(13), weight: .semibold)).foregroundStyle(Theme.muted).lineLimit(1)
            }
            Text(text ?? "\(value ?? 0)")
                .font(.system(size: sz(30), weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.text)
            if let hint {
                Text(hint).font(.system(size: sz(11))).foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(sz(14))
        .background(Theme.panel)
        .clipShape(RoundedRectangle(cornerRadius: sz(14)))
    }

    // MARK: Gráfico de leads

    private func leadsChart(_ stats: Stats) -> some View {
        let format: Date.FormatStyle = stats.byHour ? Date.FormatStyle().hour() : Date.FormatStyle().day().month(.abbreviated)
        let unit: Calendar.Component = stats.byHour ? .hour : .day
        return card(stats.byHour ? "Leads novos por hora" : "Leads novos por dia") {
            if stats.leadBuckets.allSatisfy({ $0.count == 0 }) {
                Text("Nenhum lead novo no período.")
                    .font(.system(size: sz(13))).foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, minHeight: sz(200))
            } else {
                Chart(stats.leadBuckets) { bucket in
                    BarMark(x: .value("Período", bucket.start, unit: unit),
                            y: .value("Leads", bucket.count))
                        .foregroundStyle(Theme.red)
                        .cornerRadius(sz(4))
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { _ in
                        AxisGridLine().foregroundStyle(Theme.line)
                        AxisValueLabel().foregroundStyle(Theme.muted)
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 8)) { _ in
                        AxisValueLabel(format: format)
                            .foregroundStyle(Theme.muted)
                    }
                }
                .frame(height: sz(220))
            }
        }
    }

    // MARK: Listas

    struct Row: Identifiable {
        var id: String { label }
        let label: String
        let count: Int
        var colorHex: String?
    }

    private var funnelNow: [Row] {
        store.data.columns.map { Row(label: $0.name, count: $0.cards.count, colorHex: $0.colorHex) }
    }

    private func ranking(_ title: String, rows: [Row], empty: String) -> some View {
        let maxCount = max(rows.map(\.count).max() ?? 1, 1)
        return card(title) {
            if rows.isEmpty {
                Text(empty).font(.system(size: sz(13))).foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(spacing: sz(8)) {
                    ForEach(rows) { row in
                        HStack(spacing: sz(8)) {
                            if let hex = row.colorHex { ColorDot(hex: hex, size: 8) }
                            Text(row.label).font(.system(size: sz(13), weight: .medium)).foregroundStyle(Theme.text)
                                .lineLimit(1)
                                .frame(width: sz(150), alignment: .leading)
                            GeometryReader { geo in
                                RoundedRectangle(cornerRadius: sz(3))
                                    .fill(Theme.red.opacity(0.85))
                                    .frame(width: max(geo.size.width * CGFloat(row.count) / CGFloat(maxCount), row.count > 0 ? 3 : 0))
                            }
                            .frame(height: sz(10))
                            Text("\(row.count)")
                                .font(.system(size: sz(13), weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.text)
                                .frame(width: sz(54), alignment: .trailing)
                        }
                    }
                }
            }
        }
    }

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: sz(12)) {
            Text(title).font(.system(size: sz(15), weight: .bold)).foregroundStyle(Theme.text)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(sz(14))
        .background(Theme.panel)
        .clipShape(RoundedRectangle(cornerRadius: sz(14)))
    }

    // MARK: Cálculo

    struct Bucket: Identifiable {
        var id: Date { start }
        let start: Date
        var count: Int
    }

    struct Stats {
        let byHour: Bool
        var newLeads = 0, quotes = 0, closed = 0, lost = 0
        var replies = 0, videos = 0, contactsSaved = 0
        var quotedValue = 0.0, closedValue = 0.0
        var leadBuckets: [Bucket] = []
        var topReplies: [Row] = []
        var entriesByColumn: [Row] = []
        var segments: [Row] = []

        var closeRate: String {
            guard newLeads > 0 else { return "—" }
            return "\(Int((Double(closed) / Double(newLeads) * 100).rounded()))%"
        }

        init(events all: [CRMEvent], range: Range<Date>, columns: [KanbanColumn], quotes savedQuotes: [String: QuoteInfo],
             byHour: Bool) {
            self.byHour = byHour
            let events = all.filter { range.contains($0.at) }
            let quoteColumn = FunnelStage.quote.columnId(in: columns)
            let closedColumn = FunnelStage.closed.columnId(in: columns)
            let lostColumn = FunnelStage.lost.columnId(in: columns)

            var leadKeys = Set<String>(), quoteKeys = Set<String>(), closedKeys = Set<String>(), lostKeys = Set<String>()
            var replyCounts: [String: Int] = [:], columnCounts: [String: Int] = [:], segmentCounts: [String: Int] = [:]
            var leadTimes: [Date] = []
            var quotedByKey: [String: Double] = [:]
            for event in events {
                switch event.kind {
                case .entered:
                    if event.newLead == true, leadKeys.insert(event.key).inserted { leadTimes.append(event.at) }
                    if let id = event.columnId {
                        if id == quoteColumn { quoteKeys.insert(event.key) }
                        if id == closedColumn { closedKeys.insert(event.key) }
                        if id == lostColumn { lostKeys.insert(event.key) }
                        columnCounts[id, default: 0] += 1
                    }
                case .quote, .proposal:
                    quoteKeys.insert(event.key)
                    if let value = event.value, value > 0 { quotedByKey[event.key] = value }
                case .reply:
                    replies += 1
                    replyCounts[event.title ?? "Sem título", default: 0] += 1
                case .video: videos += 1
                case .contactSaved:
                    contactsSaved += 1
                    segmentCounts[event.title ?? "Sem segmento", default: 0] += 1
                case .left, .followup: break
                }
            }
            newLeads = leadKeys.count
            self.quotes = quoteKeys.count
            closed = closedKeys.count
            lost = lostKeys.count
            quotedValue = quotedByKey.values.reduce(0, +)
            closedValue = closedKeys.reduce(0) { $0 + (savedQuotes[$1]?.value ?? 0) }

            topReplies = replyCounts.sorted { $0.value > $1.value }.prefix(10).map { Row(label: $0.key, count: $0.value) }
            entriesByColumn = columns.compactMap { column in
                guard let count = columnCounts[column.id] else { return nil }
                return Row(label: column.name, count: count, colorHex: column.colorHex)
            }
            segments = segmentCounts.sorted { $0.value > $1.value }.map { Row(label: $0.key, count: $0.value) }

            // Um balde por dia (ou por hora, em "Hoje"), inclusive os vazios.
            let cal = Calendar.current
            let unit: Calendar.Component = byHour ? .hour : .day
            var buckets: [Bucket] = []
            var cursor = range.lowerBound
            while cursor < range.upperBound {
                buckets.append(Bucket(start: cursor, count: 0))
                cursor = cal.date(byAdding: unit, value: 1, to: cursor)!
            }
            for time in leadTimes {
                let start = byHour ? cal.dateInterval(of: .hour, for: time)!.start : cal.startOfDay(for: time)
                if let i = buckets.firstIndex(where: { $0.start == start }) { buckets[i].count += 1 }
            }
            leadBuckets = buckets
        }
    }
}
