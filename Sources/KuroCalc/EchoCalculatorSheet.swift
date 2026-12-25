import SwiftUI

struct EchoCalculatorSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var selectedId: Int?
    @State private var quality = 5
    @State private var fetterId = 0
    @State private var tuned = true
    @State private var fromLevel = 0
    @State private var toLevel = 25
    @State private var searchText = ""
    @State private var isComputing = false
    @State private var result: EchoCostResult?
    @State private var errorText: String?

    private var filtered: [Phantom] {
        let keyword = searchText.trimmingCharacters(in: .whitespaces)
        let base = model.phantoms
        return keyword.isEmpty ? base : base.filter { $0.name.localizedStandardContains(keyword) }
    }

    private var selected: Phantom? {
        guard let selectedId else { return nil }
        return model.phantoms.first { $0.phantomId == selectedId }
    }

    private var fetterOptions: [Fetter] {
        guard let selected else { return [] }
        let ids = selected.fetterIdList
        let matched = ids.compactMap { model.fetter(id: $0) }
        return matched.isEmpty ? model.fetters : matched
    }

    private var levelRange: ClosedRange<Int> { 0...Phantom.maxLevel(forQuality: quality) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("声骸养成计算")
                    .font(.headline)
                Spacer()
                Button("关闭") { dismiss() }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            Divider()
            HStack(spacing: 0) {
                List(filtered, selection: $selectedId) { phantom in
                    HStack(spacing: 10) {
                        RemoteIcon(urlString: phantom.iconUrl, size: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(phantom.name)
                                .lineLimit(1)
                            Text("COST \(phantom.cost ?? 0) · \(phantom.risk ?? "-")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tag(phantom.phantomId)
                }
                .frame(width: 280)
                .searchable(text: $searchText, prompt: "搜索声骸")

                Divider()

                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 800, minHeight: 560)
        .onChange(of: selectedId) { _, _ in
            resetForPhantom()
        }
        .onChange(of: quality) { _, newValue in
            let limit = Phantom.maxLevel(forQuality: newValue)
            if toLevel > limit { toLevel = limit }
            if fromLevel > limit { fromLevel = limit }
        }
    }

    private func resetForPhantom() {
        result = nil
        errorText = nil
        quality = 5
        tuned = true
        fromLevel = 0
        toLevel = Phantom.maxLevel(forQuality: 5)
        fetterId = selected?.fetterIdList.first ?? model.fetters.first?.groupId ?? 0
    }

    @ViewBuilder
    private var detail: some View {
        if let phantom = selected {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        RemoteIcon(urlString: phantom.iconUrl, size: 64)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(phantom.name)
                                .font(.title2.weight(.semibold))
                            Text("COST \(phantom.cost ?? 0) · \(phantom.risk ?? "-")")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
                        GridRow {
                            Text("品质").foregroundStyle(.secondary)
                            Picker("品质", selection: $quality) {
                                ForEach([2, 3, 4, 5], id: \.self) { value in
                                    Text("\(value) ★（上限 Lv.\(Phantom.maxLevel(forQuality: value))）").tag(value)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                        }
                        GridRow {
                            Text("套组").foregroundStyle(.secondary)
                            Picker("套组", selection: $fetterId) {
                                ForEach(fetterOptions) { fetter in
                                    Text(fetter.name).tag(fetter.groupId)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                        }
                        GridRow {
                            Text("调谐").foregroundStyle(.secondary)
                            Toggle("已调谐（计入调谐材料）", isOn: $tuned)
                        }
                    }

                    HStack(spacing: 16) {
                        Stepper("起始 Lv.\(fromLevel)", value: $fromLevel, in: levelRange)
                        Stepper("目标 Lv.\(toLevel)", value: $toLevel, in: levelRange)
                    }
                    .onChange(of: fromLevel) { _, newValue in
                        if toLevel < newValue { toLevel = newValue }
                    }

                    Button {
                        Task { await compute(phantom) }
                    } label: {
                        Label(isComputing ? "计算中…" : "计算材料", systemImage: "function")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isComputing || fromLevel == toLevel)

                    if let errorText {
                        Text(errorText)
                            .foregroundStyle(.red)
                    }
                    if let result {
                        MaterialListView(all: result.preview?.allCost ?? [], missing: result.preview?.missingCost ?? [])
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            ContentUnavailableView(
                "选一个声骸",
                systemImage: "sparkles",
                description: Text("左边挑一个声骸，设定品质、套组和等级后算材料。")
            )
        }
    }

    private func compute(_ phantom: Phantom) async {
        isComputing = true
        errorText = nil
        defer { isComputing = false }
        let item = EchoCostItem(
            id: phantom.phantomId,
            quality: quality,
            fetterId: fetterId,
            phantomStartLevel: fromLevel,
            phantomEndLevel: toLevel,
            tune: tuned ? 1 : 0
        )
        do {
            result = try await model.echoCost(item: item)
        } catch {
            errorText = error.localizedDescription
        }
    }
}
