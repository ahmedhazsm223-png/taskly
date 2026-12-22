import 'dart:convert';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/foundation.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:to_do_task/core/cache/shared_pref_helper.dart';
import 'package:to_do_task/core/firebase/app_firebase.dart';
import 'package:to_do_task/core/notifications/app_local_notifications.dart';

/// A festive time of the year: Taskly's header dresses up for it.
enum Season { ramadan, eidFitr, eidAdha, newYear, whiteDays }

/// One special day on the calendar (Eid, Ramadan, White Days…).
@immutable
class Holiday {
  const Holiday({
    required this.key,
    required this.day,
    required this.emoji,
    required this.en,
    required this.ar,
    this.noteEn = '',
    this.noteAr = '',
    this.remindBefore = false,
    this.remindOnDay = false,
    this.fast = false,
  });

  final String key;
  final DateTime day;
  final String emoji;
  final String en;
  final String ar;

  /// A short line under the name ("Sunnah fast"…).
  final String noteEn;
  final String noteAr;

  /// Notification the evening before (10 PM) / when the day starts (12 AM).
  final bool remindBefore;
  final bool remindOnDay;

  /// A day to fast: the evening-before reminder says "fast tomorrow".
  final bool fast;

  String name(bool ar) => ar ? this.ar : en;
  String note(bool ar) => ar ? noteAr : noteEn;
}

/// Islamic and yearly occasions, worked out from the Hijri calendar
/// (Umm al-Qura), with reminders the day before and on the day.
///
/// Moon sighting can move a Hijri month by a day. Fix it for every user,
/// with no new version, in Firebase → Remote Config:
///   hijri_offset         whole days to add to every Hijri date (e.g. 1)
///   hijri_month_offsets  {"1448-10": 1} → only Shawwal 1448 moves 1 day
class Holidays extends ChangeNotifier {
  Holidays._();

  static final Holidays instance = Holidays._();

  static const _onKey = 'holiday_reminders';
  static const _countKey = 'holiday_notif_count';
  static const _firstId = 770000;

  /// How far ahead reminders are set (they're set again on every start).
  static const _ahead = Duration(days: 60);

  int _offset = 0;
  Map<String, int> _monthOffsets = const {};
  final Map<int, List<Holiday>> _byYear = {};

  /// Shows a season now, for a preview in Settings (not saved).
  Season? _preview;
  Season? get preview => _preview;
  set preview(Season? s) {
    _preview = s;
    notifyListeners();
  }

  bool get remindersOn => SharedPrefHelper.instance.getBool(_onKey) ?? true;

  Future<void> setRemindersOn(bool on, {required bool ar}) async {
    await SharedPrefHelper.instance.setBool(_onKey, on);
    await scheduleReminders(ar: ar);
    AppFirebase.instance.log('holiday_reminders', {'on': on ? 1 : 0});
  }

