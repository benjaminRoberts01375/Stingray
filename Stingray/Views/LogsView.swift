//
//  LogsView.swift
//  Stingray
//
//  Created by Ben Roberts on 6/30/26.
//

import SwiftUI

/// Shows the current session's logs, newest first, filtered to a minimum severity.
/// Logs are only held in memory for the life of the process, so this list is empty on a fresh launch.
public struct LogsView: View {
    /// Minimum severity to display. Changing it rebuilds `logEntries`
    @State private var logVerbosity: LogLevel = .info
    /// Flattened log chain at the current verbosity. `nil` while the list is still being built
    @State private var logEntries: [LogEntry]?

    public var body: some View {
        VStack {
            Picker("Log Verbosity", selection: self.$logVerbosity) {
                ForEach(LogLevel.allCases, id: \.self) { option in
                    Text(option.localized).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            if let logEntries {
                if logEntries.isEmpty {
                    Spacer(minLength: 0)
                    Text("No Logs Available")
                    Spacer(minLength: 0)
                }
                else {
                    ScrollView(.vertical) {
                        LazyVStack(alignment: .leading, spacing: 8) {
                            ForEach(logEntries) { log in
                                Button {} label: {
                                    HStack(alignment: .firstTextBaseline, spacing: 16) {
                                        Text(log.timestamp.formatted(date: .omitted, time: .standard))
                                        Text(log.level.localized)
                                            .foregroundColor({
                                                switch log.level {
                                                case .debug: nil
                                                case .info: Color.blue
                                                case .warning: Color.yellow
                                                case .error: Color.orange
                                                case .critical: Color.red
                                                }
                                            }())
                                            .frame(width: 125, alignment: .center)
                                        Text(log.message)
                                            .multilineTextAlignment(.leading)
                                        Spacer(minLength: 0)
                                    }
                                }
                            }
                        }
                    }
                    .scrollClipDisabled()
                }
            }
            else {
                Spacer(minLength: 0)
                LoadingView("Loading Logs...")
                Spacer(minLength: 0)
            }
        }
        .onChange(of: self.logVerbosity, initial: true) {
            // Build the log array to display
            Task {
                var logs: [LogEntry] = []
                var nextLog = Log.lastLogEntry
                while let goodNextLog = nextLog {
                    nextLog = goodNextLog.previous
                    if goodNextLog.level.severity < self.logVerbosity.severity { continue }
                    logs.append(goodNextLog)
                }
                self.logEntries = logs
            }
        }
        .padding([.horizontal, .top], 64)
    }
}

#if DEBUG
/// Writes an entry at every severity the first time it's read, so the list has something to filter. Logs live for the whole
/// process, so reading this again doesn't add duplicates
fileprivate let seededPreviewLogs: Void = {
    Log.debug("Requested image at /Items/1234/Images/Primary")
    Log.info("Signing in as Preview User")
    Log.info("Loaded 2 libraries")
    Log.warning("Missing key \"Taglines\" in Movie, defaulting to nil")
    Log.error("Failed to load library \"Shorts\": the server returned an unexpected response")
    Log.critical("User has purchased the support tier")
}()

/// Makes sure the sample logs exist before the view reads them
fileprivate func logsViewWithSeededLogs() -> LogsView {
    _ = seededPreviewLogs
    return LogsView()
}

#Preview("With Logs") {
    logsViewWithSeededLogs()
        .stingrayBackground()
        .ignoresSafeArea()
        .previewEnvironment()
}
#endif
