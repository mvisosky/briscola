# Briscola

The classic Italian trick-taking card game.

Made with LÖVE

![Main menu with the four opponents: Nonna Rosa, Zio Beppe, Il Professore and Il Conte, the choice between 1 vs 1 and 2 vs 2 with partners, the match length, and the How to play, Options and Quit buttons](docs/screenshots/menu.png)

## Screenshots

![A game in progress against Il Conte on Insane difficulty](docs/screenshots/gameplay.png)

*Playing against Il Conte, who has just taken a trick. The points legend is in the corner, and the trump suit is shown top left.*

![A 2 vs 2 game: you and Zio Beppe against Il Conte and Il Professore](docs/screenshots/gameplay4.png)

*2 vs 2 with partners. Zio Beppe, your partner, has announced the Asso di briscola, so it stays on show under his name. Il Conte has just told his partner "No briscole here." Everyone hears the table talk.*

![The end-of-game summary against Nonna Rosa](docs/screenshots/result.png)

*The result screen: both scores, the counting cards each player won, and a parting word from your opponent.*

![All 40 cards of the Italian deck, drawn in code](docs/screenshots/cards.png)

*All 40 cards, drawn entirely in code. Press F2 in the game to see this view.*

## Run
    love .            (or drag the folder onto love.exe)

## Building a release
Run `./build.ps1` in PowerShell from the project folder. It runs the rules tests, then writes
to `release/`:

- `briscola.love`: the game on its own (`main.lua`, `conf.lua`, `src/`). It runs anywhere
  LÖVE 11.5 is installed; double-click it or run `love briscola.love`.
- `briscola-win64.zip`: a standalone Windows build. It contains `briscola.exe` (love.exe with
  the game fused on), LÖVE's DLLs, its `license.txt` and this README. Unzip it and run
  `briscola.exe`; nothing needs to be installed.

Options: `-LoveOnly` builds just the `.love`, `-SkipTests` skips the tests, and
`-LovePath <folder>` points at a LÖVE install other than `C:\Program Files\LOVE`.
Both builds keep settings and stats in `%APPDATA%\LOVE\briscola`.

## Controls
- Click or tap a card, or press 1–3, to play it
- Hold Space (or hold the table on mobile) to speed up animations
- Esc (or the **Menu** button) pauses; F11 toggles fullscreen; F2 shows all 40 card faces
- O on the main menu opens Options (see below)
- M mutes or unmutes sound (remembered between sessions)
- N turns the background music on or off (remembered between sessions)
- Q turns the opponent's speech-bubble quips on or off (remembered between sessions)
- Once a player passes 60 points with cards still to play, you can end the game
  there (Enter) or play it out for the final score (P)
- In 2 vs 2, press T (or click/tap **Talk to partner**) on your turn to open the table talk menu
- On the main menu, Tab switches between 1 vs 1 and 2 vs 2, and B cycles the match length
  (Single game, Best of 3, Best of 5). Both are remembered between sessions
- C (or tapping the corner points/tracker panel on mobile) shows or hides the card tracker
  during a game (remembered between sessions)

## Options
Open **Options** from the main menu (button, or press O) or from the pause menu (Esc during
a game). Everything here is remembered between sessions.

![The Options screen: music and sound-effect volume sliders, window size, fullscreen, the card tracker and the card deck, with a preview of the deck](docs/screenshots/options.png)

- **Music volume** and **Sound effects**: sliders from 0% to 100% in 5% steps. Drag them
  with the mouse or use the arrow keys. A sample card snap plays when you set the
  sound-effect level. M (mute) and N (music on/off) still work, and the Options screen
  tells you when either is switched off.
- **Window size**: step through 16:10 sizes from 960×600 to 2560×1600 with the `<` / `>`
  buttons. Only sizes that fit your monitor are offered, and the window re-centres itself.
  If you resize the window by dragging its edges, that size is kept too (desktop only).
- **Fullscreen**: on or off. F11 does the same (desktop only).
- **Card tracker**: on or off (off by default). C does the same during a game; see below.
- **Opponent quips**: on or off (shown in Options on mobile instead of the window settings;
  Q does the same on desktop).
- **Card deck**: Classico, Napoletane, Piacentine or Trevigiane, with a preview of the
  back, an ace, a pip card and a king; see below. The change is immediate.

Keyboard: Up/Down chooses a setting, Left/Right changes it, Esc closes (on mobile, tap
outside the panel to close).

## Mobile
On Android and iOS, the game runs fullscreen within the device's safe area and renders
fonts at native high-DPI resolution.

- **Responsive layout**: scales cards, buttons, and text between phone and tablet screen
  sizes, and expands side HUD panels into extra horizontal space on widescreen displays.
- **Touch controls**: tap a card to play, hold the table during animations to speed them
  up, tap the corner **Card points** / **Card tracker** panel to toggle the tracker, and
  tap outside Options to close it.

