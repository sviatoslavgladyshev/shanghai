import 'dart:io';

import 'package:flutter/services.dart';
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
      location:
          (booking['location_name'] ??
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

enum BookingCalendarChoice { apple, google, outlook }

class BookingCalendarService {
  BookingCalendarService._();
  static final instance = BookingCalendarService._();

  static const _appleCalendar = MethodChannel('com.ateno/apple_calendar');

  String _two(int n) => n.toString().padLeft(2, '0');

  /// Google Calendar TEMPLATE dates: `YYYYMMDDTHHMMSSZ`.
  String googleDateStamp(DateTime dt) {
    final u = dt.toUtc();
    return '${u.year}${_two(u.month)}${_two(u.day)}T${_two(u.hour)}${_two(u.minute)}${_two(u.second)}Z';
  }

  /// Outlook compose links reject milliseconds; keep `YYYY-MM-DDTHH:mm:ssZ`.
  String outlookDateStamp(DateTime dt) {
    final u = dt.toUtc();
    return '${u.year}-${_two(u.month)}-${_two(u.day)}T${_two(u.hour)}:${_two(u.minute)}:${_two(u.second)}Z';
  }

  String _icsDate(DateTime dt) => googleDateStamp(dt);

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

  /// Opens Apple's event editor on iOS. Falls back to an `.ics` file share
  /// (file-only — no text payload) on other platforms or if the channel fails.
  ///
  /// When [serverIcs] is provided (from `GET /bookings/:id/calendar.ics`), that
  /// payload is preferred for the file fallback so calendar apps match the
  /// backend event.
  ///
  /// Returns `true` when the user saved / shared the event.
  Future<bool> addToAppleCalendar(
    BookingCalendarEvent event, {
    Rect? sharePositionOrigin,
    String? serverIcs,
  }) async {
    if (Platform.isIOS) {
      try {
        final outcome = await _appleCalendar.invokeMethod<String>(
          'presentEvent',
          {
            'title': event.title,
            'notes': event.description,
            'location': event.location,
            'startMs': event.startsAt.millisecondsSinceEpoch,
            'endMs': event.endsAt.millisecondsSinceEpoch,
          },
        );
        return outcome == 'saved';
      } on PlatformException catch (e) {
        if (e.code == 'denied' || e.code == 'busy') {
          throw StateError(
            e.message ?? 'Не удалось открыть Apple Calendar.',
          );
        }
        // Missing native bridge / unexpected — fall through to ICS.
      } on MissingPluginException {
        // Fall through to ICS share.
      }
    }

    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/ateno-booking-${event.uid.hashCode.abs()}.ics',
    );
    await file.writeAsString(
      serverIcs?.trim().isNotEmpty == true ? serverIcs! : buildIcs(event),
      flush: true,
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            file.path,
            mimeType: 'text/calendar',
            name: 'ateno-booking.ics',
          ),
        ],
        subject: event.title,
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
    return true;
  }

  Uri googleCalendarUri(BookingCalendarEvent event) {
    return Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': event.title,
      'dates':
          '${googleDateStamp(event.startsAt)}/${googleDateStamp(event.endsAt)}',
      'details': event.description,
      'location': event.location,
    });
  }

  /// Consumer Outlook.com compose deeplink.
  Uri outlookLiveCalendarUri(BookingCalendarEvent event) {
    return _outlookComposeUri(
      host: 'outlook.live.com',
      path: '/calendar/0/deeplink/compose',
      event: event,
    );
  }

  /// Microsoft 365 / work Outlook compose deeplink.
  Uri outlookOfficeCalendarUri(BookingCalendarEvent event) {
    return _outlookComposeUri(
      host: 'outlook.office.com',
      path: '/calendar/0/deeplink/compose',
      event: event,
    );
  }

  /// Alternate path used by some Outlook web clients.
  Uri outlookLiveAltCalendarUri(BookingCalendarEvent event) {
    return _outlookComposeUri(
      host: 'outlook.live.com',
      path: '/calendar/deeplink/compose',
      event: event,
    );
  }

  Uri outlookCalendarUri(BookingCalendarEvent event) =>
      outlookLiveCalendarUri(event);

  Uri _outlookComposeUri({
    required String host,
    required String path,
    required BookingCalendarEvent event,
  }) {
    return Uri.https(host, path, {
      'path': '/calendar/action/compose',
      'rru': 'addevent',
      'subject': event.title,
      'body': event.description,
      'location': event.location,
      'startdt': outlookDateStamp(event.startsAt),
      'enddt': outlookDateStamp(event.endsAt),
      'allday': 'false',
    });
  }

  Future<void> addToGoogleCalendar(BookingCalendarEvent event) async {
    await _openExternalUris(
      [googleCalendarUri(event)],
      errorLabel: 'Google Calendar',
    );
  }

  Future<void> addToOutlookCalendar(BookingCalendarEvent event) async {
    await _openExternalUris(
      [
        outlookLiveCalendarUri(event),
        outlookLiveAltCalendarUri(event),
        outlookOfficeCalendarUri(event),
      ],
      errorLabel: 'Outlook',
    );
  }

  /// Tries each URI with external + platform launch modes until one succeeds.
  Future<void> _openExternalUris(
    List<Uri> uris, {
    required String errorLabel,
  }) async {
    Object? lastError;
    for (final uri in uris) {
      for (final mode in const [
        LaunchMode.externalApplication,
        LaunchMode.platformDefault,
      ]) {
        try {
          final launched = await launchUrl(uri, mode: mode);
          if (launched) return;
        } catch (e) {
          lastError = e;
        }
      }
    }
    if (lastError != null) {
      throw StateError('Не удалось открыть $errorLabel: $lastError');
    }
    throw StateError('Не удалось открыть $errorLabel.');
  }
}
