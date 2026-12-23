/// The rules for a new PIN, the same on every screen that sets one.
///
/// A PIN is a list of ASCII digits, never a `String`: a text cannot be wiped
/// from memory. The vault itself only refuses an empty PIN.
library;

const minPinLength = 4;
const maxPinLength = 8;

const _zero = 0x30;

bool isValidPin(List<int> pin) =>
    pin.length >= minPinLength &&
    pin.length <= maxPinLength &&
    pin.every((unit) => unit >= _zero && unit <= _zero + 9);

/// Whether somebody would try [pin] early. The user is told, and may keep it.
///
/// Easy is a row of digits up or down, where 0 and 9 are neighbours, and a
/// part that fills the PIN by coming again. One digit alone is such a part.
bool isEasyPin(List<int> pin) =>
    pin.isNotEmpty && (_isRow(pin, 1) || _isRow(pin, -1) || _repeats(pin));

bool _isRow(List<int> pin, int step) {
  for (var i = 1; i < pin.length; i++) {
    if ((pin[i] - pin[i - 1] - step) % 10 != 0) return false;
  }
  return true;
}

bool _repeats(List<int> pin) {
  for (var part = 1; part <= pin.length ~/ 2; part++) {
    if (pin.length % part != 0) continue;
    var same = true;
    for (var i = part; i < pin.length; i++) {
      same = same && pin[i] == pin[i - part];
    }
    if (same) return true;
  }
  return false;
}
