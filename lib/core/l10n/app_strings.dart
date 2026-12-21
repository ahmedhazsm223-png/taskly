import 'package:to_do_task/home/models/task_model.dart';
import 'package:to_do_task/home/models/task_category.dart';
import 'package:flutter/widgets.dart';
import 'package:to_do_task/core/holidays/holidays.dart';

/// All app text in English and Arabic. Use `context.tr.someText`.
class AppStrings {
  const AppStrings(this.isAr);

  final bool isAr;

  static const supportedLocales = [Locale('en'), Locale('ar')];

  String _t(String en, String ar) => isAr ? ar : en;

  // Header
  String get planA => _t('Plan ', 'خطّط ');
  String get planB => _t('More.\n', 'أكثر.\n');
  String get forgetA => _t('Forget ', 'لا تنسَ ');
  String get forgetB => _t('Nothing.', 'شيئًا.');
  String streakDays(int n) => _t('$n day streak', 'سلسلة $n يوم');

  // Progress
  String get yourProgress => _t('Your progress', 'تقدّمك');
  String get allTasksCompleted => _t('All tasks completed', 'أنجزت كل المهام');
  String tasksOf(int n) => _t(' / $n tasks', ' / $n مهام');
  String get doneBadge => _t('🎉 Done', '🎉 تم');

  // Filters
  String get all => _t('All', 'الكل');
  String get active => _t('Active', 'النشطة');
  String get done => _t('Done', 'المنجزة');
  String get clearCompleted => _t('Clear completed', 'حذف المنجزة');
  String get searchHint => _t('Search tasks...', 'ابحث في المهام...');
  String get noResults => _t('No tasks found', 'لا توجد مهام');
  String get emptyTitle => _t('All clear ✨', 'كل شيء مُنجز ✨');
  String get emptyBody => _t(
      'Nothing left on your list.\nAdd a new task below to get started.',
      'قائمتك فارغة الآن.\nأضف مهمة جديدة من الأسفل للبدء.');
  String get noResultsTitle => _t('Nothing here', 'لا شيء هنا');
  String get noResultsBody => _t('No tasks match this filter or search.',
      'لا توجد مهام تطابق هذا الفلتر أو البحث.');
  String get noTasks => _t(
      'No tasks yet. Add your first one!', 'لا توجد مهام بعد. أضف أول مهمة!');

  // Input
  String get inputHint => _t('Tap here to add a task...', 'اكتب مهمة جديدة...');
  String get add => _t('Add', 'إضافة');

  // Card
  String get edit => _t('Edit', 'تعديل');
  String get delete => _t('Delete', 'حذف');
  String get cancel => _t('Cancel', 'إلغاء');
  String get completed => _t('Completed', 'منجزة');
  String get overdue => _t('Overdue', 'متأخرة');
  String get today => _t('Today', 'اليوم');
  String get tomorrow => _t('Tomorrow', 'غدًا');
  String get yesterday => _t('Yesterday', 'أمس');
  String get dragHint =>
      _t('Long-press a task to reorder', 'اضغط مطولاً على مهمة لترتيبها');

  // Undo
  String get taskDeleted => _t('Task deleted', 'تم حذف المهمة');
  String tasksCleared(int n) =>
      _t('$n completed tasks cleared', 'تم حذف $n مهام منجزة');
  String get undo => _t('Undo', 'تراجع');

  // Editor
  String get newTask => _t('New task', 'مهمة جديدة');
  String get editTask => _t('Edit task', 'تعديل المهمة');
  String get titleHint => _t('What do you need to do?', 'ماذا تريد أن تفعل؟');
  String get category => _t('Category', 'التصنيف');
  String get none => _t('None', 'بدون');
  String get dueDate => _t('Due date & reminder', 'الموعد والتذكير');
  String get pickDate => _t('Pick date & time', 'اختر التاريخ والوقت');
  String get reminderNote => _t(
      "You'll get a notification at this time.", 'سيصلك إشعار في هذا الوقت.');
  String get save => _t('Save', 'حفظ');
  String get repeatToday =>
      _t('Repeat the reminder today', 'كرّر التذكير اليوم');
  String get off => _t('Off', 'إيقاف');
  String interval(int minutes) => minutes < 60
      ? _t('$minutes min', '$minutes د')
      : _t('${minutes ~/ 60} h', '${minutes ~/ 60} س');
  String every(int minutes) =>
      _t('every ${interval(minutes)}', 'كل ${interval(minutes)}');
  String remindersToday(int n, String first, String last) => n == 1
      ? _t('🔔 One reminder at $first', '🔔 تذكير واحد الساعة $first')
      : _t('🔔 $n reminders: $first → $last, stops when done',
          '🔔 $n تذكيرات: من $first إلى $last، وتتوقف عند الإنجاز');

  String categoryName(String id) => switch (id) {
        'work' => _t('Work', 'عمل'),
        'home' => _t('Home', 'المنزل'),
        'study' => _t('Study', 'دراسة'),
        'personal' => _t('Personal', 'شخصي'),
        'shopping' => _t('Shopping', 'تسوّق'),
        'health' => _t('Health', 'صحة'),
        _ => TaskCategory.byId(id)?.name ?? id,
      };

