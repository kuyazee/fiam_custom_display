package com.kuyazee.fiam_custom_display

import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.util.Log
import com.google.firebase.inappmessaging.FirebaseInAppMessaging
import com.google.firebase.inappmessaging.FirebaseInAppMessagingDisplay
import com.google.firebase.inappmessaging.FirebaseInAppMessagingDisplayCallbacks
import com.google.firebase.inappmessaging.FirebaseInAppMessagingDisplayCallbacks.InAppMessagingDismissType
import com.google.firebase.inappmessaging.FirebaseInAppMessagingDisplayCallbacks.InAppMessagingErrorReason
import com.google.firebase.inappmessaging.model.Action
import com.google.firebase.inappmessaging.model.BannerMessage
import com.google.firebase.inappmessaging.model.CardMessage
import com.google.firebase.inappmessaging.model.ImageOnlyMessage
import com.google.firebase.inappmessaging.model.InAppMessage
import com.google.firebase.inappmessaging.model.ModalMessage
import io.flutter.embedding.engine.plugins.FlutterPlugin
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * Hands every Firebase In-App Messaging campaign to Dart instead of drawing it natively.
 *
 * The app must not also depend on `firebase-inappmessaging-display`. That SDK registers its own
 * display component on every activity resume and would replace this one.
 */
class FiamCustomDisplayPlugin : FlutterPlugin, FiamHostApi {
  // A member, not a supertype, so the generated plugin registrant compiles without the
  // Firebase classes on the app's compile classpath.
  private val display = FirebaseInAppMessagingDisplay { message, callbacks -> show(message, callbacks) }

  private var flutterApi: FiamFlutterApi? = null
  private var context: Context? = null
  private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

  /** Messages on screen in Dart, keyed by display id, until Dart reports a dismiss. */
  private val shown = mutableMapOf<String, Shown>()
  private var nextId = 0

  private class Shown(
    val message: InAppMessage,
    val callbacks: FirebaseInAppMessagingDisplayCallbacks,
  )

