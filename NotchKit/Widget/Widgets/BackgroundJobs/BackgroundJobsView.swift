import SwiftUI

struct BackgroundJobsView: View {

    @Environment(BackgroundJobsManager.self) private var manager

    var body: some View {
        if manager.jobs.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "gearshape.arrow.triangle.2.circlepath")
                    .font(.system(size: 20))
                    .foregroundStyle(.white.opacity(0.3))
                Text("No background jobs")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(manager.jobs) { job in
                        JobCard(job: job, manager: manager)
                    }
                }
                .padding(6)
            }
        }
    }
}

struct JobCard: View {

    let job: BackgroundJobsManager.Job
    let manager: BackgroundJobsManager

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: job.type == .screen ? "rectangle.on.rectangle" : "terminal")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.4))
                .frame(width: 16)

            VStack(alignment: .leading, spacing: 1) {
                Text(job.name)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Text(job.type.rawValue)
                        .font(.system(size: 8))
                        .foregroundStyle(.white.opacity(0.3))
                    Text(job.status)
                        .font(.system(size: 8))
                        .foregroundStyle(job.status == "Detached" ? .yellow.opacity(0.5) : .green.opacity(0.5))
                }
            }

            Spacer()

            if job.type == .screen {
                Button { manager.attachScreen(job.name) } label: {
                    Image(systemName: "arrow.right.circle")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.4))
                }
                .buttonStyle(.plain)
            }

            Button { manager.killJob(job) } label: {
                Image(systemName: "xmark.circle")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.3))
            }
            .buttonStyle(.plain)
        }
        .widgetCard()
    }
}
