//
//  ContentView.swift
//  runner01
//
//  Created by 11344216 on 2026/5/4.
//

import SwiftUI

struct Obstacle: Identifiable {
    let id = UUID()
    var x: CGFloat
    var width: CGFloat
    var height: CGFloat
    var needsDoubleJump: Bool
}

struct ContentView: View {
    @State private var isRunning = false
    @State private var isGameOver = false
    @State private var score = 0

    @State private var playerY: CGFloat = 0
    @State private var velocityY: CGFloat = 0
    @State private var jumpCount = 0

    @State private var obstacles: [Obstacle] = []
    @State private var distanceSinceLastSpawn: CGFloat = 0
    @State private var nextSpawnDistance: CGFloat = 280
    @State private var farBackgroundOffset: CGFloat = 0
    @State private var nearBackgroundOffset: CGFloat = 0

    private let groundHeight: CGFloat = 100
    private let playerSize = CGSize(width: 44, height: 44)
    private let gravity: CGFloat = 1.45
    private let jumpVelocity: CGFloat = -21
    private let obstacleSpeed: CGFloat = 6.6
    private let maxJumpCount = 2
    private let farBackgroundSpeed: CGFloat = 1.2
    private let nearBackgroundSpeed: CGFloat = 2.4
    private let frameTime: UInt64 = 16_666_667 // ~60 FPS

