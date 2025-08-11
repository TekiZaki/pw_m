import 'dart:math';

class PasswordUtils {
  static String generatePassword({
    int length = 12,
    bool includeUppercase = true,
    bool includeLowercase = true,
    bool includeNumbers = true,
    bool includeSymbols = true,
  }) {
    String chars = '';
    if (includeUppercase) chars += 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    if (includeLowercase) chars += 'abcdefghijklmnopqrstuvwxyz';
    if (includeNumbers) chars += '0123456789';
    if (includeSymbols)
      chars += '!@#\$%^&*()-_+=[]{}|;:,.<>?'; // Expanded symbols

    if (chars.isEmpty) {
      // Fallback if no character types are selected (should not happen with good UI validation)
      return '';
    }

    final random = Random();
    String password = '';

    // Ensure at least one character from each selected type is included if length allows
    List<Function> charTypeGenerators = [];
    if (includeUppercase) {
      charTypeGenerators
          .add(() => 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'[random.nextInt(26)]);
    }
    if (includeLowercase) {
      charTypeGenerators
          .add(() => 'abcdefghijklmnopqrstuvwxyz'[random.nextInt(26)]);
    }
    if (includeNumbers) {
      charTypeGenerators.add(() => '0123456789'[random.nextInt(10)]);
    }
    if (includeSymbols) {
      charTypeGenerators.add(() => '!@#\$%^&*()-_+=[]{}|;:,.<>?'[
          random.nextInt('!@#\$%^&*()-_+=[]{}|;:,.<>?'.length)]);
    }

    if (charTypeGenerators.isNotEmpty) {
      for (int i = 0; i < length && i < charTypeGenerators.length; i++) {
        password += charTypeGenerators[i]();
      }
    }

    // Fill the remaining length with random characters from the combined set
    for (int i = password.length; i < length; i++) {
      password += chars[random.nextInt(chars.length)];
    }

    // Shuffle the password to ensure randomness
    password = (password.split('')..shuffle()).join();

    return password;
  }

  static String censorPassword(String password) {
    if (password.isEmpty) return '';
    // Mask most of the password, showing only the first two and last two characters
    if (password.length <= 4) return '*' * password.length; // Or '****'
    return password.substring(0, 2) +
        '*' * (password.length - 4) +
        password.substring(password.length - 2);
  }
}
