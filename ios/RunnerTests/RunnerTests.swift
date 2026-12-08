import Flutter
import UIKit
import XCTest

@testable import Runner

class RunnerTests: XCTestCase {

  func testExample() {
    // If you add code to the Runner application, consider adding tests here.
    // See https://developer.apple.com/documentation/xctest for more information about using XCTest.
  }

}

final class BackupCryptoTests: XCTestCase {
  private let context = Data("header".utf8)
  private let plain = Data("Sam Tāne, 2022-01-01".utf8)

  private func hex(_ data: Data?) -> String? { data?.map { String(format: "%02x", $0) }.joined() }

  /// Expected value computed independently with Python's hashlib.pbkdf2_hmac.
  func testKeyDerivationMatchesPBKDF2SHA256() {
    let key = BackupCrypto.deriveKey(passphrase: "correct horse", salt: Data("0123456789abcdef".utf8), iterations: 600_000)
    XCTAssertEqual(hex(key), "91828083f760ed60bb550e24f3e89aa29bbcb27c4219d034c4c4f03c2e6db9d9")
  }

  func testRoundTripAndFreshSaltAndNonce() throws {
    let a = try XCTUnwrap(BackupCrypto.seal(plain, passphrase: "correct horse", iterations: 600_000, context: context))
    let b = try XCTUnwrap(BackupCrypto.seal(plain, passphrase: "correct horse", iterations: 600_000, context: context))
    XCTAssertEqual(a.salt.count, 16)
    XCTAssertEqual(a.nonce.count, 12)
    XCTAssertEqual(a.data.count, plain.count + 16)
    XCTAssertNotEqual(a.salt, b.salt)
    XCTAssertNotEqual(a.nonce, b.nonce)
    XCTAssertNil(a.data.range(of: Data("2022".utf8)))
    XCTAssertEqual(BackupCrypto.open(a, passphrase: "correct horse", iterations: 600_000, context: context), plain)
  }

  func testWrongPassphraseOrAnyAlterationDoesNotOpen() throws {
    let good = try XCTUnwrap(BackupCrypto.seal(plain, passphrase: "correct horse", iterations: 600_000, context: context))
    func flipped(_ d: Data) -> Data {
      var copy = Data(d)
      copy[copy.startIndex] ^= 1
      return copy
    }
    func open(_ s: BackupCrypto.Sealed, _ pass: String = "correct horse", _ ctx: Data? = nil) -> Data? {
      BackupCrypto.open(s, passphrase: pass, iterations: 600_000, context: ctx ?? context)
    }
    XCTAssertNil(open(good, "wrong horse"))
    XCTAssertNil(open(good, "correct horse", Data("other".utf8)))
    XCTAssertNil(open(.init(salt: flipped(good.salt), nonce: good.nonce, data: good.data)))
    XCTAssertNil(open(.init(salt: good.salt, nonce: flipped(good.nonce), data: good.data)))
    XCTAssertNil(open(.init(salt: good.salt, nonce: good.nonce, data: flipped(good.data))))
    XCTAssertNil(open(.init(salt: good.salt, nonce: good.nonce, data: Data(good.data.dropLast()))))
    XCTAssertNil(open(.init(salt: good.salt, nonce: good.nonce, data: Data())))
  }

  func testComposedAndDecomposedAccentsGiveTheSameKey() {
    let salt = Data("0123456789abcdef".utf8)
    XCTAssertEqual(BackupCrypto.deriveKey(passphrase: "T\u{0101}ne pass", salt: salt, iterations: 1000),
                   BackupCrypto.deriveKey(passphrase: "Ta\u{0304}ne pass", salt: salt, iterations: 1000))
  }
}
