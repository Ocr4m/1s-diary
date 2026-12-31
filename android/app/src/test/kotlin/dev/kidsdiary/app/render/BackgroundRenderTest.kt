package dev.kidsdiary.app.render

import android.content.pm.ServiceInfo
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class BackgroundRenderTest {

  @Test
  fun android15AndLaterRenderAsMediaProcessing() {
    assertEquals(ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROCESSING, foregroundServiceTypeFor(35))
    assertEquals(ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROCESSING, foregroundServiceTypeFor(37))
  }

  @Test
  fun olderVersionsRenderAsDataSyncWhichCoversLocalFileProcessing() {
    assertEquals(ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC, foregroundServiceTypeFor(34))
    assertEquals(ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC, foregroundServiceTypeFor(30))
  }

  @Test
  fun progressStepsReportEachWholePercentOnce() {
    val steps = ProgressSteps()

    assertEquals(0, steps.next(0.0))
    assertNull(steps.next(0.004))
    assertEquals(1, steps.next(0.01))
    assertEquals(50, steps.next(0.5))
    assertNull(steps.next(0.501))
    assertEquals(100, steps.next(1.0))
    assertNull(steps.next(1.0))
  }

  @Test
  fun progressStepsStayWithinZeroAndAHundred() {
    val steps = ProgressSteps()

    assertEquals(0, steps.next(-0.2))
    assertEquals(100, steps.next(1.7))
  }
}
