import Foundation
import Observation

@MainActor
@Observable
final class Store {
    var folder: URL?
    var options = Options()
    var interval = 300.0
    var markdown = true
    var json = true
    var text = false
    var status = "/"
    var current = 0
    var total = 0
    var running = false
    private var loop: Task<Void, Never>?
    private let key = "folder"

    init() {
        restore()
    }

    func choose(_ url: URL) {
        do {
            let data = try url.bookmarkData(
                options: [],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            UserDefaults.standard.set(data, forKey: key)
            folder = url
            status = url.path
            start()
        } catch {
            status = error.localizedDescription
        }
    }

    func start() {
        loop?.cancel()
        loop = Task {
            await scan()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(interval))
                await scan()
            }
        }
    }

    func stop() {
        loop?.cancel()
        loop = nil
    }

    func scan() async {
        guard !running, let folder else { return }
        running = true
        defer { running = false }
        let access = folder.startAccessingSecurityScopedResource()
        defer {
            if access {
                folder.stopAccessingSecurityScopedResource()
            }
        }
        do {
            let todo = folder.appending(path: "todo", directoryHint: .isDirectory)
            let done = folder.appending(path: "done", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: todo, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: done, withIntermediateDirectories: true)
            let files = try FileManager.default.contentsOfDirectory(
                at: todo,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles]
            )
            .filter { $0.pathExtension.lowercased() == "pdf" }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            total = files.count
            current = 0
            for file in files {
                try Task.checkCancellation()
                try await process(file, done: done)
                current += 1
            }
            status = "\(done.path): \(current)/\(total)"
        } catch {
            status = error.localizedDescription
        }
    }

    private func process(_ input: URL, done: URL) async throws {
        try await download(input)
        let stem = input.deletingPathExtension().lastPathComponent
        let output = done.appending(path: "\(stem).pdf")
        if FileManager.default.fileExists(atPath: output.path) {
            try FileManager.default.removeItem(at: input)
            return
        }
        let temporary = done.appending(path: ".\(stem).pdf")
        try? FileManager.default.removeItem(at: temporary)
        status = input.lastPathComponent
        let result = try await Pdf.run(input, temporary, options: options) { page, pages in
            await MainActor.run {
                self.status = "\(input.lastPathComponent): \(page)/\(pages)"
            }
        }
        try FileManager.default.moveItem(at: temporary, to: output)
        if markdown {
            try write(Format.markdown(result), to: done.appending(path: "\(stem).md"))
        }
        if json {
            try write(Format.json(result), to: done.appending(path: "\(stem).json"))
        }
        if text {
            try write(Format.text(result), to: done.appending(path: "\(stem).txt"))
        }
        try FileManager.default.removeItem(at: input)
    }

    private func download(_ url: URL) async throws {
        let values = try url.resourceValues(forKeys: [.ubiquitousItemIsDownloadedKey])
        guard values.ubiquitousItemIsDownloaded == false else { return }
        try FileManager.default.startDownloadingUbiquitousItem(at: url)
        while try url.resourceValues(forKeys: [.ubiquitousItemIsDownloadedKey]).ubiquitousItemIsDownloaded == false {
            try Task.checkCancellation()
            try await Task.sleep(for: .seconds(1))
        }
    }

    private func write(_ value: String, to output: URL) throws {
        let temporary = output.deletingLastPathComponent().appending(path: ".\(output.lastPathComponent)")
        try value.write(to: temporary, atomically: true, encoding: .utf8)
        if FileManager.default.fileExists(atPath: output.path) {
            _ = try FileManager.default.replaceItemAt(output, withItemAt: temporary)
        } else {
            try FileManager.default.moveItem(at: temporary, to: output)
        }
    }

    private func restore() {
        guard let data = UserDefaults.standard.data(forKey: key) else { return }
        do {
            var stale = false
            let url = try URL(
                resolvingBookmarkData: data,
                options: [.withoutUI],
                relativeTo: nil,
                bookmarkDataIsStale: &stale
            )
            folder = url
            status = url.path
            if stale {
                choose(url)
            }
        } catch {
            status = error.localizedDescription
        }
    }
}
