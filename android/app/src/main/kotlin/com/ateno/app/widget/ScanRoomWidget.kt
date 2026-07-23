package com.ateno.app.widget

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.ColorFilter
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalContext
import androidx.glance.LocalSize
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import com.ateno.app.MainActivity
import com.ateno.app.R

private val ScanRoomUri: Uri = Uri.parse("ateno://scan-room")

// Two named breakpoints rather than continuous Exact sizing — this widget's
// content only ever needs to pick between the compact and wide layout below,
// matching the iOS small/medium widget families one-for-one.
private val CompactSize = DpSize(110.dp, 110.dp)
private val WideSize = DpSize(250.dp, 110.dp)

private val foregroundColor = ColorProvider(R.color.scan_room_widget_foreground)
private val secondaryForegroundColor = ColorProvider(R.color.scan_room_widget_foreground_secondary)
private val accentColor = ColorProvider(R.color.scan_room_widget_accent)

/**
 * Glance widget — a single static entry point into the scan flow, no
 * per-user data. Renders one of two layouts depending on the space the
 * system actually grants it; see [ScanRoomWidgetReceiver] for registration.
 */
class ScanRoomWidget : GlanceAppWidget() {
  override val sizeMode = SizeMode.Responsive(setOf(CompactSize, WideSize))

  override suspend fun provideGlance(context: Context, id: GlanceId) {
    provideContent {
      val size = LocalSize.current
      if (size.width >= WideSize.width) {
        ScanRoomWideContent()
      } else {
        ScanRoomCompactContent()
      }
    }
  }
}

private fun scanRoomClickAction(context: Context) = actionStartActivity(
  Intent(context, MainActivity::class.java).apply {
    action = Intent.ACTION_VIEW
    data = ScanRoomUri
    flags = Intent.FLAG_ACTIVITY_NEW_TASK or
      Intent.FLAG_ACTIVITY_SINGLE_TOP or
      Intent.FLAG_ACTIVITY_CLEAR_TOP
  }
)

/**
 * The scan CTA shared by both widget sizes — a small flat rounded-square with
 * a faint accent tint (mirrors the SwiftUI `CameraActionButton`). No
 * gradient, no shadow: it should read as a native, subtle control rather
 * than a pasted-on button. The whole card already deep-links to the scan
 * flow, so this button lands on the same destination.
 */
@Composable
private fun CameraActionButton(size: Dp) {
  Box(
    modifier = GlanceModifier
      .size(size)
      .background(ImageProvider(R.drawable.scan_room_widget_camera_button)),
    contentAlignment = Alignment.Center
  ) {
    Image(
      provider = ImageProvider(R.drawable.ic_widget_camera),
      contentDescription = "Scan room",
      modifier = GlanceModifier.size(size * 0.46f),
      colorFilter = ColorFilter.tint(accentColor)
    )
  }
}

@Composable
private fun ScanRoomCompactContent() {
  val context = LocalContext.current
  Column(
    modifier = GlanceModifier
      .fillMaxSize()
      .background(ImageProvider(R.drawable.scan_room_widget_background))
      .padding(14.dp)
      .clickable(scanRoomClickAction(context))
  ) {
    Image(
      provider = ImageProvider(R.drawable.ic_launcher_foreground),
      contentDescription = "Ateno",
      modifier = GlanceModifier.width(16.dp).height(16.dp)
    )
    Spacer(modifier = GlanceModifier.defaultWeight())
    Text(
      text = "Scan room",
      style = TextStyle(color = foregroundColor, fontSize = 21.sp, fontWeight = FontWeight.Bold)
    )
    Text(
      text = "Create a redesign",
      style = TextStyle(color = secondaryForegroundColor, fontSize = 13.sp, fontWeight = FontWeight.Normal),
      maxLines = 1
    )
    Spacer(modifier = GlanceModifier.defaultWeight())
    Row(modifier = GlanceModifier.fillMaxWidth()) {
      Spacer(modifier = GlanceModifier.defaultWeight())
      CameraActionButton(size = 36.dp)
    }
  }
}

@Composable
private fun ScanRoomWideContent() {
  val context = LocalContext.current
  Column(
    modifier = GlanceModifier
      .fillMaxSize()
      .background(ImageProvider(R.drawable.scan_room_widget_background))
      .padding(16.dp)
      .clickable(scanRoomClickAction(context))
  ) {
    Image(
      provider = ImageProvider(R.drawable.ic_launcher_foreground),
      contentDescription = "Ateno",
      modifier = GlanceModifier.width(16.dp).height(16.dp)
    )
    Spacer(modifier = GlanceModifier.defaultWeight())
    Row(verticalAlignment = Alignment.CenterVertically, modifier = GlanceModifier.fillMaxWidth()) {
      Column(modifier = GlanceModifier.defaultWeight()) {
        Text(
          text = "Ready to redesign?",
          style = TextStyle(color = secondaryForegroundColor, fontSize = 12.sp, fontWeight = FontWeight.Medium),
          maxLines = 1
        )
        Spacer(modifier = GlanceModifier.height(4.dp))
        Text(
          text = "Scan your room",
          style = TextStyle(color = foregroundColor, fontSize = 22.sp, fontWeight = FontWeight.Bold),
          maxLines = 1
        )
        Spacer(modifier = GlanceModifier.height(4.dp))
        Text(
          text = "Create a new look.",
          style = TextStyle(color = secondaryForegroundColor, fontSize = 13.sp, fontWeight = FontWeight.Normal),
          maxLines = 1
        )
      }
      Spacer(modifier = GlanceModifier.width(14.dp))
      CameraActionButton(size = 44.dp)
    }
    Spacer(modifier = GlanceModifier.defaultWeight())
  }
}
