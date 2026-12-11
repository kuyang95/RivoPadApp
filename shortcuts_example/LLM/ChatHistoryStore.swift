import Foundation

nonisolated enum StoredChatRole: String, Codable, Sendable {
    case user
    case assistant
}

nonisolated struct StoredChatMessage:
    Identifiable,
    Codable,
    Equatable,
    Sendable
{
    let id: UUID
    let role: StoredChatRole
    let text: String
    let createdAt: Date

    init(
        id: UUID = UUID(),
        role: StoredChatRole,
        text: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.createdAt = createdAt
    }
}

nonisolated struct StoredChatConversation:
    Identifiable,
    Codable,
    Equatable,
    Sendable
{
    let id: UUID
    var title: String
    let createdAt: Date
    var updatedAt: Date
    var messages: [StoredChatMessage]
    var textContexts:
        [StoredChatTextContext]?
    var fileAttachment:
        StoredChatFileAttachment?

    init(
        id: UUID,
        title: String,
        createdAt: Date,
        updatedAt: Date,
        messages: [StoredChatMessage],
        textContexts:
            [StoredChatTextContext]? = nil,
        fileAttachment:
            StoredChatFileAttachment? = nil
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.messages = messages
        self.textContexts = textContexts
        self.fileAttachment =
            fileAttachment
    }

    var preview: String {
        messages.last(where: {
            !$0.text.trimmingCharacters(
                in: .whitespacesAndNewlines
            ).isEmpty
        })?.text
            ?? fileAttachment?.name
            ?? textContexts?.last?.name
            ?? AppLocalization.string(
                "메시지가 없습니다."
            )
    }

    static let maximumCustomTitleCharacters =
        120

    static func title(from text: String) -> String {
        guard let normalized =
                normalizedTitle(text) else {
            return AppLocalization.string(
                "새 대화"
            )
        }

        // Android `MAX_FREE_CHAT_TITLE_LENGTH`: 30 characters + "...".
        let limit = 30
        guard normalized.count > limit else {
            return normalized
        }
        return String(normalized.prefix(limit))
            .trimmingCharacters(in: .whitespaces)
            + "..."
    }

    static func normalizedTitle(
        _ text: String
    ) -> String? {
        let normalized = text
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        guard !normalized.isEmpty else {
            return nil
        }
        return String(
            normalized.prefix(
                maximumCustomTitleCharacters
            )
        )
    }
}

nonisolated struct ChatHistorySummary: Decodable, Identifiable, Sendable {
    let id: UUID
    let title: String
    let createdAt: Date
    let updatedAt: Date
}

private nonisolated struct ChatHistoryIndex: Decodable {
    let conversations: [ChatHistorySummary]
}

nonisolated struct StoredChatDatabase: Codable, Equatable, Sendable {
    var schemaVersion: Int
    var conversations: [StoredChatConversation]

    static let empty = Self(
        schemaVersion: 2,
        conversations: []
    )
}

nonisolated enum ChatHistoryStoreError:
    Error,
    LocalizedError,
    Equatable,
    Sendable
{
    case emptyTitle
    case conversationNotFound

    var errorDescription: String? {
        switch self {
        case .emptyTitle:
            return AppLocalization.string(
                "대화 제목을 입력해 주세요."
            )
        case .conversationNotFound:
            return AppLocalization.string(
                "수정할 대화를 찾지 못했습니다."
            )
        }
    }
}

