//
//  RVLog.swift
//  FirstLanding
//
//  Created by meee on 4/8/25.
//

import os
import Foundation

nonisolated enum RVLogger {
    static let subsystem = Bundle.main.bundleIdentifier ?? "com.rivo.pangmo"
    static let network = Logger(subsystem: subsystem, category: "network")
    static let ui = Logger(subsystem: subsystem, category: "ui")
    static let core = Logger(subsystem: subsystem, category: "core")
    
    static func d(_ message: String, category: Logger = RVLogger.core, file : String = #fileID, line : Int = #line, function: String = #function){
        let timestamp = timestampFormatter.string(from: Date())
        let formatted = "\(timestamp) \(file):\(line)\n▶️ \(message)"
        category.log(level: .debug, "\(formatted)")
    }
    
    static func e(_ message: String, category: Logger = RVLogger.core, file : String = #fileID, line : Int = #line, function: String = #function){
        let timestamp = timestampFormatter.string(from: Date())
        let formatted = "\(timestamp) \(file):\(line)\n▶️ \(message)"
        category.log(level: .error, "\(formatted)")
    }
    
    private static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter
    }()
}
