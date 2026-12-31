package com.example.terpiez

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.IBinder
import android.os.SystemClock
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import org.json.JSONArray

class ProximityLocationService : Service(), LocationListener {
    private var locationManager: LocationManager? = null
    private val alertTimes = mutableMapOf<String, Long>()

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopSelf()
            return START_NOT_STICKY
        }

        intent?.getStringExtra(EXTRA_LOCATIONS)?.let { locations ->
            getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
                .edit()
                .putString(KEY_LOCATIONS, locations)
                .apply()
        }

        createNotificationChannel()
        startForeground(ONGOING_NOTIFICATION_ID, buildOngoingNotification())
        startLocationUpdates()

        return START_STICKY
    }

    override fun onDestroy() {
        locationManager?.removeUpdates(this)
        locationManager = null
        super.onDestroy()
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        scheduleRestart()
        super.onTaskRemoved(rootIntent)
    }

    override fun onLocationChanged(location: Location) {
        checkProximity(location)
    }

    private fun startLocationUpdates() {
        if (!hasLocationPermission()) {
            updateOngoingNotification("Location permission is required for background scanning.")
            return
        }

        if (!hasBackgroundLocationPermission()) {
            updateOngoingNotification("Enable Always location permission for closed-app alerts.")
            return
        }

        val manager = getSystemService(LOCATION_SERVICE) as LocationManager
        locationManager = manager

        val providers = listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)
        var registeredProvider = false

        for (provider in providers) {
            if (!manager.isProviderEnabled(provider)) {
                continue
            }

            manager.requestLocationUpdates(provider, LOCATION_INTERVAL_MS, LOCATION_DISTANCE_M, this)
            manager.getLastKnownLocation(provider)?.let(::checkProximity)
            registeredProvider = true
        }

        if (!registeredProvider) {
            updateOngoingNotification("Turn on location services to scan for nearby Terpiez.")
        }
    }

    private fun scheduleRestart() {
        val locations = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .getString(KEY_LOCATIONS, "[]")
            ?: "[]"
        val intent = Intent(this, ProximityLocationService::class.java).apply {
            action = ACTION_START
            putExtra(EXTRA_LOCATIONS, locations)
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getService(this, RESTART_REQUEST_CODE, intent, flags)
        val alarmManager = getSystemService(ALARM_SERVICE) as AlarmManager

        alarmManager.setAndAllowWhileIdle(
            AlarmManager.ELAPSED_REALTIME_WAKEUP,
            SystemClock.elapsedRealtime() + RESTART_DELAY_MS,
            pendingIntent
        )
    }

    private fun checkProximity(location: Location) {
        val rawLocations = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .getString(KEY_LOCATIONS, "[]")
            ?: "[]"
        val terpiez = JSONArray(rawLocations)
        val now = System.currentTimeMillis()

        for (index in 0 until terpiez.length()) {
            val terp = terpiez.optJSONObject(index) ?: continue
            val lat = terp.optDouble("lat", Double.NaN)
            val lon = terp.optDouble("lon", Double.NaN)

            if (lat.isNaN() || lon.isNaN()) {
                continue
            }

            val result = FloatArray(1)
            Location.distanceBetween(location.latitude, location.longitude, lat, lon, result)

            if (result[0] <= PROXIMITY_METERS) {
                val id = terp.optString("id", index.toString())
                val lastAlert = alertTimes[id] ?: 0L

                if (now - lastAlert >= ALERT_COOLDOWN_MS) {
                    alertTimes[id] = now
                    showProximityAlert(id)
                }
            }
        }
    }

    private fun showProximityAlert(id: String) {
        if (!hasNotificationPermission()) {
            return
        }

        NotificationManagerCompat.from(this).notify(
            id.hashCode(),
            NotificationCompat.Builder(this, CHANNEL_ID)
                .setSmallIcon(applicationInfo.icon)
                .setContentTitle("Terpiez Nearby!")
                .setContentText("A Terpiez is within 20 meters!")
                .setContentIntent(openAppIntent())
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .build()
        )
    }

    private fun updateOngoingNotification(content: String) {
        if (!hasNotificationPermission()) {
            return
        }

        NotificationManagerCompat.from(this).notify(
            ONGOING_NOTIFICATION_ID,
            buildOngoingNotification(content)
        )
    }

    private fun buildOngoingNotification(
        content: String = "Scanning for nearby Terpiez..."
    ) = NotificationCompat.Builder(this, CHANNEL_ID)
        .setSmallIcon(applicationInfo.icon)
        .setContentTitle("Terpiez Scanner")
        .setContentText(content)
        .setContentIntent(openAppIntent())
        .setPriority(NotificationCompat.PRIORITY_LOW)
        .setOngoing(true)
        .build()

    private fun openAppIntent(): PendingIntent {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            putExtra(MainActivity.EXTRA_OPEN_FINDER, true)
            addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }

        return PendingIntent.getActivity(this, 0, launchIntent, flags)
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }

        val channel = NotificationChannel(
            CHANNEL_ID,
            "Proximity Alerts",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Notifications for nearby Terpiez"
        }

        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    private fun hasLocationPermission(): Boolean {
        val fine = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        val coarse = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_COARSE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED

        return fine || coarse
    }

    private fun hasBackgroundLocationPermission(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.ACCESS_BACKGROUND_LOCATION
            ) == PackageManager.PERMISSION_GRANTED
    }

    private fun hasNotificationPermission(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
    }

    companion object {
        private const val ACTION_START = "com.example.terpiez.START_PROXIMITY_SERVICE"
        private const val ACTION_STOP = "com.example.terpiez.STOP_PROXIMITY_SERVICE"
        private const val EXTRA_LOCATIONS = "locations"
        private const val PREFS_NAME = "terpiez_proximity_service"
        private const val KEY_LOCATIONS = "locations"
        private const val CHANNEL_ID = "proximity_channel"
        private const val ONGOING_NOTIFICATION_ID = 889
        private const val RESTART_REQUEST_CODE = 890
        private const val LOCATION_INTERVAL_MS = 10_000L
        private const val LOCATION_DISTANCE_M = 5f
        private const val PROXIMITY_METERS = 20f
        private const val ALERT_COOLDOWN_MS = 5 * 60 * 1000L
        private const val RESTART_DELAY_MS = 1_000L

        fun start(context: Context, locations: String) {
            val intent = Intent(context, ProximityLocationService::class.java).apply {
                action = ACTION_START
                putExtra(EXTRA_LOCATIONS, locations)
            }
            ContextCompat.startForegroundService(context, intent)
        }

        fun stop(context: Context) {
            val intent = Intent(context, ProximityLocationService::class.java).apply {
                action = ACTION_STOP
            }
            context.startService(intent)
        }
    }
}