  // Celebration
  String get allDoneTitle => _t('All Done!', 'أحسنت!');
  String get allDoneBody => _t(
      'You completed every task.\nTake a moment to celebrate 🎉',
      'أنجزت كل المهام.\nخذ لحظة للاحتفال 🎉');
  String get awesome => _t('Awesome', 'رائع');

  // Settings
  String get settings => _t('Settings', 'الإعدادات');
  String get theme => _t('Theme', 'المظهر');
  String get system => _t('System', 'النظام');
  String get light => _t('Light', 'فاتح');
  String get dark => _t('Dark', 'داكن');
  String get language => _t('Language', 'اللغة');

  // Stats
  String get statistics => _t('Statistics', 'الإحصائيات');
  String get currentStreak => _t('Current streak', 'السلسلة الحالية');
  String get bestStreak => _t('Best streak', 'أفضل سلسلة');
  String days(int n) => _t(n == 1 ? '1 day' : '$n days', '$n يوم');
  String get completedTotal => _t('Completed', 'منجزة');
  String get openNow => _t('Open', 'متبقية');
  String get completionRate => _t('Done rate', 'نسبة الإنجاز');
  String get last7Days => _t('Last 7 days', 'آخر 7 أيام');
  String get byCategory => _t('By category', 'حسب التصنيف');
  String get uncategorized => _t('No category', 'بدون تصنيف');
  String get streakHint => _t(
      'Complete at least one task every day to grow your streak.',
      'أنجز مهمة واحدة على الأقل كل يوم لتكبر سلسلتك.');

  // Notification
  String get reminder => _t('Reminder', 'تذكير');

  // Daily tasks
  String get repeatTask => _t('Repeat', 'التكرار');
  String get once => _t('Once', 'مرة واحدة');
  String get everyDay => _t('Every day', 'كل يوم');
  String get everyDayHint => _t(
      'Starts fresh every morning. The reminder rings every day.',
      'تبدأ من جديد كل صباح، والتذكير يرنّ كل يوم.');
  String get everyDayNeedsTime => _t(
      'Pick a time below to get a reminder every day.',
      'اختر وقتًا بالأسفل ليصلك تذكير كل يوم.');

  // Calendar
  String get calendar => _t('Calendar', 'التقويم');
  String get noTasksThisDay =>
      _t('No tasks on this day', 'لا توجد مهام في هذا اليوم');
  String get addForThisDay =>
      _t('Add a task for this day', 'أضف مهمة لهذا اليوم');
  String tasksCount(int n) => _t(n == 1 ? '1 task' : '$n tasks', '$n مهام');
  String monthSummary(int total, int done) => _t(
      '${total == 1 ? '1 task' : '$total tasks'} · $done done',
      '$total مهام · $done منجزة');
  String get showWeek => _t('Show week', 'عرض الأسبوع');
  String get showMonth => _t('Show month', 'عرض الشهر');

  // Home screen widget
  String get widgetTitle => _t('Today', 'اليوم');
  String widgetLeft(int n) => _t('$n left', 'متبقّي $n');
  String get widgetAllDone =>
      _t('All done for today 🎉', 'أنجزت كل مهام اليوم 🎉');
  String widgetMore(int n) => _t('+$n more', '+$n أخرى');
  String get widgetUpcoming => _t('Upcoming', 'القادم');
  String get widgetTomorrow => _t('Tomorrow', 'غدًا');
  String widgetProgress(int done, int total) =>
      _t('$done of $total done', 'أنجزت $done من $total');

  // Details + checklist
  String get details => _t('Details', 'التفاصيل');
  String get notesHint => _t('Add notes…', 'أضف ملاحظات…');
  String get checklist => _t('Checklist', 'قائمة الخطوات');
  String get addStep => _t('Add a step', 'أضف خطوة');

  // Daily task: done for today, or stop repeating
  String get dailyDoneTitle => _t('Nice work! 🎉', 'أحسنت! 🎉');
  String get dailyDoneQuestion => _t(
      'This task repeats every day. What do you want?',
      'هذه المهمة تتكرر كل يوم. ماذا تريد؟');
  String get doneToday => _t('Done for today', 'تمت لليوم');
  String get dailyTickToday => _t('A daily task can be ticked only on today',
      'المهمة اليومية تُنجز في يومها فقط (اليوم)');
  String get or => _t('or', 'أو');
  String doneTodayBody(String? time) => time == null
      ? _t('It comes back fresh tomorrow', 'تعود من جديد غدًا')
      : _t('It comes back tomorrow at $time', 'تعود غدًا الساعة $time');
  String get stopEveryDay => _t('Finish for good', 'إنهاء نهائيًا');
  String get stopEveryDayBody => _t(
      'Stop repeating every day. No more reminders.',
      'إيقاف التكرار اليومي وإيقاف التذكيرات');

  // Checklist step reminder
  String get stepReminder => _t('Step reminder', 'تذكير الخطوة');

