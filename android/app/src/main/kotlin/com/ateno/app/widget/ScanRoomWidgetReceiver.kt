package com.ateno.app.widget

import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetReceiver

/**
 * The actual `AppWidgetProvider`/`BroadcastReceiver` registered in
 * AndroidManifest.xml — see `@xml/scan_room_widget_info` for placement
 * constraints. Delegates all rendering to [ScanRoomWidget].
 */
class ScanRoomWidgetReceiver : GlanceAppWidgetReceiver() {
  override val glanceAppWidget: GlanceAppWidget = ScanRoomWidget()
}