## Card tracker
Keeping track of which counting cards have gone is the core skill of Briscola. To practise it
with some help, switch on the **card tracker** in Options or press C during a game. The points
legend in the corner then becomes a grid with a column for each suit (the briscola column
is shaded) and a row for each counting card:

![A match game against Il Conte with the card tracker showing in the corner and the match score under the briscola](docs/screenshots/tracker.png)

- a gold dot means the card is still out, in the deck or in another player's hand
- a ring means it's in your hand
- a faint dot means it has been played

The bottom row counts the 0-point cards still out in each suit. Under the grid are the
points still out and how many briscole are still out. The tracker only uses what you
could know at the table: the cards that have been played and the ones in your hand.

## Card decks
Italy has many regional card patterns. Besides the house deck, there are three original
decks in the spirit of the best-known regional styles, all drawn in code. Choose one under
**Card deck** in Options.

![The same eight cards in each of the four decks: Classico, Napoletane, Piacentine and Trevigiane](docs/screenshots/decks.png)

- **Classico**: the house deck, with framed cards, index boxes, laurel aces and full-length
  figures named on a banner.
- **Napoletane**: in the southern style, with bold numerals in two corners, rough-hewn clubs,
  sunburst aces and a blue tartan back.
- **Piacentine**: in the northern style, with two-headed court figures, curved swords
  nested in ovals, clubs crossed in a sheaf, small boxed numerals and a
  terracotta back.
- **Trevigiane**: in the Venetian style, with two-headed court figures, long straight swords and
  batons crossed through the centre, small boxed numerals and a plum back.

Your chosen deck is used everywhere, including the suit symbols in the corner panels and the
F2 gallery.

## Matches
The button beside 1 vs 1 / 2 vs 2 on the main menu (or B) sets the match length: **Single
game**, **Best of 3** or **Best of 5**. In a match, the running score sits under the
briscola panel, and the result screen shows the match score and offers **Next game**.
Once one side has won enough games, the screen announces the match winner and offers
**New match**. A drawn game (60 each) counts for neither side. The lead alternates from
game to game, and every game still counts in your win/loss record.

## 2 vs 2 with partners
Choose **2 vs 2 · partners** on the main menu to play four-handed Briscola. You and your
partner sit opposite each other, against the two players on your left and right. Play
passes to the right. Partners pool their tricks, and the team with 61 or more of the 120
points wins. Each difficulty seats a different cast, and all three computer players play
at the chosen difficulty.

**Table talk** is open, as in *briscola parlata*: everyone at the table hears it, opponents
included. On your turn you can say one thing per trick:

- tell your partner about your hand: "I have the Asso di briscola", "I have the Tre di
  briscola", "I've got briscole", "No briscole here", "I'm holding a carico". Only true
  claims are offered.
- ask your partner to load points onto a trick you'll win ("Caricami!") or to play low
  ("Liscio!").

The computer players talk to their own partners in the same way, and they listen to
everything said at the table. Announced trumps stay on show under the player's name
until they are played. When the Hard and Insane players sample the hidden hands, they
only consider hands that fit what has been said.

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

## Music
The background music is a small book of original "elevator music" songs, synthesized live
while you play: a D minor lounge loop (also the main-menu theme), a bossa nova in F, a jazz
waltz in G and an easy swing in Bb with a walking bass. Every new match, including Play
again, fades into a different song chosen at random, in a slightly different key. The
melodies are improvised as the song plays, so no two plays are quite the same.

## Developer flags
Requires LÖVE 11.x (developed and tested with 11.5).

    lovec . --test [--games=N]   rules tests + AI-vs-AI tournament (headless)
    lovec . --test --match=insane,hard --deals=50 [--budget=0.25]
                                 one matchup; each deal is played twice with seats swapped
    lovec . --shots              screenshots of gallery/menu/options/table into the save folder
                                 (all screenshot flags ignore the saved window size)
    lovec . --decks              the F2 gallery in every deck style (deck_<id>.png), with render times
    lovec . --musicwav[=SECS[,N]] renders each song (or just song N) to musicN.wav in the save folder
    lovec . --autoplay[=insane]  plays a full game hands-off (vs Hard, or the given level)
    lovec . --test --match4=hard,medium --deals=20
                                 2 vs 2 team matchup; each deal is played twice with teams swapped
    lovec . --autoplay4[=hard]   plays a full 2 vs 2 game hands-off (Medium, or the given level)
    lovec . --shots4[=level]     screenshots of the 2 vs 2 menu, rules, table and talk menu
    lovec . --shot4[=level]      plays a 2 vs 2 game and saves gameplay4.png on your turn
                                 once there are cards on the table and table talk on show

All card art (`src/art.lua`), sound effects (`src/sfx.lua`) and music (`src/music.lua`)
are generated in code; there are no image or audio assets.