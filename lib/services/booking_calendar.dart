import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Builds calendar events for completed Ateno bookings.
class BookingCalendarEvent {
  final String title;
  final String description;
  final String location;
  final DateTime startsAt;
  final DateTime endsAt;
  final String uid;

  const BookingCalendarEvent({
    required this.title,
    required this.description,
    required this.location,
    required this.startsAt,
    required this.endsAt,
    required this.uid,
  });

  factory BookingCalendarEvent.fromBooking(
    Map booking, {
    String businessName = 'Ateno',
  }) {
    final starts = DateTime.parse(booking['starts_at'].toString()).toUtc();
    final ends = booking['ends_at'] != null
        ? DateTime.parse(booking['ends_at'].toString()).toUtc()
        : starts.add(const Duration(hours: 1));
    final code = (booking['confirmation_code'] ?? '').toString();
    final party = booking['party_size']?.toString() ?? '1';
    return BookingCalendarEvent(
      title: 'Ateno · $businessName',
      description:
          'Бронирование Ateno\nКод: $code\nГостей: $party\nСтатус: ${booking['status'] ?? ''}',
      location: (booking['location_name'] ??
              booking['location_address'] ??
              booking['address'] ??
              businessName)
          .toString(),
      startsAt: starts,
      endsAt: ends,
      uid: 'ateno-booking-${booking['id']}@ateno.china',
    );
  }
}

class BookingCalendarService {
  BookingCalendarService._();
  static final instance = BookingCalendarService._();

  String _icsDate(DateTime dt) {
    final u = dt.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${u.year}${two(u.month)}${two(u.day)}T${two(u.hour)}${two(u.minute)}${two(u.second)}Z';
  }

  String buildIcs(BookingCalendarEvent event) {
    final stamp = _icsDate(DateTime.now().toUtc());
    String esc(String value) => value
        .replaceAll('\\', '\\\\')
        .replaceAll('\n', '\\n')
        .replaceAll(',', '\\,')
        .replaceAll(';', '\\;');
    return [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Ateno China//Booking//RU',
      'CALSCALE:GREGORIAN',
      'METHOD:PUBLISH',
      'BEGIN:VEVENT',
      'UID:${event.uid}',
      'DTSTAMP:$stamp',
      'DTSTART:${_icsDate(event.startsAt)}',
      'DTEND:${_icsDate(event.endsAt)}',
      'SUMMARY:${esc(event.title)}',
      'DESCRIPTION:${esc(event.description)}',
      'LOCATION:${esc(event.location)}',
      'STATUS:CONFIRMED',
      'END:VEVENT',
      'END:VCALENDAR',
      '',
    ].join('\r\n');
  }

  /// Apple Calendar / any ICS-capable app (also Outlook desktop via share).
  Future<void> addToAppleCalendar(BookingCalendarEvent event) async {
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/ateno-booking-${event.uid.hashCode.abs()}.ics',
    );
    await file.writeAsString(buildIcs(event), flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/calendar')],
        subject: event.title,
        text: 'Добавьте бронирование Ateno в календарь',
      ),
    );
  }

  Uri googleCalendarUri(BookingCalendarEvent event) {
    String fmt(DateTime dt) {
      final u = dt.toUtc();
      String two(int n) => n.toString().padLeft(2, '0');
      return '${u.year}${two(u.month)}${two(u.day)}T${two(u.hour)}${two(u.minute)}${two(u.second)}Z';
    }
    return Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': event.title,
      'dates': '${fmt(event.startsAt)}/${fmt(event.endsAt)}',
      'details': event.description,
      'location': event.location,
      'sf': 'true',
      'output': 'xml',
    });
  }

  Uri outlookCalendarUri(BookingCalendarEvent event) {
    return Uri.https('outlook.live.com', '/calendar/0/deeplink/compose', {
      'path': '/calendar/action/compose',
      'rru': 'addevent',
      'subject': event.title,
      'body': event.description,
      'location': event.location,
      'startdt': event.startsAt.toUtc().toIso8601String(),
      'enddt': event.endsAt.toUtc().toIso8601String(),
    });
  }

  Future<void> addToGoogleCalendar(BookingCalendarEvent event) async {
    final uri = googleCalendarUri(event);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw StateError('Не удалось открыть Google Calendar.');
    }
  }

  Future<void> addToOutlookCalendar(BookingCalendarEvent event) async {
    final uri = outlookCalendarUri(event);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw StateError('Не удалось открыть Outlook Calendar.');
    }
  }
}
