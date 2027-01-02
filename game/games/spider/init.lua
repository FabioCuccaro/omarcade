-- games/spider/init.lua – la "scheda" di Spider (core/cardtable.lua)
return require("core.cardtable").game({
  id = "spider", title = "SPIDER", info = "CARDS · 1P", def = "games.spider.play",
  rules = {
    { "GOAL", "Build 8 runs from K down to A in one", "suit: each full run leaves the table." },
    { "MOVES",
      "Any card goes on one a step higher.",
      "Only runs of one suit move together.",
      "An empty column takes any card.",
      "The stock deals a card on each column,",
      "but not while a column is empty.",
    },
    { "SCORE", "Start 500, -1 per move, +100 per run." },
    { "KEYS", "Arrows + ENTER · Z undo · H hint", "SPACE on the stock deals · P pause" },
    { "TOUCH", "Drag cards, or tap a card to send it", "to the best place. Tap the stock." },
  },
  icon = { { r = 13, s = 3 }, { r = 12, s = 3 }, { r = 11, s = 3 } },
  menu = {
    portrait = false, tagline = "TWO DECKS · TEN COLUMNS · EIGHT RUNS FROM KING TO ACE",
    modes = { "1 SUIT", "2 SUITS", "4 SUITS" }, mode = 1, modeLabel = "SUITS",
    play = "A new deal", demo = "The computer tries",
    decor = { { { r = 13, s = 3 }, { r = 12, s = 3 } }, { { r = 2, s = 1 }, { r = 1, s = 1 } } },
  },
  stats = function(b)
    return string.format("WON %d / %d", b.wins or 0, b.games or 0), "BEST SCORE " .. (b.best or "--")
  end,
  cells = function(b)
    return { { "WON", (b.wins or 0) .. " / " .. (b.games or 0) }, { "BEST SCORE", b.best or "--" } }
  end,
})
