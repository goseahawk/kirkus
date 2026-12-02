# Plasma reads this at login. It makes System Settings use kirkus's build of the Touchpad page (KDE's
# own page with "Physical clicks: Ignore" added), but only when that build was made for the
# plasma-desktop that's installed. Otherwise System Settings shows KDE's page as it comes.
# See DEVELOPMENT.md, "Touchpad page".
kirkus_tp=/usr/lib/kirkus
if [ -r "$kirkus_tp/touchpad-page.version" ] && read -r kirkus_tp_built < "$kirkus_tp/touchpad-page.version"; then
  for kirkus_tp_db in /var/lib/pacman/local/plasma-desktop-"$kirkus_tp_built"-*; do
    if [ -n "$kirkus_tp_built" ] && [ -d "$kirkus_tp_db" ]; then
      export QT_PLUGIN_PATH="$kirkus_tp/plugins${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
    fi
  done
fi
unset kirkus_tp kirkus_tp_built kirkus_tp_db
