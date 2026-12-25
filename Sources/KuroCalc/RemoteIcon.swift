import SwiftUI

/// 远端图标（带内存 + URLCache 缓存），失败时用 SF Symbol 兜底。
struct RemoteIcon: View {
    let urlString: String?
    let size: CGFloat

    var body: some View {
        AsyncImage(url: urlString.flatMap(URL.init(string:))) { phase in
            switch phase {
            case .success(let image):
                image.resizable().scaledToFill()
            case .failure:
                placeholder
            case .empty:
                placeholder
            @unknown default:
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
    }

    private var placeholder: some View {
        RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
            .fill(.quaternary)
            .overlay {
                Image(systemName: "person.crop.square")
                    .font(.system(size: size * 0.45))
                    .foregroundStyle(.secondary)
            }
    }
}
