package com.follow.clash

import android.app.Application
import android.content.Context
import com.follow.clash.common.GlobalState
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

class FlClashApplication : Application() {
    override fun attachBaseContext(base: Context?) {
        super.attachBaseContext(base)
        GlobalState.init(this)
    }

    override fun onCreate() {
        super.onCreate()
        UsageCollector.launch()
        // 代理状态一变就刷新桌面小组件（与磁贴同一状态源）。
        CoroutineScope(SupervisorJob() + Dispatchers.Main).launch {
            ServiceState.runState.collect {
                LiliWidgetUpdater.refresh(this@FlClashApplication)
            }
        }
    }
}
