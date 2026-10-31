package com.example.momease

import android.content.Intent
import android.os.Bundle
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.RenderMode

/**
 * Use TextureView instead of the default SurfaceView.
 * This avoids stale Flutter frames on some Android devices when a deep link
 * resumes the Activity while Flutter is navigating to password recovery.
 */
class MainActivity : FlutterActivity() {
    private val tag = "MomEaseActivity"

    override fun getRenderMode(): RenderMode = RenderMode.texture

    override fun onCreate(savedInstanceState: Bundle?) {
        Log.d(tag, "onCreate instance=${System.identityHashCode(this)}")
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        Log.d(tag, "onNewIntent instance=${System.identityHashCode(this)} hasData=${intent.data != null}")
        super.onNewIntent(intent)
        setIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        Log.d(tag, "onResume instance=${System.identityHashCode(this)}")
    }

    override fun onPause() {
        Log.d(tag, "onPause instance=${System.identityHashCode(this)}")
        super.onPause()
    }
}
