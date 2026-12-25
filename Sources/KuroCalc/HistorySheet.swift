import SwiftUI

struct HistorySheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var records: [CostHistoryRecord] = []
    @State private var isLoading = false
    @State private var errorText: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("计算历史")
                    .font(.headline)
                Spacer()
                Button("刷新", systemImage: "arrow.clockwise") {
                    Task { await load() }
                }
                .disabled(isLoading)
                Button("关闭") { dismiss() }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            Divider()

            if isLoading {
                ProgressView("读取历史…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorText {
                Text(errorText)
                    .foregroundStyle(.red)
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if records.isEmpty {
                ContentUnavailableView(
                    "还没有历史记录",
                    systemImage: "clock.arrow.circlepath",
                    description: Text("在官方页面点过「开始计算」后，这里会有记录。")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(records) { record in
                    DisclosureGroup {
                        Text(pretty(record.lastReq))
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                            .padding(.vertical, 4)
                    } label: {
                        HStack(spacing: 10) {
                            Text("#\(record.index ?? 0)")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            ForEach(Array((record.roleList ?? []).prefix(8).enumerated()), id: \.offset) { _, role in
                                RemoteIcon(urlString: role.roleIcon, size: 26)
                            }
                            Text("\(record.roleCount) 个角色")
                                .font(.callout)
                        }
                    }
                }
                .listStyle(.inset)
            }
        }
        .frame(minWidth: 720, minHeight: 520)
        .task {
            await load()
        }
    }

    private func load() async {
        isLoading = true
        errorText = nil
        defer { isLoading = false }
        do {
            records = try await model.history()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func pretty(_ raw: String?) -> String {
        guard let raw, let data = raw.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let pretty = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]),
              let text = String(data: pretty, encoding: .utf8) else {
            return raw ?? "（空）"
        }
        return text
    }
}
