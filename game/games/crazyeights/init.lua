-- games/crazyeights/init.lua – la "scheda" di Crazy Eights (core/cardtable.lua)
return require("core.cardtable").game({
  id = "crazyeights", title = "CRAZY EIGHTS", info = "CARDS · 1P VS 3 CPU", def = "games.crazyeights.play",
  rules = {
    { "GOAL", "Be the first to empty your hand.", "First to 100 points wins." },
    { "PLAY",
      "Match the suit or the number on top.",
      "An 8 goes on anything: pick the suit.",
      "Nothing fits? Draw until one does.",
    },
    { "SCORE", "The winner takes the cards left:", "8 = 50, 10 J Q K = 10, A = 1." },
    { "KEYS", "Arrows + ENTER · SPACE draw · P pause" },
    { "TOUCH", "Tap a card to lift it, tap to play.", "Tap the stock to draw." },
  },
  icon = { { r = 8, s = 1 }, { r = 8, s = 3 }, { r = 8, s = 2 } },
  menu = {
    tagline = "MATCH SUIT OR NUMBER · EIGHTS ARE WILD",
    modes = { "EASY", "NORMAL" }, mode = 2, modeLabel = "CPU",
    play = "A game to 100 points", demo = "Four computers play",
    decor = { { { r = 8, s = 3 }, { r = 8, s = 1 } }, { { r = 8, s = 2 }, { r = 8, s = 4 } } },
  },
  stats = function(b) return string.format("WON %d / %d", b.wins or 0, b.games or 0) end,
  cells = function(b) return { { "WON", (b.wins or 0) .. " / " .. (b.games or 0) } } end,
})
