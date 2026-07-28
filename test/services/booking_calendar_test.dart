import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/services/booking_calendar.dart';

void main() {
  final event = BookingCalendarEvent(
    title: 'Ateno · Demo Cafe',
    description: 'Код: ABC\nГостей: 2',
    location: 'Shanghai',
    startsAt: DateTime.utc(2026, 8, 1, 10, 30),
    endsAt: DateTime.utc(2026, 8, 1, 11, 30),
    uid: 'ateno-booking-1@ateno.china',
  );

  test('Google Calendar TEMPLATE URI has required params', () {
    final uri = BookingCalendarService.instance.googleCalendarUri(event);
    expect(uri.scheme, 'https');
    expect(uri.host, 'calendar.google.com');
    expect(uri.path, '/calendar/render');
    expect(uri.queryParameters['action'], 'TEMPLATE');
    expect(uri.queryParameters['text'], event.title);
    expect(
      uri.queryParameters['dates'],
      '20260801T103000Z/20260801T113000Z',
    );
    expect(uri.queryParameters['details'], event.description);
    expect(uri.queryParameters['location'], 'Shanghai');
    expect(uri.queryParameters.containsKey('output'), isFalse);
  });

  test('Outlook compose URI uses second-precision UTC stamps', () {
    final uri = BookingCalendarService.instance.outlookLiveCalendarUri(event);
    expect(uri.host, 'outlook.live.com');
    expect(uri.path, '/calendar/0/deeplink/compose');
    expect(uri.queryParameters['rru'], 'addevent');
    expect(uri.queryParameters['path'], '/calendar/action/compose');
    expect(uri.queryParameters['subject'], event.title);
    expect(uri.queryParameters['startdt'], '2026-08-01T10:30:00Z');
    expect(uri.queryParameters['enddt'], '2026-08-01T11:30:00Z');
    expect(uri.queryParameters['startdt']!.contains('.'), isFalse);
  });

  test('Outlook office fallback URI is Microsoft 365 host', () {
    final uri = BookingCalendarService.instance.outlookOfficeCalendarUri(event);
    expect(uri.host, 'outlook.office.com');
    expect(uri.queryParameters['rru'], 'addevent');
    expect(uri.queryParameters['startdt'], '2026-08-01T10:30:00Z');
  });
}
