package com.deckhold.google;

import android.app.Activity;
import android.os.Bundle;
import android.os.CancellationSignal;
import android.view.View;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.credentials.ClearCredentialStateRequest;
import androidx.credentials.Credential;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.CustomCredential;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.ClearCredentialException;
import androidx.credentials.exceptions.GetCredentialCancellationException;
import androidx.credentials.exceptions.GetCredentialException;

import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;
import com.google.firebase.FirebaseApp;
import com.google.firebase.analytics.FirebaseAnalytics;

import org.godotengine.godot.Dictionary;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.Collections;
import java.util.Set;

/** What the game needs from Android itself: the sheet of Google accounts (ui/google_door.gd) and the counting of events. */
public class DeckholdGoogle extends GodotPlugin {
    private CancellationSignal waiting;

    public DeckholdGoogle(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "DeckholdGoogle";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> all = new java.util.HashSet<>();
        Collections.addAll(all, new SignalInfo("signed_in", String.class), new SignalInfo("failed", String.class));
        return all;
    }

    /** What Firebase's own provider would do (see template.sh why it is not there). */
    @Nullable
    @Override
    public View onMainCreate(@Nullable Activity activity) {
        if (activity != null) {
            FirebaseApp.initializeApp(activity.getApplicationContext());
            FirebaseAnalytics.getInstance(activity);
        }
        return null;
    }

    /** Shows the accounts of the phone; ends in signed_in with an ID token for webId, or in failed. */
    @UsedByGodot
    public void signIn(String webId) {
        Activity activity = getActivity();
        if (activity == null) {
            emitSignal("failed", "refused");
            return;
        }
        activity.runOnUiThread(() -> {
            waiting = new CancellationSignal();
            GetCredentialRequest ask = new GetCredentialRequest.Builder()
                    .addCredentialOption(new GetSignInWithGoogleOption.Builder(webId).build()).build();
            CredentialManager.create(activity).getCredentialAsync(activity, ask, waiting, activity.getMainExecutor(),
                    new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
                        @Override
                        public void onResult(GetCredentialResponse got) {
                            Credential c = got.getCredential();
                            if (c instanceof CustomCredential && GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL.equals(c.getType())) {
                                emitSignal("signed_in", GoogleIdTokenCredential.createFrom(c.getData()).getIdToken());
                            } else {
                                emitSignal("failed", "refused");
                            }
                        }

                        @Override
                        public void onError(@NonNull GetCredentialException e) {
                            android.util.Log.w("DeckholdGoogle", e.getType() + ": " + e.getMessage());
                            emitSignal("failed", e instanceof GetCredentialCancellationException ? "stopped" : "refused");
                        }
                    });
        });
    }

    /** The person pressed the button of the game that gives up. */
    @UsedByGodot
    public void cancel() {
        if (waiting != null) {
            waiting.cancel();
        }
    }

    @UsedByGodot
    public void signOut() {
        Activity activity = getActivity();
        if (activity == null) {
            return;
        }
        CredentialManager.create(activity).clearCredentialStateAsync(new ClearCredentialStateRequest(), null, activity.getMainExecutor(),
                new CredentialManagerCallback<Void, ClearCredentialException>() {
                    @Override
                    public void onResult(Void v) {
                    }

                    @Override
                    public void onError(@NonNull ClearCredentialException e) {
                    }
                });
    }

    /** One event for Google Analytics; the facts are numbers or short words. */
    @UsedByGodot
    public void count(String event, Dictionary facts) {
        Activity activity = getActivity();
        if (activity == null) {
            return;
        }
        Bundle b = new Bundle();
        for (String key : facts.get_keys()) {
            Object v = facts.get(key);
            if (v instanceof Number) {
                b.putLong(key, ((Number) v).longValue());
            } else if (v != null) {
                b.putString(key, String.valueOf(v));
            }
        }
        FirebaseAnalytics.getInstance(activity).logEvent(event, b);
    }
}