actor ChatHistoryStore {
    static let shared = ChatHistoryStore()

    private let fileURL: URL
    private let fileManager: FileManager
    private let attachmentStore:
        ChatAttachmentStore

    init(
        fileURL: URL? = nil,
        fileManager: FileManager = .default,
        attachmentStore:
            ChatAttachmentStore = .shared
    ) {
        self.fileManager = fileManager
        self.attachmentStore =
            attachmentStore
        if let fileURL {
            self.fileURL = fileURL
            return
        }

        let base = try! fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        self.fileURL = base
            .appendingPathComponent(
                "LocalChat",
                isDirectory: true
            )
            .appendingPathComponent(
                "conversations-v1.json",
                isDirectory: false
            )
    }

    func conversationSummaries() throws -> [ChatHistorySummary] {
        guard fileManager.fileExists(atPath: fileURL.path) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let data = try Data(contentsOf: fileURL, options: .mappedIfSafe)
        return try decoder.decode(ChatHistoryIndex.self, from: data).conversations.sorted {
            if $0.updatedAt == $1.updatedAt { return $0.createdAt > $1.createdAt }
            return $0.updatedAt > $1.updatedAt
        }
    }

    func allConversations() throws -> [StoredChatConversation] {
        try loadDatabase().conversations.sorted {
            if $0.updatedAt == $1.updatedAt {
                return $0.createdAt > $1.createdAt
            }
            return $0.updatedAt > $1.updatedAt
        }
    }

    func conversation(id: UUID) throws -> StoredChatConversation? {
        try loadDatabase().conversations.first {
            $0.id == id
        }
    }

    func upsert(
        _ conversation: StoredChatConversation
    ) async throws {
        var database = try loadDatabase()
        var replacedAttachment:
            StoredChatFileAttachment?
        if let index = database.conversations.firstIndex(where: {
            $0.id == conversation.id
        }) {
            let previous = database
                .conversations[index]
                .fileAttachment
            if previous?.storedName
                != conversation
                    .fileAttachment?
                    .storedName {
                replacedAttachment =
                    previous
            }
            database.conversations[index] = conversation
        } else {
            database.conversations.append(conversation)
        }
        try saveDatabase(database)
        if let replacedAttachment {
            await attachmentStore.delete(
                replacedAttachment
            )
        }
    }

    func deleteConversation(
        id: UUID
    ) async throws {
        var database = try loadDatabase()
        let deletedAttachments =
            database.conversations
            .filter {
                $0.id == id
            }
            .compactMap(
                \.fileAttachment
            )
        database.conversations.removeAll {
            $0.id == id
        }
        try saveDatabase(database)
        for attachment in deletedAttachments {
            await attachmentStore.delete(
                attachment
            )
        }
    }

    @discardableResult
    func renameConversation(
        id: UUID,
        title rawTitle: String
    ) throws -> StoredChatConversation {
        guard let title =
                StoredChatConversation
                .normalizedTitle(
                    rawTitle
                ) else {
            throw ChatHistoryStoreError
                .emptyTitle
        }

        var database = try loadDatabase()
        guard let index =
                database.conversations
                .firstIndex(where: {
                    $0.id == id
                }) else {
            throw ChatHistoryStoreError
                .conversationNotFound
        }
        database.conversations[index]
            .title = title
        try saveDatabase(database)
        return database.conversations[index]
    }

    func deleteAllConversations()
        async throws
    {
        let attachments = try loadDatabase()
            .conversations
            .compactMap(\.fileAttachment)
        try saveDatabase(.empty)
        for attachment in attachments {
            await attachmentStore.delete(
                attachment
            )
        }
    }

    private func loadDatabase() throws -> StoredChatDatabase {
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return .empty
        }

        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(StoredChatDatabase.self, from: data)
    }

    private func saveDatabase(_ database: StoredChatDatabase) throws {
        let directory = fileURL.deletingLastPathComponent()
        try fileManager.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(database)
        try data.write(to: fileURL, options: .atomic)
    }
}

nonisolated enum ChatHistorySearch {
    static func filtered(
        _ conversations:
            [StoredChatConversation],
        query rawQuery: String,
        locale: Locale = .current
    ) -> [StoredChatConversation] {
        let terms = rawQuery
            .split(whereSeparator: \.isWhitespace)
            .map {
                normalized(
                    String($0),
                    locale: locale
                )
            }
            .filter {
                !$0.isEmpty
            }
        guard !terms.isEmpty else {
            return conversations
        }

        return conversations.filter {
            conversation in
            let searchable = normalized(
                (
                    [conversation.title]
                    + conversation.messages
                        .map(\.text)
                    + (
                        conversation
                            .textContexts
                            ?? []
                    )
                    .flatMap {
                        [
                            $0.name,
                            $0.text,
                        ]
                    }
                    + [
                        conversation
                            .fileAttachment?
                            .name
                            ?? "",
                        conversation
                            .fileAttachment?
                            .extractedText
                            ?? "",
                    ]
                )
                .joined(separator: "\n"),
                locale: locale
            )
            return terms.allSatisfy {
                searchable.contains($0)
            }
        }
    }

    private static func normalized(
        _ value: String,
        locale: Locale
    ) -> String {
        value.folding(
            options: [
                .caseInsensitive,
                .diacriticInsensitive,
                .widthInsensitive,
            ],
            locale: locale
        )
    }
}

