# dmgbuild settings for Heed's 660x440 Retina drag-to-Applications installer window.
# Used by mac/release.sh (build-time only; dmgbuild is MIT-licensed and never shipped).
import os

app = defines["app"]
bg = defines["bg"]
icon = defines["icon"]

format = "UDZO"
files = [app]
symlinks = {"Applications": "/Applications"}
background = bg
badge_icon = icon
icon_size = 112
text_size = 13
window_rect = ((200, 140), (660, 440))
default_view = "icon-view"
show_icon_preview = False
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
icon_locations = {
    "Heed.app": (170, 305),
    "Applications": (490, 305),
}
