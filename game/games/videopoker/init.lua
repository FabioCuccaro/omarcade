-- games/videopoker/init.lua – la "scheda" di Video Poker (core/cardtable.lua)
return require("core.cardtable").game({
  id = "videopoker", title = "VIDEO POKER", info = "CARDS · 1P", def = "games.videopoker.play",
  rules = {
    { "GOAL", "Make the best five-card poker hand.", "A pair of jacks or better wins." },
    { "PLAY",
      "Bet 1 to 5, then DEAL.",
      "Tap the cards you want to HOLD.",
      "DRAW changes the others, once.",
      "A royal flush with bet 5 pays 4000.",
    },
    { "KEYS", "1-5 hold · SPACE deal or draw", "B bet · H advice · P pause" },
    { "TOUCH", "Tap cards to hold, then DRAW." },
  },
  icon = { { r = 10, s = 3 }, { r = 11, s = 3 }, { r = 12, s = 3 } },
  menu = {
    tagline = "JACKS OR BETTER · HOLD, DRAW, GET PAID",
    play = "Your bank is saved", demo = "The computer plays",
    decor = { { { r = 11, s = 1 }, { r = 11, s = 3 } }, { { r = 1, s = 2 }, { r = 13, s = 2 } } },
  },
  stats = function(b)
    return "BANK " .. (b.bank or 100), "BEST BANK " .. (b.best or "--") .. "   BIGGEST WIN " .. (b.win or "--")
  end,
  cells = function(b)
    return { { "BANK", b.bank or 100 }, { "BEST BANK", b.best or "--" }, { "BIGGEST WIN", b.win or "--" } }
  end,
})
