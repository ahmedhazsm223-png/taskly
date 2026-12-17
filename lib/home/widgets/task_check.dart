import 'package:flutter/material.dart';

/// Round animated check: the circle fills and the tick pops in.
class TaskCheck extends StatelessWidget {
  const TaskCheck({
    super.key,
    required this.value,
    required this.color,
    required this.checkColor,
    required this.onChanged,
  });

  final bool value;
  final Color color;
  final Color checkColor;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: value ? color : Colors.transparent,
              border: Border.all(color: color, width: 1.8),
            ),
            child: AnimatedScale(
              scale: value ? 1 : 0,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutBack,
              child: Icon(Icons.check_rounded, size: 17, color: checkColor),
            ),
          ),
        ),
      ),
    );
  }
}
