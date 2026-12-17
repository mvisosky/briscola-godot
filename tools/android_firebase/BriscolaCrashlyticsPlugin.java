package com.godot.game;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import androidx.annotation.NonNull;

import com.google.firebase.analytics.FirebaseAnalytics;
import com.google.firebase.crashlytics.FirebaseCrashlytics;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/**
 * Godot Android Plugin v2 bridging GDScript to Firebase Crashlytics and Firebase Analytics.
 */
public class BriscolaCrashlyticsPlugin extends GodotPlugin {
    private static final String TAG = "BriscolaCrashlytics";
    private boolean testCrashScheduled = false;

    public BriscolaCrashlyticsPlugin(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "BriscolaCrashlytics";
    }

    @Override
    public void onGodotSetupCompleted() {
        super.onGodotSetupCompleted();
        Activity activity = getActivity();
        if (BuildConfig.DEBUG && activity != null && !testCrashScheduled) {
            Intent intent = activity.getIntent();
            if (intent != null && intent.getBooleanExtra("briscola_test_crash", false)) {
                testCrashScheduled = true;
                Log.w(TAG, "Debug test crash requested via intent extra; crashing in 2s.");
                new Handler(Looper.getMainLooper()).postDelayed(() -> {
                    throw new RuntimeException("Briscola Crashlytics Intent Test Crash");
                }, 2000);
            }
        }
    }

    @UsedByGodot
    public void log(String message) {
        if (message != null && !message.isEmpty()) {
            FirebaseCrashlytics.getInstance().log(message);
        }
    }

    @UsedByGodot
    public void setCustomKeyString(String key, String value) {
        if (key != null && !key.isEmpty()) {
            FirebaseCrashlytics.getInstance().setCustomKey(key, value != null ? value : "");
        }
    }

    @UsedByGodot
    public void setCustomKeyBool(String key, boolean value) {
        if (key != null && !key.isEmpty()) {
            FirebaseCrashlytics.getInstance().setCustomKey(key, value);
        }
    }

    @UsedByGodot
    public void setCustomKeyInt(String key, int value) {
        if (key != null && !key.isEmpty()) {
            FirebaseCrashlytics.getInstance().setCustomKey(key, value);
        }
    }

    @UsedByGodot
    public void recordNonFatal(String message) {
        String text = (message != null && !message.isEmpty()) ? message : "Non-fatal GDScript error";
        FirebaseCrashlytics.getInstance().recordException(new Exception(text));
    }

    @UsedByGodot
    public void setCrashlyticsCollectionEnabled(boolean enabled) {
        FirebaseCrashlytics.getInstance().setCrashlyticsCollectionEnabled(enabled);
    }

    @UsedByGodot
    public void logAnalyticsEvent(String name, String paramKey, String paramValue) {
        Activity activity = getActivity();
        if (activity == null || name == null || name.isEmpty()) {
            return;
        }
        Bundle bundle = new Bundle();
        if (paramKey != null && !paramKey.isEmpty()) {
            bundle.putString(paramKey, paramValue != null ? paramValue : "");
        }
        FirebaseAnalytics.getInstance(activity).logEvent(name, bundle);
    }

    @UsedByGodot
    public void forceTestCrash() {
        if (!BuildConfig.DEBUG) {
            return;
        }
        Activity activity = getActivity();
        if (activity != null) {
            activity.runOnUiThread(() -> {
                throw new RuntimeException("Briscola Crashlytics Test Crash");
            });
        }
    }
}
