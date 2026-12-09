import CommonCrypto
import CryptoKit
import Foundation

/// Encryption of backup files: PBKDF2-SHA256 turns the passphrase into a 256-bit key, AES-256-GCM encrypts and
/// authenticates. Only Apple's own libraries are used. Nothing here stores the passphrase or the key.
enum BackupCrypto {
  struct Sealed {
    let salt: Data
    let nonce: Data
    /// Ciphertext followed by the 16-byte tag.
    let data: Data
  }

  private static let tagLength = 16

  static func deriveKey(passphrase: String, salt: Data, iterations: Int) -> Data? {
    // The same characters typed on another keyboard must give the same bytes.
    let password = Array(passphrase.precomposedStringWithCanonicalMapping.utf8).map { CChar(bitPattern: $0) }
    guard !password.isEmpty, !salt.isEmpty, iterations > 0, iterations <= Int(UInt32.max) else { return nil }
    var key = [UInt8](repeating: 0, count: 32)
    let status = salt.withUnsafeBytes { saltBytes in
      CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), password, password.count,
                           saltBytes.bindMemory(to: UInt8.self).baseAddress, salt.count,
                           CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), UInt32(iterations), &key, key.count)
    }
    return status == kCCSuccess ? Data(key) : nil
  }

  static func seal(_ plaintext: Data, passphrase: String, iterations: Int, context: Data) -> Sealed? {
    var salt = [UInt8](repeating: 0, count: 16)
    guard SecRandomCopyBytes(kSecRandomDefault, salt.count, &salt) == errSecSuccess,
          let key = deriveKey(passphrase: passphrase, salt: Data(salt), iterations: iterations),
          let box = try? AES.GCM.seal(plaintext, using: SymmetricKey(data: key), authenticating: context) else { return nil }
    return Sealed(salt: Data(salt), nonce: box.nonce.withUnsafeBytes { Data($0) }, data: box.ciphertext + box.tag)
  }

  /// Nil for a wrong passphrase or any altered byte; GCM cannot tell the two apart.
  static func open(_ sealed: Sealed, passphrase: String, iterations: Int, context: Data) -> Data? {
    guard sealed.data.count >= tagLength,
          let key = deriveKey(passphrase: passphrase, salt: sealed.salt, iterations: iterations),
          let nonce = try? AES.GCM.Nonce(data: sealed.nonce),
          let box = try? AES.GCM.SealedBox(nonce: nonce, ciphertext: sealed.data.dropLast(tagLength),
                                           tag: sealed.data.suffix(tagLength)) else { return nil }
    return try? AES.GCM.open(box, using: SymmetricKey(data: key), authenticating: context)
  }
}
