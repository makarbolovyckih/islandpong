// Widget extension target only.
import ActivityKit
import SwiftUI
import WidgetKit

@main
struct PongWidgetBundle: WidgetBundle {
    var body: some Widget { PongWidget() }
}

struct PongWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PongAttributes.self) { context in
            // Lock Screen
            Court(state: context.state)
                .frame(height: 120)
                .padding()
                .activityBackgroundTint(.black)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("Score \(context.state.score)").font(.caption.bold())
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("Best \(context.state.best)").font(.caption.bold())
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Court(state: context.state).frame(height: 104)
                }
            } compactLeading: {
                Text("PONG").font(.caption2.bold())
            } compactTrailing: {
                Text("\(context.state.score)")
            } minimal: {
                Text("\(context.state.score)")
            }
        }
    }
}

struct Court: View {
    let state: PongAttributes.ContentState

    var body: some View {
        GeometryReader { geo in
            let ball = 10.0
            let paddleHeight = geo.size.height * 0.36
            let paddleWidth = 7.0

            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .stroke(.white.opacity(0.3), lineWidth: 1)

                Circle()
                    .fill(.white)
                    .frame(width: ball, height: ball)
                    .position(
                        x: ball / 2 + state.ballX * (geo.size.width - ball - paddleWidth - 6),
                        y: ball / 2 + state.ballY * (geo.size.height - ball))
                    .animation(.linear(duration: 1), value: state.ballX)

                Capsule()
                    .fill(.green)
                    .frame(width: paddleWidth, height: paddleHeight)
                    .position(
                        x: geo.size.width - paddleWidth / 2 - 4,
                        y: state.paddleY * geo.size.height)
                    .animation(.easeOut(duration: 0.2), value: state.paddleY)
            }
        }
    }
}
