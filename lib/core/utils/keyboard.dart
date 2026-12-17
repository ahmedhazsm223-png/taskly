import 'package:flutter/widgets.dart';

/// Closes the keyboard and removes focus from any text field.
///
/// Call it before opening a sheet, dialog or page. Otherwise Flutter gives
/// the focus back to the text field when that sheet closes, and the keyboard
/// pops up again by itself.
void hideKeyboard() => FocusManager.instance.primaryFocus?.unfocus();