  // Snooze, postpone, overdue, remind before
  String get snooze15 => _t('15 min', '15 د');
  String get overdueTitle => _t('Still not done', 'لم تُنجز بعد');
  String get postpone => _t('Postpone', 'تأجيل');
  String get postponeTitle => _t('Postpone to…', 'تأجيل إلى…');
  String get in15m => _t('In 15 min', 'بعد 15 دقيقة');
  String get in30m => _t('In 30 min', 'بعد 30 دقيقة');
  String get in1h => _t('In 1 hour', 'بعد ساعة');
  String get tomorrowSameTime => _t('Tomorrow', 'غدًا');
  String postponedTo(String when) => _t('Moved to $when', 'نُقلت إلى $when');
  String remindIn(int minutes) => minutes >= 1440
      ? _t('tomorrow', 'غدًا')
      : minutes >= 60
          ? _t('in ${minutes ~/ 60} h', 'بعد ${minutes ~/ 60} س')
          : _t('in $minutes min', 'بعد $minutes د');
  String get remindMe => _t('Remind me', 'ذكّرني');
  String get atTime => _t('On time', 'في الموعد');
  String get before10m => _t('10 min before', 'قبل 10 د');
  String get before1h => _t('1 hour before', 'قبل ساعة');
  String get before1d => _t('1 day before', 'قبل يوم');
  String get suggested => _t('Suggested', 'مقترح');

  // Flexible repeat
  String get repeatDaily => _t('Daily', 'يوميًا');
  String get repeatWeekly => _t('Weekly', 'أسبوعيًا');
  String get repeatMonthly => _t('Monthly', 'شهريًا');
  String monthlyOn(int day) =>
      _t('Every month on day $day', 'كل شهر في يوم $day');
  String get pickDays => _t('On these days', 'في هذه الأيام');

  // History, archive, trash
  String get history => _t('History', 'السجل');
  String eventName(String kind) => switch (kind) {
        'created' => _t('Created', 'أُنشئت'),
        'edited' => _t('Edited', 'عُدّلت'),
        'postponed' => _t('Postponed', 'أُجّلت'),
        'completed' => _t('Completed', 'أُنجزت'),
        'reopened' => _t('Marked not done', 'أُعيد فتحها'),
        'archived' => _t('Archived', 'أُرشفت'),
        'focused' => _t('Focus session', 'جلسة تركيز'),
        _ => _t('Restored', 'استُعيدت'),
      };
  String get archive => _t('Archive', 'أرشفة');
  String get archiveTitle => _t('Archive & trash', 'الأرشيف والمحذوفات');
  String get archivedTab => _t('Archived', 'المؤرشفة');
  String get trashTab => _t('Recently deleted', 'المحذوفة مؤخرًا');
  String get taskArchived => _t('Task archived', 'تمت أرشفة المهمة');
  String get restore => _t('Restore', 'استعادة');
  String get deleteForever => _t('Delete forever', 'حذف نهائي');
  String get emptyTrash => _t('Empty', 'إفراغ');
  String get noArchived => _t('Nothing archived', 'لا شيء في الأرشيف');
  String get noArchivedBody => _t('Swipe a task, tap More, then Archive',
      'اسحب مهمة واضغط المزيد ثم أرشفة');
  String get noTrash => _t('Trash is empty', 'سلة المحذوفات فارغة');
  String get noTrashBody => _t('Deleted tasks stay here for 30 days',
      'تبقى المهام المحذوفة هنا 30 يومًا');
  String daysLeft(int n) => _t('$n days left', 'متبقّي $n يوم');
  String get more => _t('More', 'المزيد');
  String get taskRestored => _t('Task restored', 'تمت استعادة المهمة');

  String get addToCalendar =>
      _t('Add to phone calendar', 'إضافة إلى تقويم الهاتف');

  // Focus tracking, daily goal, daily review
  String focusToday(int sessions, int minutes) => _t(
      'Today: $sessions ${sessions == 1 ? 'session' : 'sessions'} · $minutes min',
      'اليوم: $sessions جلسة · $minutes د');
  String get focusMinutes => _t('Focus', 'تركيز');
  String get dailyGoal => _t('Daily goal', 'هدف اليوم');
  String get dailyGoalHint => _t(
      'How many tasks do you want to finish each day?',
      'كم مهمة تريد أن تنجز كل يوم؟');
  String goalProgress(int done, int goal) =>
      _t('Daily goal · $done of $goal', 'هدف اليوم · $done من $goal');
  String get goalReached => _t('Goal reached! 🎉', 'حققت هدفك! 🎉');
  String get goalOff => _t('No goal', 'بدون هدف');
  String goalTasks(int n) => _t('$n tasks a day', '$n مهام يوميًا');
  String get dailyReview => _t('Daily review', 'مراجعة اليوم');
  String get reviewYourDay => _t('Review your day', 'راجع يومك');
  String get reviewYourDayBody =>
      _t('See what you did and plan tomorrow', 'شاهد ما أنجزته وخطط للغد');
  String get doneTodaySection => _t('Done today', 'أُنجزت اليوم');
  String get stillOpen => _t('Still open', 'لم تُنجز بعد');
  String get overdueSection => _t('Overdue', 'متأخرة');
  String get moveToTomorrow => _t('Move to tomorrow', 'انقل للغد');
  String movedToTomorrow(int n) =>
      _t('$n moved to tomorrow', 'نُقلت $n إلى الغد');
  String get moveAllToTomorrow =>
      _t('Move unfinished to tomorrow', 'انقل غير المنجز للغد');
  String get reviewAllClear => _t(
      'Nothing left today. Great day! 🌙', 'لا شيء متبقٍ اليوم. يوم رائع! 🌙');
  String get tasksDone => _t('Tasks done', 'مهام أُنجزت');
  String get focusTime => _t('Focus time', 'وقت التركيز');
  String get goal => _t('Goal', 'الهدف');
  String minutesShort(int m) => _t('$m min', '$m د');

