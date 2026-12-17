import 'package:flutter/material.dart';
import 'package:to_do_task/core/l10n/app_strings.dart';
import 'package:to_do_task/home/models/task_model.dart';

/// Flag color of a priority (none = no flag).
Color priorityColor(TaskPriority p) => switch (p) {
      TaskPriority.high => const Color(0xFFFF453A),
      TaskPriority.medium => const Color(0xFFFF9F0A),
      TaskPriority.low => const Color(0xFF0A84FF),
      TaskPriority.none => const Color(0xFF8E8E93),
    };

/// "High", "Medium", "Low" or "None".
String priorityName(AppStrings tr, TaskPriority p) => switch (p) {
      TaskPriority.high => tr.priorityHigh,
      TaskPriority.medium => tr.priorityMedium,
      TaskPriority.low => tr.priorityLow,
      TaskPriority.none => tr.none,
    };
