import SwiftUI
import AppKit

struct AppIconView: View {
    let path: String
    var size: CGFloat = 34

    var body: some View {
        Image(nsImage: AppIconCache.shared.icon(forFile: path, pointSize: size))
            .resizable()
            .interpolation(.medium)
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.2, style: .continuous))
    }
}
