package com.kuyazee.fiam_custom_display

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

internal fun CoroutineScope.deliverUnlessSuppressed(
  isSuppressed: () -> Boolean,
  deliver: suspend () -> Unit,
) {
  if (isSuppressed()) return
  launch {
    // Suppression can change while the message waits for the main thread.
    if (!isSuppressed()) deliver()
  }
}
