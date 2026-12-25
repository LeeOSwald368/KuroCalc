import SwiftUI

struct PlanSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var result: CostResult?
    @State private var isComputing = false
    @State private var errorText: String?

    private var plan: [PlanEntry] { model.plan }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if plan.isEmpty {
                ContentUnavailableView(
                    "清单是空的",
                    systemImage: "list.bullet.clipboard",
                    description: Text("在角色详情里点「加入清单」，最多 \(model.planLimit) 个共鸣者一起算。")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(alignment: .top, spacing: 0) {
                    entryList
                        .frame(width: 300)
                    Divider()
                    resultPane
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            Divider()
            footer
        }
        .frame(minWidth: 820, minHeight: 540)
        .onChange(of: plan) { _, _ in
            result = nil
            errorText = nil
        }
        .task {
            if ProcessInfo.processInfo.environment["KUROCALC_AUTOPLANCALC"] == "1", !plan.isEmpty {
                await compute()
            }
        }
    }

    private var header: some View {
        HStack {
            Text("养成清单")
                .font(.headline)
            Text("\(plan.count)/\(model.planLimit)")
                .foregroundStyle(.secondary)
            Spacer()
            if let notice = model.planNotice {
                Text(notice)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var entryList: some View {
        List {
            ForEach(plan) { entry in
                HStack(spacing: 10) {
                    RemoteIcon(urlString: entry.iconUrl, size: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.roleName)
                            .font(.body.weight(.medium))
                        Text(entry.summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Spacer()
                    Button {
                        model.removeFromPlan(roleId: entry.roleId)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("从清单移除 \(entry.roleName)")
                }
                .padding(.vertical, 2)
            }
        }
        .listStyle(.inset)
    }

    @ViewBuilder
    private var resultPane: some View {
        if let result {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("合计所需材料")
                            .font(.headline)
                        MaterialListView(result: result)
                    }
                    if let entries = result.costList, !entries.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("按角色拆分")
                                .font(.headline)
                            ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                                DisclosureGroup(name(for: entry, at: index)) {
                                    MaterialListView(entry: entry)
                                        .padding(.top, 6)
                                }
                            }
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else if let errorText {
            Text(errorText)
                .foregroundStyle(.red)
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            Text("点下面的「计算全部」一次算完整份清单。")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func name(for entry: CostEntry, at index: Int) -> String {
        if index < plan.count { return plan[index].roleName }
        if let id = entry.roleId { return "角色 \(id)" }
        return "角色 \(index + 1)"
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Button("清空清单") {
                model.clearPlan()
            }
            .disabled(plan.isEmpty || isComputing)

            Spacer()

            Button("关闭") { dismiss() }

            Button {
                Task { await compute() }
            } label: {
                Label(isComputing ? "计算中…" : "计算全部", systemImage: "function")
            }
            .buttonStyle(.borderedProminent)
            .disabled(plan.isEmpty || isComputing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func compute() async {
        isComputing = true
        errorText = nil
        defer { isComputing = false }
        do {
            result = try await model.computePlan()
        } catch {
            errorText = error.localizedDescription
        }
    }
}