  /// Reads the moon-sighting fixes from Remote Config (already fetched).
  void readRemoteConfig() {
    try {
      final rc = FirebaseRemoteConfig.instance;
      final offset = rc.getInt('hijri_offset');
      final raw = rc.getString('hijri_month_offsets').trim();
      final months = <String, int>{};
      if (raw.isNotEmpty) {
        final map = jsonDecode(raw);
        if (map is Map) {
          map.forEach((k, v) {
            final n = v is num ? v.toInt() : int.tryParse('$v');
            if (n != null) months['$k'] = n;
          });
        }
      }
      if (offset != _offset || !mapEquals(months, _monthOffsets)) {
        _offset = offset;
        _monthOffsets = months;
        _byYear.clear();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Holidays config: $e');
    }
  }

  static DateTime _date(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Hijri date → Gregorian day, with the Remote Config fixes.
  DateTime _g(int y, int m, int d) {
    final base = HijriCalendar().hijriToGregorian(y, m, d);
    final extra = _offset +
        (_monthOffsets['$y-${m.toString().padLeft(2, '0')}'] ??
            _monthOffsets['$y-$m'] ??
            0);
    return _date(base).add(Duration(days: extra));
  }

  /// All special days of a Gregorian year.
  List<Holiday> ofYear(int year) => _byYear.putIfAbsent(year, () {
        final list = <Holiday>[];
        void add(Holiday h) {
          if (h.day.year == year) list.add(h);
        }

        // Gregorian.
        add(Holiday(
          key: 'new_year_$year',
          day: DateTime(year),
          emoji: '🎆',
          en: 'New Year $year',
          ar: 'رأس السنة $year',
          noteEn: 'Happy New Year!',
          noteAr: 'سنة سعيدة!',
          remindBefore: true,
          remindOnDay: true,
        ));
        add(Holiday(
          key: 'coptic_christmas_$year',
          day: DateTime(year, 1, 7),
          emoji: '🎄',
          en: 'Coptic Christmas',
          ar: 'عيد الميلاد المجيد',
          noteEn: 'Public holiday in Egypt',
          noteAr: 'إجازة رسمية في مصر',
          remindOnDay: true,
        ));

        // Hijri years that touch this Gregorian year.
        final from = HijriCalendar.fromDate(DateTime(year)).hYear;
        final to = HijriCalendar.fromDate(DateTime(year, 12, 31)).hYear;
        for (var y = from; y <= to; y++) {
          try {
            _hijriYear(y).forEach(add);
          } catch (e) {
            debugPrint('Hijri $y: $e');
          }
        }
        list.sort((a, b) => a.day.compareTo(b.day));
        return list;
      });

  List<Holiday> _hijriYear(int y) {
    final list = <Holiday>[
      Holiday(
        key: 'hijri_new_year_$y',
        day: _g(y, 1, 1),
        emoji: '🌙',
        en: 'Islamic New Year $y',
        ar: 'رأس السنة الهجرية $y',
        noteEn: 'Happy new Hijri year',
        noteAr: 'كل عام وأنتم بخير',
        remindBefore: true,
        remindOnDay: true,
      ),
      Holiday(
        key: 'tasua_$y',
        day: _g(y, 1, 9),
        emoji: '🤲',
        en: "Tasu'a (9 Muharram)",
        ar: 'تاسوعاء',
        noteEn: 'Sunnah fast',
        noteAr: 'صيام سنة',
        remindBefore: true,
        fast: true,
      ),
      Holiday(
        key: 'ashura_$y',
        day: _g(y, 1, 10),
        emoji: '🤲',
        en: 'Ashura (10 Muharram)',
        ar: 'يوم عاشوراء',
        noteEn: 'Sunnah fast',
        noteAr: 'صيام سنة',
        remindBefore: true,
        fast: true,
      ),
      Holiday(
        key: 'mawlid_$y',
        day: _g(y, 3, 12),
        emoji: '🕌',
        en: "Prophet's Birthday",
        ar: 'المولد النبوي الشريف',
        noteEn: 'Mawlid an-Nabi',
        noteAr: 'كل عام وأنتم بخير',
        remindOnDay: true,
      ),
      Holiday(
        key: 'isra_$y',
        day: _g(y, 7, 27),
        emoji: '✨',
        en: "Isra and Mi'raj",
        ar: 'الإسراء والمعراج',
        noteEn: '27 Rajab',
        noteAr: '٢٧ رجب',
        remindOnDay: true,
      ),
      Holiday(
        key: 'mid_shaban_$y',
        day: _g(y, 8, 15),
        emoji: '🌕',
        en: "Mid-Sha'ban",
        ar: 'النصف من شعبان',
        noteEn: 'The night before is the night of mid-Sha’ban',
        noteAr: 'ليلة النصف من شعبان ليلة هذا اليوم',
        remindBefore: true,
      ),
      Holiday(
        key: 'ramadan_$y',
        day: _g(y, 9, 1),
        emoji: '🌙',
        en: 'Ramadan starts',
        ar: 'أول أيام رمضان',
        noteEn: 'Ramadan Kareem',
        noteAr: 'رمضان كريم',
        remindBefore: true,
        remindOnDay: true,
        fast: true,
      ),
      Holiday(
        key: 'qadr_$y',
        day: _g(y, 9, 27),
        emoji: '✨',
        en: 'Night of 27 Ramadan',
        ar: 'ليلة ٢٧ رمضان',
        noteEn: 'Laylat al-Qadr is hoped for on the night before this day',
        noteAr: 'تُرجى ليلة القدر في ليلة هذا اليوم',
        remindBefore: true,
      ),
      Holiday(
        key: 'eid_fitr_$y',
        day: _g(y, 10, 1),
        emoji: '🎉',
        en: 'Eid al-Fitr',
        ar: 'عيد الفطر',
        noteEn: 'Eid Mubarak!',
        noteAr: 'عيد مبارك!',
        remindBefore: true,
        remindOnDay: true,
      ),
      Holiday(
        key: 'dhul_hijjah_$y',
        day: _g(y, 12, 1),
        emoji: '🕋',
        en: 'First 10 days of Dhul Hijjah',
        ar: 'العشر الأوائل من ذي الحجة',
        noteEn: 'The best days of the year',
        noteAr: 'أفضل أيام الدنيا',
        remindOnDay: true,
      ),
      Holiday(
        key: 'arafah_$y',
        day: _g(y, 12, 9),
        emoji: '🤲',
        en: 'Day of Arafah',
        ar: 'يوم عرفة',
        noteEn: 'Sunnah fast',
        noteAr: 'صيام سنة',
        remindBefore: true,
        fast: true,
      ),
      Holiday(
        key: 'eid_adha_$y',
        day: _g(y, 12, 10),
        emoji: '🐑',
        en: 'Eid al-Adha',
        ar: 'عيد الأضحى',
        noteEn: 'Eid Mubarak!',
        noteAr: 'عيد مبارك!',
        remindBefore: true,
        remindOnDay: true,
      ),
    ];

    // The White Days: 13, 14, 15 of every Hijri month. Not in Ramadan
    // (already fasting); in Dhul Hijjah the 13th is a day of Eid, so only
    // the 14th and 15th.
    for (var m = 1; m <= 12; m++) {
      if (m == 9) continue;
      final days = m == 12 ? const [14, 15] : const [13, 14, 15];
      for (final d in days) {
        list.add(Holiday(
          key: 'white_${y}_${m}_$d',
          day: _g(y, m, d),
          emoji: '🤍',
          en: 'White Days',
          ar: 'الأيام البيض',
          noteEn: 'Sunnah fast · $d ${_monthsEn[m - 1]}',
          noteAr: 'صيام سنة · $d ${_monthsAr[m - 1]}',
          // One reminder, the evening before the first White Day.
          remindBefore: d == days.first,
          fast: true,
        ));
      }
    }
    return list;
  }

  /// Special days on [day].
  List<Holiday> on(DateTime day) {
    final d = _date(day);
    return ofYear(d.year).where((h) => h.day == d).toList();
  }

  /// Special days from [from] to [to] (both included).
  List<Holiday> between(DateTime from, DateTime to) {
    final a = _date(from), b = _date(to);
    final list = <Holiday>[];
    for (var y = a.year; y <= b.year; y++) {
      list.addAll(
          ofYear(y).where((h) => !h.day.isBefore(a) && !h.day.isAfter(b)));
    }
    return list;
  }

  /// The next big occasion (Ramadan, Eid, New Year…) in the next 30 days,
  /// for the countdown on the progress card.
  Holiday? nextBig(DateTime now) {
    final today = _date(now);
    const big = [
      'ramadan_',
      'eid_fitr_',
      'eid_adha_',
      'new_year_',
      'hijri_new_year_',
      'arafah_'
    ];
    for (final h in between(today.add(const Duration(days: 1)),
        today.add(const Duration(days: 30)))) {
      if (big.any(h.key.startsWith)) return h;
    }
    return null;
  }

  /// The festive season on [day] (Ramadan, Eid days, New Year), or null.
  Season? seasonOn(DateTime day) {
    if (_preview != null) return _preview;
    final d = _date(day);
    // New Year: 31 December to 2 January.
    if ((d.month == 12 && d.day == 31) || (d.month == 1 && d.day <= 2)) {
      return Season.newYear;
    }
    try {
      final h = HijriCalendar.fromDate(d);
      for (final y in [h.hYear, h.hYear - 1]) {
        bool inRange(int m1, int d1, int m2, int d2) =>
            !d.isBefore(_g(y, m1, d1)) && !d.isAfter(_g(y, m2, d2));
        // Ramadan: from 1 Ramadan to the day before Eid.
        if (!d.isBefore(_g(y, 9, 1)) && d.isBefore(_g(y, 10, 1))) {
          return Season.ramadan;
        }
        if (inRange(10, 1, 10, 3)) return Season.eidFitr;
        if (inRange(12, 10, 12, 13)) return Season.eidAdha;
      }
      // White Days: 13–15 of each Hijri month (not in Ramadan).
      for (final (y, m) in [
        (h.hYear, h.hMonth),
        h.hMonth == 1 ? (h.hYear - 1, 12) : (h.hYear, h.hMonth - 1),
      ]) {
        if (m == 9) continue;
        if (!d.isBefore(_g(y, m, 13)) && !d.isAfter(_g(y, m, 15))) {
          return Season.whiteDays;
        }
      }
    } catch (_) {}
    return null;
  }

  /// "12 Rajab 1448" for [day].
  String hijriLabel(DateTime day, {required bool ar}) {
    try {
      final d = _date(day);
      // Undo the global/month fixes: find the Hijri date whose fixed day is d.
      var h = HijriCalendar.fromDate(d.subtract(Duration(days: _offset)));
      final mo =
          _monthOffsets['${h.hYear}-${h.hMonth.toString().padLeft(2, '0')}'] ??
              _monthOffsets['${h.hYear}-${h.hMonth}'] ??
              0;
      if (mo != 0) {
        h = HijriCalendar.fromDate(d.subtract(Duration(days: _offset + mo)));
      }
      final month = (ar ? _monthsAr : _monthsEn)[h.hMonth - 1];
      return '${h.hDay} $month ${h.hYear}';
    } catch (_) {
      return '';
    }
  }

  /// Sets the notifications for the next 60 days (and removes old ones).
  /// Called on every app start, so the texts follow the app language.
  Future<void> scheduleReminders({required bool ar}) async {
    final n = AppLocalNotifications.instance;
    final prefs = SharedPrefHelper.instance;
    final old = prefs.getInt(_countKey) ?? 0;
    for (var i = 0; i < old; i++) {
      await n.cancel(_firstId + i);
    }
    if (!remindersOn) {
      await prefs.setInt(_countKey, 0);
      return;
    }
    final now = DateTime.now();
    // Today's occasions too (from midnight), for the missed-9-AM case.
    final soon = between(_date(now), now.add(_ahead));
    // Occasions whose day-notification was already set (or shown).
    final planned = {...?prefs.getStringList(_plannedKey)};
    var id = _firstId;
    for (final h in soon) {
      // Two reminders per occasion: 10 PM the evening before ("tomorrow")
      // and 12 AM when its first day starts ("today"). White Days last
      // 3 days: only the first one counts.
      if (h.key.startsWith('white_') && !h.remindBefore) continue;
      // The evening before, 10 PM.
      final before = h.day
          .subtract(const Duration(days: 1))
          .add(const Duration(hours: 22));
      if (before.isAfter(now)) {
        await n.scheduleMessage(
          id: id++,
          title: '${h.emoji} ${h.name(ar)} · ${ar ? 'غدًا' : 'tomorrow'}',
          body: h.fast
              ? (ar
                  ? 'غدًا صيام سنة. لا تنسَ نية الصيام والسحور 🤍'
                  : 'Tomorrow is a Sunnah fast. Remember your intention and suhoor 🤍')
              : h.note(ar),
          dateTime: before,
          payload: 'holiday',
        );
      }
      // When the first day starts, 12 AM.
      final at = h.day;
      final today = _date(now) == h.day;
      if (at.isAfter(now)) {
        await n.scheduleMessage(
          id: id++,
          title: _todayTitle(h, ar),
          body: _todayBody(h, ar),
          dateTime: at,
          payload: 'holiday',
        );
        planned.add(h.key);
      } else if (today && !planned.contains(h.key)) {
        // 12 AM already passed and nothing was set for it (the phone was
        // off, or the app was installed or updated after 9): show it now.
        await n.scheduleMessage(
          id: id++,
          title: _todayTitle(h, ar),
          body: _todayBody(h, ar),
          dateTime: now.add(const Duration(seconds: 5)),
          payload: 'holiday',
        );
        planned.add(h.key);
      }
    }
    await prefs.setInt(_countKey, id - _firstId);
    // Keep only keys of occasions that are still near.
    final near = between(now.subtract(const Duration(days: 2)), now.add(_ahead))
        .map((h) => h.key)
        .toSet();
    await prefs.setStringList(
        _plannedKey, planned.where(near.contains).toList());
  }

  static const _plannedKey = 'holiday_planned';

  String _todayTitle(Holiday h, bool ar) =>
      '${h.emoji} ${h.name(ar)} · ${ar ? 'اليوم' : 'today'}';

  String _todayBody(Holiday h, bool ar) {
    if (!h.fast) return h.note(ar);
    return ar
        ? '${h.note(ar)}. تقبّل الله صيامك 🤍'
        : '${h.note(ar)}. May Allah accept your fast 🤍';
  }

  static const _monthsEn = [
    'Muharram',
    'Safar',
    "Rabi' al-Awwal",
    "Rabi' al-Thani",
    'Jumada al-Ula',
    'Jumada al-Akhirah',
    'Rajab',
    "Sha'ban",
    'Ramadan',
    'Shawwal',
    "Dhu al-Qi'dah",
    'Dhu al-Hijjah',
  ];
  static const _monthsAr = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];
}

extension SeasonLook on Season {
  /// The picture next to the greeting and the "Taskly" title.
  String get emoji => switch (this) {
        Season.ramadan => '🌙',
        Season.eidFitr => '🎉',
        Season.eidAdha => '🐑',
        Season.newYear => '🎆',
        Season.whiteDays => '🤍',
      };

