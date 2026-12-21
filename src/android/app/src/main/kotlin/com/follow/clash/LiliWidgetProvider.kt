package com.follow.clash

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import com.follow.clash.common.QuickAction
import com.follow.clash.common.quickIntent

/**
 * 桌面小组件：显示连接状态 / 当前节点 / 延迟，点按开关代理。
 * 状态读与磁贴同一来源 [ServiceState.runState]，开关走与磁贴相同的
 * QuickAction.TOGGLE 通道；节点与延迟读 Flutter 侧写入的快照
 * （lili_widget_node / lili_widget_delay），拿不到显示 —，不编造。
 */
class LiliWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        LiliWidgetUpdater.refresh(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == LiliWidgetUpdater.refreshAction(context)) {
            LiliWidgetUpdater.refresh(context)
        }
    }
}

object LiliWidgetUpdater {
    // 用本应用包名做 action，正式版与 .beta 测试版互不串线。
    fun refreshAction(context: Context): String =
        "${context.packageName}.action.LILI_WIDGET_REFRESH"

    private const val FLUTTER_PREFERENCES = "FlutterSharedPreferences"
    private const val KEY_NODE = "flutter.lili_widget_node"
    private const val KEY_DELAY = "flutter.lili_widget_delay"

    fun refresh(context: Context) {
        val manager = AppWidgetManager.getInstance(context) ?: return
        val ids = manager.getAppWidgetIds(
            ComponentName(context, LiliWidgetProvider::class.java),
        )
        if (ids.isEmpty()) return
        val views = buildViews(context)
        ids.forEach { id -> manager.updateAppWidget(id, views) }
    }

    private fun buildViews(context: Context): RemoteViews {
        val prefs = context.getSharedPreferences(
            FLUTTER_PREFERENCES,
            Context.MODE_PRIVATE,
        )
        val node = prefs.getString(KEY_NODE, null)?.takeIf { it.isNotEmpty() }
        // Flutter 的 shared_preferences 把 int 存成 Long，按 Number 读。
        val delay = (prefs.all[KEY_DELAY] as? Number)?.toLong()
            ?.takeIf { it > 0 }
        val status = when (ServiceState.runState.value) {
            RunState.STARTED -> "已连接"
            RunState.STARTING -> "连接中…"
            RunState.STOPPING -> "关闭中…"
            RunState.STOPPED -> "已关闭"
        }
        return RemoteViews(context.packageName, R.layout.lili_widget).apply {
            setTextViewText(R.id.lili_widget_status, status)
            setTextViewText(R.id.lili_widget_node, node ?: "—")
            setTextViewText(
                R.id.lili_widget_delay,
                if (delay != null) "$delay ms" else "—",
            )
            setOnClickPendingIntent(R.id.lili_widget_root, togglePendingIntent(context))
        }
    }

    private fun togglePendingIntent(context: Context): PendingIntent {
        // 与 TileService 相同：走 QuickActionActivity 开关代理。
        return PendingIntent.getActivity(
            context,
            0,
            QuickAction.TOGGLE.quickIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }
}