    var body: some View {
        GeometryReader { geo in
            let sceneWidth = geo.size.width
            let sceneHeight = geo.size.height
            let groundY = sceneHeight - groundHeight

            ZStack {
                LinearGradient(
                    colors: [Color.cyan.opacity(0.6), Color.blue.opacity(0.2)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                movingMountains(sceneWidth: sceneWidth, sceneHeight: sceneHeight)
                    .frame(width: sceneWidth, height: sceneHeight)
                    .clipped()
                movingNearLayer(sceneWidth: sceneWidth, groundY: groundY)
                    .frame(width: sceneWidth, height: sceneHeight, alignment: .bottomLeading)
                    .clipped()

                // Ground
                Rectangle()
                    .fill(Color.green.opacity(0.85))
                    .frame(height: groundHeight)
                    .position(x: sceneWidth / 2, y: sceneHeight - groundHeight / 2)

                // Player
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.orange)
                    .frame(width: playerSize.width, height: playerSize.height)
                    .overlay(
                        Image(systemName: "bolt.fill")
                            .foregroundStyle(.white)
                    )
                    .position(
                        x: 80,
                        y: groundY - playerSize.height / 2 + playerY
                    )

                // Obstacles
                ForEach(obstacles) { obstacle in
                    RoundedRectangle(cornerRadius: 6)
                        .fill(obstacle.needsDoubleJump ? Color.purple : Color.red)
                        .frame(width: obstacle.width, height: obstacle.height)
                        .position(
                            x: obstacle.x,
                            y: groundY - obstacle.height / 2
                        )
                }

                VStack {
                    HStack {
                        Text("Score: \(score)")
                            .font(.title2.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(.black.opacity(0.35), in: Capsule())
                        Spacer()
                    }
                    .padding()
                    Spacer()
                }

                if !isRunning && !isGameOver {
                    overlayCard(
                        title: "跑酷遊戲",
                        subtitle: "點擊畫面可雙段跳，躲開障礙物",
                        buttonTitle: "開始遊戲"
                    ) {
                        startGame()
                    }
                }

                if isGameOver {
                    overlayCard(
                        title: "遊戲結束",
                        subtitle: "你的分數：\(score)",
                        buttonTitle: "再玩一次"
                    ) {
                        startGame()
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                jump()
            }
            .task {
                await gameLoop(sceneWidth: sceneWidth, groundY: groundY)
            }
        }
    }

    @ViewBuilder
    private func overlayCard(
        title: String,
        subtitle: String,
        buttonTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 14) {
            Text(title)
                .font(.largeTitle.bold())
                .foregroundStyle(.white)
            Text(subtitle)
                .foregroundStyle(.white.opacity(0.95))
            Button(buttonTitle, action: action)
                .buttonStyle(.borderedProminent)
        }
        .padding(24)
        .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 20))
    }

    private func jump() {
        guard isRunning, !isGameOver else { return }
        if jumpCount < maxJumpCount {
            velocityY = jumpVelocity
            jumpCount += 1
        }
    }

    private func startGame() {
        isRunning = true
        isGameOver = false
        score = 0
        playerY = 0
        velocityY = 0
        jumpCount = 0
        obstacles.removeAll()
        distanceSinceLastSpawn = 0
        nextSpawnDistance = randomSpawnDistance()
        farBackgroundOffset = 0
        nearBackgroundOffset = 0
    }

    private func gameLoop(sceneWidth: CGFloat, groundY: CGFloat) async {
        while !Task.isCancelled {
            if isRunning && !isGameOver {
                updatePlayer()
                updateObstacles(sceneWidth: sceneWidth)
                updateBackground(sceneWidth: sceneWidth)
                checkCollision(groundY: groundY)
                score += 1
            }

            try? await Task.sleep(nanoseconds: frameTime)
        }
    }

    private func updatePlayer() {
        velocityY += gravity
        playerY += velocityY

        if playerY > 0 {
            playerY = 0
            velocityY = 0
            jumpCount = 0
        }
    }

    private func updateBackground(sceneWidth: CGFloat) {
        farBackgroundOffset -= farBackgroundSpeed
        nearBackgroundOffset -= nearBackgroundSpeed

        if farBackgroundOffset <= -sceneWidth {
            farBackgroundOffset += sceneWidth
        }

        if nearBackgroundOffset <= -sceneWidth {
            nearBackgroundOffset += sceneWidth
        }
    }

    private func updateObstacles(sceneWidth: CGFloat) {
        distanceSinceLastSpawn += obstacleSpeed

        if distanceSinceLastSpawn >= nextSpawnDistance {
            obstacles.append(makeObstacle(sceneWidth: sceneWidth))
            distanceSinceLastSpawn = 0
            nextSpawnDistance = randomSpawnDistance()
        }

        for index in obstacles.indices {
            obstacles[index].x -= obstacleSpeed
        }

        obstacles.removeAll { $0.x < -80 }
    }

    private func makeObstacle(sceneWidth: CGFloat) -> Obstacle {
        let makeTall = Int.random(in: 0...99) < 35
        if makeTall {
            return Obstacle(
                x: sceneWidth + 40,
                width: CGFloat.random(in: 26...42),
                height: CGFloat.random(in: 135...158),
                needsDoubleJump: true
            )
        }

        return Obstacle(
            x: sceneWidth + 40,
            width: CGFloat.random(in: 24...42),
            height: CGFloat.random(in: 52...110),
            needsDoubleJump: false
        )
    }

    private func randomSpawnDistance() -> CGFloat {
        // Keep spacing visibly different: short, medium, and long intervals.
        let roll = Int.random(in: 0...99)
        if roll < 30 { return CGFloat.random(in: 260...340) }
        if roll < 80 { return CGFloat.random(in: 360...470) }
        return CGFloat.random(in: 500...650)
    }

    private func checkCollision(groundY: CGFloat) {
        let playerRect = CGRect(
            x: 80 - playerSize.width / 2,
            y: groundY - playerSize.height + playerY,
            width: playerSize.width,
            height: playerSize.height
        )

        for obstacle in obstacles {
            let obstacleRect = CGRect(
                x: obstacle.x - obstacle.width / 2,
                y: groundY - obstacle.height,
                width: obstacle.width,
                height: obstacle.height
            )

            if playerRect.intersects(obstacleRect) {
                isGameOver = true
                isRunning = false
                break
            }
        }
    }

    @ViewBuilder
    private func movingMountains(sceneWidth: CGFloat, sceneHeight: CGFloat) -> some View {
        HStack(spacing: 0) {
            mountainLayer(width: sceneWidth, sceneHeight: sceneHeight)
            mountainLayer(width: sceneWidth, sceneHeight: sceneHeight)
        }
        .offset(x: farBackgroundOffset)
    }

    @ViewBuilder
    private func mountainLayer(width: CGFloat, sceneHeight: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            Rectangle()
                .fill(Color.clear)
                .frame(width: width, height: sceneHeight)

            RoundedRectangle(cornerRadius: 50)
                .fill(Color.white.opacity(0.22))
                .frame(width: width * 0.34, height: sceneHeight * 0.22)
                .offset(x: width * 0.10, y: -groundHeight - 30)

            RoundedRectangle(cornerRadius: 60)
                .fill(Color.white.opacity(0.18))
                .frame(width: width * 0.42, height: sceneHeight * 0.27)
                .offset(x: width * 0.48, y: -groundHeight - 20)
        }
        .frame(width: width, height: sceneHeight)
    }

    @ViewBuilder
    private func movingNearLayer(sceneWidth: CGFloat, groundY: CGFloat) -> some View {
        HStack(spacing: 0) {
            nearLayer(width: sceneWidth, groundY: groundY)
            nearLayer(width: sceneWidth, groundY: groundY)
        }
        .offset(x: nearBackgroundOffset)
    }

    @ViewBuilder
    private func nearLayer(width: CGFloat, groundY: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            Rectangle()
                .fill(Color.clear)
                .frame(width: width, height: groundY)

            HStack(spacing: 18) {
                ForEach(0..<8, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.mint.opacity(0.35))
                        .frame(width: 20, height: 40)
                }
            }
            .offset(x: width * 0.05, y: -groundHeight - 6)
        }
        .frame(width: width, height: groundY)
    }
}

#Preview {
    ContentView()
}
