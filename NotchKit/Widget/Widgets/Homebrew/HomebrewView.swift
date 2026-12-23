import SwiftUI

struct HomebrewView: View {

    @Environment(HomebrewManager.self) private var manager

    var body: some View {
        if !manager.isBrewAvailable {
            emptyState("Homebrew not found", subtitle: "Install from brew.sh")
        } else if manager.packages.isEmpty {
            emptyState("All up to date", subtitle: manager.isRefreshing ? "Checking..." : "No outdated packages")
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4) {
                    // Upgrade all button
                    Button { manager.upgradeAll() } label: {
                        HStack {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.system(size: 9))
                            Text("Upgrade All (\(manager.packages.count))")
                                .font(.system(size: 9, weight: .medium))
                        }
                        .foregroundStyle(.white.opacity(0.5))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 4).fill(.white.opacity(0.05)))
                    }
                    .buttonStyle(.plain)

                    ForEach(manager.packages) { pkg in
                        BrewPackageCard(pkg: pkg, manager: manager)
                    }
                }
                .padding(6)
            }
        }
    }

    private func emptyState(_ title: String, subtitle: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: "mug")
                .font(.system(size: 20))
                .foregroundStyle(.white.opacity(0.3))
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.4))
            Text(subtitle)
                .font(.system(size: 8))
                .foregroundStyle(.white.opacity(0.25))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct BrewPackageCard: View {

    let pkg: HomebrewManager.OutdatedPackage
    let manager: HomebrewManager

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(pkg.name)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1)
                HStack(spacing: 2) {
                    Text(pkg.currentVersion)
                        .font(.system(size: 8, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.3))
                    Image(systemName: "arrow.right")
                        .font(.system(size: 6))
                        .foregroundStyle(.white.opacity(0.2))
                    Text(pkg.latestVersion)
                        .font(.system(size: 8, design: .monospaced))
                        .foregroundStyle(.green.opacity(0.6))
                }
            }

            Spacer()

            if pkg.isUpgrading {
                ProgressView()
                    .scaleEffect(0.5)
                    .frame(width: 20, height: 20)
            } else {
                Button { manager.upgrade(pkg.name) } label: {
                    Image(systemName: "arrow.up.circle")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.4))
                }
                .buttonStyle(.plain)
            }
        }
        .widgetCard()
    }
}