  String get pickFromContacts =>
      _t('Choose from contacts', 'اختر من جهات الاتصال');

  // App lock
  String get lockSheetTitle => _t('App lock', 'قفل التطبيق');
  String get lockSheetSubtitle =>
      _t('Keep your tasks private', 'حافظ على خصوصية مهامك');
  String get lockExplain => _t(
      'Taskly will ask for a 4-digit PIN (or your fingerprint) when you open it.',
      'سيطلب Taskly رمزًا من 4 أرقام (أو بصمتك) عند فتحه.');
  String get lockTurnOn => _t('Turn on App lock', 'تفعيل قفل التطبيق');
  String get lockTurnOff => _t('Turn off App lock', 'إيقاف قفل التطبيق');
  String get lockChangePin => _t('Change PIN', 'تغيير الرمز');
  String get lockUseFingerprint => _t('Use fingerprint', 'استخدام البصمة');
  String get lockTitle => _t('Taskly is locked', 'Taskly مقفل');
  String get lockEnterPin => _t('Enter your PIN', 'أدخل الرمز');
  String get lockNewPin => _t('Choose a PIN', 'اختر رمزًا');
  String get lockNewPinHint =>
      _t('4 numbers you will remember', '4 أرقام تتذكرها');
  String get lockConfirmPin => _t('Enter it again', 'أدخله مرة أخرى');
  String get lockConfirmHint => _t('To make sure', 'للتأكد');
  String get lockWrong => _t('Wrong PIN, try again', 'رمز خاطئ، حاول مرة أخرى');
  String lockWait(int s) =>
      _t('Too many tries. Wait $s s', 'محاولات كثيرة. انتظر $s ث');
  String get lockReason => _t('Unlock Taskly', 'افتح Taskly');
  String get lockDelete => _t('Delete', 'حذف');
  String get lockShowPin => _t('Show PIN', 'إظهار الرمز');
  String get lockHidePin => _t('Hide PIN', 'إخفاء الرمز');
  String lockDigits(int n, int of) => _t('$n of $of digits', '$n من $of أرقام');
  String get lockOnDone => _t('App lock is on', 'تم تفعيل القفل');
  String get lockOffDone => _t('App lock is off', 'تم إيقاف القفل');
  String get lockPinChanged => _t('PIN changed', 'تم تغيير الرمز');
  String get lockNote => _t(
      'Taskly locks when you leave it for 30 seconds. The home screen widget still shows your tasks.',
      'يُقفل Taskly إذا تركته 30 ثانية. أداة الشاشة الرئيسية ما زالت تعرض مهامك.');

  // App icon
  String get iconTitle => _t('App icon', 'أيقونة التطبيق');
  String get iconSubtitle =>
      _t('Pick a color for your home screen', 'اختر لونًا لشاشتك الرئيسية');
  String iconName(String id) => switch (id) {
        'ocean' => _t('Ocean', 'محيط'),
        'violet' => _t('Violet', 'بنفسجي'),
        'sunset' => _t('Sunset', 'غروب'),
        'forest' => _t('Forest', 'غابة'),
        _ => _t('Classic', 'كلاسيكي'),
      };
  String get iconNote => _t('The home screen may take a few seconds to update.',
      'قد تحتاج الشاشة الرئيسية ثوانيَ قليلة لتتحدث.');
  String get iconChanged => _t(
      'Done! Look at your home screen in a few seconds.',
      'تم! انظر إلى شاشتك الرئيسية بعد ثوانٍ.');

  // Text size
  String get textSizeTitle => _t('Text size', 'حجم الخط');
  String get textSizeSubtitle =>
      _t('Make Taskly easier to read', 'اجعل Taskly أسهل للقراءة');
  String get textSmall => _t('Small', 'صغير');
  String get textDefault => _t('Default', 'عادي');
  String get textLarge => _t('Large', 'كبير');
  String get textHuge => _t('Larger', 'أكبر');
  String get textPreviewTitle => _t('Buy fresh bread', 'شراء خبز طازج');
  String get textPreviewBody => _t('Today · 6:30 PM', 'اليوم · 6:30 م');
  String get textSizeNote => _t(
      'Works together with your phone\'s font size.', 'يعمل مع حجم خط هاتفك.');

