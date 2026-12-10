import Foundation

/// Quais colunas do Kanban são "Orçamento enviado", "Fechado" e "Perdido".
/// Por padrão acha pelo nome; dá para trocar em Relatórios → Colunas do funil.
enum FunnelStage: String, CaseIterable, Identifiable {
    case quote, closed, lost
    var id: String { rawValue }

    var title: String {
        switch self {
        case .quote: return "Orçamento enviado"
        case .closed: return "Fechado"
        case .lost: return "Perdido"
        }
    }

    private var words: [String] {
        switch self {
        case .quote: return ["orcamento", "orcado", "proposta"]
        case .closed: return ["fechad", "vendid", "ganho", "pago", "venda"]
        case .lost: return ["perdid", "desist", "frio", "nao comprou"]
        }
    }

    var defaultsKey: String { "bsl.stage.\(rawValue)" }

    static func simplify(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_BR"))
    }

    /// Coluna escolhida, ou a primeira cujo nome bate com as palavras da etapa.
    func columnId(in columns: [KanbanColumn]) -> String? {
        if let saved = UserDefaults.standard.string(forKey: defaultsKey) {
            if saved.isEmpty { return nil }
            if columns.contains(where: { $0.id == saved }) { return saved }
        }
        return columns.first { column in
            let name = Self.simplify(column.name)
            return words.contains { name.contains($0) }
        }?.id
    }

    /// nil = automático pelo nome; "" = nenhuma.
    func set(_ columnId: String?) {
        if let columnId { UserDefaults.standard.set(columnId, forKey: defaultsKey) }
        else { UserDefaults.standard.removeObject(forKey: defaultsKey) }
    }
}
