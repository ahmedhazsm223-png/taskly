import 'package:flutter/material.dart';

PreferredSize appBarWidget() {
  return PreferredSize(
    preferredSize: const Size.fromHeight(60),
    child: ClipRRect(
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(25),
        bottomRight: Radius.circular(25),
      ),
      child: AppBar(
        centerTitle: true,
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                colors: [Colors.deepPurple, Colors.purple, Colors.deepPurple],
              ).createShader(bounds),
              child: const Text(
                'MY TASK',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: Colors.white, // Required but overridden by shader
                  letterSpacing: 2,
                ),
              ),
            ),
            const SizedBox(
              width: 3,
            ),
            Icon(
              Icons.task_alt,
              color: Colors.purple.shade900,
              size: 40,
            ),
          ],
        ),
        backgroundColor: Colors.deepPurple.shade300,
      ),
    ),
  );
}
