import Foundation

struct UserInfo: Decodable, Hashable {
    let name: String
    let email: String
}

struct CompanyInfo: Decodable, Identifiable, Hashable {
    var id: String { slug }
    let slug: String
    let name: String
    let permissions: [String: Bool]

    func can(_ permission: String) -> Bool { permissions[permission] ?? false }
}

struct Me: Decodable {
    let user: UserInfo
    let companies: [CompanyInfo]
}

struct LoginStart: Decodable {
    let challenge: String
    let method: String
    let hint: String
}

struct LoginDone: Decodable {
    let token: String
    let user: UserInfo
    let companies: [CompanyInfo]
}

struct OKResponse: Decodable {
    let ok: Bool
}

struct Option: Decodable, Identifiable, Hashable {
    var id: String { key }
    let key: String
    let label: String
}

struct Category: Decodable, Identifiable, Hashable {
    let id: Int
    let name: String
    let color: String?
}

struct TableInfo: Decodable, Identifiable, Hashable {
    let id: Int
    let name: String
    let seats: Int
    let group: String
}

struct Meta: Decodable {
    let statuses: [Option]
    let sources: [Option]
    let categories: [Category]
    let tables: [TableInfo]
    let defaultDuration: Int
}

struct Reservation: Decodable, Identifiable, Hashable {
    let id: Int
    let code: String
    let name: String
    let email: String?
    let phone: String?
    let date: String
    let time: String
    let duration: Int
    let guests: Int
    let status: String
    let source: String
    let categoryId: Int?
    let category: String?
    let tableIds: [Int]
    let tables: String
    let notes: String
    let internalNote: String
    let lastChange: String
}

struct Totals: Decodable {
    let reservations: Int
    let guests: Int
    let arrived: Int
}

struct DayList: Decodable {
    let date: String
    let label: String
    let totals: Totals
    let reservations: [Reservation]
}

struct ReservationResponse: Decodable {
    let reservation: Reservation
}

struct VoucherMove: Decodable, Hashable {
    let type: String
    let amount: Int
    let at: String
    let by: String
}

struct Voucher: Decodable, Identifiable {
    let id: Int
    let code: String
    let state: String
    let stateLabel: String
    let value: Int
    let balance: Int
    let validUntil: String?
    let moves: [VoucherMove]
}

struct VoucherFind: Decodable {
    let voucher: Voucher
    let validMonths: Int
    let canActivate: Bool
}

struct VoucherResponse: Decodable {
    let voucher: Voucher
}

/// Statussen van reserveringen (zelfde als in het paneel).
enum ResStatus {
    static func label(_ key: String) -> String {
        ["bevestigd": "Bevestigd", "aangekomen": "Aangekomen", "vertrokken": "Vertrokken", "no-show": "No-show", "geannuleerd": "Geannuleerd"][key] ?? key
    }
}

/// Bedragen in centen → "€ 12,50"; datums tussen app en server.
enum Fmt {
    static let euroFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.locale = Locale(identifier: "nl_NL")
        f.currencyCode = "EUR"
        return f
    }()

    static func euro(_ cents: Int) -> String {
        euroFormatter.string(from: NSNumber(value: Double(cents) / 100)) ?? "€ \(cents / 100)"
    }

    /// "12,50" / "12.5" / "€ 12" → 1250; ongeldig → nil
    static func cents(_ text: String) -> Int? {
        let t = text.replacingOccurrences(of: "€", with: "").replacingOccurrences(of: " ", with: "").replacingOccurrences(of: ",", with: ".")
        guard !t.isEmpty, let d = Double(t), d > 0, d < 100000 else { return nil }
        return Int((d * 100).rounded())
    }

    static let apiDate: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Europe/Amsterdam")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static let apiTime: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Europe/Amsterdam")
        f.dateFormat = "HH:mm"
        return f
    }()

    static let dayTitle: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "nl_NL")
        f.timeZone = TimeZone(identifier: "Europe/Amsterdam")
        f.dateFormat = "EEEE d MMMM"
        return f
    }()

    /// "2027-11-27" → "27-11-2027"
    static func dmy(_ ymd: String?) -> String {
        guard let s = ymd, s.count >= 10 else { return "" }
        let p = s.prefix(10).split(separator: "-")
        return p.count == 3 ? "\(p[2])-\(p[1])-\(p[0])" : s
    }
}
