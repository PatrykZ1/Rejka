// letter of location feature (wyróżnik miejsca)
const _p = '[A-PR-Z]';
// letters of vehicle feature (wyróżnik pojazdu)
const _l = '[ACEFGHJKLMNPRSTUVWXY]';
const _n = '[1-9]';
// groups of digits cannot be made of just zeros
const _d2 = r'(?!00)\d{2}';
const _d3 = r'(?!000)\d{3}';
const _d4 = r'(?!0000)\d{4}';
const _d5 = r'(?!00000)\d{5}';

final _formats = [
  // 2 letters + 5 characters
  '$_p{2}($_d5|$_d4$_l|$_d3$_l{2}|$_n$_l$_d3|$_n$_l{2}$_d2)',
  // 2 letters + 4 characters
  '$_p{2}($_d4|$_d3$_l|$_d2$_l$_n|$_l$_d3|$_d2$_l{2}|$_l{2}$_d2)',
  // 3 letters + 4 characters
  '$_p{3}($_l$_d3|$_d2$_l{2}|$_n$_l$_d2|$_n$_l{2}$_n|$_l{2}$_d2|$_l$_d2$_l|$_l$_n$_l{2})',
  // 1 letter + 3 characters - shortened
  '$_p($_d3|$_d2$_l|$_n$_l$_n|$_l$_d2|$_n$_l{2}|$_l{2}$_n|$_l$_n$_l)',
  // historic (zabytkowy)
  '$_p{2}($_d2$_l|$_d3)',
  '$_p{3}($_n$_l|$_d2|$_l$_n)',
  // temporary: letter + digit + 4 digits or 3 digits and letter
  '$_p\\d($_d4|$_d3$_l)',
  // individual: letter + digit + 3-5 characters, of which max 2 last are digits
  '$_p\\d($_p{3,5}|$_p{2,4}\\d|$_p{1,3}\\d\\d)',
];

final _registrationRegex = RegExp('^(?:${_formats.join('|')})\$');

bool isValidRegistration(String registration) =>
    _registrationRegex.hasMatch(registration);
