package com.kuyazee.fiam_custom_display

import kotlin.coroutines.CoroutineContext
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope

// From android/, with COROUTINES set to the kotlinx-coroutines-core-jvm jar:
// mkdir -p build
// kotlinc -cp "$COROUTINES" src/{main,test}/kotlin/com/kuyazee/fiam_custom_display/MessageDelivery*.kt -include-runtime -d build/delivery.jar
// java -cp "build/delivery.jar:$COROUTINES" com.kuyazee.fiam_custom_display.MessageDeliveryTestKt
fun main() {
  val pending = mutableListOf<Runnable>()
  val scope = CoroutineScope(object : CoroutineDispatcher() {
    override fun dispatch(context: CoroutineContext, block: Runnable) {
      pending.add(block)
    }
  })
  var suppressed = true
  val delivered = mutableListOf<String>()
  fun receive(id: String) = scope.deliverUnlessSuppressed({ suppressed }) { delivered.add(id) }

  receive("suppressed")
  suppressed = false
  check(pending.isEmpty()) { "A suppressed message must never enter the queue" }

  receive("waiting")
  suppressed = true
  pending.removeAt(0).run()
  check(delivered.isEmpty()) { "Suppression during the wait must stop delivery" }

  suppressed = false
  receive("next")
  pending.removeAt(0).run()
  check(delivered == listOf("next") && pending.isEmpty()) { "Only the next message should reach Dart" }
}
