# Read at login, by Kirkshell as by KDE Plasma. Going back to an earlier kirkus version (System Update)
# can bring back an earlier Firefox; without this, Firefox would then refuse to open your profile
# ("You've launched an older version of Firefox") and offer to make a new, empty one.
export MOZ_ALLOW_DOWNGRADE=1
