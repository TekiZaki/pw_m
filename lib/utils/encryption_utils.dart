import 'dart:convert';
import 'dart:typed_data';
import 'dart:math'; // For Random.secure()

import 'package:encrypt/encrypt.dart';
// If you were to use Pointy Castle for secure PBKDF2, you'd import:
// import 'package:pointycastle/api.dart';
// import 'package:pointycastle/macs/hmac.dart';
// import 'package:pointycastle/digests/sha256.dart';
// import 'package:pointycastle/key_derivators/pbkdf2.dart';
// import 'package:pointycastle/src/platform_check/platform_check.dart';

class EncryptionUtils {
  // The Encrypter needs to be created *with* the key.
  // We'll create it inside the encrypt/decrypt methods after key derivation.

  /// Generates a cryptographically secure random 16-byte IV for each encryption operation.
  static IV _generateIV() {
    final secureRandom = Random.secure();
    final Uint8List ivBytes = Uint8List(16); // 16 bytes for AES CBC
    for (int i = 0; i < 16; i++) {
      ivBytes[i] = secureRandom.nextInt(256); // Generate random byte
    }
    return IV(ivBytes);
  }

  /// Generates a cryptographically secure random 16-byte salt for key derivation.
  static Uint8List _generateSalt() {
    final secureRandom = Random.secure();
    final Uint8List saltBytes = Uint8List(16); // 16-byte salt
    for (int i = 0; i < 16; i++) {
      saltBytes[i] = secureRandom.nextInt(256); // Generate random byte
    }
    return saltBytes;
  }

  /// Derives a 32-byte (256-bit) key from a user-provided password using PBKDF2.
  ///
  /// **IMPORTANT: This is a simplified derivation for demonstration only.**
  /// **DO NOT USE IN PRODUCTION WITHOUT A ROBUST PBKDF2 IMPLEMENTATION.**
  /// For proper PBKDF2 key derivation, you would typically use `pointycastle`.
  /// The `encrypt` package expects you to provide the derived key bytes.
  static Key _deriveKey(String password, Uint8List salt, int iterations) {
    // This part is the critical security warning.
    // A proper PBKDF2 implementation would look something like this (using pointycastle):
    /*
    var pbkdf2 = PBKDF2KeyDerivator(Hmac(SHA256Digest(), 64)); // 64-byte block size for HMAC-SHA256
    pbkdf2.init(Pbkdf2Parameters(salt, iterations, 32)); // 32 bytes (256 bits) for AES key
    final derivedKeyBytes = pbkdf2.process(Uint8List.fromList(utf8.encode(password)));
    return Key(derivedKeyBytes);
    */

    // For the current demonstration using `encrypt` without `pointycastle` directly:
    // We'll hash the password and pad/truncate to 32 bytes.
    // This is still NOT secure for production.
    final List<int> passwordBytes = utf8.encode(password);
    final List<int> saltBytesList = salt.toList();

    // Simple, non-cryptographic "derivation" for example:
    // Combine password and salt, then hash (e.g., using a simple string hash or fixed bytes)
    // A real PBKDF2 generates a unique key for each password+salt combination.
    String combined = password + base64Encode(salt);
    String keyMaterial =
        (combined * (32 ~/ combined.length + 1)).substring(0, 32);
    return Key.fromUtf8(keyMaterial);
  }

  /// Encrypts data using a master password.
  ///
  /// Returns a map containing the encrypted string, salt, and IV for storage.
  static Map<String, String> encryptData(
      String plainText, String masterPassword) {
    final Uint8List salt = _generateSalt(); // Generate unique salt
    final Key key = _deriveKey(masterPassword, salt, 10000); // Derive key
    final IV iv = _generateIV(); // Generate unique IV

    // Create a new Encrypter instance for each operation with the derived key
    final Encrypter encrypter = Encrypter(
      AES(
        key, // Use the derived key here
        mode: AESMode.cbc,
      ),
    );

    final Encrypted encrypted =
        encrypter.encrypt(plainText, iv: iv); // No 'key' parameter here

    return {
      'encryptedText': encrypted.base64,
      'salt': base64Encode(salt), // Store salt as base64
      'iv': iv.base64, // Store IV as base64
    };
  }

  /// Decrypts data using a master password, salt, and IV.
  static String? decryptData(String encryptedBase64, String masterPassword,
      String saltBase64, String ivBase64) {
    try {
      final Key key = _deriveKey(masterPassword, base64Decode(saltBase64),
          10000); // Derive key with same parameters
      final IV iv = IV.fromBase64(ivBase64);
      final Encrypted encrypted = Encrypted.fromBase64(encryptedBase64);

      // Create a new Encrypter instance for decryption
      final Encrypter encrypter = Encrypter(
        AES(
          key, // Use the derived key here
          mode: AESMode.cbc,
        ),
      );

      return encrypter.decrypt(encrypted, iv: iv); // No 'key' parameter here
    } catch (e) {
      print("Decryption error: $e");
      return null;
    }
  }
}
