import SwiftUI

struct MaterialListView: View {
    let all: [Material]
    let missing: [Material]

    init(all: [Material], missing: [Material]) {
        self.all = all
        self.missing = missing
    }

    init(result: CostResult) {
        self.init(all: result.preview?.allCost ?? [], missing: result.preview?.missingCost ?? [])
    }

    init(entry: CostEntry) {
        self.init(all: entry.allCost ?? [], missing: entry.missingCost ?? [])
    }

    private var missingByID: [String: Int] {
        Dictionary(uniqueKeysWithValues: missing.map { ($0.id, $0.num) })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if all.isEmpty {
                Text("这个目标不需要任何材料。")
                    .foregroundStyle(.secondary)
            } else {
                HStack {
                    Text("共 \(all.count) 种材料")
                        .font(.headline)
                    Spacer()
                    if !missing.isEmpty {
                        Text("缺口 \(missing.count) 种")
                            .font(.callout)
                            .foregroundStyle(.orange)
                    }
                }
                Divider()
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                    ForEach(all) { material in
                        GridRow {
                            RemoteIcon(urlString: material.iconUrl, size: 28)
                            Text(material.name)
                            Spacer(minLength: 8)
                            Text("\(material.num)")
                                .monospacedDigit()
                            if let lack = missingByID[material.id], lack > 0 {
                                Text("缺 \(lack)")
                                    .monospacedDigit()
                                    .foregroundStyle(.orange)
                            } else {
                                Text("够")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
