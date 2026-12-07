//
//  AppStrings.swift
//  G1 test
//
//  Centralized UI text for the in-app language toggle. Because the user
//  picks the language inside the app (rather than relying on the device
//  locale), the strings are keyed on `AppLanguage` here instead of using
//  a .strings/String Catalog file.
//

import Foundation

struct AppStrings {
    let language: AppLanguage

    private var isFa: Bool { language == .persian }

    // MARK: Welcome
    var welcomeTitle: String { isFa ? "آزمون تمرینی جی-۱" : "G1 Practice Test" }
    var selectLanguage: String { isFa ? "لطفاً زبان خود را انتخاب کنید" : "Please select your language" }

    // MARK: Menu
    var selectTest: String { isFa ? "یک آزمون را انتخاب کنید" : "Select a Test" }
    var mockTest: String { isFa ? "آزمون آزمایشی" : "Mock Test" }
    var mistakes: String { isFa ? "اشتباهات" : "Mistakes" }

    func testTitle(_ number: Int) -> String {
        isFa ? "تست \(localizedNumber(number))" : "Test \(number)"
    }

    // MARK: Quiz
    var next: String { isFa ? "بعدی" : "Next" }
    var finish: String { isFa ? "پایان" : "Finish" }
    var results: String { isFa ? "نتیجه" : "Results" }
    var tryAgain: String { isFa ? "تلاش دوباره" : "Try Again" }
    var done: String { isFa ? "بستن" : "Done" }

    func progress(_ current: Int, _ total: Int) -> String {
        isFa ? "\(localizedNumber(current)) از \(localizedNumber(total))"
             : "\(current) of \(total)"
    }

    /// Empty-state message for the Mistakes list.
    var noMistakes: String {
        isFa ? "هنوز اشتباهی نداری. آفرین!" : "No mistakes yet. Nice work!"
    }

    var emptyTest: String {
        isFa ? "سؤالی برای این آزمون موجود نیست." : "No questions available for this test."
    }

    /// Encouraging feedback based on the final score.
    func feedback(score: Int, total: Int) -> String {
        guard total > 0 else { return "" }
        let pct = Double(score) / Double(total)
        switch pct {
        case 0.9...:
            return isFa ? "عالی بود!" : "Excellent work!"
        case 0.7..<0.9:
            return isFa ? "آفرین، تقریباً کامل." : "Nice job — almost perfect."
        case 0.5..<0.7:
            return isFa ? "ادامه بده، نزدیکی." : "Keep practicing — you're close."
        default:
            return isFa ? "یک بار دیگر امتحان کن." : "Give it another go!"
        }
    }

    // MARK: Leaving a test
    var exit: String { isFa ? "خروج" : "Exit" }
    var leaveTestTitle: String { isFa ? "آیا می‌خواهید از آزمون خارج شوید؟" : "Leave this test?" }
    var leaveTestMessage: String { isFa ? "پیشرفت این آزمون ذخیره نمی‌شود." : "Your progress in this test will not be saved." }
    var exitAndDiscard: String { isFa ? "خروج و حذف پیشرفت" : "Exit and discard progress" }
    var continueTest: String { isFa ? "ادامه آزمون" : "Continue test" }

    // MARK: Mock exam result
    var mockPassed: String { isFa ? "شما قبول شدید" : "You passed!" }
    var mockFailed: String { isFa ? "نیاز به امتحان مجدد" : "You need to retake the exam" }
    var roadRules: String { isFa ? "قوانین رانندگی" : "Road rules" }
    var roadSigns: String { isFa ? "علائم راهنمایی و رانندگی" : "Road signs" }

    /// e.g. "Road rules: 17 / 20 (need 16)".
    func sectionScore(_ name: String, correct: Int, total: Int, needed: Int) -> String {
        isFa
            ? "\(name): \(localizedNumber(correct)) از \(localizedNumber(total)) (حداقل \(localizedNumber(needed)))"
            : "\(name): \(correct) / \(total) (need \(needed))"
    }

    // MARK: Ads
    var adLabel: String { isFa ? "تبلیغ" : "Ad" }
    var closeAd: String { isFa ? "بستن تبلیغ" : "Close ad" }
    var claimReward: String { isFa ? "دریافت جایزه" : "Claim reward" }

    /// A string in one language, or in both when the screen is bilingual.
    static func both(_ key: KeyPath<AppStrings, String>, for language: AppLanguage?) -> String {
        both(for: language, separator: " · ") { $0[keyPath: key] }
    }

    static func both(for language: AppLanguage?, separator: String,
                     _ make: (AppStrings) -> String) -> String {
        if let language { return make(AppStrings(language: language)) }
        return AppLanguage.allCases
            .map { make(AppStrings(language: $0)) }
            .joined(separator: separator)
    }

    static func adLabel(for language: AppLanguage?) -> String {
        both(\.adLabel, for: language)
    }

    // MARK: Remove Ads
    var removeAds: String { isFa ? "حذف تبلیغات" : "Remove ads" }
    var removeAdsLifetime: String { isFa ? "حذف تبلیغات — مادام‌العمر" : "Remove Ads — Lifetime" }
    var tiredOfAds: String { isFa ? "از تبلیغات خسته شدید؟" : "Tired of ads?" }
    var restorePurchases: String { isFa ? "بازیابی خریدها" : "Restore Purchases" }
    var close: String { isFa ? "بستن" : "Close" }
    var purchaseThanks: String { isFa ? "متشکریم! تبلیغات حذف شد." : "Thank you! Ads are removed." }
    var purchasePending: String { isFa ? "خرید در انتظار تأیید است." : "Your purchase is waiting for approval." }
    var purchaseFailed: String { isFa ? "مشکلی پیش آمد. دوباره تلاش کنید." : "Something went wrong. Please try again." }
    var nothingToRestore: String { isFa ? "خرید قبلی پیدا نشد." : "No earlier purchase was found." }
    var adsOffForNow: String { isFa ? "تبلیغات فعلاً خاموش است." : "Ads are off for now." }

    func removeAdsPitch(price: String?) -> String {
        guard let price else {
            return isFa ? "با یک خرید، تبلیغات برای همیشه حذف می‌شود."
                        : "Remove ads forever with one purchase."
        }
        return isFa ? "حذف همیشگی تبلیغات — \(localizedDigits(price))، فقط یک بار."
                    : "Remove ads forever — \(price), one time."
    }

    func watchAdForAdFree(minutes: Int) -> String {
        isFa ? "یک تبلیغ ببینید و \(localizedNumber(minutes)) دقیقه بدون تبلیغ باشید"
             : "Watch one ad, get \(minutes) minutes ad-free"
    }

    // MARK: Helpers

    /// Converts Western digits to Persian digits for display.
    func localizedNumber(_ value: Int) -> String {
        localizedDigits(String(value))
    }

    /// Same for text that already contains digits, such as a price.
    func localizedDigits(_ text: String) -> String {
        guard isFa else { return text }
        let map: [Character: Character] = [
            "0": "۰", "1": "۱", "2": "۲", "3": "۳", "4": "۴",
            "5": "۵", "6": "۶", "7": "۷", "8": "۸", "9": "۹"
        ]
        return String(text.map { map[$0] ?? $0 })
    }
}