  // Backup & export
  String get backupTitle => _t('Backup & export', 'نسخ احتياطي وتصدير');
  String get backupSubtitle =>
      _t('Move your tasks to another phone', 'انقل مهامك إلى هاتف آخر');
  String get backupMoveSection =>
      _t('Move to another phone', 'النقل إلى هاتف آخر');
  String get backupMake => _t('Make a backup file', 'إنشاء ملف نسخة احتياطية');
  String get backupMakeHint => _t(
      'Everything, with photos. Send it to your other phone (WhatsApp, Drive…)',
      'كل شيء مع الصور. أرسله لهاتفك الآخر (واتساب، درايف…)');
  String get backupRestore => _t('Restore from a file', 'استعادة من ملف');
  String get backupRestoreHint => _t('Pick the .taskly file on the new phone',
      'اختر ملف ‎.taskly على الهاتف الجديد');
  String get exportSection => _t('Export', 'تصدير');
  String get exportPdf => _t('PDF', 'PDF');
  String get exportPdfHint =>
      _t('A clean list to print or send', 'قائمة مرتبة للطباعة أو الإرسال');
  String get exportCsv => _t('Excel (CSV)', 'إكسل (CSV)');
  String get exportCsvHint =>
      _t('Open in Excel or Google Sheets', 'افتحه في إكسل أو جوجل شيتس');
  String get exportJson => _t('JSON', 'JSON');
  String get exportJsonHint => _t('For developers. Can be imported again',
      'للمطورين. يمكن استيراده مجددًا');
  String backupAdded(int n) => _t('Done! $n ${n == 1 ? 'task' : 'tasks'} added',
      n == 1 ? 'تم! أُضيفت مهمة واحدة' : 'تم! أُضيفت $n مهام');
  String get backupNothingNew =>
      _t('All these tasks are already here', 'كل هذه المهام موجودة بالفعل');
  String get backupBadFile => _t('This is not a Taskly backup file',
      'هذا ليس ملف نسخة احتياطية من Taskly');

  // Feedback / complaint
  String get fbTitle => _t('Send feedback', 'أرسل رأيك أو شكوى');
  String get fbSubtitle =>
      _t('The developer reads every message', 'المطوّر يقرأ كل رسالة');
  String get fbComplaint => _t('Complaint', 'شكوى');
  String get fbBug => _t('Bug', 'مشكلة');
  String get fbIdea => _t('Idea', 'فكرة');
  String get fbPraise => _t('Praise', 'إشادة');
  String get fbMood =>
      _t('How do you feel about Taskly?', 'ما شعورك تجاه Taskly؟');
  String get fbMessageHint =>
      _t('Tell us what happened or what you want…', 'اكتب ما حدث أو ما تريده…');
  String get fbContactHint =>
      _t('Email or phone (optional, to reply)', 'إيميل أو هاتف (اختياري للرد)');
  String get fbAddPhoto =>
      _t('Add a screenshot (optional)', 'أضف صورة شاشة (اختياري)');
  String get fbPhotoAdded => _t('Screenshot added', 'تمت إضافة الصورة');
  String get fbPhotoBig => _t('This picture is too big', 'الصورة كبيرة جدًا');
  String get feedbackPhotoBig => fbPhotoBig;
  String get fbSend => _t('Send', 'إرسال');
  String get feedbackFailed => _t(
      'Could not send. Check the internet and try again.',
      'تعذّر الإرسال. تأكد من الإنترنت وحاول مرة أخرى.');
  String get fbThanks => _t('Thank you!', 'شكرًا لك!');
  String get fbThanksBody =>
      _t('Your message was sent to the developer.', 'وصلت رسالتك إلى المطوّر.');
  String get fbPrivacy => _t(
      'Sent: your message, mood, optional photo and contact, language and Android version. No tasks.',
      'يُرسل: رسالتك وشعورك والصورة وطريقة التواصل إن وُجدت ولغة التطبيق وإصدار أندرويد. لا تُرسل مهامك.');

  // About / tools
  String get developedBy => _t('DEVELOPED BY', 'تطوير');
  String get developerName => _t('Ahmed Hazem', 'أحمد حازم');
  String get tools => _t('Tools', 'أدوات');

  // Priority, pin, sort
  String get priority => _t('Priority', 'الأولوية');
  String get priorityHigh => _t('High', 'عالية');
  String get priorityMedium => _t('Medium', 'متوسطة');
  String get priorityLow => _t('Low', 'منخفضة');
  String get pin => _t('Pin', 'تثبيت');
  String get unpin => _t('Unpin', 'إلغاء التثبيت');
  String get pinned => _t('Pinned', 'مثبّتة');
  String get sortBy => _t('Sort by', 'ترتيب حسب');
  String get sortManual => _t('My order', 'ترتيبي');
  String get sortTime => _t('Time', 'الوقت');
  String get sortPriority => _t('Priority', 'الأولوية');
  String get sortNewest => _t('Newest', 'الأحدث');
  String get sortManualHint =>
      _t('Long-press a task and drag it', 'اضغط مطولًا على المهمة واسحبها');
  String get sortTimeHint => _t('Earliest due first', 'الأقرب موعدًا أولًا');
  String get sortPriorityHint =>
      _t('High, then Medium, then Low', 'العالية ثم المتوسطة ثم المنخفضة');
  String get sortNewestHint => _t('Last added first', 'آخر ما أضفته أولًا');

