# Briscola

The classic Italian trick-taking card game for LÖVE 11.x: you against the computer.

## Run
    love .            (or drag the folder onto love.exe)

## Controls
- Click a card, or press 1–3, to play it
- Hold Space to speed up animations
- Esc pauses; F11 toggles fullscreen; F2 shows all 40 card faces
- M mutes or unmutes sound (remembered between sessions)
- N turns the background music on or off (remembered between sessions)
- Once a player passes 60 points with cards still to play, you can end the game
  there (Enter) or play it out for the final score (P)

## Difficulty
- **Easy**: plays mostly at random
- **Medium**: rule-based play (cheapest winning card, saves trumps, discards low cards)
- **Hard**: tracks every card played. Before the deck runs out, it uses Monte Carlo
  sampling of the hidden cards with simulated playouts. Once the deck is empty it plays
  perfectly with exact minimax search.
- **Insane**: thinks for about 1 second per move with the same sampling approach, but
  imagines thousands of possible hidden hands instead of 120. Its playouts use card
  tracking, and it switches to a fast exact solver while cards are still left in the deck.
  It also weights each guessed hand by how well it fits the way you've actually played.

## Developer flags
    lovec . --test [--games=N]   rules tests + AI-vs-AI tournament (headless)
    lovec . --test --match=insane,hard --deals=50 [--budget=0.25]
                                 one matchup; each deal is played twice with seats swapped
    lovec . --shots              screenshots of gallery/menu/table into the save folder
    lovec . --musicwav[=SECS]    renders the background music to music.wav in the save folder
    lovec . --autoplay[=insane]  plays a full game hands-off (vs Hard, or the given level)

All card art (`src/art.lua`), sound effects (`src/sfx.lua`) and music (`src/music.lua`)
are generated in code; there are no image or audio assets.
