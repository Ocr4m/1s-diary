package dev.kidsdiary.app.work

import android.content.pm.ServiceInfo
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Test

class BackgroundWorkTest {

  @Test
  fun android15AndLaterRenderAsMediaProcessing() {
    assertEquals(
      ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROCESSING,
      foregroundServiceTypeFor(WorkKind.RENDER, 35),
    )
    assertEquals(
      ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROCESSING,
      foregroundServiceTypeFor(WorkKind.RENDER, 37),
    )
  }

  @Test
  fun olderVersionsRenderAsDataSyncWhichCoversLocalFileProcessing() {
    assertEquals(
      ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
      foregroundServiceTypeFor(WorkKind.RENDER, 34),
    )
    assertEquals(
      ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
      foregroundServiceTypeFor(WorkKind.RENDER, 30),
    )
  }

  @Test
  fun importsAreDataSyncOnEveryVersion() {
    assertEquals(
      ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
      foregroundServiceTypeFor(WorkKind.IMPORT, 30),
    )
    assertEquals(
      ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
      foregroundServiceTypeFor(WorkKind.IMPORT, 37),
    )
  }

  @Test
  fun kindsAreReadByTheirDartNames() {
    assertEquals(WorkKind.RENDER, WorkKind.fromName("render"))
    assertEquals(WorkKind.IMPORT, WorkKind.fromName("import"))
    assertThrows(IllegalArgumentException::class.java) { WorkKind.fromName("export") }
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
