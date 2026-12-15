// Used by both the app and the widget.
import ActivityKit

struct PongAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        // All positions go from 0 to 1. y = 0 is the top.
        var ballX = 0.1
        var ballY = 0.5
        var paddleY = 0.5
        var score = 0
        var best = 0
    }
}
