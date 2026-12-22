-- Windows yazi init -- config/yazi/init.lua'nin Windows karsiligi.
-- Gerekceler ve olcumler Linux dosyasinda. Alinmayanlar: sshfs (Linux/Mac) ve
-- sduf (`df` ister, Windows desteklenmiyor).

-- Ornekler arasi yank/paste.
require("session"):setup({
	sync_yanked = true,
})

require("full-border"):setup {
	set = "rounded",
}

-- Isaretler theme.toml'un [git] bolumunde.
require("git"):setup({
	order = 1500,
})

-- Veritabaninda olmayan uzanti file(1)'e duser (YAZI_FILE_ONE).
require("mime-ext.local"):setup({
	fallback_file1 = true,
})

require("what-size"):setup()

-- Durum cubugunda imlecin ustundeki girdinin mtime'i.
Status:children_add(function(self)
	local h = self._current.hovered
	local t = h and h.cha.mtime
	if not t or t == 0 then
		return ""
	end
	return ui.Line {
		ui.Span(" " .. os.date("%Y-%m-%d %H:%M", math.floor(t))):style(th.status.perm_type),
		ui.Span(" "),
	}
end, 900, Status.RIGHT)

-- Kopya/tasima bitince bildirim.
local function paste_done(title, items)
	local n = #items
	if n == 0 then
		return
	end
	local what = n == 1 and tostring(items[1].to.name) or string.format("%d items", n)
	ya.notify({
		title = title,
		content = what .. " → " .. tostring(items[1].to.parent),
		timeout = 4,
		level = "info",
	})
end

ps.sub("duplicate", function(body) paste_done("Copied", body.items) end)
ps.sub("move", function(body) paste_done("Moved", body.items) end)