  // Quick action: call / WhatsApp / link / another app
  String get quickAction => _t('Quick action', 'إجراء سريع');
  String get quickActionHint => _t('Call, WhatsApp, a link or any app',
      'اتصال أو واتساب أو رابط أو أي تطبيق');
  String get addQuickAction =>
      _t('Add a call, app or link', 'أضف اتصالًا أو تطبيقًا أو رابطًا');
  String get actionCall => _t('Call', 'اتصال');
  String get actionWhatsApp => _t('WhatsApp', 'واتساب');
  String get actionLink => _t('Link', 'رابط');
  String get actionApp => _t('App', 'تطبيق');
  String get contactName => _t('Name (optional)', 'الاسم (اختياري)');
  String get phoneNumber => _t('Phone number', 'رقم الهاتف');
  String get linkAddress => _t('Website or link', 'موقع أو رابط');
  String get searchApps => _t('Search apps', 'ابحث عن تطبيق');
  String get noApps => _t('No apps found', 'لا توجد تطبيقات');
  String get removeAction => _t('Remove action', 'إزالة الإجراء');
  String get couldNotOpen => _t('Could not open it', 'تعذّر الفتح');
  String actionTitle(TaskActionKind kind, String label) => switch (kind) {
        TaskActionKind.call => label.isEmpty
            ? _t('Call', 'اتصال')
            : _t('Call $label', 'اتصل بـ $label'),
        TaskActionKind.whatsapp => label.isEmpty
            ? _t('WhatsApp', 'واتساب')
            : _t('WhatsApp $label', 'واتساب $label'),
        TaskActionKind.link =>
          label.isEmpty ? _t('Open link', 'افتح الرابط') : label,
        TaskActionKind.app => _t('Open $label', 'افتح $label'),
      };
  String get pickTime => _t('Pick a time', 'اختر الوقت');
  String get removeReminder => _t('Remove reminder', 'إزالة التذكير');
  String get stepDailyHint =>
      _t('Rings every day at this time', 'يرنّ كل يوم في هذا الوقت');
  String steps(int done, int total) =>
      _t('$done/$total steps', '$done/$total خطوات');

  // Alert type
  String get alertType => _t('Alert with', 'التنبيه بواسطة');
  String get alertNotification => _t('Notification', 'إشعار');
  String get alertAlarm => _t('Alarm', 'منبّه');
  String get alertNotificationHint =>
      _t('A normal notification with sound.', 'إشعار عادي مع صوت.');
  String get alertAlarmHint => _t(
      'Rings like an alarm clock until you stop it.',
      'يرنّ مثل المنبّه حتى توقفه.');
  String get stop => _t('Stop', 'إيقاف');
  String get markDone => _t('Mark as done', 'تم الإنجاز');
  String get doneShort => _t('Done', 'تم');
  String get alarmNow => _t('It\'s time!', 'حان الوقت!');

  // Welcome / name
  String get tagline =>
      _t('Plan more. Forget nothing.', 'خطّط أكثر. لا تنسَ شيئًا.');
  String get welcomeHi => _t('Hi there 👋', 'أهلًا بك 👋');
  String get askName => _t('What should we call you?', 'بماذا نناديك؟');
  String get nameHint => _t('Your name', 'اسمك');
  String get letsGo => _t('Let\'s go', 'هيا نبدأ');
  String get yourName => _t('Your name', 'اسمك');
  String greeting(String name) {
    final h = DateTime.now().hour;
    final en = h < 12
        ? 'Good morning'
        : h < 18
            ? 'Good afternoon'
            : 'Good evening';
    final ar = h < 12 ? 'صباح الخير' : 'مساء الخير';
    return isAr ? '$ar، $name' : '$en, $name';
  }

  // Settings: home screen widget
  String get homeWidget => _t('Home screen widget', 'أداة الشاشة الرئيسية');
  String get addWidget => _t('Add to home screen', 'أضف إلى الشاشة الرئيسية');
  String get addWidgetHint => _t(
      'See, add and finish tasks without opening the app',
      'شاهد وأضف وأنجز المهام دون فتح التطبيق');
  String get addWidgetManual => _t(
      'Long-press your home screen → Widgets → Taskly',
      'اضغط مطولًا على الشاشة الرئيسية ← الأدوات ← Taskly');

  // Timeline, category cards, ongoing
  String get anyTime => _t('Any time', 'أي وقت');
  String get timeline => _t('Timeline', 'الجدول');
  String get list => _t('List', 'القائمة');
  String get categories => _t('Categories', 'الفئات');
  String get ongoing => _t('In progress', 'قيد التنفيذ');
  String taskCount(int n) => _t(n == 1 ? '1 Task' : '$n Tasks', '$n مهام');
  String daysLeftShort(int n) =>
      _t(n == 0 ? 'Today' : '${n}d', n == 0 ? 'اليوم' : '$n ي');

  // Today's wins
  String get winsTitle => _t('Done today', 'أنجزتها اليوم');
  String get winsBody =>
      _t('Look what you finished today 🎉', 'انظر ماذا أنجزت اليوم 🎉');
  String get winsEmpty =>
      _t('Finish a task and it shows up here', 'أنجز مهمة وستظهر هنا');
  String get winsHint =>
      _t('Swipe ↓ next · ↑ previous', 'اسحب ↓ للتالية · ↑ للسابقة');
  String doneAt(String time) => _t('Done $time', 'تمت $time');

  // Settings rows
  String get reminders => _t('Reminders', 'التذكيرات');
  String get remindersHint =>
      _t('Notifications and alarms for tasks', 'إشعارات ومنبهات المهام');

  // Holidays and seasons
  String get holidayReminders =>
      _t('Holidays & occasions', 'المناسبات والأعياد');
  String get holidayRemindersHint => _t(
      'Ramadan, Eid, White Days… a day before and on the day',
      'رمضان والعيد والأيام البيض… قبلها بيوم وفي يومها');
  String get holidayPreviewHint =>
      _t('Tap the moon to preview', 'اضغط على الهلال للمعاينة');
  String countdown(String name, int days) => days == 1
      ? _t('$name · tomorrow', '$name · غدًا')
      : _t('$name · in $days days', '$name · بعد $days يوم');

