-- Rex keys, migrated from tmux (~/.tmux.conf), Herdr (~/.config/herdr/config.toml),
-- Ghostty and iTerm2. Prefix: ctrl+s. Where tmux and Herdr bound the same key, Herdr's won.

-- tmux ----------------------------------------------------------------------

-- ctrl+s twice sends ctrl+s to the program (tmux:5, bind -r C-s send-prefix)
rex.bind("ctrl+s>ctrl+s", "pane.send_key", { key = "ctrl+s" })

-- Repeat mode for tmux's bind -r: ctrl+s then ctrl+r enters, enter or escape leaves
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+s>ctrl+r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")
rex.bind("repeat/ctrl+s", "pane.send_key", { key = "ctrl+s" })

-- Coarse resize, no prefix (tmux:36-39)
rex.bind("ctrl+left", "pane.resize", { amount = 10, direction = "left" })
rex.bind("ctrl+right", "pane.resize", { amount = 10, direction = "right" })
rex.bind("ctrl+down", "pane.resize", { amount = 5, direction = "down" })
rex.bind("ctrl+up", "pane.resize", { amount = 5, direction = "up" })

-- Herdr ---------------------------------------------------------------------

rex.bind("ctrl+s>r", "client.config.reload")

-- Panes
rex.bind("ctrl+s>\\", "pane.split", { direction = "right" })
rex.bind("ctrl+s>-", "pane.split", { direction = "down" })
rex.bind("ctrl+s>x", "pane.close")
rex.bind("ctrl+s>z", "pane.zoom")
rex.bind("ctrl+s>o", "pane.focus_next")
rex.bind("ctrl+s>shift+h", "pane.move", { direction = "left" })
rex.bind("ctrl+s>shift+j", "pane.move", { direction = "down" })
rex.bind("ctrl+s>shift+k", "pane.move", { direction = "up" })
rex.bind("ctrl+s>shift+l", "pane.move", { direction = "right" })
rex.bind("shift+left", "pane.resize", { direction = "left" })
rex.bind("shift+down", "pane.resize", { direction = "down" })
rex.bind("shift+up", "pane.resize", { direction = "up" })
rex.bind("shift+right", "pane.resize", { direction = "right" })
rex.bind("ctrl+s>shift+p", "pane.rename")

-- Resize mode: ctrl+s then shift+r enters, enter or escape leaves
rex.mode("resize", { exclusive = true })
rex.bind("resize/enter", "client.mode.exit")
rex.bind("resize/escape", "client.mode.exit")
rex.bind("ctrl+s>shift+r", "client.mode.enter", { name = "resize" })
rex.bind("resize/left", "pane.resize", { direction = "left" })
rex.bind("resize/down", "pane.resize", { direction = "down" })
rex.bind("resize/up", "pane.resize", { direction = "up" })
rex.bind("resize/right", "pane.resize", { direction = "right" })

-- Tabs
rex.bind("ctrl+s>c", "client.tab.new")
rex.bind("ctrl+s>,", "client.tab.rename")
rex.bind("ctrl+s>shift+7", "client.tab.close")
rex.bind("ctrl+s>1", "client.tab.goto", { index = 1 })
rex.bind("ctrl+s>2", "client.tab.goto", { index = 2 })
rex.bind("ctrl+s>3", "client.tab.goto", { index = 3 })
rex.bind("ctrl+s>4", "client.tab.goto", { index = 4 })
rex.bind("ctrl+s>5", "client.tab.goto", { index = 5 })
rex.bind("ctrl+s>6", "client.tab.goto", { index = 6 })
rex.bind("ctrl+s>7", "client.tab.goto", { index = 7 })
rex.bind("ctrl+s>8", "client.tab.goto", { index = 8 })
rex.bind("ctrl+s>9", "client.tab.goto", { index = 9 })
rex.bind("ctrl+s>p", "client.tab.previous")
rex.bind("ctrl+s>n", "client.tab.next")

-- Sessions (Herdr workspaces)
rex.bind("ctrl+s>w", "session.switch")
rex.bind("ctrl+s>s", "session.switch")
rex.bind("ctrl+s>shift+c", "session.new")
rex.bind("ctrl+s>shift+4", "session.rename")
rex.bind("ctrl+s>shift+d", "session.close")
rex.bind("ctrl+s>shift+9", "session.previous")
rex.bind("ctrl+s>shift+0", "session.next")

rex.bind("ctrl+s>shift+s", "client.settings")

-- iTerm2 (Default profile): ctrl+digit sends a control byte -------------------

rex.bind("ctrl+2", "pane.send_key", { key = "ctrl+space" })   -- 0x00
rex.bind("ctrl+3", "pane.send_key", { key = "esc" })          -- 0x1b
rex.bind("ctrl+4", "pane.send_key", { key = "ctrl+\\" })      -- 0x1c
rex.bind("ctrl+5", "pane.send_key", { key = "ctrl+]" })       -- 0x1d
rex.bind("ctrl+6", "pane.send_key", { key = "ctrl+shift+6" }) -- 0x1e
rex.bind("ctrl+7", "pane.send_key", { key = "ctrl+shift+-" }) -- 0x1f
rex.bind("ctrl+8", "pane.send_key", { key = "backspace" })    -- 0x7f
rex.bind("ctrl+-", "pane.send_key", { key = "ctrl+shift+-" }) -- 0x1f
