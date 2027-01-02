-- games/spades/init.lua – la "scheda" di Spades (core/cardtable.lua)
return require("core.cardtable").game({
  id = "spades", title = "SPADES", info = "CARDS · PAIRS VS CPU", def = "games.spades.play",
  rules = {
    { "GOAL", "You and NORTH against WEST and EAST.", "Take the tricks your pair has bid." },
    { "TRICKS",
      "Follow suit if you can. Spades win over",
      "the other suits. Spades can't lead until",
      "one has been played.",
    },
    { "SCORE",
      "10 per trick bid, -10 if you miss it.",
      "Each extra trick: 1 point and a bag.",
      "10 bags: -100.",
      "NIL: +100 for no tricks, else -100.",
    },
    { "KEYS", "Arrows + ENTER · P pause · ESC menu" },
    { "TOUCH", "Tap a bid. Tap a card to lift it,", "tap again to play." },
  },
  icon = { { r = 12, s = 3 }, { r = 1, s = 3 }, { r = 13, s = 3 } },
  menu = {
    tagline = "BID YOUR TRICKS · SPADES ARE TRUMP",
    modes = { "SHORT 250", "FULL 500" }, mode = 1, modeLabel = "GAME",
    play = "You and NORTH vs two CPUs", demo = "Four computers play",
    decor = { { { r = 1, s = 3 }, { r = 13, s = 3 } }, { { r = 12, s = 3 }, { r = 11, s = 3 } } },
  },
  stats = function(b) return string.format("WON %d / %d", b.wins or 0, b.games or 0) end,
  cells = function(b) return { { "WON", (b.wins or 0) .. " / " .. (b.games or 0) } } end,
})
