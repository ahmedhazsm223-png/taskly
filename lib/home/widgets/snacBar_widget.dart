import 'package:flutter/material.dart';

SnackBar snackBarWidget() {
  return SnackBar(
    duration: const Duration(seconds: 2),
    behavior: SnackBarBehavior.floating,
    shape: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(
        color: Colors.transparent,
      ),
    ),
    showCloseIcon: true,
    backgroundColor: Colors.grey.withOpacity(.2),
    margin: const EdgeInsets.symmetric(
      vertical: 12,
      horizontal: 80,
    ),
    content: const Text(
      'Add a task first !',
      style: TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 17,
      ),
    ),
  );
}
