import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'add_task_state.dart';

class AddTaskCubit extends Cubit<AddTaskState> {
  AddTaskCubit() : super(AddTaskInitial());

  int? edit;

  List toDoList = [];

  int? selectedColorIndex;

  final List<Color> taskColors = [
    Colors.deepPurple.shade300,
    Colors.blue,
    Colors.red.shade300,
    Colors.green,
    Colors.orange,
    Colors.pink,
    Colors.teal,
    Colors.amber,
  ];

  void addTask(String title) {
    if (title.trim().isEmpty) return;

    if (edit != null) {
      toDoList[edit!][0] = title.trim();
      edit = null;
    } else {
      toDoList.add([
        title.trim(),
        false,
        DateFormat('EEEE').format(DateTime.now()),
        DateFormat('dd/MM/yyyy').format(DateTime.now()),
        0,
      ]);
    }

    emit(AddTaskSuccess());

    saveData();
  }

  Future<void> loadTasks() async {
    final prefs = await SharedPreferences.getInstance();

    List<String>? list = prefs.getStringList('todolist');

    if (list != null) {
      toDoList = list.map((task) {
        final parts = task.split('|');

        return [
          parts[0],
          parts[1] == 'true',
          parts[2],
          parts[3],
          int.parse(
            parts.length > 4 ? parts[4] : '0',
          ),
        ];
      }).toList();
    }

    emit(AddTaskSuccess());
  }

  Future<void> saveData() async {
    final pref = await SharedPreferences.getInstance();

    final List<String> list = toDoList
        .map(
          (task) => '${task[0]}|'
              '${task[1]}|'
              '${task[2]}|'
              '${task[3]}|'
              '${task[4]}',
        )
        .toList();

    await pref.setStringList(
      'todolist',
      list,
    );
  }

  Future<void> removeTask(int i) async {
    toDoList.removeAt(i);

    emit(AddTaskSuccess());

    await saveData();
  }

  void editTask(int index) {
    edit = index;
    emit(AddTaskEdit());
  }

  Future<void> changeTaskStatus(
    int index,
    bool value,
  ) async {
    toDoList[index][1] = value;
    emit(AddTaskSuccess());
    await saveData();
  }

  Future<void> changeTaskColor(int taskIndex, int colorIndex) async {
    toDoList[taskIndex][4] = colorIndex;

    emit(AddTaskSuccess());

    await saveData();
  }

  void selectColor(int index) {
    selectedColorIndex = selectedColorIndex == index ? null : index;

    emit(AddTaskSuccess());
  }
}
