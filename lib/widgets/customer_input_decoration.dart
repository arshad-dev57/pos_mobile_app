import 'package:flutter/material.dart';

InputDecoration customerInputDecoration() {
  return InputDecoration(
    filled: true,
    fillColor: const Color(0xfff7faff),
    isDense: true,
    hintStyle: const TextStyle(color: Color(0xff797f95), fontSize: 13.5),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xffdce6f2)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xffdce6f2)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xff146bb5), width: 1.5),
    ),
  );
}
