-- games/pyramid/init.lua – la "scheda" di Pyramid (core/cardtable.lua)
return require("core.cardtable").game({
  id = "pyramid", title = "PYRAMID", info = "CARDS · 1P", def = "games.pyramid.play",
  rules = {
    { "GOAL", "Clear the pyramid of 28 cards." },
    { "PAIRS",
      "Remove two free cards that add up to 13.",
      "A = 1, J = 11, Q = 12. A K goes alone.",
      "A card is free when nothing covers it.",
      "The top card of the waste counts too.",
    },
    { "STOCK", "EASY: go through it as often as you like.", "NORMAL: three times only." },
    { "KEYS", "Arrows + ENTER · Z undo · H hint" },
    { "TOUCH", "Tap one card, then its partner.", "Tap the stock to turn a card." },
  },
  icon = { { r = 13, s = 1 }, { r = 6, s = 3 }, { r = 7, s = 2 } },
  menu = {
    tagline = "PAIRS THAT ADD UP TO THIRTEEN",
    modes = { "EASY", "NORMAL" }, mode = 1, modeLabel = "STOCK",
    play = "A new pyramid", demo = "The computer plays",
    decor = { { { r = 6, s = 2 }, { r = 7, s = 3 } }, { { r = 13, s = 1 }, { r = 13, s = 4 } } },
  },
  stats = function(b)
    return string.format("CLEARED %d / %d", b.wins or 0, b.games or 0), "FEWEST CARDS LEFT " .. (b.left or "--")
  end,
  cells = function(b)
    return { { "CLEARED", (b.wins or 0) .. " / " .. (b.games or 0) }, { "BEST LEFT", b.left or "--" } }
  end,
})
