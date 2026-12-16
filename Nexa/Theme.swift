import SwiftUI

enum NexaTheme {
    static let ink = Color(red: 16/255, green: 20/255, blue: 38/255)
    static let muted = Color(red: 133/255, green: 139/255, blue: 161/255)
    static let violet = Color(red: 118/255, green: 103/255, blue: 248/255)
    static let cyan = Color(red: 73/255, green: 215/255, blue: 208/255)
    static let canvas = Color(red: 247/255, green: 248/255, blue: 252/255)
    static let gradient = LinearGradient(colors: [violet, Color(red: 98/255, green: 84/255, blue: 217/255)], startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct BrandMark: View {
    var body: some View {
        HStack(spacing: 7) {
            Text("nexa").font(.system(size: 26, weight: .black, design: .rounded)).tracking(1).foregroundStyle(.white)
            Image(systemName: "sparkle").font(.system(size: 14, weight: .bold)).foregroundStyle(NexaTheme.cyan)
        }
    }
}
