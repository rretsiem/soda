format = "UDZO"
files = [defines["app"]]
symlinks = {"Applications": "/Applications"}
badge_icon = defines["icon"]
background = defines["background"]

window_rect = ((200, 200), (640, 440))
default_view = "icon-view"
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False

icon_size = 128
text_size = 13
icon_locations = {
    "Soda.app": (180, 170),
    "Applications": (460, 170),
}
hide_extensions = ["Soda.app"]
