/// Shows a short list on the phone's home screen widget.
///
/// The app only talks to this interface, so the widget code can be reused in
/// other apps, and tests can pass a fake.
///
/// ─── How to use (3 steps) ──────────────────────────────────────────────
/// 1. Add the native widget once (see `AppHomeWidget` for the Android files).
/// 2. Build the data:
///      final data = HomeWidgetData(
///        title: 'Today',
///        subtitle: '2 left',
///        emptyText: 'All done 🎉',
///        rows: [HomeWidgetRow(title: 'Gym', time: '6:00 PM')],
///      );
/// 3. Send it:  await AppHomeWidget.instance.show(data);
/// ────────────────────────────────────────────────────────────────────────
abstract interface class HomeWidgetService {
  /// Replaces what the widget shows. Safe to call often.
  Future<void> show(HomeWidgetData data);

  /// Link of the widget button that opened the app (e.g. `taskly://add`),
  /// or null when the app was opened normally.
  Future<Uri?> launchedWith();

  /// Links of widget buttons tapped while the app is already open.
  Stream<Uri?> get clicks;
}

/// Everything the widget shows: a header, up to [maxRows] rows, and a
/// message when there are no rows.
class HomeWidgetData {
  const HomeWidgetData({
    required this.title,
    required this.subtitle,
    required this.emptyText,
    required this.rows,
    this.moreText = '',
    this.date = '',
    this.progress = 0,
    this.progressText = '',
    this.upcomingTitle = '',
    this.upcoming = const [],
  });

  /// How many rows the widget layout has room for.
  static const int maxRows = 40;

  final String title;
  final String subtitle;
  final String emptyText;
  final List<HomeWidgetRow> rows;

  /// Shown under the rows when there are more than [maxRows], e.g. "+3 more".
  final String moreText;

  /// Today's date, e.g. "Thursday, 17 Dec".
  final String date;

  /// Today's progress, 0 to 1, and its text ("2 of 5 done").
  final double progress;
  final String progressText;

  /// Later tasks (the next days), under a small title like "Upcoming".
  final String upcomingTitle;
  final List<HomeWidgetRow> upcoming;
}

class HomeWidgetRow {
  const HomeWidgetRow({
    this.id = '',
    required this.title,
    this.time = '',
    this.isLate = false,
  });

  /// Task id: sent back when the row's check box is tapped.
  final String id;

  final String title;

  /// Short time text, e.g. "10:00 AM". Empty = no time.
  final String time;

  /// Draws the time in red (overdue).
  final bool isLate;
}
