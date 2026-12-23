import SwiftUI

struct CronView: View {

    @Environment(CronManager.self) private var manager

    var body: some View {
        if manager.jobs.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "clock.arrow.2.circlepath")
                    .font(.system(size: 20))
                    .foregroundStyle(.white.opacity(0.3))
                Text("No scheduled jobs")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(manager.jobs) { job in
                        CronJobCard(job: job, manager: manager)
                    }
                }
                .padding(6)
            }
        }
    }
}

struct CronJobCard: View {

    let job: CronManager.ScheduledJob
    let manager: CronManager

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: job.type == .cron ? "clock" : "gearshape")
                .font(.system(size: 10))
                .foregroundStyle(job.isLoaded ? .white.opacity(0.5) : .white.opacity(0.2))
                .frame(width: 16)

            VStack(alignment: .leading, spacing: 1) {
                Text(job.name)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(job.isLoaded ? 0.9 : 0.4))
                    .lineLimit(1)

                Text(job.schedule)
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.3))
                    .lineLimit(1)
            }

            Spacer()

            if job.type == .launchAgent {
                Toggle("", isOn: Binding(
                    get: { job.isLoaded },
                    set: { _ in manager.toggleAgent(job) }
                ))
                .toggleStyle(.switch)
                .scaleEffect(0.5)
                .frame(width: 30)
            }
        }
        .widgetCard()
    }
}