  /// A small decoration that floats next to the greeting (one, so the
  /// name still fits on small phones).
  List<String> get sparkles => switch (this) {
        Season.ramadan => const ['🏮'],
        Season.eidFitr => const ['🎈'],
        Season.eidAdha => const ['🕋'],
        Season.newYear => const ['🎊'],
        Season.whiteDays => const ['🌕'],
      };
}

/// Colors of each season (cards, progress card, decorations).
extension SeasonColors on Season {
  /// Two deep colors for the festive progress card.
  List<Color> get gradient => switch (this) {
        Season.ramadan => const [Color(0xFF1B1F4B), Color(0xFF41306E)],
        Season.eidFitr => const [Color(0xFF5B2A86), Color(0xFFC2416B)],
        Season.eidAdha => const [Color(0xFF0E4D3B), Color(0xFF1F7D5C)],
        Season.newYear => const [Color(0xFF0F1838), Color(0xFF2E3D91)],
        Season.whiteDays => const [Color(0xFF1E2A3A), Color(0xFF3B4C63)],
      };

  /// The bright color: progress bar, task cards' side bar.
  Color get glow => switch (this) {
        Season.ramadan => const Color(0xFFF5C451),
        Season.eidFitr => const Color(0xFFFFD166),
        Season.eidAdha => const Color(0xFFF2C94C),
        Season.newYear => const Color(0xFF8FE3FF),
        Season.whiteDays => const Color(0xFFF4F1E6),
      };

  /// The season color on the app's background: the bright [glow] in dark
  /// mode, a deeper shade that reads well on white in light mode.
  Color ink({required bool dark}) => dark
      ? glow
      : switch (this) {
          Season.ramadan => const Color(0xFFB7791F),
          Season.eidFitr => const Color(0xFFC2416B),
          Season.eidAdha => const Color(0xFF1F7D5C),
          Season.newYear => const Color(0xFF2E6FD8),
          Season.whiteDays => const Color(0xFF7D8AA3),
        };

  /// Things that hang from the top of the home screen.
  List<String> get garland => switch (this) {
        Season.ramadan => const ['🏮', '🌙', '🏮'],
        Season.eidFitr => const ['🎈', '🎉', '🎈'],
        Season.eidAdha => const ['🎈', '🐑', '🎈'],
        Season.newYear => const ['⭐', '🎄', '🎁'],
        Season.whiteDays => const ['✨', '🌕', '✨'],
      };
}