  /// The event name alone ("Ramadan Kareem"), shown big and shining.
  String seasonTitle(Season s) => seasonGreeting(s, '');
  String seasonWho(String name) =>
      name.isEmpty ? '' : (isAr ? ' يا $name' : ', $name');
  String seasonGreeting(Season s, String name) {
    final who = name.isEmpty ? '' : (isAr ? ' يا $name' : ', $name');
    final year = DateTime.now().month == 12
        ? DateTime.now().year + 1
        : DateTime.now().year;
    return switch (s) {
      Season.ramadan => _t('Ramadan Kareem$who', 'رمضان كريم$who'),
      Season.eidFitr => _t('Eid Mubarak$who', 'عيد فطر مبارك$who'),
      Season.eidAdha => _t('Eid al-Adha Mubarak$who', 'عيد أضحى مبارك$who'),
      Season.newYear => _t('Happy New Year $year$who', 'سنة سعيدة $year$who'),
      Season.whiteDays => _t('White Days$who', 'الأيام البيض$who'),
    };
  }

  // Custom categories
  String get newCategory => _t('New category', 'فئة جديدة');
  String get categoryNameHint => _t('Name, e.g. Travel', 'الاسم، مثل: سفر');
  String get create => _t('Create', 'إنشاء');
  String get icon => _t('Icon', 'الأيقونة');
  String get color => _t('Color', 'اللون');
  String get deleteCategory => _t('Delete this category?', 'حذف هذه الفئة؟');
  String get deleteCategoryBody =>
      _t('Its tasks stay, without a category.', 'ستبقى مهامها بدون فئة.');

  // Attachments
  String get attachments => _t('Photos & files', 'صور وملفات');
  String get camera => _t('Camera', 'الكاميرا');
  String get photosVideos => _t('Gallery', 'المعرض');
  String get photos => _t('Photos', 'الصور');
  String get photosHint =>
      _t('Swipe for more · tap to zoom', 'اسحب للمزيد · اضغط للتكبير');
  String get open => _t('Open', 'فتح');
  String get tapToZoom => _t('Tap to zoom', 'اضغط للتكبير');
  String get file => _t('File', 'ملف');

  // Voice notes
  String get voiceNote => _t('Voice note', 'ملاحظة صوتية');
  String get recordVoice =>
      _t('Tap to record a voice note', 'اضغط لتسجيل ملاحظة صوتية');
  String get micDenied => _t('Allow the microphone in Settings to record',
      'اسمح بالميكروفون من الإعدادات للتسجيل');

  // Focus mode (timer for one task)
  String get focus => _t('Focus', 'التركيز');
  String get focusHint => _t('One task at a time', 'مهمة واحدة في كل مرة');
  String get focusDone =>
      _t('Nothing left for today 🎉', 'لم يتبقَّ شيء لليوم 🎉');
  String focusLeft(int n) =>
      _t(n == 1 ? '1 task left' : '$n tasks left', 'متبقّي $n');
  String get focusPick => _t('Pick a task', 'اختر مهمة');
  String minutes(int n) => _t('$n min', '$n د');
  String get timeUp => _t('Time\'s up! 🎉', 'انتهى الوقت! 🎉');
  String get focusing => _t('Focusing on', 'تركّز على');
  String get paused => _t('Paused', 'متوقّف');
  String get customTime => _t('Your own time', 'وقتك الخاص');
  String get setTime => _t('Set time', 'تعيين الوقت');
  String get custom => _t('Custom', 'مخصّص');

  // Share a task
  String get share => _t('Share', 'مشاركة');
  String get sharedFromTaskly =>
      _t('Shared from Taskly', 'تمت المشاركة من Taskly');
  String get shareFailed =>
      _t('Could not share this task', 'تعذّرت مشاركة هذه المهمة');
  String get shareWhat => _t('What to share?', 'ماذا تريد أن تشارك؟');
  String get shareWhatHint => _t('Tick one or more', 'اختر واحدًا أو أكثر');
  String get sharePhotos => _t('Photos', 'الصور');
  String sharePhotosCount(int n) => _t('$n photos & files', '$n صور وملفات');
  String get shareTextCopied => _t('Text copied: paste it in the same chat',
      'تم نسخ النص: الصقه في نفس المحادثة');
  String get shareVoiceOnly => _t('Voice note', 'الرسالة الصوتية');
  String get shareTextOnly => _t('Text', 'النص');
  String get shareTextOnlySub => _t('Title, deadline, notes, checklist',
      'العنوان والموعد والملاحظات والخطوات');
  String get select => _t('Select', 'تحديد');
  String get selectAll => _t('Select all', 'تحديد الكل');
  String get cancel2 => _t('Cancel', 'إلغاء');
  String shareN(int n) => _t('Share $n', 'مشاركة $n');
  String selectedN(int n) => _t('$n selected', 'تم تحديد $n');

