import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class FloatingButtonWidget extends StatelessWidget {
  const FloatingButtonWidget({
    super.key,
    required this.controller,
    required this.onPressed,
  });

  final TextEditingController controller;
  final void Function()? onPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 15.0, left: 30),
            child: TextField(
              style: const TextStyle(color: Colors.white),
              controller: controller,
              decoration: InputDecoration(
                hintText: 'Add new task...',
                hintStyle: TextStyle(color: Colors.grey.shade300),
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
                filled: true,
                fillColor: Colors.deepPurple.shade300,
                focusedBorder: OutlineInputBorder(
                  borderSide: const BorderSide(color: Colors.white, width: 1),
                  borderRadius: BorderRadius.circular(15),
                ),
                enabledBorder: OutlineInputBorder(
                  borderSide: const BorderSide(color: Colors.white, width: 1),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ),
        ),
        FloatingActionButton(
          shape: const StadiumBorder(side: BorderSide(color: Colors.white)),
          backgroundColor: Colors.deepPurple.shade300,
          onPressed: onPressed,
          child: const Icon(
            CupertinoIcons.add,
            weight: 12,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}
