#pragma once

#include "settings/objectnode.hpp"
#include "common.hpp"

namespace caelestia::shell::config {

using Qt::StringLiterals::operator""_s;

class NotchConfig : public settings::ObjectNode {
    CONFIG_NODE(NotchConfig, settings::ObjectNode)

    CONFIG_PROPERTY(bool, enabled, true)
    // Placement when not placed directly as a taskbar component ("auto" | "below")
    CONFIG_PROPERTY(QString, placement, u"auto"_s)
    // Duration (ms) the transient pill stays up on track change or Pomodoro phase change
    CONFIG_PROPERTY(int, showDuration, 4000)
    CONFIG_PROPERTY(int, maxTitleWidth, 260)
    CONFIG_PROPERTY(bool, showArtist, true)
    CONFIG_PROPERTY(bool, artistFirst, true)
    // Standing notch visibility
    CONFIG_PROPERTY(bool, showOnEmptyWorkspace, true)
    CONFIG_PROPERTY(bool, showWithWindows, true)
    CONFIG_PROPERTY(bool, alwaysCompact, false)
    CONFIG_PROPERTY(bool, compactWithWindows, true)
    // Standing notch sections
    CONFIG_PROPERTY(bool, showClock, false)
    CONFIG_PROPERTY(bool, showMusic, true)
    CONFIG_PROPERTY(bool, showFocus, true)
    CONFIG_PROPERTY(bool, showRecording, true)
    CONFIG_PROPERTY(bool, showMic, true)
    // Clock customization
    CONFIG_PROPERTY(bool, showDate, true)
    CONFIG_PROPERTY(bool, showClockSeconds, false)
    CONFIG_PROPERTY(QString, clockLayout, u"stacked"_s) // "stacked" | "inline"
    CONFIG_PROPERTY(QString, dateFormat, u"ddd d MMM"_s)
    // Quick controls drawer ("hover", "click", "none")
    CONFIG_PROPERTY(QString, expandMode, u"hover"_s)
    CONFIG_PROPERTY(bool, showMediaControls, true)
    CONFIG_PROPERTY(bool, showFocusControls, true)
    CONFIG_PROPERTY(bool, showRecordingControls, true)
    CONFIG_PROPERTY(bool, showMicControls, true)
};

} // namespace caelestia::shell::config