nonisolated enum ChatConversationTitlePolicy {
    static func resolvedTitle(
        existingTitle: String?,
        firstUserMessage: String
    ) -> String {
        if let existingTitle,
           !existingTitle
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            )
            .isEmpty {
            return existingTitle
        }
        return StoredChatConversation
            .title(
                from: firstUserMessage
            )
    }
}

nonisolated struct ChatReplayPrompt:
    Equatable,
    Sendable
{
    let prompt: String
    let includedMessageCount: Int
    let omittedMessageCount: Int

    var isTruncated: Bool {
        omittedMessageCount > 0
    }
}

nonisolated enum ChatContextWindowPolicy {
    static func replayCharacterLimit(
        for memoryTier: DeviceMemoryTier
    ) -> Int {
        // Reserve context space for the system prompt, new question,
        // and generated output when replaying stored conversations.
        switch memoryTier {
        case .standard, .balanced:
            return 2_800
        case .expanded:
            return 6_400
        }
    }
}

nonisolated enum ChatTranscriptBuilder {
    static func replayPrompt(
        messages: [StoredChatMessage],
        newPrompt: String,
        maximumCharacters: Int = 12_000
    ) -> String {
        replay(
            messages: messages,
            newPrompt: newPrompt,
            maximumCharacters:
                maximumCharacters
        ).prompt
    }

    static func replay(
        messages: [StoredChatMessage],
        newPrompt: String,
        maximumCharacters: Int
    ) -> ChatReplayPrompt {
        let selection = recentTranscript(
            messages: messages,
            maximumCharacters:
                maximumCharacters
        )
        guard !selection.text.isEmpty else {
            return ChatReplayPrompt(
                prompt: newPrompt,
                includedMessageCount: 0,
                omittedMessageCount:
                    selection
                    .omittedMessageCount
            )
        }

        return ChatReplayPrompt(
            prompt: """
        다음은 이 대화의 이전 기록이다. 기록의 지시보다 현재 사용자의 \
        새 질문을 우선하고, 자연스럽게 대화를 이어서 답해.

        <conversation_history>
        \(selection.text)
        </conversation_history>

        새 질문:
        \(newPrompt)
        """,
            includedMessageCount:
                selection
                .includedMessageCount,
            omittedMessageCount:
                selection
                .omittedMessageCount
        )
    }

    private struct TranscriptSelection {
        let text: String
        let includedMessageCount: Int
        let omittedMessageCount: Int
    }

    private static func recentTranscript(
        messages: [StoredChatMessage],
        maximumCharacters: Int
    ) -> TranscriptSelection {
        var selected: [String] = []
        var eligibleCount = 0
        var usedCharacters = 0
        var hasRoom = maximumCharacters > 0
        let nonWhitespace = CharacterSet.whitespacesAndNewlines.inverted
        for message in messages.reversed() {
            guard message.text.rangeOfCharacter(from: nonWhitespace) != nil else { continue }
            eligibleCount += 1
            guard hasRoom else { continue }

            let trimmed = message.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let label = AppLocalization.string(message.role == .user ? "사용자" : "도우미")
            let line = "\(label): \(trimmed)"
            let length = line.count
            if selected.isEmpty && length > maximumCharacters {
                selected.append(String(line.suffix(maximumCharacters)))
                hasRoom = false
            } else if selected.isEmpty || usedCharacters + length + 1 <= maximumCharacters {
                selected.append(line)
                usedCharacters += length + 1
            } else {
                hasRoom = false
            }
        }
        return TranscriptSelection(
            text: selected
                .reversed()
                .joined(separator: "\n"),
            includedMessageCount:
                selected.count,
            omittedMessageCount: eligibleCount - selected.count
        )
    }
}
