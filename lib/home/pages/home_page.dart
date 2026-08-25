import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:lottie/lottie.dart';
import 'package:to_do_task/home/cubit/add_task_cubit.dart';
import 'package:to_do_task/home/widgets/floating_button_widget.dart';

import '../widgets/app_bar_widget.dart';
import '../widgets/snacBar_widget.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AddTaskCubit()..loadTasks(),
      child: const HomePageBody(),
    );
  }
}

class HomePageBody extends StatefulWidget {
  const HomePageBody({super.key});

  @override
  State<HomePageBody> createState() => _HomePageBodyState();
}

class _HomePageBodyState extends State<HomePageBody> {
  final TextEditingController controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void addTask() {
    if (controller.text.trim().isEmpty) {
      scaffoldMess();
      return;
    }
    final cubit = context.read<AddTaskCubit>();
    cubit.addTask(controller.text);
    controller.clear();
    FocusScope.of(context).unfocus();
  }

  void scaffoldMess() {
    ScaffoldMessenger.of(context).showSnackBar(
      snackBarWidget(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AddTaskCubit, AddTaskState>(
      builder: (context, state) {
        final cubit = context.read<AddTaskCubit>();
        return GestureDetector(
          onTap: () {
            FocusScope.of(context).unfocus();
          },
          child: Scaffold(
            appBar: appBarWidget(),
            backgroundColor: Colors.deepPurple,
            body: cubit.toDoList.isEmpty
                ? Center(
                    child: Lottie.asset(
                      'assets/taskmana.json',
                      repeat: false,
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.only(
                      top: 20,
                      right: 20,
                      left: 20,
                    ),
                    child: ListView.builder(
                      itemCount: cubit.toDoList.length,
                      itemBuilder: (context, i) {
                        final task = cubit.toDoList[i];
                        return Container(
                          decoration: BoxDecoration(
                            color: cubit.taskColors[task[4]],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          margin: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                          child: Slidable(
                            endActionPane: ActionPane(
                              motion: const DrawerMotion(),
                              children: [
                                SlidableAction(
                                  onPressed: (c) {
                                    cubit.editTask(i);
                                    controller.text = task[0];
                                  },
                                  backgroundColor: Colors.blue,
                                  foregroundColor: Colors.white,
                                  icon: Icons.create,
                                  label: 'EDIT',
                                ),
                                SlidableAction(
                                  borderRadius: const BorderRadius.only(
                                    topRight: Radius.circular(8),
                                    bottomRight: Radius.circular(8),
                                  ),
                                  onPressed: (c) {
                                    cubit.removeTask(i);
                                  },
                                  backgroundColor: Colors.red,
                                  foregroundColor: Colors.white,
                                  icon: CupertinoIcons.delete,
                                  label: 'Delete',
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (cubit.selectedColorIndex == i)
                                  SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: Row(
                                        children: List.generate(
                                          cubit.taskColors.length,
                                          (index) {
                                            return Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                              ),
                                              child: InkWell(
                                                onTap: () {
                                                  cubit.changeTaskColor(
                                                    i,
                                                    index,
                                                  );
                                                },
                                                child: Container(
                                                  width: 40,
                                                  height: 40,
                                                  decoration: BoxDecoration(
                                                    color:
                                                        cubit.taskColors[index],
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                      color: task[4] == index
                                                          ? Colors.white
                                                          : Colors.transparent,
                                                      width: 3,
                                                    ),
                                                  ),
                                                  child: task[4] == index
                                                      ? const Icon(
                                                          Icons.check,
                                                          color: Colors.white,
                                                        )
                                                      : null,
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                ListTile(
                                  leading: Checkbox(
                                    activeColor: Colors.white,
                                    checkColor: cubit.taskColors[task[4]],
                                    value: task[1],
                                    onChanged: (value) {
                                      cubit.changeTaskStatus(
                                        i,
                                        value ?? false,
                                      );
                                    },
                                    side: const BorderSide(
                                      color: Colors.white,
                                      width: 1.5,
                                    ),
                                  ),
                                  title: Text(
                                    '${task[0]}',
                                    style: TextStyle(
                                      color: task[1]
                                          ? Colors.grey.shade300
                                          : Colors.white,
                                      decoration: task[1]
                                          ? TextDecoration.lineThrough
                                          : TextDecoration.none,
                                      decorationThickness: 2,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${task[3]}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  trailing: IconButton(
                                    padding: EdgeInsets.zero,
                                    onPressed: () {
                                      cubit.selectColor(i);
                                    },
                                    icon: const Icon(
                                      CupertinoIcons.paintbrush,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
            floatingActionButton: FloatingButtonWidget(
              controller: controller,
              onPressed: addTask,
            ),
          ),
        );
      },
    );
  }
}