  // Cloud save
  String get cloudTitle => _t('Cloud save', 'الحفظ السحابي');
  String get cloudSubtitle =>
      _t('Where should your tasks live?', 'أين تريد حفظ مهامك؟');
  String get cloudPhone => _t('Only on this phone', 'على هذا الهاتف فقط');
  String get cloudPhoneSub =>
      _t('Private, works offline', 'خاص، ويعمل بدون إنترنت');
  String get cloudBoth => _t('Phone + cloud', 'الهاتف + السحابة');
  String get cloudBothSub => _t(
      'Safe in your Google account. Comes back on a new phone',
      'محفوظة في حساب Google. تعود على أي هاتف جديد');
  String get cloudSignIn =>
      _t('Sign in with Google', 'تسجيل الدخول بحساب Google');
  String get cloudMediaNote => _t(
      'Photos, files and voice notes stay on this phone. Use Backup to move them.',
      'الصور والملفات والرسائل الصوتية تبقى على هذا الهاتف. استخدم النسخ الاحتياطي لنقلها.');
  String get cloudSaving => _t('Saving…', 'جارٍ الحفظ…');
  String get cloudSaved => _t('Saved in the cloud', 'محفوظة في السحابة');
  String cloudSavedAgo(String when) =>
      _t('Saved in the cloud · $when', 'محفوظة في السحابة · $when');
  String get cloudWaiting => _t('Waiting for internet…', 'في انتظار الإنترنت…');
  String get cloudJustNow => _t('just now', 'الآن');
  String cloudMinAgo(int n) => _t('$n min ago', 'منذ $n دقيقة');
  String get cloudSaveNow => _t('Save now', 'احفظ الآن');
  String get cloudRestore =>
      _t('Get tasks from the cloud', 'استرجاع المهام من السحابة');
  String cloudRestored(int n) => n == 0
      ? _t('Everything is already here', 'كل المهام موجودة بالفعل')
      : _t('$n tasks came back', 'عادت $n مهمة');
  String get cloudTurnOff => _t('Stop cloud save', 'إيقاف الحفظ السحابي');
  String get cloudDelete => _t('Delete my cloud copy', 'حذف نسختي من السحابة');
  String get cloudDeleteAsk => _t(
      'Delete your tasks from the cloud? They stay on this phone.',
      'حذف مهامك من السحابة؟ ستبقى على هذا الهاتف.');
  String get cloudDeleteYes => _t('Delete', 'حذف');
  String get cloudOnDone => _t('Cloud save is on', 'تم تشغيل الحفظ السحابي');
  String get cloudOffDone => _t(
      'Your tasks are only on this phone now', 'مهامك على هذا الهاتف فقط الآن');
  String get cloudNotSetUp => _t(
      'Google sign-in is not ready yet. Try again later.',
      'تسجيل الدخول بحساب Google غير جاهز بعد. حاول لاحقًا.');
  String get cloudFailed => _t(
      'Could not sign in. Check the internet and try again.',
      'تعذّر تسجيل الدخول. تحقق من الإنترنت وحاول مرة أخرى.');

  // Updates
  String get updTitle => _t('App updates', 'تحديثات التطبيق');
  String get updNew => _t('New update ready', 'تحديث جديد متاح');
  String get updMust => _t('Please update Taskly', 'يرجى تحديث Taskly');
  String get updMustSub => _t('This version is too old to keep working well.',
      'هذا الإصدار قديم ولن يعمل بشكل جيد.');
  String updVersion(String v) => _t('You have version $v', 'لديك الإصدار $v');
  String get updLatest => _t("You're up to date ⚡", 'لديك أحدث إصدار ⚡');
  String get updLatestSub => _t(
      'Small fixes arrive by themselves when you open the app.',
      'الإصلاحات الصغيرة تصل تلقائيًا عند فتح التطبيق.');
  String get updChecking => _t('Checking…', 'جارٍ التحقق…');
  String get updOffline => _t("Can't check now. Are you online?",
      'تعذّر التحقق الآن. هل أنت متصل بالإنترنت؟');
  String get updWhatsNew => _t("What's new", 'الجديد');
  String get updNow => _t('Update now', 'حدّث الآن');
  String get updLater => _t('Later', 'لاحقًا');
  String get updCheck => _t('Check again', 'تحقق مرة أخرى');
  String get updNote => _t('Message from Taskly', 'رسالة من Taskly');
  String get updGotIt => _t('Got it', 'حسنًا');
  String get inboxTitle => _t('Messages', 'الرسائل');
  String inboxUnread(int n) => _t('$n unread', '$n غير مقروءة');
  String get inboxNew => _t('New', 'جديدة');
  String get inboxRead => _t('Read', 'مقروءة');
  String get inboxAutoDelete => _t('Read messages are removed after one day',
      'تُحذف الرسائل المقروءة بعد يوم واحد');
  String hoursAgo(int n) => _t('$n h ago', 'منذ $n ساعة');
  String daysAgo(int n) => _t('$n d ago', 'منذ $n يوم');
  String get updPatchReady => _t('Update downloaded ✨', 'تم تنزيل التحديث ✨');
  String get updPatchSub => _t('Restart Taskly to use the new version.',
      'أعد تشغيل Taskly لاستخدام الإصدار الجديد.');
  String get updRestart => _t('Restart now', 'أعد التشغيل الآن');
  String get inboxSub => _t('Messages from Taskly', 'رسائل من Taskly');
  String get inboxEmpty => _t('Nothing new right now', 'لا يوجد جديد الآن');
  String get inboxEmptySub =>
      _t('New messages will show up here', 'ستظهر الرسائل الجديدة هنا');
}

extension AppStringsX on BuildContext {
  AppStrings get tr =>
      AppStrings(Localizations.localeOf(this).languageCode == 'ar');
}
