package com.gathin.tvhome;

import android.content.Context;
import android.content.SharedPreferences;
import android.os.Handler;
import android.os.HandlerThread;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.Locale;

/**
 * Lightweight live weather fetcher for the Home screen panel using Open-Meteo (no API key).
 * Runs only while Home is resumed, caches the latest reading, and refreshes at most every 30 minutes.
 */
final class HomeWeather {
    private static final String PREFS = "home_weather";
    private static final String KEY_JSON = "last_json";
    private static final String KEY_TS = "last_ts";
    private static final long REFRESH_MS = 30 * 60_000L;
    private static final long RETRY_MS = 5 * 60_000L;
    private static final int TIMEOUT_MS = 8_000;

    static final class Reading {
        final String city;
        final int tempC;
        final int feelsC;
        final int humidity;
        final int windKmh;
        final int maxC;
        final int minC;
        final int code;
        final boolean isDay;

        Reading(String city, int tempC, int feelsC, int humidity, int windKmh,
                int maxC, int minC, int code, boolean isDay) {
            this.city = city;
            this.tempC = tempC;
            this.feelsC = feelsC;
            this.humidity = humidity;
            this.windKmh = windKmh;
            this.maxC = maxC;
            this.minC = minC;
            this.code = code;
            this.isDay = isDay;
        }

        String condition() {
            switch (code) {
                case 0: return isDay ? "Sunny" : "Clear";
                case 1: return isDay ? "Mostly sunny" : "Mostly clear";
                case 2: return "Partly cloudy";
                case 3: return "Cloudy";
                case 45: case 48: return "Fog";
                case 51: case 53: case 55: return "Drizzle";
                case 56: case 57: return "Freezing drizzle";
                case 61: return "Light rain";
                case 63: return "Rain";
                case 65: return "Heavy rain";
                case 66: case 67: return "Freezing rain";
                case 71: return "Light snow";
                case 73: return "Snow";
                case 75: return "Heavy snow";
                case 77: return "Snow grains";
                case 80: case 81: case 82: return "Showers";
                case 85: case 86: return "Snow showers";
                default: return code >= 95 ? "Thunderstorm" : "Cloudy";
            }
        }
    }

    private final Context ctx;
    private final Handler mainHandler;
    private final Runnable onUpdate;
    private final String city;
    private final String latitude;
    private final String longitude;
    private volatile Reading current;
    private HandlerThread bgThread;
    private volatile Handler bgHandler;

    private HomeWeather(Context ctx, Handler mainHandler, Runnable onUpdate,
                        String city, String latitude, String longitude) {
        this.ctx = ctx.getApplicationContext();
        this.mainHandler = mainHandler;
        this.onUpdate = onUpdate;
        this.city = city;
        this.latitude = latitude;
        this.longitude = longitude;
        loadCache();
    }

    static HomeWeather create(Context ctx, Handler mainHandler, Runnable onUpdate) {
        String city = ctx.getString(R.string.weather_city).trim();
        String lat = ctx.getString(R.string.latitude).trim();
        String lon = ctx.getString(R.string.longitude).trim();
        if (city.isEmpty() || lat.isEmpty() || lon.isEmpty()) return null;
        return new HomeWeather(ctx, mainHandler, onUpdate, city, lat, lon);
    }

    Reading current() {
        return current;
    }

    void start() {
        if (bgThread != null) return;
        bgThread = new HandlerThread("home_weather");
        bgThread.start();
        final Handler bg = new Handler(bgThread.getLooper());
        bgHandler = bg;
        SharedPreferences prefs = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        long age = System.currentTimeMillis() - prefs.getLong(KEY_TS, 0L);
        long delay = (current != null && age >= 0 && age < REFRESH_MS) ? (REFRESH_MS - age) : 250L;
        bg.postDelayed(new Runnable() {
            @Override
            public void run() {
                if (bgHandler != bg) return;
                boolean ok = fetchOnce();
                if (bgHandler == bg) {
                    bg.postDelayed(this, ok ? REFRESH_MS : RETRY_MS);
                }
            }
        }, delay);
    }

    void stop() {
        if (bgThread == null) return;
        if (bgHandler != null) bgHandler.removeCallbacksAndMessages(null);
        bgThread.quit();
        bgThread = null;
        bgHandler = null;
    }

    private void loadCache() {
        try {
            SharedPreferences prefs = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
            String raw = prefs.getString(KEY_JSON, null);
            if (raw != null && !raw.isEmpty()) {
                current = parse(new JSONObject(raw));
            }
        } catch (Throwable ignored) {
        }
    }

    private boolean fetchOnce() {
        HttpURLConnection conn = null;
        try {
            String url = String.format(Locale.ROOT,
                    "https://api.open-meteo.com/v1/forecast?latitude=%s&longitude=%s&models=icon_seamless"
                            + "&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,is_day,wind_speed_10m"
                            + "&daily=temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=1",
                    latitude, longitude);
            conn = (HttpURLConnection) new URL(url).openConnection();
            conn.setConnectTimeout(TIMEOUT_MS);
            conn.setReadTimeout(TIMEOUT_MS);
            String body;
            try (InputStream in = conn.getInputStream()) {
                ByteArrayOutputStream out = new ByteArrayOutputStream();
                byte[] buf = new byte[4096];
                for (int n; (n = in.read(buf)) != -1; ) out.write(buf, 0, n);
                body = out.toString("UTF-8");
            }
            Reading parsed = parse(new JSONObject(body));
            current = parsed;
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                    .putString(KEY_JSON, body)
                    .putLong(KEY_TS, System.currentTimeMillis())
                    .apply();
            mainHandler.post(onUpdate);
            return true;
        } catch (IOException | JSONException ignored) {
            return false;
        } finally {
            if (conn != null) conn.disconnect();
        }
    }

    private Reading parse(JSONObject root) throws JSONException {
        JSONObject cur = root.getJSONObject("current");
        JSONObject daily = root.getJSONObject("daily");
        JSONArray maxArr = daily.getJSONArray("temperature_2m_max");
        JSONArray minArr = daily.getJSONArray("temperature_2m_min");
        return new Reading(
                city,
                (int) Math.round(cur.getDouble("temperature_2m")),
                (int) Math.round(cur.getDouble("apparent_temperature")),
                (int) Math.round(cur.getDouble("relative_humidity_2m")),
                (int) Math.round(cur.optDouble("wind_speed_10m", 0.0)),
                (int) Math.round(maxArr.getDouble(0)),
                (int) Math.round(minArr.getDouble(0)),
                cur.getInt("weather_code"),
                cur.getInt("is_day") == 1
        );
    }
}
