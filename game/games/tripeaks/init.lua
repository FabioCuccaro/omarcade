-- games/tripeaks/init.lua – la "scheda" di TriPeaks (core/cardtable.lua)
return require("core.cardtable").game({
  id = "tripeaks", title = "TRIPEAKS", info = "CARDS · 1P", def = "games.tripeaks.play",
  rules = {
    { "GOAL", "Clear the three peaks." },
    { "MOVES",
      "Take a free card one step above or",
      "below the card on the waste.",
      "Stuck? Turn a card from the stock.",
      "WRAP: K and A are neighbours too.",
    },
    { "SCORE", "A streak scores 1, 2, 3, 4...", "Each peak top is worth 15 more." },
    { "KEYS", "Arrows + ENTER · SPACE turn a card", "Z undo · H hint" },
    { "TOUCH", "Tap a card to take it, tap the stock." },
  },
  icon = { { r = 9, s = 2 }, { r = 10, s = 3 }, { r = 11, s = 1 } },
  menu = {
    tagline = "ONE UP OR ONE DOWN · CHAIN AS MANY AS YOU CAN",
    modes = { "WRAP", "NO WRAP" }, mode = 1, modeLabel = "K-A",
    play = "Three new peaks", demo = "The computer plays",
    decor = { { { r = 4, s = 1 }, { r = 5, s = 3 } }, { { r = 6, s = 2 }, { r = 7, s = 4 } } },
  },
  stats = function(b)
    return string.format("CLEARED %d / %d", b.wins or 0, b.games or 0), "BEST SCORE " .. (b.best or "--")
  end,
  cells = function(b)
    return { { "CLEARED", (b.wins or 0) .. " / " .. (b.games or 0) }, { "BEST SCORE", b.best or "--" } }
  end,
})
