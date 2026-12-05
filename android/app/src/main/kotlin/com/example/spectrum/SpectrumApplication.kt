package com.example.spectrum

import android.app.Application

class SpectrumApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        MediaBroadcasts.register(this)
    }
}