  override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    FiamHostApi.setUp(binding.binaryMessenger, this)
    flutterApi = FiamFlutterApi(binding.binaryMessenger)
    context = binding.applicationContext
  }

  override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    detach()
    FiamHostApi.setUp(binding.binaryMessenger, null)
    flutterApi = null
    context = null
    scope.cancel()
  }

  private val fiam get() = FirebaseInAppMessaging.getInstance()

  override fun attach() = fiam.setMessageDisplayComponent(display)

  override fun detach() {
    // getInstance throws when Firebase was never initialised, and then nothing is registered.
    runCatching { fiam.clearDisplayListener() }
    shown.clear()
  }

  override fun triggerEvent(eventName: String) = fiam.triggerEvent(eventName)

  override fun setMessagesSuppressed(suppressed: Boolean) {
    fiam.setMessagesSuppressed(suppressed)
  }

  override fun setAutomaticDataCollectionEnabled(enabled: Boolean) {
    fiam.setAutomaticDataCollectionEnabled(enabled)
  }

  override fun impressionDetected(displayId: String) {
    shown[displayId]?.callbacks?.impressionDetected()
  }

  override fun messageClicked(displayId: String, action: FiamActionKind) {
    val entry = shown.remove(displayId) ?: return
    val target = actionFor(entry.message, action)
    if (target == null) {
      entry.callbacks.messageDismissed(InAppMessagingDismissType.CLICK)
    } else {
      entry.callbacks.messageClicked(target)
      openUrl(target.actionUrl)
    }
  }

  /**
   * The headless Android SDK only logs a click. Opening the action URL is the display layer's
   * job, which the iOS SDK does by itself.
   */
  private fun openUrl(url: String?) {
    val ctx = context ?: return
    if (url.isNullOrBlank()) return
    val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    runCatching { ctx.startActivity(intent) }.onFailure { Log.w(TAG, "No app can open $url", it) }
  }

  override fun messageDismissed(displayId: String, dismissType: FiamDismissType) {
    val entry = shown.remove(displayId) ?: return
    entry.callbacks.messageDismissed(
      when (dismissType) {
        FiamDismissType.SWIPE -> InAppMessagingDismissType.SWIPE
        FiamDismissType.CLICK -> InAppMessagingDismissType.CLICK
        FiamDismissType.AUTO -> InAppMessagingDismissType.AUTO
        FiamDismissType.UNKNOWN -> InAppMessagingDismissType.UNKNOWN_DISMISS_TYPE
      },
    )
  }

  override fun displayErrorEncountered(displayId: String, error: FiamDisplayError) {
    val entry = shown.remove(displayId) ?: return
    entry.callbacks.displayErrorEncountered(errorReason(error))
  }

  private fun show(
    message: InAppMessage,
    callbacks: FirebaseInAppMessagingDisplayCallbacks,
  ) {
    val api = flutterApi
    if (api == null) {
      callbacks.displayErrorEncountered(InAppMessagingErrorReason.UNSPECIFIED_RENDER_ERROR)
      return
    }
    // The headless SDK leaves suppression to the display component.
    val messaging = fiam
    if (messaging.areMessagesSuppressed()) return
    val displayId = (nextId++).toString()
    shown[displayId] = Shown(message, callbacks)
    val payload = toPigeon(displayId, message)
    scope.launch {
      // Suppression can change while the message waits for the main thread.
      if (messaging.areMessagesSuppressed()) {
        shown.remove(displayId)
        return@launch
      }
      try {
        api.displayMessage(payload)
      } catch (e: Exception) {
        Log.w(TAG, "Dart did not take the message", e)
        shown.remove(displayId)
          ?.callbacks
          ?.displayErrorEncountered(InAppMessagingErrorReason.UNSPECIFIED_RENDER_ERROR)
      }
    }
  }

  private fun actionFor(message: InAppMessage, kind: FiamActionKind): Action? =
    when (message) {
      is CardMessage -> when (kind) {
        FiamActionKind.PRIMARY -> message.primaryAction
        FiamActionKind.SECONDARY -> message.secondaryAction
        FiamActionKind.MESSAGE -> null
      }
      is ModalMessage -> message.action
      is BannerMessage -> message.action
      is ImageOnlyMessage -> message.action
      else -> null
    }

  private fun errorReason(error: FiamDisplayError) = when (error) {
    FiamDisplayError.RENDER -> InAppMessagingErrorReason.UNSPECIFIED_RENDER_ERROR
    FiamDisplayError.IMAGE_FETCH -> InAppMessagingErrorReason.IMAGE_FETCH_ERROR
    FiamDisplayError.IMAGE_DISPLAY -> InAppMessagingErrorReason.IMAGE_DISPLAY_ERROR
    FiamDisplayError.IMAGE_UNSUPPORTED -> InAppMessagingErrorReason.IMAGE_UNSUPPORTED_FORMAT
  }

  companion object {
    private const val TAG = "FiamCustomDisplay"

    private fun color(hex: String?): Long? =
      hex?.takeIf { it.isNotBlank() }?.let { runCatching { Color.parseColor(it).toLong() and 0xFFFFFFFFL }.getOrNull() }

    private fun action(action: Action?): FiamAction? = action?.let {
      FiamAction(
        url = it.actionUrl,
        button = it.button?.let { b ->
          FiamButton(
            text = b.text.text,
            textColor = color(b.text.hexColor),
            backgroundColor = color(b.buttonHexColor),
          )
        },
      )
    }

    fun toPigeon(displayId: String, message: InAppMessage): FiamMessage {
      val campaign = message.campaignMetadata
      val base = FiamMessage(
        displayId = displayId,
        campaignId = campaign?.campaignId ?: "",
        campaignName = campaign?.campaignName ?: "",
        isTestMessage = campaign?.isTestMessage ?: false,
        type = FiamMessageType.UNSUPPORTED,
        data = message.data ?: emptyMap(),
      )
      return when (message) {
        is CardMessage -> base.copy(
          type = FiamMessageType.CARD,
          title = message.title.text,
          titleColor = color(message.title.hexColor),
          body = message.body?.text,
          bodyColor = color(message.body?.hexColor),
          backgroundColor = color(message.backgroundHexColor),
          imageUrl = message.portraitImageData?.imageUrl,
          landscapeImageUrl = message.landscapeImageData?.imageUrl,
          primaryAction = action(message.primaryAction),
          secondaryAction = action(message.secondaryAction),
        )
        is ModalMessage -> base.copy(
          type = FiamMessageType.MODAL,
          title = message.title.text,
          titleColor = color(message.title.hexColor),
          body = message.body?.text,
          bodyColor = color(message.body?.hexColor),
          backgroundColor = color(message.backgroundHexColor),
          imageUrl = message.imageData?.imageUrl,
          primaryAction = action(message.action),
        )
        is BannerMessage -> base.copy(
          type = FiamMessageType.BANNER,
          title = message.title.text,
          titleColor = color(message.title.hexColor),
          body = message.body?.text,
          bodyColor = color(message.body?.hexColor),
          backgroundColor = color(message.backgroundHexColor),
          imageUrl = message.imageData?.imageUrl,
          messageAction = action(message.action),
        )
        is ImageOnlyMessage -> base.copy(
          type = FiamMessageType.IMAGE_ONLY,
          imageUrl = message.imageData.imageUrl,
          messageAction = action(message.action),
        )
        else -> base
      }
    }
  }
}
