# Briscola

The classic Italian trick-taking card game.

Made with LÖVE

![Main menu with the four opponents: Nonna Rosa, Zio Beppe, Il Professore and Il Conte](docs/screenshots/menu.png)

## Screenshots

![A game in progress against Il Conte on Insane difficulty](docs/screenshots/gameplay.png)

*Playing against Il Conte, who has just taken a trick. The points legend is in the corner, and the trump suit is shown top left.*

![The end-of-game summary against Nonna Rosa](docs/screenshots/result.png)

*The result screen: both scores, the counting cards each player won, and a parting word from your opponent.*

![All 40 cards of the Italian deck, drawn in code](docs/screenshots/cards.png)

*All 40 cards, drawn entirely in code. Press F2 in the game to see this view.*

## Run
    love .            (or drag the folder onto love.exe)

## Controls
- Click a card, or press 1–3, to play it
- Hold Space to speed up animations
- Esc pauses; F11 toggles fullscreen; F2 shows all 40 card faces
- M mutes or unmutes sound (remembered between sessions)
- N turns the background music on or off (remembered between sessions)
- Q turns the opponent's speech-bubble quips on or off (remembered between sessions)
- Once a player passes 60 points with cards still to play, you can end the game
  there (Enter) or play it out for the final score (P)

## Opponents
Each difficulty has its own opponent, drawn in code in the same style as the court cards.
Their expressions react to the game: they think, gloat over big tricks, sulk when they
lose one, and comment now and then.

- **Easy (Nonna Rosa)**: plays mostly at random
- **Medium (Zio Beppe)**: rule-based play (cheapest winning card, saves trumps, discards low cards)
- **Hard (Il Professore)**: tracks every card played. Before the deck runs out, it uses Monte Carlo
  sampling of the hidden cards with simulated playouts. Once the deck is empty it plays
  perfectly with exact minimax search.
- **Insane (Il Conte)**: thinks for about 1 second per move with the same sampling approach, but
  imagines thousands of possible hidden hands instead of 120. Its playouts use card
  tracking, and it switches to a fast exact solver while cards are still left in the deck.
  It also weights each guessed hand by how well it fits the way you've actually played.

## Developer flags
Requires LÖVE 11.x (developed and tested with 11.5).

    lovec . --test [--games=N]   rules tests + AI-vs-AI tournament (headless)
    lovec . --test --match=insane,hard --deals=50 [--budget=0.25]
                                 one matchup; each deal is played twice with seats swapped
    lovec . --shots              screenshots of gallery/menu/table into the save folder
    lovec . --musicwav[=SECS]    renders the background music to music.wav in the save folder
    lovec . --autoplay[=insane]  plays a full game hands-off (vs Hard, or the given level)

All card art (`src/art.lua`), sound effects (`src/sfx.lua`) and music (`src/music.lua`)
are generated in code; there are no image or audio assets.
