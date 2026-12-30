package dev.kidsdiary.app

import org.junit.Assert.assertEquals
import org.junit.Test

class ScreenOnHoldsTest {

  private companion object {
    const val DART_A = "dart:render-preview"
    const val DART_B = "dart:share-receive"
  }

  @Test
  fun oneDartOwnerReleasingKeepsAnotherDartOwnersHold() {
    val applied = mutableListOf<Boolean>()
    val holds = ScreenOnHolds { applied.add(it) }

    holds.set(DART_A, true)
    holds.set(DART_B, true)
    holds.set(DART_A, false)
    assertEquals(listOf(true), applied)

    holds.set(DART_B, false)
    assertEquals(listOf(true, false), applied)
  }

  @Test
  fun dartReleasingItsHoldKeepsARunningRenderOnScreen() {
    val applied = mutableListOf<Boolean>()
    val holds = ScreenOnHolds { applied.add(it) }

    holds.set(DART_A, true)
    holds.set(ScreenOnHolds.RENDER, true)
    holds.set(DART_A, false)
    assertEquals(listOf(true), applied)

    holds.set(ScreenOnHolds.RENDER, false)
    assertEquals(listOf(true, false), applied)
  }

  @Test
  fun renderEndingKeepsDartsHold() {
    val applied = mutableListOf<Boolean>()
    val holds = ScreenOnHolds { applied.add(it) }

    holds.set(ScreenOnHolds.RENDER, true)
    holds.set(DART_A, true)
    holds.set(ScreenOnHolds.RENDER, false)
    assertEquals(listOf(true), applied)

    holds.set(DART_A, false)
    assertEquals(listOf(true, false), applied)
  }

  @Test
  fun repeatingAHoldOrAReleaseChangesNothing() {
    val applied = mutableListOf<Boolean>()
    val holds = ScreenOnHolds { applied.add(it) }

    holds.set(DART_A, false)
    holds.set(DART_A, true)
    holds.set(DART_A, true)
    holds.set(DART_A, false)
    holds.set(DART_A, false)

    assertEquals(listOf(true, false), applied)
  }
}
