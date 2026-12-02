import Foundation

/// Accumulates network chunks up to the caller's limit. The media sessions use serial delegate queues.
nonisolated final class MediaHTTPBody: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let limit: Int
    private let allowPrefix: Bool
    private let bodyTimeout: Duration?
    private let accepts: @Sendable (HTTPURLResponse) -> Bool
    private var deadline: ContinuousClock.Instant?
    private var body = Data()
    private var continuation: AsyncThrowingStream<Data, Error>.Continuation?

    private init(limit: Int, allowPrefix: Bool, bodyTimeout: Duration?, accepts: @escaping @Sendable (HTTPURLResponse) -> Bool,
                 continuation: AsyncThrowingStream<Data, Error>.Continuation) {
        self.limit = limit
        self.allowPrefix = allowPrefix
        self.bodyTimeout = bodyTimeout
        self.accepts = accepts
        self.continuation = continuation
    }

    static func read(_ request: URLRequest, session: URLSession = .shared, limit: Int, allowPrefix: Bool = false,
                     bodyTimeout: Duration? = nil, accepts: @escaping @Sendable (HTTPURLResponse) -> Bool) async throws -> Data {
        try Task.checkCancellation()
        let (stream, continuation) = AsyncThrowingStream<Data, Error>.makeStream()
        let task = session.dataTask(with: request)
        task.delegate = MediaHTTPBody(limit: limit, allowPrefix: allowPrefix, bodyTimeout: bodyTimeout,
                                      accepts: accepts, continuation: continuation)
        task.resume()
        defer { task.cancel() }
        var iterator = stream.makeAsyncIterator()
        guard let body = try await iterator.next() else { throw CancellationError() }
        try Task.checkCancellation()
        return body
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping @Sendable (URLSession.ResponseDisposition) -> Void) {
        guard let http = response as? HTTPURLResponse, accepts(http) else {
            finish(URLError(.badServerResponse))
            completionHandler(.cancel)
            return
        }
        deadline = bodyTimeout.map { ContinuousClock.now.advanced(by: $0) }
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard continuation != nil else { return }
        if let deadline, ContinuousClock.now >= deadline {
            finish(URLError(.timedOut))
            dataTask.cancel()
            return
        }
        let remaining = limit - body.count
        if data.count <= remaining {
            body.append(data)
        } else {
            if allowPrefix { body.append(data.prefix(remaining)) }
            finish(allowPrefix ? nil : URLError(.dataLengthExceedsMaximum))
            dataTask.cancel()
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        finish(error)
    }

    private func finish(_ error: Error?) {
        guard let continuation else { return }
        self.continuation = nil
        if let error { continuation.finish(throwing: error) }
        else {
            continuation.yield(body)
            continuation.finish()
        }
    }
}
